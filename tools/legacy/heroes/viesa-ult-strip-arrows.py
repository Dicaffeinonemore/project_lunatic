"""Remove the drawn arrows from Viesa's 흑월 난사 motion sheet.

The ultimate's arrows are drawn by the black-moon-volley effect now, so the
motion sheet keeps only Viesa, her bow and the charge aura. This script:

1. erases each frame's nocked arrow (a band along the shaft, a wider band at
   the head, and only the pink fletching near the drawing hand) and fills the
   erased pixels from their neighbours, so the hand and bow underneath stay;
2. drops the released arrows, which are separate pieces away from the body;
3. writes the cleaned sheet, and repaints the matching cells of the built
   moveset atlas (godot/phase14/movesets/art/viesa-*.webp) in place with the
   ORIGINAL crop box, so every anchor in hero-moveset-data.js stays valid.

It always reads the uncleaned sheet kept in assets/viesa/autosprite/original/
(assets/viesa/ is not in git), so running it again gives the same result.
A later full rebuild with tools/build-hero-movesets.py reads the cleaned sheet.

Needs scipy (run with .venv-streamlit-test/Scripts/python.exe).
"""
import argparse
import importlib.util
import json
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[1]
SHEET = ROOT / "assets/viesa/autosprite/비에사 흑월 난사 22f.png"
ORIGINAL = ROOT / "assets/viesa/autosprite/original/비에사 흑월 난사 22f.png"
CELL, COLUMNS = 1536, 5
SCALE = 136 * 0.72 * 2 / 508          # build-hero-movesets.py: VIESA_DISPLAY_HEIGHT * 2 / reference
ULT_AIR = range(6, 19)                 # source frames packed as clip ult_air

# Nocked or attached arrows, in cell pixels: rear point, tip, shaft half-width,
# and whether the rear end has pink fletching over the drawing hand.
ARROWS = {
    5: ((790, 782), (933, 990), 8, False),
    6: ((745, 566), (1003, 822), 8, True),
    7: ((705, 500), (985, 763), 8, True),
    8: ((695, 475), (960, 728), 8, True),
    9: ((745, 527), (1080, 857), 28, False),
    11: ((790, 577), (1066, 842), 20, False),
    13: ((760, 560), (933, 723), 18, False),
    14: ((790, 585), (1168, 950), 30, False),
    15: ((795, 570), (985, 768), 20, False),
}
HEAD_LENGTH, HEAD_HALF = 115, 36
FLETCH_LENGTH, FLETCH_HALF = 70, 24
LOOSE_FROM = 9                         # frames with released arrows flying away from her
LOOSE_MIN = 600                        # pieces this big are arrows; petals and sparks are smaller
SCRAP_GREEN = 70                       # loose pieces darker than this (mean green) are arrow scraps
NEAR_LINE = 70                         # loose pieces centred this close to an erased shaft go with it


def cell_of(sheet, index):
    x, y = index % COLUMNS * CELL, index // COLUMNS * CELL
    return x, y


def band(shape, p0, p1, half, start=0.0, stop=1.0):
    """Pixels within `half` of segment p0-p1, limited to the part between start and stop (0..1)."""
    yy, xx = np.mgrid[0:shape[0], 0:shape[1]]
    d = np.array(p1, float) - np.array(p0, float)
    length = np.hypot(*d)
    u = ((xx - p0[0]) * d[0] + (yy - p0[1]) * d[1]) / (length * length)
    across = np.abs((xx - p0[0]) * d[1] - (yy - p0[1]) * d[0]) / length
    return (across <= half) & (u >= start - 4 / length) & (u <= stop + 4 / length)


def inpaint(rgba, mask):
    """Fill masked pixels from known neighbours (premultiplied), growing inward."""
    a = rgba[..., 3:4].astype(float) / 255
    work = np.concatenate([rgba[..., :3] * a, a * 255], axis=2)
    known = ~mask
    kernel = np.ones((3, 3))
    for _ in range(200):
        if known.all():
            break
        weight = ndimage.convolve(known.astype(float), kernel, mode="constant")
        grow = (~known) & (weight > 0)
        if not grow.any():
            break
        for c in range(4):
            total = ndimage.convolve(work[..., c] * known, kernel, mode="constant")
            work[..., c][grow] = total[grow] / weight[grow]
        known = known | grow
    alpha = work[..., 3]
    out = rgba.copy()
    filled = mask & (alpha >= 24)
    out[..., 3][mask] = 0
    out[..., 3][filled] = np.clip(alpha[filled], 0, 255)
    for c in range(3):
        out[..., c][filled] = np.clip(work[..., c][filled] / (alpha[filled] / 255), 0, 255)
    out[..., :3][mask & ~filled] = 0
    return out


