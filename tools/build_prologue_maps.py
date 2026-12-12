"""프롤로그 9구역의 움직이는 배경을 게임용으로 만든다.

저장소 루트에서:  python tools/build_prologue_maps.py [구역 id ...]
(구역을 생략하면 9구역 전부. ffmpeg(libtheora)가 PATH에 있어야 한다.)

원본: source_art/prologue/maps/forest-layers/<구역>/animation/  (출처: docs/asset-sources.md)
  <구역>.gif (01은 같은 장면의 .mp4가 있으면 그것을 쓴다), background.png, floor.png, layout.json

결과: assets/prologue/maps/
  <구역>/loop.ogv     배경 반복 영상 (Theora, 4:4:4). Godot VideoStreamPlayer가 재생한다
  <구역>/still.webp   background.png + floor.png 합성 정지 화면 (헤드리스 테스트, 영상 로드 전 표시)
  zones.json          구역 순서와 월드 좌표 메타데이터

월드 좌표: 원본 캔버스(2172×724)를 화면 높이 720에 맞춘다. 원본 1px = 월드 SCALE px.
  walk      캐릭터 발이 다닐 수 있는 깊이(월드 y) [위, 아래]
  seam      배경과 바닥의 경계선 (월드 좌표 점 목록)
  lighting  영웅 조명 (layout.json heroLighting 그대로)
"""
import json
import subprocess
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "source_art/prologue/maps/forest-layers"
DEST = ROOT / "assets/prologue/maps"
RES = "res://assets/prologue/maps/"
CANVAS_H = 724
SCALE = 720 / CANVAS_H
QUALITY = 7

ZONES = [
    ("01-blood-moon-approach", "붉은 달의 숲 입구"),
    ("02-burning-village-gate", "불길에 휩싸인 숲 마을 성문"),
    ("03-ash-choked-lane", "잿빛 숲 마을 골목"),
    ("04-panicked-market", "불붙은 숲 속 장터"),
    ("05-butchers-corner", "잿불 속 도살자들의 작업장"),
    ("06-burning-town-square", "숲에 둘러싸인 불타는 광장"),
    ("07-burning-bell-tower", "불붙은 숲과 무너지는 종탑"),
    ("08-riverside-escape", "불타는 숲을 비추는 강변"),
    ("09-windswept-blood-moon-field", "붉은 달 아래 숲 속 들판"),
]


def world(v):
    return round(v * SCALE, 2)


def build_zone(zone_id, name, encode=True):
    src = SOURCE / zone_id / "animation"
    out = DEST / zone_id
    out.mkdir(parents=True, exist_ok=True)
    layout = json.loads((src / "layout.json").read_text(encoding="utf-8"))
    cw, ch = layout["canvas"]
    assert ch == CANVAS_H, f"{zone_id}: canvas height {ch}"

    still = Image.new("RGBA", (cw, ch))
    for part in ("background", "floor"):
        with Image.open(src / layout[part]["file"]) as layer:
            still.alpha_composite(layer.convert("RGBA"), tuple(layout[part]["offset"]))
    still.convert("RGB").save(out / "still.webp", quality=90, method=6)

    video = src / f"{zone_id}.mp4"
    if not video.exists():
        video = src / f"{zone_id}.gif"
    preview = layout.get("video") or layout["preview"]
    fps = preview.get("fps") or round(1000 / preview["frameMs"])
    if encode:
        subprocess.run([
            "ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", str(video),
            "-vf", f"scale={cw}:{ch}:flags=neighbor",
            "-c:v", "libtheora", "-q:v", str(QUALITY), "-pix_fmt", "yuv444p", "-r", str(fps),
            "-an", str(out / "loop.ogv"),
        ], check=True)

    return {
        "id": zone_id,
        "name": name,
        "size": [world(cw), world(ch)],
        "sourceScale": round(SCALE, 6),
        "video": RES + zone_id + "/loop.ogv",
        "still": RES + zone_id + "/still.webp",
        "videoSource": video.name,
        "fps": fps,
        "walk": [world(v) for v in layout["walkYSource"]],
        "seam": [[world(x), world(y)] for x, y in layout["seam"]],
        "lighting": layout.get("heroLighting", {}),
    }


def main():
    wanted = set(sys.argv[1:])
    DEST.mkdir(parents=True, exist_ok=True)
    zones = []
    for zone_id, name in ZONES:
        encode = not wanted or zone_id in wanted
        print(("build " if encode else "meta  ") + zone_id, flush=True)
        zones.append(build_zone(zone_id, name, encode))
    meta = {
        "formatVersion": 1,
        "note": "tools/build_prologue_maps.py가 만든다. 손으로 고치지 않는다.",
        "zones": zones,
    }
    (DEST / "zones.json").write_text(json.dumps(meta, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
