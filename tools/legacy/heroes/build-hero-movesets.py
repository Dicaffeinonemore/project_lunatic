"""Make web and Godot hero atlases from the two supplied AutoSprite ZIPs."""
from io import BytesIO
import argparse
import json
from pathlib import Path
from zipfile import ZipFile

from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
DEST = ROOT / "godot/phase14/movesets"
CELL = 1536
PAGE = 2048
PADDING = 2
PIXELS_PER_UNIT = 2
# Standing heights in the game before the AutoSprite update. The old frame
# heights were measured before the common 0.72 presentation scale was applied.
BAREL_DISPLAY_HEIGHT = 142 * 0.72
VIESA_DISPLAY_HEIGHT = 136 * 0.72

# Clip names, source names, start pose height, ground line, and source indices.
# Sheet variants have different canvas scales. Reuse the standing silhouette
# in each variant to keep the same actor height when switching clips.
BAREL = (
    ("idle", "대기", 16, 470, 1388, range(16)),
    ("walk", "걷기", 16, 469, 1387, range(2, 14)),
    # 달리기 25장(2차): 3~17번이 한 바퀴(18번 = 3번). assets/barel/autosprite/ 에서 읽는다.
    ("run", "달리기", 25, 620, 1463, range(3, 18)),
    ("dash", "대시", 16, 619, 1462, (3, 4, 5, 6, 8, 9, 10, 11, 12)),
    ("jump", "점프", 16, 469, None, range(3, 13)),
    # 점프 공격 20장(2차): 0번부터 공중 자세라 서 있는 키는 끝의 19번(469px)에서 잰다. 착지하면 상태가 끝나므로
    # 11~19(착지·일어서기)는 쓰지 않는다. 24틱에 고르게: 0·2 칼을 뒤로 → 3 아래로 휘두름 → 4 큰 초승달
    # → 5~9 칼을 머리 위로 → 10 칼을 든 채 내려옴(착지까지 유지). 공중이라 장마다 제 발끝을 기준으로 둔다.
    ("air", "점프 공격", 20, 469, None, (0, 2, 3, 3, 4, 4, 5, 6, 7, 8, 9, 10)),
    ("hurt", "피격", 16, 469, 1387, (2, *range(4, 16))),
    ("down", "녹다운", 16, 472, None, range(2, 16)),
    # 1타 22장·2,3타 25장(2차, assets/barel/autosprite/): 0번이 서 있는 자세(468px, 발 1387).
    # 게임은 동작 길이에 걸쳐 장을 고르게 나누므로(hero-moveset.js revisedMotion), 같은 장을 되풀이해
    # 칼이 지나가는 장을 판정 시점에 맞춘다. 판정: 1타 128.5ms/350, 2타 105ms/310, 3타 249ms(땅 319ms)/680.
    # 1타 16칸(21.9ms): 3~9 칼을 등 뒤로 → 10 머리 위 궤적 → 11 내려벤 초승달(109~131ms) → 12~20 거둠 → 21 대기
    ("combo0", "1타", 22, 468, 1387, (3, 5, 7, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21)),
    # 2타 12칸(25.8ms): 2~5 칼을 들어올림 → 6 큰 초승달(103~129ms) → 7 → 8 웅크림(3타로 이어지는 자세)
    # → 이어치지 않으면 3타 끝의 19~21(일어서기)로 대기에 돌아간다
    ("combo1", "2,3타", 25, 468, 1387, (2, 3, 4, 5, 6, 7, 8, 8, 19, 20, 21, 21)),
    # 3타 20칸(34ms): 9~13 머리 위로 돌려 들어올림 → 14 내려베는 초승달(238~306ms) → 15 땅 충격(306ms~)
    # → 16~18 칼을 땅에 박은 채 → 19~21 일어섬
    ("combo2", "2,3타", 25, 468, 1387, (9, 9, 10, 10, 11, 12, 13, 14, 14, 15, 15, 16, 16, 17, 17, 18, 18, 19, 20, 21)),
    ("redwave", "검기 방출", 16, 469, 1387, range(16)),
    ("slam", "대지 강타", 16, 619, 1462, range(16)),
    ("leap", "점프 강타", 16, 469, 1388, range(16)),
    ("grab_hold", "잡기", 16, 620, 1463, range(3, 16)),
    ("grab_strike", "잡고 찌르기", 11, 625, 1465, range(11)),
    ("grab_throw", "반대로 집어 던지기", 25, 624, 1464, range(5, 25)),
)
VIESA = (
    ("idle", "대기", 16, 617, 1463, range(16)),
    ("walk", "걷기", 16, 645, 1477, range(16)),
    # 달리기 23장(2차): 2~21번이 한 바퀴(22번 = 2번). assets/viesa/autosprite/ 에서 읽는다.
    ("run", "달리기", 23, 512, 1406, range(2, 22)),
    ("dash", "대쉬", 16, 512, 1402, range(3, 16)),
    ("jump", "점프", 25, 508, None, range(5, 20)),
    ("land_jump", "점프", 25, 508, 1406, range(19, 25)),
    ("air_melee", "점프 근접 공격", 16, 508, None, range(2, 16)),
    ("jump_shot", "점프 사격", 16, 507, None, range(3, 16)),
    ("shot", "기본 사격", 25, 510, 1406, (6, 7, 8, 9, 10, 12, 13, 14, 15, 16, 17, 21, 22, 23)),
    ("hurt", "피격", 16, 508, 1405, range(3, 16)),
    ("down", "녹다운", 25, 508, None, range(1, 25)),
    ("dead", "사망", 25, 508, None, range(13, 25)),
    ("slash1", "근접 공격 1타", 16, 512, 1406, range(3, 16)),
    ("slash2", "근접 공격 2,3타", 16, 508, 1405, range(0, 8)),
    ("kick", "근접 공격 2,3타", 16, 508, 1405, range(8, 16)),
    ("slash4", "근접 공격 4타", 16, 512, 1406, range(2, 16)),
    ("dash_slash", "돌진 후 백플립", 23, 508, 1405, range(2, 15)),
    ("backflip", "돌진 후 백플립", 23, 508, None, range(15, 20)),
    ("land_backflip", "돌진 후 백플립", 23, 508, 1405, range(20, 23)),
    ("rapid_start", "연속 사격", 16, 508, 1405, range(0, 5)),
    ("rapid_loop", "연속 사격", 16, 508, 1405, range(6, 14)),
    ("rapid_end", "연속 사격", 16, 508, 1405, range(13, 16)),
    # 차지 샷 시트 0번은 활을 머리 위로 세운 자세라 테두리 높이 664px 가 키가 아니라 활 끝까지다.
    # 그 값으로 담긴 지금 아틀라스는 몸이 1/1.2 로 작아, 데이터의 viesa.clipScale(1.2)로 키워 그린다
    # (기본 사격·연속 사격 장과 활 길이를 맞춘 배수). 그래서 이 두 clip 은 월드 px 당 아틀라스 1.67px 이다.
    # 원본 ZIP 으로 다시 만들면 이 키(664 / 1.2)로 2px 밀도가 되고 clipScale 은 데이터에서 빠진다.
    ("snipe_draw", "차지 샷", 22, 553, 1460, range(0, 10)),
    ("snipe_release", "차지 샷", 22, 553, 1460, (12, 14, 15, 16, 17)),
    ("grab_hold", "잡기", 16, 508, 1405, range(3, 16)),
    ("grab_strike", "잡기 공격", 16, 508, 1405, range(16)),
    ("grab_throw", "잡기 후 반대로 던지기", 25, 508, 1405, range(5, 24)),
    ("trap_place", "함정 설치", 25, 509, 1405, range(25)),
    # 필살기 흑월 난사 22장(assets/viesa/autosprite/): 0번이 서 있는 자세(508px, 발 1405).
    # 2~4 웅크려 붉은 기운 → 5 도약 → 6~9 공중에서 활을 당김 → 10~18 아래로 난사 → 19~21 착지.
    # 게임이 공중 높이(z = 1.2 × 키 = 시트 605px)를 따로 올리므로, 공중 장은 바닥선 1405 − 605 = 800 을
    # 발 기준으로 둔다(최고 높이에서 시트에 그린 위치 그대로). 도약 장은 z 가 0 에서 오를 때 쓰므로 제 발끝 기준.
    ("ult_charge", "흑월 난사", 22, 508, 1405, (2, 3, 4)),
    ("ult_rise", "흑월 난사", 22, 508, None, (5,)),
    ("ult_air", "흑월 난사", 22, 508, 800, range(6, 19)),
    ("ult_land", "흑월 난사", 22, 508, 1405, (19, 20, 21)),
)
# 옆 칸에서 번진 1~3px 점이 칸 끝에 남은 시트: 칸 끝에 닿은 작은 조각을 지워 테두리 상자가 칸 전체로 커지지 않게 한다.
DESPECK = {"비에사 흑월 난사 22f.png"}