def clean(cell, index):
    rgba = np.array(cell)
    if index in ARROWS:
        p0, p1, half, fletch = ARROWS[index]
        length = np.hypot(p1[0] - p0[0], p1[1] - p0[1])
        mask = band(rgba.shape, p0, p1, half)
        mask |= band(rgba.shape, p0, p1, HEAD_HALF, 1 - HEAD_LENGTH / length, 1)
        if fletch:
            r, g, b = (rgba[..., c].astype(int) for c in range(3))
            pink = (rgba[..., 3] > 0) & (r > 110) & (b > g + 20)
            mask |= band(rgba.shape, p0, p1, FLETCH_HALF, 0, FLETCH_LENGTH / length) & pink
        rgba = inpaint(rgba, mask & (rgba[..., 3] > 0))
    if index >= LOOSE_FROM or index in ARROWS:
        labels, count = ndimage.label(rgba[..., 3] > 8, structure=np.ones((3, 3)))
        if count > 1:
            sizes = np.bincount(labels.ravel())
            sizes[0] = 0
            body = sizes.argmax()
            edge = set(np.unique(np.concatenate([labels[-1], labels[:, -1]]))) - {0}
            # Mean green per piece: arrow scraps are dark crimson (G < 70); petals and
            # flash rays are light pink (G ~90-160) and stay.
            green = ndimage.mean(rgba[..., 1].astype(float), labels, range(count + 1))
            loose = index >= LOOSE_FROM
            # Pieces left next to the erased shaft (fletching tips, the shot flash) go too.
            near = np.zeros(count + 1, bool)
            if index in ARROWS:
                p0, p1 = ARROWS[index][:2]
                centres = ndimage.center_of_mass(np.ones_like(labels), labels, range(1, count + 1))
                d = np.subtract(p1, p0, dtype=float)
                for k, (cy, cx) in enumerate(centres, 1):
                    u = np.clip(((cx - p0[0]) * d[0] + (cy - p0[1]) * d[1]) / d.dot(d), 0, 1)
                    near[k] = np.hypot(cx - p0[0] - u * d[0], cy - p0[1] - u * d[1]) <= NEAR_LINE
            drop = [k for k in range(1, count + 1)
                    if k != body and (loose and (sizes[k] >= LOOSE_MIN or k in edge and sizes[k] >= 100)
                                      or sizes[k] >= 40 and (green[k] < SCRAP_GREEN or near[k]))]
            gone = np.isin(labels, drop)
            # Soft edges below the label threshold go with their piece.
            gone = ndimage.binary_dilation(gone, iterations=2) & (rgba[..., 3] <= 8) | gone
            rgba[gone] = 0
    return Image.fromarray(rgba)


def load_builder():
    spec = importlib.util.spec_from_file_location("build_hero_movesets", ROOT / "tools/build-hero-movesets.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--original", type=Path, default=ORIGINAL,
                        help="uncleaned sheet with the arrows (read, never written); default: %(default)s")
    args = parser.parse_args()
    builder = load_builder()
    original = Image.open(args.original).convert("RGBA")
    sheet = original.copy()
    data_path = ROOT / "hero-moveset-data.js"
    text = data_path.read_text(encoding="utf-8")
    data = json.loads(text[text.index("{"):text.rindex("}") + 1])["viesa"]
    pages = {}
    for index in sorted(set(ARROWS) | set(range(LOOSE_FROM, 19))):
        x, y = cell_of(sheet, index)
        cleaned = clean(sheet.crop((x, y, x + CELL, y + CELL)), index)
        sheet.paste(cleaned, (x, y))
        if index not in ULT_AIR:
            continue
        page, px, py, w, h, *_ = data["clips"]["ult_air"][index - ULT_AIR.start]
        bounds = builder.despeck(original.crop((x, y, x + CELL, y + CELL))).getbbox()
        size = (round((bounds[2] - bounds[0]) * SCALE), round((bounds[3] - bounds[1]) * SCALE))
        assert size == (w, h), f"frame {index}: crop {size} does not match atlas cell {(w, h)}"
        art = builder.despeck(cleaned).crop(bounds).resize(size, Image.Resampling.LANCZOS)
        if page not in pages:
            pages[page] = Image.open(ROOT / data["pages"][page]).convert("RGBA")
        pages[page].paste(Image.new("RGBA", size), (px, py))
        pages[page].paste(art, (px, py))
        print(f"frame {index}: atlas page {page} cell ({px},{py}) {w}x{h}")
    # Frame 5 (ult_rise) lives in the same sheet; repaint its cell too.
    x, y = cell_of(sheet, 5)
    page, px, py, w, h, *_ = data["clips"]["ult_rise"][0]
    bounds = builder.despeck(original.crop((x, y, x + CELL, y + CELL))).getbbox()
    art = builder.despeck(sheet.crop((x, y, x + CELL, y + CELL))).crop(bounds).resize((w, h), Image.Resampling.LANCZOS)
    pages.setdefault(page, Image.open(ROOT / data["pages"][page]).convert("RGBA"))
    pages[page].paste(Image.new("RGBA", (w, h)), (px, py))
    pages[page].paste(art, (px, py))
    print(f"frame 5: atlas page {page} cell ({px},{py}) {w}x{h}")
    for page, image in pages.items():
        image.save(ROOT / data["pages"][page], lossless=True)
    sheet.save(SHEET)


if __name__ == "__main__":
    main()
