"""바렐·비에사 AutoSprite 시트로 게임용 아틀라스(assets/characters/heroes)를 만든다.

구 프로젝트 tools/build-hero-movesets.py(태그 legacy-final)를 이 프로젝트 경로로 옮겼다.
저장소 루트에서:  python tools/build_hero_atlas.py            (두 영웅 모두)
                  python tools/build_hero_atlas.py --hero viesa (한 영웅만. 다른 영웅 페이지와 항목은 그대로 둔다)
(원본 경로를 생략하면 source_art/ 안의 기본 원본을 쓴다. 출처: docs/asset-sources.md)

결과물
  assets/characters/heroes/frames.json  캐릭터별 {pixelScale, standHeight, pages, clips}
      clips[이름] = [[페이지, x, y, 폭, 높이, 발 기준점 x, 발 기준점 y], ...]
      발 기준점은 그 장 영역의 왼쪽 위에서 잰 아틀라스 px. 공중 장(바닥선 None)은 제 발끝이다.
  assets/characters/heroes/art/<영웅>-<n>.webp  무손실 아틀라스 페이지

크기 기준: 월드 단위 1 = 1280×720 화면 1px. 프롤로그 배경(원본 2172×724)을 화면 높이 720에 맞추면
배경 원본 px당 월드 0.9945px이고, 배경을 검수한 영웅 키(구 960×540 게임에서 바렐 102, 비에사 98)는
새 월드에서 4/3배인 136.3, 130.6이다. 아틀라스는 월드 1px당 2px(PIXELS_PER_UNIT)로 담는다.
원본 시트의 서 있는 키는 바렐 468px(월드 1px당 3.4px), 비에사 4차 613px(4.7px)이라 2px 밀도를 채운다.
"""
from io import BytesIO
import argparse
import json
from pathlib import Path
from zipfile import ZipFile

import numpy as np
from PIL import Image

from sprite_cleanup import clean

ROOT = Path(__file__).resolve().parents[1]
DEST = ROOT / "assets/characters/heroes"
RES_PREFIX = "res://assets/characters/heroes/art/"
CELL = 1536
PAGE = 2048
PADDING = 2
PIXELS_PER_UNIT = 2
# 서 있는 키(월드 단위). 구 게임의 142·136에 표시 배율 0.72를 곱한 값(102.2·97.9)을 새 해상도로 4/3배 했다.
BAREL_DISPLAY_HEIGHT = 142 * 0.72 * 4 / 3
VIESA_DISPLAY_HEIGHT = 136 * 0.72 * 4 / 3
BAREL_ZIP = ROOT / "source_art/heroes/barel/autosprite-4th-zip/varel autosprite.zip"
# 비에사 4차 도안: 동작마다 폴더 하나(spritesheet.png + atlas.json). 폴더 이름이 곧 시트 이름이다.
VIESA_DIR = ROOT / "source_art/heroes/viesa/autosprite-4th"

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


def seq(a, b):
    return tuple(range(a, b + 1))


