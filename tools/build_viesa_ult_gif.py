"""비에사 필살기 흑월난사(viesa_ult 25장) 미리보기 GIF를 만든다.

저장소 루트에서:  python tools/build_viesa_ult_gif.py
결과물: docs/previews/viesa-ult.gif  (게임 아틀라스와 같은 회색 얼룩 정리를 거친 장, 15fps, 반복)
GIF는 반투명을 담지 못해(투명은 켜고 끄기만) 연기·소용돌이가 깨지므로 어두운 배경 위에 그린다.
"""
import argparse
import json
from pathlib import Path

import numpy as np
from PIL import Image

from sprite_cleanup import clean

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "source_art/heroes/viesa/autosprite-4th/viesa_ult"
OUT = ROOT / "docs/previews/viesa-ult.gif"
BACKGROUND = (24, 18, 24)
FPS = 15


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--size", type=int, default=512, help="GIF 한 변 px (원본 칸 1536px)")
    args = parser.parse_args()
    meta = json.loads((SOURCE / "atlas.json").read_text(encoding="utf-8"))
    sheet = Image.open(SOURCE / "spritesheet.png").convert("RGBA")
    frames = []
    for key in sorted(meta["frames"], key=int):
        f = meta["frames"][key].get("frame", meta["frames"][key])
        cell = sheet.crop((f["x"], f["y"], f["x"] + f["w"], f["y"] + f["h"]))
        pixels, _ = clean(np.array(cell))
        art = Image.fromarray(pixels)
        canvas = Image.new("RGBA", art.size, BACKGROUND + (255,))
        canvas.alpha_composite(art)
        small = canvas.convert("RGB").resize((args.size, args.size), Image.Resampling.LANCZOS)
        frames.append(small.quantize(colors=255, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE))
    OUT.parent.mkdir(parents=True, exist_ok=True)
    frames[0].save(OUT, save_all=True, append_images=frames[1:], duration=round(1000 / FPS), loop=0, optimize=True)
    print(f"{OUT.relative_to(ROOT)}: {len(frames)}장, {args.size}px, {OUT.stat().st_size // 1024}KB")


if __name__ == "__main__":
    main()
