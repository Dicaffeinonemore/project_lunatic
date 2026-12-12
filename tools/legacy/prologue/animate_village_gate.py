"""Expand floor depth and unify animation layout for 02-burning-village-gate."""
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter
from prologue_dirt_detail import enhance_dirt_floor

ROOT = Path(__file__).resolve().parents[1]
LAYERS = ROOT / "output/prologue-maps-v3-forest-layers"
SCENE_ID = "02-burning-village-gate"
SCENE = LAYERS / SCENE_ID
OUT = SCENE / "animation"
LIFT = 78


def byte(a):
    return np.clip(a, 0, 255).astype("uint8")


def extend_road_02(floor):
    src = np.array(floor.convert("RGB"))
    w, h = floor.size
    target_h = h + LIFT
    soil = src[:30].copy()
    for off, flip, y0, y1 in [(520, False, 26, 86), (-410, True, 26, 86), (0, False, 30, None)]:
        if off:
            strip = np.roll(src[y0:y1], off, axis=1)
            join = off % w
            fade = np.hanning(78)[20:58]
            fade = np.minimum(1, (fade - 0.5) * 3)[None, :, None]
            reg = strip[:, join - 19:join + 19]
            reg[:] = byte(reg * (1 - fade) + src[y0:y1, 864:902] * fade)
            if flip:
                strip = strip[:, ::-1]
            overlap = 14
        else:
            strip = src[y0:]
            overlap = len(soil) + len(strip) - target_h
        overlap = max(8, min(overlap, len(soil), len(strip)))
        diff = soil[-overlap:].astype(float) - strip[:overlap]
        cost = np.sum(diff ** 2, axis=2)
        prev_idx = np.zeros_like(cost, dtype=int)
        for i in range(1, w):
            v = np.pad(cost[:, i - 1], 1, constant_values=np.inf)
            cands = np.stack([v[:-2], v[1:-1] - 80, v[2:]])
            prev_idx[:, i] = cands.argmin(0) - 1
            cost[:, i] += cands.min(0)
        cut = [cost[:, -1].argmin()]
        for i in range(w - 1, 0, -1):
            cut.append(cut[-1] + prev_idx[cut[-1], i])
        alpha = np.clip((np.arange(overlap)[:, None] - cut[::-1]) * 0.42 + 0.5, 0, 1)
        soil[-overlap:] = byte(soil[-overlap:] + alpha[..., None] * -diff)
        soil = np.concatenate([soil, strip[overlap:]])
    assert len(soil) == target_h, f"Expected {target_h}, got {len(soil)}"
    y, x = np.mgrid[:target_h, :w]
    shade = np.clip((y - 25) / 195, 0, 1)
    soil = byte(soil * (1 - 0.14 * shade + 0.032 * np.sin(0.009 * x + 0.016 * y) * shade)[..., None])
    result = Image.fromarray(soil).convert("RGBA")
    result.paste(floor.crop((0, 0, w, 28)))
    return enhance_dirt_floor(result, seed=202, bottom_keep=24, top_keep=22)


def framing_02(bg_rgba, seam_y=568):
    w, src_h = bg_rgba.size
    floor_y = seam_y - LIFT
    h = src_h - LIFT
    y, x = np.indices((h, w))
    sy = np.interp(y, [0, 140, 290, 405, floor_y, h - 1], [0, 176, 365, 483, seam_y, src_h - 1])
    disk = np.clip((68 - np.hypot(x - 623, y - 56)) / 24, 0, 1)
    sy += disk * (y + 12 - sy)
    sy = np.clip(sy, 0, src_h - 1.001)
    row = sy.astype(int)
    gain = (sy - row).astype("f")[..., None]
    alpha = bg_rgba.getchannel("A").crop((0, LIFT, w, src_h))

    def project(rgb_arr):
        out = Image.fromarray(byte(rgb_arr[row, x] * (1 - gain) + rgb_arr[(row + 1).clip(max=src_h - 1), x] * gain + 0.5))
        out.putalpha(alpha)
        return out

    return project, floor_y


def gif_encoder(first):
    w, h = first.size
    sample = Image.new("RGB", (w, h + 120))
    sample.paste(first)
    for j, (sx, sy) in enumerate([(550, 10), (1100, 180), (280, 180), (1650, 180), (1200, 340), (800, 220)]):
        sample.paste(first.crop((sx, sy, sx + 362, sy + 120)), (j * 362, h))
    palette = sample.quantize(colors=255, method=Image.Quantize.MEDIANCUT).getpalette()[:765]
    colors = np.asarray(palette).reshape(-1, 3).astype("f")
    table = np.empty(64 ** 3, dtype="uint8")
    for left in range(0, len(table), 4096):
        n = np.arange(left, left + 4096)
        pts = np.stack([n >> 12, (n >> 6) & 63, n & 63], axis=1).astype("f") * 4 + 1.5
        dist = sum((pts[:, c, None] - colors[:, c]) ** 2 for c in range(3))
        table[left:left + 4096] = dist.argmin(axis=1)

    def encode(frame):
        r, g, b = np.asarray(frame).astype(np.uint32).transpose(2, 0, 1) >> 2
        res = Image.fromarray(table[(r << 12) + (g << 6) + b])
        res.putpalette(palette + [0, 0, 0])
        return res

    return encode