# 비에사 4차: (클립, 시트 폴더, 바닥선, 장 번호들). 장 번호는 1부터다(원본 frames/0001.png와 같은 번호).
# 모든 시트의 1번 장이 같은 서 있는 자세(키 613px, 768칸 시트는 발 685, 1536칸은 발 1453)라서
# 서 있는 키·발 위치·몸 가운데는 시트마다 1번 장에서 잰다. 발 기준점 x는 칸 가운데가 아니라 이 몸 가운데다.
# 바닥선: "ground" = 시트의 발 위치(동작에 그려진 높이를 그대로 보인다),
#         None = 장마다 제 발끝(게임이 높이 z를 따로 올리는 공중 장), 숫자 = 시트 y 고정선.
VIESA = (
    # 대기 49장(원래 21fps) 전부가 한 바퀴
    ("idle", "idle_right", "ground", seq(1, 49)),
    # 걷기·달리기 49장: 앞뒤 3장은 서 있는 자세. 걷기는 6~26번이 한 바퀴(27번 = 6번),
    # 달리기는 13장 주기(8 = 21 = 34번)라 8~33번 두 바퀴를 쓴다. 게임이 16fps로 재생한다.
    ("walk", "walk_right", "ground", seq(6, 26)),
    ("run", "viessa_run", "ground", seq(8, 33)),
    # 대시: 5 웅크림 → 6~20 낮게 미끄러짐 → 21~22 일어섬
    ("dash", "viesa_dash", "ground", (5, 6, 8, 10, 12, 14, 16, 18, 20, 21, 22)),
    # 점프: 1~6 웅크림(게임은 바로 뜬다) → 7~13 오름 → 14~15 꼭대기 → 16~19 내려옴. 20~25 착지
    ("jump", "viesa_jump", None, seq(7, 19)),
    ("jump_land", "viesa_jump", "ground", seq(20, 25)),
    # 점프 공격 = 날아차기: 5~14 공중 자세 → 15~19 회전 발차기(바람 고리) → 20~25 다리를 뻗은 채.
    # 바람 고리가 발 아래로 내려가 장마다 발끝을 잡으면 몸이 튀므로, 공중 자세의 발 높이(시트 y 1000)에 고정한다.
    ("air", "viesa_jump_kick", 1000, (6, 7, 8, 10, 12, 14, 15, 16, 17, 18, 19, 20, 22, 24)),
    # 피격: 3 섬광 → 4~6 뒤로 젖힘 → 7~10 돌아옴
    ("hurt", "viesa_hit", "ground", seq(3, 10)),
    # 넘어짐: 9~11 뒤로 쓰러짐 → 12~18 누움(게임의 착지 장 = 이 클립의 4번째, down_land_frame 3) → 19~25 일어섬
    ("down", "viesa_knockdown", "ground", seq(9, 25)),
    ("death", "viesa_death", "ground", seq(1, 25)),
    # 근접 3연타 melee1 → melee1_2 → melee3
    # 1타 melee1: 5~6 준비 → 7~8 주먹(8 충격) → 9~10 뻗은 채 → 16 → 17~18 두 번째 주먹(18 충격) → 19~20
    ("combo0", "viesa_melee1", "ground", (5, 6, 7, 8, 9, 10, 16, 17, 18, 19, 20)),
    # 2타 melee1_2: 3~4 몸을 비틂 → 5~8 팔꿈치·주먹을 뻗음 → 9~12 거둠
    ("combo1", "viesa_melee1_2", "ground", seq(3, 12)),
    # 3타 melee3: 6~8 돌며 준비 → 9~10 돌려차기(바람) → 11~15 높이 차기 → 16~18 한 바퀴 더 → 19~22 착지
    ("combo2", "viesa_melee3", "ground", seq(6, 22)),
    # 차지 샷: 1~9 활을 당김 → 10~19 녹색 기운을 모음(단계마다 빨라지는 반복) → 20 발사 → 21~25 잎이 흩날림
    ("charge_draw", "viesa_chargeshot", "ground", seq(1, 9)),
    ("charge_loop", "viesa_chargeshot", "ground", seq(10, 19)),
    ("charge_release", "viesa_chargeshot", "ground", seq(20, 25)),
    # 필살기 흑월난사: 1~6 웅크림 → 7~8 붉은 소용돌이로 뜀 → 9~19 공중에서 아래로 난사 → 20~22 거대한 화살
    # → 23 착지 먼지 → 24~25 일어섬. 뜨는 높이가 시트에 그려져 있어 바닥선에 붙여 그린다(게임은 z를 올리지 않는다).
    ("ult", "viesa_ult", "ground", seq(1, 25)),
    # 아직 게임에서 쓰지 않는 동작 (다음 단계용). 모두 시트 바닥선 기준
    ("shot", "viesa_shot", "ground", seq(1, 25)),
    ("jump_shot", "viesa_jumpshot", "ground", seq(1, 25)),
    ("rapid", "viesa_rapidfire", "ground", seq(1, 25)),
    ("trap", "viesa_trap", "ground", seq(1, 25)),
    ("grab", "viesa_grab", "ground", seq(1, 25)),
    ("grab_knee", "viesa_grab_knee", "ground", seq(1, 25)),
    ("grab_throw", "viesa_grab_throw", "ground", seq(1, 25)),
    ("dash_backflip", "viesa_dash_backflip", "ground", seq(1, 25)),
    ("scroll", "viesa_scroll", "ground", seq(1, 25)),
    ("melee2", "viesa_melee2", "ground", seq(1, 25)),
)