def despeck(cell, max_px=8):
    import numpy as np
    from scipy import ndimage
    rgba = np.array(cell)
    labels, count = ndimage.label(rgba[..., 3] > 0, structure=np.ones((3, 3)))
    if count:
        sizes = np.bincount(labels.ravel())
        edge = np.unique(np.concatenate([labels[0], labels[-1], labels[:, 0], labels[:, -1]]))
        rgba[np.isin(labels, [k for k in edge if k and sizes[k] <= max_px])] = 0
    return Image.fromarray(rgba)


# Sheets redone after the ZIPs were made. A file here with the same name as a ZIP
# entry ("바렐 달리기 25f.png") is used instead of the ZIP.
OVERRIDES = {"barel": ROOT / "assets/barel/autosprite", "viesa": ROOT / "assets/viesa/autosprite"}


def pack(zip_path, hero, label, height, clips):
    paths = []
    canvas = Image.new("RGBA", (PAGE, PAGE))
    x = y = PADDING
    row = right = bottom = 0
    packed = {}
    placed = {}   # (시트 이름, 장 번호) → 이미 넣은 칸. 되풀이한 장은 같은 칸을 가리킨다.

    def save_page():
        name = f"{hero}-{len(paths)}.webp"
        canvas.crop((0, 0, right + PADDING, bottom + PADDING)).save(DEST / "art" / name, lossless=True)
        paths.append(f"godot/phase14/movesets/art/{name}")

    with ZipFile(zip_path) as archive:
        files = {Path(name).name: name for name in archive.namelist() if not name.endswith("/")}
        for clip, source, count, reference, floor, indices in clips:
            name = f"{label} {source} {count}f.png"
            loose = OVERRIDES[hero] / name
            sheet = Image.open(loose if loose.exists() else BytesIO(archive.read(files[name])))
            columns = sheet.width // CELL
            assert sheet.width % CELL == sheet.height % CELL == 0 and count <= columns * (sheet.height // CELL)
            scale = height * PIXELS_PER_UNIT / reference
            packed[clip] = frames = []
            for index in indices:
                if (name, index) in placed:
                    frames.append(placed[name, index])
                    continue
                sx, sy = index % columns * CELL, index // columns * CELL
                cell = sheet.crop((sx, sy, sx + CELL, sy + CELL)).convert("RGBA")
                if name in DESPECK:
                    cell = despeck(cell)
                bounds = cell.getbbox()
                if bounds is None:
                    raise ValueError(f"Empty source frame {index + 1} in {name}")
                left, top, r, b = bounds
                width, depth = round((r - left) * scale), round((b - top) * scale)
                art = cell.crop(bounds).resize((width, depth), Image.Resampling.LANCZOS)
                if x + width + PADDING > PAGE:
                    x, y, row = PADDING, y + row + PADDING, 0
                if y + depth + PADDING > PAGE:
                    save_page()
                    canvas = Image.new("RGBA", (PAGE, PAGE))
                    x = y = PADDING
                    row = right = bottom = 0
                canvas.paste(art, (x, y))
                placed[name, index] = [len(paths), x, y, width, depth,
                                       round((768 - left) * scale), round(((floor or b) - top) * scale)]
                frames.append(placed[name, index])
                right, bottom = max(right, x + width), max(bottom, y + depth)
                x += width + PADDING
                row = max(row, depth)
    save_page()
    return {"pixelScale": 1 / PIXELS_PER_UNIT, "pages": paths, "clips": packed}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("barel_zip", type=Path)
    parser.add_argument("viesa_zip", type=Path)
    args = parser.parse_args()
    (DEST / "art").mkdir(parents=True, exist_ok=True)
    data = {
        "barel": pack(args.barel_zip, "barel", "바렐", BAREL_DISPLAY_HEIGHT, BAREL),
        "viesa": pack(args.viesa_zip, "viesa", "비에사", VIESA_DISPLAY_HEIGHT, VIESA),
    }
    encoded = json.dumps(data, separators=(",", ":"))
    (DEST / "frames.json").write_text(encoded + "\n", encoding="utf-8")
    (ROOT / "hero-moveset-data.js").write_text("const HERO_MOVESET_DATA = " + encoded + ";\n", encoding="utf-8")
    manifest = ROOT / "data/runtime-assets.json"
    paths = {path for path in json.loads(manifest.read_text(encoding="utf-8"))
             if not path.startswith("godot/phase14/movesets/art/")}
    manifest.write_text(json.dumps(sorted(paths | {p for hero in data.values() for p in hero["pages"]}), indent=2)
                        + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