def main():
    layout_root = json.loads((LAYERS / "layout.json").read_text(encoding="utf-8"))
    scene_layout = next(item for item in layout_root["scenes"] if item["id"] == SCENE_ID)
    with Image.open(SCENE / "background.png") as im:
        cleaned_bg = im.convert("RGBA")
    with Image.open(SCENE / "floor.png") as im:
        orig_floor = im.convert("RGBA")

    cleaned_arr = np.array(cleaned_bg.convert("RGB"))
    floor = extend_road_02(orig_floor)
    project, floor_y = framing_02(cleaned_bg, seam_y=scene_layout["floor"]["offset"][1])

    # Load existing 02 animated GIF frames, replace bandit box with cleaned palisade, re-frame, composite new floor.
    gif_path = OUT / f"{SCENE_ID}.gif"
    el = json.loads((LAYERS / "element-layout.json").read_text(encoding="utf-8"))
    s_el = next(x for x in el["scenes"] if x["id"] == SCENE_ID)
    l_bandit = next(x for x in s_el["layers"] if x["id"] == "axe-bandit")
    bx, by = l_bandit["offset"]
    with Image.open(LAYERS / l_bandit["file"]) as elem:
        bandit_a = elem.convert("RGBA").getchannel("A").point(lambda v: 255 if v > 15 else 0).filter(ImageFilter.MaxFilter(11))
    full_m = np.zeros((cleaned_bg.height, cleaned_bg.width), dtype=bool)
    full_m[by:by + bandit_a.height, bx:bx + bandit_a.width] = np.array(bandit_a) > 0
    full_m[552:564, 80:160] = True
    m_patch = Image.fromarray((full_m[436:568, 76:162].astype("uint8") * 255)).filter(ImageFilter.GaussianBlur(2))
    m_alpha = (np.array(m_patch).astype("f") / 255.0)[..., None]
    clean_palisade = cleaned_arr[436:568, 76:162].astype("f")

    rendered = []
    bg_first = None
    with Image.open(gif_path) as gif:
        n_frames = gif.n_frames
        frame_ms = gif.info.get("duration", 50)
        for fi in range(n_frames):
            gif.seek(fi)
            fr_arr = np.array(gif.convert("RGB"))
            # Use animated GIF pixels down to max seam (586), and cleaned background for underlap (586..610).
            src_610 = np.vstack([fr_arr[:586], cleaned_arr[586:610]])
            reg = src_610[436:568, 76:162].astype("f")
            src_610[436:568, 76:162] = np.clip(reg * (1.0 - m_alpha) + clean_palisade * m_alpha, 0, 255).astype("uint8")

            bg_lifted = project(src_610)
            if fi == 0:
                bg_first = bg_lifted
            comp = Image.new("RGBA", tuple(scene_layout["canvas"]))
            comp.alpha_composite(bg_lifted)
            comp.alpha_composite(floor, (0, floor_y))
            rendered.append(comp.convert("RGB"))

    bg_first.save(OUT / "background.png")
    floor.save(OUT / "floor.png")
    encode = gif_encoder(rendered[0])
    gif_frames = [encode(fr) for fr in rendered]
    gif_frames[0].save(
        gif_path,
        save_all=True,
        append_images=gif_frames[1:],
        duration=frame_ms,
        loop=0,
        disposal=1,
        transparency=255,
        optimize=True,
    )

    walk = [scene_layout["walkYSource"][0] - LIFT, scene_layout["walkYSource"][1]]
    world_scale = round(540 / scene_layout["canvas"][1], 6)
    metadata = {
        "id": SCENE_ID,
        "canvas": scene_layout["canvas"],
        "worldOrigin": [0, 0],
        "worldPixelsPerSourcePixel": world_scale,
        "background": {"file": "background.png", "offset": [0, 0]},
        "floor": {"file": "floor.png", "offset": [0, floor_y]},
        "seam": [[pt[0], pt[1] - LIFT] for pt in scene_layout["seam"]],
        "walkYSource": walk,
        "walkYWorld": [round(world_scale * y, 2) for y in walk],
        "preview": {"file": f"{SCENE_ID}.gif", "frames": n_frames, "frameMs": frame_ms, "loop": True},
    }
    (OUT / "layout.json").write_text(json.dumps(metadata, indent=2) + "\n", encoding="utf-8")
    print(f"{SCENE_ID}: lifted={LIFT}, floor_y={floor_y}, walkYWorld={metadata['walkYWorld']}")


if __name__ == "__main__":
    main()