def despeck(cell, max_px=8):
    """칸 테두리에 닿은 8방향 연결 조각 중 max_px 이하인 것을 지운다 (구 도구의 scipy 버전과 같은 결과)."""
    rgba = np.array(cell)
    solid = rgba[..., 3] > 0
    h, w = solid.shape
    seen = np.zeros_like(solid)
    edge = [(0, x) for x in range(w)] + [(h - 1, x) for x in range(w)] + \
           [(y, 0) for y in range(h)] + [(y, w - 1) for y in range(h)]
    for start in edge:
        if not solid[start] or seen[start]:
            continue
        stack, piece = [start], []
        seen[start] = True
        while stack:
            y, x = stack.pop()
            piece.append((y, x))
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    ny, nx = y + dy, x + dx
                    if 0 <= ny < h and 0 <= nx < w and solid[ny, nx] and not seen[ny, nx]:
                        seen[ny, nx] = True
                        stack.append((ny, nx))
        if len(piece) <= max_px:
            for y, x in piece:
                rgba[y, x] = 0
    return Image.fromarray(rgba)


# Sheets redone after the ZIPs were made. A file here with the same name as a ZIP
# entry ("바렐 달리기 25f.png") is used instead of the ZIP.
BAREL_OVERRIDES = ROOT / "source_art/heroes/barel/autosprite-overrides"


class Pager:
    """잘라 낸 장을 2048px 페이지에 왼쪽부터 줄지어 담는다."""

    def __init__(self, hero):
        self.hero = hero
        self.paths = []
        self._new_page()

    def _new_page(self):
        self.canvas = Image.new("RGBA", (PAGE, PAGE))
        self.x = self.y = PADDING
        self.row = self.right = self.bottom = 0

    def add(self, art):
        width, depth = art.size
        if self.x + width + PADDING > PAGE:
            self.x, self.y, self.row = PADDING, self.y + self.row + PADDING, 0
        if self.y + depth + PADDING > PAGE:
            self.save()
            self._new_page()
        self.canvas.paste(art, (self.x, self.y))
        spot = (len(self.paths), self.x, self.y)
        self.right, self.bottom = max(self.right, self.x + width), max(self.bottom, self.y + depth)
        self.x += width + PADDING
        self.row = max(self.row, depth)
        return spot

    def save(self):
        name = f"{self.hero}-{len(self.paths)}.webp"
        self.canvas.crop((0, 0, self.right + PADDING, self.bottom + PADDING)).save(DEST / "art" / name, lossless=True)
        self.paths.append(RES_PREFIX + name)


def place(pager, cell, bounds, scale, pivot_x, floor):
    """bounds 영역을 scale로 줄여 담고 [페이지, x, y, 폭, 높이, 발 x, 발 y]를 돌려준다."""
    left, top, r, b = bounds
    width, depth = round((r - left) * scale), round((b - top) * scale)
    art = cell.crop(bounds).resize((width, depth), Image.Resampling.LANCZOS)
    page, x, y = pager.add(art)
    return [page, x, y, width, depth, round((pivot_x - left) * scale), round(((floor or b) - top) * scale)]


