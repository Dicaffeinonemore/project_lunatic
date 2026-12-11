"""Add the 뇌격 두루마리 (lightning scroll, I key) motion to both heroes' moveset art.

Sources: AutoSprite sheets, 4×4 cells of 1536px, 16 frames, feet on one ground line.
    assets/barel/autosprite/바렐 뇌격 두루마리 16f.png
    assets/viesa/autosprite/비에사 뇌격 두루마리 16f.png

Each hero gets a clip "cast" in hero-moveset-data.js / godot/phase14/movesets/frames.json,
on its own page godot/phase14/movesets/art/<hero>-cast.webp. The other clips and pages
are left as they are (build-hero-movesets.py needs the original ZIPs), so run this again
after a full moveset rebuild.

Size and pivot follow build-hero-movesets.py: the standing frame 0 is scaled to the
hero's display height × 2 atlas px (pixelScale 0.5), the ground line is frame 0's feet
and x is the cell centre (768).

The game plays "cast" over MAGIC.dur (640ms); the lightning strikes at MAGIC.fire (380ms).
All 16 source frames play in order over 32 slots of 20ms. Slot 19 starts the sheet's
lightning burst (Barel) or scroll discharge (Viesa). The original effects and any
intentional transparency within each source cell are included in the atlas.

Each frame also carries a visual aim point for the web cast glow. The raised hand is
specified explicitly while lightning extends above it.
"""
import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
CELL, COLUMNS, CENTRE = 1536, 4, 768
PIXELS_PER_UNIT = 2
PAGE = 2048
PAD = 2
DURATION_MS, FIRE_MS, SLOT_MS = 640, 380, 20

# hero: (sheet, standing height in world px, first strike frame, slots per source frame)
HEROES = {
    "barel": ("assets/barel/autosprite/바렐 뇌격 두루마리 16f.png", 142 * 0.72, 9,
              (1, 2, 2, 2, 2, 2, 2, 3, 3, 2, 2, 2, 2, 2, 2, 1)),
    "viesa": ("assets/viesa/autosprite/비에사 뇌격 두루마리 16f.png", 136 * 0.72, 10,
              (1, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 3)),
}

# Cell coordinates for the fist/open hand on frames with effects above or beside it.
RELEASE_TIPS = {
    "barel": {9: (805, 833), 10: (805, 833), 11: (805, 833), 12: (805, 829), 13: (848, 855)},
    "viesa": {10: (780, 775), 11: (780, 775)},
}


def cell(sheet, index):
    x, y = index % COLUMNS * CELL, index // COLUMNS * CELL
    return sheet.crop((x, y, x + CELL, y + CELL)).convert("RGBA")


def build(hero, path, display, release, holds):
    sheet = Image.open(ROOT / path)
    assert sheet.width == sheet.height == CELL * COLUMNS, f"{path}: expected {CELL * COLUMNS}px square"
    assert len(holds) == COLUMNS ** 2 and min(holds) > 0
    assert sum(holds[:release]) * SLOT_MS == FIRE_MS and sum(holds) * SLOT_MS == DURATION_MS
    _, top, _, floor = cell(sheet, 0).getbbox()
    scale = display * PIXELS_PER_UNIT / (floor - top)
    page = Image.new("RGBA", (PAGE, PAGE))
    x = y = PAD
    row = right_edge = bottom_edge = 0
    frames = []
    for index, hold in enumerate(holds):
        source = cell(sheet, index)
        left, top, right, bottom = source.getbbox()
        width, height = round((right - left) * scale), round((bottom - top) * scale)
        # Pillow filters RGBA in premultiplied alpha when resizing.
        art = source.crop((left, top, right, bottom)).resize((width, height), Image.Resampling.LANCZOS)
        if x + width + PAD > PAGE:
            x, y, row = PAD, y + row + PAD, 0
        assert y + height + PAD <= PAGE, f"{hero}: cast frames do not fit one {PAGE}px page"
        page.paste(art, (x, y))
        if index in RELEASE_TIPS[hero]:
            source_x, source_y = RELEASE_TIPS[hero][index]
            tip_x, tip_y = round((source_x - left) * scale), round((source_y - top) * scale)
        else:
            opaque = art.getchannel("A").point(lambda a: 255 if a >= 128 else 0)
            tip_y = opaque.getbbox()[1]
            xs = [tx for tx in range(width) if opaque.getpixel((tx, tip_y))]
            tip_x = round(sum(xs) / len(xs))
        frame = [x, y, width, height, round((CENTRE - left) * scale), round((floor - top) * scale),
                 x + tip_x, y + tip_y]
        frames.extend([frame] * hold)
        right_edge, bottom_edge = max(right_edge, x + width), max(bottom_edge, y + height)
        x += width + PAD
        row = max(row, height)
    name = f"{hero}-cast.webp"
    page.crop((0, 0, right_edge + PAD, bottom_edge + PAD)).save(ROOT / "godot/phase14/movesets/art" / name, lossless=True)
    print(f"{hero}: standing {floor - top}px → {display * PIXELS_PER_UNIT:.1f} atlas px (×{scale:.4f}), "
          f"{len(holds)} frames across {len(frames)} slots, pivot ({CENTRE}, {floor})")
    return f"godot/phase14/movesets/art/{name}", frames


def main():
    frames_path = ROOT / "godot/phase14/movesets/frames.json"
    data = json.loads(frames_path.read_text(encoding="utf-8"))
    for hero, config in HEROES.items():
        page_path, frames = build(hero, *config)
        pages = data[hero]["pages"]
        if page_path not in pages:
            pages.append(page_path)
        page = pages.index(page_path)
        # [page, x, y, w, h, ax, ay, tip x, tip y] — Godot reads the first seven.
        data[hero]["clips"]["cast"] = [[page, *frame] for frame in frames]
    encoded = json.dumps(data, separators=(",", ":"))
    frames_path.write_text(encoded + "\n", encoding="utf-8")
    (ROOT / "hero-moveset-data.js").write_text("const HERO_MOVESET_DATA = " + encoded + ";\n", encoding="utf-8")
    manifest = ROOT / "data/runtime-assets.json"
    paths = set(json.loads(manifest.read_text(encoding="utf-8")))
    paths |= {p for hero in HEROES for p in data[hero]["pages"]}
    manifest.write_text(json.dumps(sorted(paths), indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
