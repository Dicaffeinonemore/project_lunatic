"""Apply 540px full-height framing, heroLighting metadata, and dirt-floor detail across prologue scenes."""
import json
from pathlib import Path

import numpy as np
from PIL import Image
from prologue_dirt_detail import enhance_dirt_floor

ROOT = Path(__file__).resolve().parents[1]
LAYERS = ROOT / "output/prologue-maps-v3-forest-layers"
WORLD_SCALE = round(540 / 724, 6)  # 0.745856 -> 724 * scale = 540.00px, 2172 * scale = 1620.00px

HERO_LIGHTING = {
    "preset": "prologue_fire",
    "barel": {
        "tintColor": [1.06, 0.95, 0.87],
        "tintStrength": 0.28,
        "rimColor": [1.0, 0.48, 0.14],
        "rimStrength": 0.48,
        "rimWidth": 2.0,
        "lightDir": [0.18, -0.98],
    },
    "viesa": {
        "tintColor": [1.04, 0.96, 0.89],
        "tintStrength": 0.16,
        "rimColor": [1.0, 0.64, 0.22],
        "rimStrength": 0.42,
        "rimWidth": 2.0,
        "lightDir": [0.18, -0.98],
    },
}


def encode_gif_frames(rgb_frames, out_path, duration=50, loop=0):
    first = rgb_frames[0]
    w, h = first.size
    sample = Image.new("RGB", (w, h + 120))
    sample.paste(first)
    for i in range(8):
        sx = (i * 251) % max(1, w - 240)
        sy = (i * 89) % max(1, h - 120)
        sample.paste(first.crop((sx, sy, sx + 240, sy + 120)), (i * 240, h))
    pal = sample.quantize(colors=255, method=Image.Quantize.MEDIANCUT).getpalette()[:765]
    colors = np.asarray(pal).reshape(-1, 3).astype("f")
    table = np.empty(64 ** 3, dtype="uint8")
    for left in range(0, len(table), 4096):
        idx = np.arange(left, left + 4096)
        pts = np.stack([idx >> 12, (idx >> 6) & 63, idx & 63], axis=1).astype("f") * 4 + 1.5
        dist = sum((pts[:, c, None] - colors[:, c]) ** 2 for c in range(3))
        table[left:left + 4096] = dist.argmin(axis=1)
    encoded = []
    for fr in rgb_frames:
        r, g, b = np.asarray(fr).astype(np.uint32).transpose(2, 0, 1) >> 2
        q = Image.fromarray(table[(r << 12) + (g << 6) + b])
        q.putpalette(pal + [0, 0, 0])
        encoded.append(q)
    encoded[0].save(
        out_path,
        save_all=True,
        append_images=encoded[1:],
        duration=duration,
        loop=loop,
        disposal=1,
        transparency=255,
        optimize=True,
    )


def enhance_scene_floor_and_gif(sid, seed, bottom_keep=24, top_keep=20):
    ad = LAYERS / sid / "animation"
    al = json.loads((ad / "layout.json").read_text(encoding="utf8"))
    floor_path = ad / al["floor"]["file"]
    floor_y = al["floor"]["offset"][1]
    with Image.open(floor_path) as im:
        enhanced = enhance_dirt_floor(im.convert("RGBA"), seed=seed, bottom_keep=bottom_keep, top_keep=top_keep)
    enhanced.save(floor_path)

    gif_path = ad / al["preview"]["file"]
    frames = []
    with Image.open(gif_path) as gif:
        duration = gif.info.get("duration", 50)
        loop = gif.info.get("loop", 0)
        for fi in range(gif.n_frames):
            gif.seek(fi)
            fr = gif.convert("RGBA")
            fr.alpha_composite(enhanced, (0, floor_y))
            frames.append(fr.convert("RGB"))
    encode_gif_frames(frames, gif_path, duration=duration, loop=loop)
    print(f"Enhanced dirt floor & GIF for {sid}")


def sync_all_layouts_540():
    root_path = LAYERS / "layout.json"
    root_doc = json.loads(root_path.read_text(encoding="utf8"))
    root_doc["worldPixelsPerSourcePixel"] = WORLD_SCALE
    root_doc["heroLighting"] = HERO_LIGHTING
    for s in root_doc["scenes"]:
        s["worldOrigin"] = [0, 0]
        s["walkYWorld"] = [round(y * WORLD_SCALE, 2) for y in s["walkYSource"]]
    root_path.write_text(json.dumps(root_doc, indent=2) + "\n", encoding="utf8")

    for s in root_doc["scenes"]:
        sid = s["id"]
        lp = LAYERS / sid / "animation/layout.json"
        al = json.loads(lp.read_text(encoding="utf8"))
        al["worldOrigin"] = [0, 0]
        al["worldPixelsPerSourcePixel"] = WORLD_SCALE
        al["walkYWorld"] = [round(y * WORLD_SCALE, 2) for y in al["walkYSource"]]
        al["heroLighting"] = HERO_LIGHTING
        lp.write_text(json.dumps(al, indent=2) + "\n", encoding="utf8")
        span = round(al["walkYWorld"][1] - al["walkYWorld"][0], 2)
        print(f"Synced 540px layout: {sid} walkYWorld={al['walkYWorld']} (span={span}px)")


if __name__ == "__main__":
    enhance_scene_floor_and_gif("02-burning-village-gate", seed=202, bottom_keep=24, top_keep=22)
    enhance_scene_floor_and_gif("05-butchers-corner", seed=505, bottom_keep=22, top_keep=18)
    sync_all_layouts_540()
