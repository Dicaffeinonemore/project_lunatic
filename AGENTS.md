# 캐릭터 스프라이트 변경 필수 규칙

플레이어 직업(2차 전직 포함), 보스, 일반 적, NPC의 그림을 바꾸는 모든 작업에 적용한다.
그림을 그리는 곳은 두 갈래다.

- **프롤로그(새 전투 코어, `scripts/fight/`):** 영웅(바렐·비에사)은 아틀라스를 `Fighter._draw_hero()`가 그린다. 임시 적은 `Fighter._draw_fig()`가 `fig.gd`로 그린다. 적 에셋을 적용할 때는 `_draw_fig()` 자리만 바꾼다.
- **프로토타입(`scripts/combat/`):** 모든 캐릭터를 `scripts/core/fig.gd`의 절차적 드로잉으로 그린다. 스프라이트 시트로 바꿀 때는 `Player.draw_body()` / `Enemy.draw_body()` / `Boss.draw_body()`만 교체한다. NPC는 `scripts/world/npc.gd`의 `_draw()`가 그린다.

## 좌표와 크기 기준

- 월드 단위 1 = 기준 해상도(1280×720) 화면에서 1픽셀. `project.godot`의 stretch 설정(`canvas_items`, `expand`)이 실제 창 크기에 맞춰 늘린다.
- 액터 노드의 `position`이 **발밑 지면점(x, 깊이)** 이다. 몸은 `Vector2(0, -z)`에 그리고 그림자는 원점에 그린다.
- 화면상 키는 액터의 `height`가 정한다. 몸 폭과 그림자는 `radius`를 따른다.
  - 프롤로그: `scripts/fight/fighter_kit.gd`의 `height`. 바렐 136, 비에사 131, 도적 128~132, 사냥개 66, 정예 도살자 166. 영웅 키는 프롤로그 배경을 검수한 키(구 960×540 게임의 바렐 102·비에사 98)를 4/3배 한 값이다. 배경 원본(2172×724)은 화면 높이 720에 맞춰 원본 1px = 월드 0.9945px로 그린다.
  - 프롤로그 카메라는 전투 중 1.35배 확대(`prologue.gd`의 `PLAY_ZOOM`)하고, 컷신 자리 카드에서만 1.0으로 물러난다. 월드 값은 그대로이고 화면에 보이는 크기만 커진다(바렐 약 184px). 스크린샷 비교는 같은 배율 화면끼리 한다.
  - 프로토타입: 플레이어 90, 철퇴수 96, 일반 적 `86 × size`, 보스 `84 × size`.

## 규칙

- **교체 전 비교:** 그림을 바꾸기 전에 원본 시트나 프레임을 현재 게임 속 모습(절차적 드로잉 또는 기존 아틀라스)과 나란히 놓고 비교한다. 원본이 가진 실제 해상도, 게임 속 키, 지면 기준점을 확인한다.
- **크기와 기준점 유지:** 의도한 게임 속 키(`height`)와 발밑 기준점을 그대로 지킨다. 스프라이트의 발 중앙을 `Vector2(0, -z)`에 맞추고, 발 아래 투명 여백은 기준점 계산에서 뺀다.
- **밀도와 배율 분리:** 아틀라스 픽셀 밀도는 게임플레이 크기와 따로 관리한다. 화면 크기는 노드 `scale` = `height ÷ 원본 캐릭터 픽셀 키`로 맞추고, `height`, `radius` 같은 게임플레이 값을 그림에 맞춰 바꾸지 않는다.
- **최고 원본 사용:** 가장 좋은 원본으로 만든다. 원본은 `source_art/`(git 밖)에 있고, 출처와 백업 위치는 `docs/asset-sources.md`에 있다. 원본에 디테일이 있으면 월드 픽셀 1개당 원본 픽셀을 최소 2개 유지한다(키 90 캐릭터라면 원본 캐릭터 키 180px 이상). 그보다 작은 원본은 가진 픽셀을 그대로 쓰고, 그 한계를 아틀라스 메타데이터나 커밋 메시지에 기록한다.
- **메타데이터 재생성:** 원본 그림이나 프레임 순서가 바뀌면 아틀라스 메타데이터(프레임 영역, 기준점, 프레임 순서)를 빌드 스크립트로 다시 만든다. 손으로 고치지 않는다. 아틀라스 빌드 도구를 만들면 이 문서에 경로를 적는다. 구 프로젝트(`streamlit_practice`, 태그 `legacy-final`)의 `tools/build-enemy-detail.py`를 참고해 이식할 수 있다.
  - 영웅 아틀라스: `python tools/build_hero_atlas.py [--hero viesa]` → `assets/characters/heroes/frames.json`, `art/*.webp` (월드 1px당 2px). 비에사 4차 장은 `tools/sprite_cleanup.py`로 머리카락 둘레 회색 얼룩을 지운 뒤 담는다
  - 비에사 흑월난사 미리보기: `python tools/build_viesa_ult_gif.py` → `docs/previews/viesa-ult.gif`
  - HUD 스킬 아이콘: `godot --headless --path . --script tools/build_hud_icons.gd` → `assets/ui/player/skills.png` (최종 HUD 시안의 아이콘 6개)
  - 프롤로그 배경: `python tools/build_prologue_maps.py` → `assets/prologue/maps/` (구역별 반복 영상 `loop.ogv`, 정지 화면 `still.webp`, `zones.json`)
- **판정은 월드 단위:** 애니메이션 타이밍(`DB`의 `t` 등), 피격·공격 판정(`DB`의 `reach`, 공격 코드의 깊이 폭, 액터의 `radius`, `height`)은 월드 단위로 유지하고 스프라이트 크기에서 계산하지 않는다. 그림 교체로 이 값이 바뀌면 안 된다.
- **검증:** 새 그림을 이전과 같은 화면 크기에서 확인한다.
  - 스크린샷: `godot --path . -- --shots <출력 폴더>`로 교체 전후를 찍어 키, 발 위치, 그림자 정렬을 비교한다.
  - 프롤로그 스크린샷: `godot --path . -- --prologue-shots <출력 폴더>` (구역마다 시작·전투 화면, 영상 배경)
  - 회귀 테스트: `godot --headless --path . --fixed-fps 60 -- --smoke`, `-- --combat`, `-- --prologue`가 모두 통과해야 한다.