def pack_barel(zip_path, height):
    pager = Pager("barel")
    packed, placed = {}, {}   # placed: (시트 이름, 장 번호) → 이미 넣은 칸. 되풀이한 장은 같은 칸을 가리킨다.
    with ZipFile(zip_path) as archive:
        files = {Path(name).name: name for name in archive.namelist() if not name.endswith("/")}
        for clip, source, count, reference, floor, indices in BAREL:
            name = f"바렐 {source} {count}f.png"
            loose = BAREL_OVERRIDES / name
            sheet = Image.open(loose if loose.exists() else BytesIO(archive.read(files[name])))
            columns = sheet.width // CELL
            assert sheet.width % CELL == sheet.height % CELL == 0 and count <= columns * (sheet.height // CELL)
            scale = height * PIXELS_PER_UNIT / reference
            packed[clip] = frames = []
            for index in indices:
                if (name, index) not in placed:
                    sx, sy = index % columns * CELL, index // columns * CELL
                    cell = sheet.crop((sx, sy, sx + CELL, sy + CELL)).convert("RGBA")
                    bounds = cell.getbbox()
                    if bounds is None:
                        raise ValueError(f"Empty source frame {index + 1} in {name}")
                    placed[name, index] = place(pager, cell, bounds, scale, 768, floor)
                frames.append(placed[name, index])
    pager.save()
    return {"pixelScale": 1 / PIXELS_PER_UNIT, "standHeight": round(height, 2), "pages": pager.paths, "clips": packed}


class FolderSheet:
    """AutoSprite 내보내기 폴더 하나: spritesheet.png + atlas.json(frames["0"]부터, {x,y,w,h} 또는 {frame:{...}})."""

    def __init__(self, folder):
        meta = json.loads((folder / "atlas.json").read_text(encoding="utf-8"))
        self.rects = {int(k): v.get("frame", v) for k, v in meta["frames"].items()}
        self.sheet = Image.open(folder / "spritesheet.png").convert("RGBA")
        self.name = folder.name
        stand = self.raw(1).getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox()
        self.stand_height = stand[3] - stand[1]
        self.floor = stand[3]
        self.center = (stand[0] + stand[2]) / 2
        # 1번 장이 서 있는 자세가 아니면 키 기준이 틀어지므로 멈춘다
        assert 600 <= self.stand_height <= 625, f"{self.name}: 1번 장 키 {self.stand_height}px"

    def raw(self, number):
        f = self.rects[number - 1]
        return self.sheet.crop((f["x"], f["y"], f["x"] + f["w"], f["y"] + f["h"]))


def pack_viesa(folder, height):
    pager = Pager("viesa")
    packed, placed, sheets = {}, {}, {}
    removed = 0
    for clip, sheet_name, floor_rule, numbers in VIESA:
        if sheet_name not in sheets:
            sheets[sheet_name] = FolderSheet(folder / sheet_name)
        sheet = sheets[sheet_name]
        scale = height * PIXELS_PER_UNIT / sheet.stand_height
        floor = sheet.floor if floor_rule == "ground" else floor_rule
        packed[clip] = frames = []
        for number in numbers:
            key = (sheet_name, number)
            if key not in placed:
                pixels, gone = clean(np.array(despeck(sheet.raw(number))))
                removed += gone
                cell = Image.fromarray(pixels)
                bounds = cell.getbbox()
                if bounds is None:
                    raise ValueError(f"Empty source frame {number} in {sheet_name}")
                placed[key] = place(pager, cell, bounds, scale, sheet.center, floor)
            frames.append(placed[key])
        print(f"  viesa {clip}: {len(numbers)}장 ({sheet_name})", flush=True)
    pager.save()
    print(f"  viesa 회색 얼룩 {removed}px 지움")
    return {"pixelScale": 1 / PIXELS_PER_UNIT, "standHeight": round(height, 2), "pages": pager.paths, "clips": packed}


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--hero", choices=("barel", "viesa"), help="이 영웅만 다시 만든다")
    parser.add_argument("--barel-zip", type=Path, default=BAREL_ZIP)
    parser.add_argument("--viesa-dir", type=Path, default=VIESA_DIR)
    args = parser.parse_args()
    art = DEST / "art"
    art.mkdir(parents=True, exist_ok=True)
    catalog = DEST / "frames.json"
    data = json.loads(catalog.read_text(encoding="utf-8")) if args.hero and catalog.exists() else {}
    builders = {
        "barel": lambda: pack_barel(args.barel_zip, BAREL_DISPLAY_HEIGHT),
        "viesa": lambda: pack_viesa(args.viesa_dir, VIESA_DISPLAY_HEIGHT),
    }
    for hero in ([args.hero] if args.hero else ["barel", "viesa"]):
        # 이전 빌드의 페이지를 지운다(페이지 수가 줄면 남은 파일이 frames.json과 어긋나므로).
        for old in art.glob(f"{hero}-[0-9]*.webp"):
            old.unlink()
        data[hero] = builders[hero]()
    data = {hero: data[hero] for hero in ("barel", "viesa") if hero in data}
    catalog.write_text(json.dumps(data, separators=(",", ":")) + "\n", encoding="utf-8")
    for hero, entry in data.items():
        print(f"{hero}: {len(entry['pages'])} pages, {len(entry['clips'])} clips, stand {entry['standHeight']}")


if __name__ == "__main__":
    main()
