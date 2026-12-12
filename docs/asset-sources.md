# 에셋 출처

구 프로젝트 `streamlit_practice`(GitHub `Lunatic_nights`, 태그 `legacy-final`)에서 2026-12-11에 옮긴 에셋의 출처와 상태를 적는다.
바렐은 구 게임 최종판(v1.76) 기준이다. 비에사는 2026-12-12에 바탕화면의 4차 도안으로 바꿨다. 바렐 5차는 아직 옮기지 않았다.

## 저장 위치

| 폴더 | git | 내용 |
|---|---|---|
| `assets/` | 커밋 | 게임에 바로 쓸 수 있게 만든 아틀라스와 메타데이터 |
| `source_art/` | **무시** (`.gitignore`) | 원본 시트. 용량이 커서(약 600MB) git 밖에 둔다. `.gdignore`가 있어 Godot도 가져오지 않는다 |
| `tools/legacy/` | 커밋 | 구 프로젝트의 빌드 도구. 경로가 구 프로젝트 기준이라 그대로는 돌지 않는다. `.gdignore`가 있어 Godot이 `.gd`를 읽지 않는다 |

`source_art/`가 지워졌을 때 되살릴 곳은 아래 표의 "백업" 칸에 적었다.
"바탕화면"은 `C:\Users\훈도\Desktop\흑월의 기사 리부트`, "구 저장소"는 `legacy-final` 태그다.

## 영웅 (v1.76)

### 게임용 아틀라스 — `assets/characters/heroes/`

| 파일 | 내용 | 구 프로젝트 경로 |
|---|---|---|
| `frames.json` | 바렐·비에사 클립별 장 배치 (페이지, 영역, 발 기준점). `pixelScale` 0.5 = 월드 1px당 아틀라스 2px, `standHeight` = 서 있는 키(월드) | 2026-12-12 `tools/build_hero_atlas.py`로 다시 만듦 |
| `art/barel-0~5.webp` | 바렐 대기·걷기·달리기·대시·점프·콤보·점프 공격·피격·넘어짐·잡기·검기 등 17클립 | 같음 |
| `art/viesa-0~10.webp` | 비에사 4차 도안 27클립 (대기·걷기·달리기·대시·점프·날아차기·피격·넘어짐·사망·3연타·차지 샷·흑월난사, 다음 단계용 사격·연사·함정·잡기·백플립·두루마리·melee2) | 2026-12-12 4차 원본으로 다시 만듦 |
| `rika/*.png`, `rika/frames.json` | 바렐 회전 베기(whirl)·견제 찌르기(thrust)·대시 찌르기·흑월참 1~3 | `godot/phase14/movesets/rika/` |

만든 도구: 위 아틀라스는 모두 AutoSprite 시트로 만들었다. `rika/`라는 이름은 구 프로젝트의 처리 도구 이름(`build-barel-rika.py`)이고, 원본 6장은 바탕화면 `바렐 4차\varel autosprite`의 AutoSprite 시트와 바이트 단위로 같다(2026-12-11 해시 비교). `source_art/heroes/barel/rika-source/`의 나머지 시트(2026-11-05~06의 10f 시트들과 `o키 16f`, `u키 14f` 등)는 Rika AI 출력물이거나 출처가 확인되지 않았으며, 게임용 아틀라스에 쓰이지 않는다. 출시 빌드에 넣지 않는다(`docs/RELEASE_PLAN.md`).

2026-12-12: `tools/build_hero_atlas.py`(구 `build-hero-movesets.py` 이식)로 아래 원본에서 다시 만들었다. 새 해상도(1280×720)에서 바렐 키 136.3·비에사 130.6을 월드 1px당 2px로 담는다(원본 서 있는 키 468·508px라 밀도 충분).
구 v1.76 페이지 중 두루마리 시전(`barel-cast`, `viesa-cast`, `cast` 클립)은 다른 도구(`build-hero-scroll-cast.py`)가 덧붙이던 것이라 이번 빌드에 없다. 필요해지면 그 도구도 옮긴다. 이전 페이지는 git 기록(커밋 `d2617f2`)에 있다.
`rika/`는 아직 구 프로젝트 기준 경로의 메타데이터 그대로다. 구 흑월 난사 효과 시트(`art/viesa-black-moon-volley.*`)는 4차 `viesa_ult` 시트가 화살까지 그려 있어 지웠다(커밋 `324ce3c`까지 있음).

2026-12-12 비에사 4차: AutoSprite가 머리카락 다발 사이를 회색으로 칠하거나 머리 둘레에 반투명 회색·검붉은 막을 남겨, 빌드가 `tools/sprite_cleanup.py`로 지운다(머리카락에 둘러싸인 불투명 회색 덩어리, 몸에서 떨어진 작은 회색 막, 머리카락 가까이의 어두운 막). 연기·소용돌이·바람 같은 큰 효과는 남긴다. 원본 서 있는 키 613px(월드 1px당 4.7px).
동작 타이밍(판정 ms)은 `tools/legacy/heroes/barel-rika.js`, `tools/legacy/heroes/godot/*.gd`와 구 저장소 `patch_note/patch_1.76.txt`에 있다.

### 원본 — `source_art/heroes/`

| 폴더 | 내용 | 백업 |
|---|---|---|
| `barel/autosprite-4th-zip/varel autosprite.zip` | 바렐 4차 AutoSprite 시트 (`build-hero-movesets.py`의 첫 번째 인자) | 바탕화면 `바렐 에셋\바렐 4차` |
| `barel/autosprite-overrides/` | ZIP보다 우선하는 2차 시트: 1타 22f, 2,3타 25f, 달리기 25f, 점프 공격 20f, 뇌격(두루마리) | 구 프로젝트 폴더 `assets/barel/autosprite` (git 미추적), 바탕화면 4차 `varel autosprite` 폴더 |
| `barel/rika-source/` | 회전 베기·견제 찌르기·흑월참 원본 (`build-barel-rika.py`) | 구 프로젝트 폴더 `assets/barel/rika-source` (git 미추적) |
| `viesa/autosprite-4th/<동작>/spritesheet.png, atlas.json` | 비에사 4차 도안 AutoSprite 내보내기 27동작 (지금 아틀라스의 원본, `build_hero_atlas.py`의 `--viesa-dir`). 같은 폴더의 `frames/` 낱장은 복사하지 않았다. `lightning scroll`, `scroll cast v2/v3`은 크기 기준이 달라 아직 쓰지 않는다 | 바탕화면 `비에사 에셋\4차 도안\Viesa-spritesheet` |
| `viesa/autosprite-2nd-zip/viesa autosprite.zip`, `viesa_ult.zip` | (이전) 비에사 2차 도안 AutoSprite 시트 (`build-hero-movesets.py`의 두 번째 인자) | 바탕화면 `비에사 에셋\2차 도안` |
| `viesa/autosprite-overrides/` | 달리기 23f, 흑월 난사 22f, 뇌격 두루마리 | 구 프로젝트 폴더 `assets/viesa/autosprite` (git 미추적) |
| `viesa/lightning-scroll/` | 뇌격 두루마리 시전 원본 | 구 저장소 `assets_src/viesa/lightning-scroll` |

## 프롤로그

### 게임용 스프라이트 — `assets/prologue/villagers/`

| 파일 | 내용 | 구 프로젝트 경로 |
|---|---|---|
| `sprites/*.png` (40장) | 주민 10명 × 서기·도주 × 측면·대각 | `output/prologue-villagers-v2/sprites` |
| `sprites.json` | 위 스프라이트 메타데이터 | `output/prologue-villagers-v2/sprites.json` |

### 게임용 배경 — `assets/prologue/maps/`

`python tools/build_prologue_maps.py`가 아래 원본의 `animation/`으로 만든다 (2026-12-12).

| 파일 | 내용 |
|---|---|
| `<구역>/loop.ogv` | 움직이는 배경 반복 영상. 미리보기 GIF(01은 MP4)를 Theora 4:4:4, 품질 7로 바꿨다. GIF가 256색이라 원본 프레임보다 색이 거칠다. 원본 프레임이 필요하면 `tools/legacy/prologue/animate_*.py`로 다시 렌더한다(01·02·08·09만 스크립트가 있다) |
| `<구역>/still.webp` | `background.png` + `floor.png` 합성 정지 화면. 헤드리스 테스트와 영상 로드 전 표시용 |
| `zones.json` | 구역 순서·이름·월드 크기·보행 깊이·영웅 조명 |

### 원본 — `source_art/prologue/`

| 폴더 | 내용 | 백업 |
|---|---|---|
| `villagers/autosprite/<이름>/<동작>/` | 주민 10명 AutoSprite 시트(`spritesheet.png` + `atlas.json`). 대기·도주·겁먹은 대기·달리기 | 바탕화면 `프롤로그\마을 주민\*.zip` (ZIP 안의 낱장 `frames/`는 시트와 같아 빼고 옮김) |
| `villagers/v2-standing-source/`, `v2-fleeing-source/` | v2 스프라이트를 만든 서기·도주 원본 | 구 저장소 `output/prologue-villagers-v2` |
| `villagers/*-comparison.png` | v2 크기 비교 이미지 | 같은 곳 |
| `npcs/` | 잡화상, 약초상, 민병대 보급관, 민병대 참모 (정면·대각) | 구 저장소 `output/prologue-npcs` |
| `militia/` | 민병대 궁수·지휘관·창병·검병 (리메이크 예정) | 구 저장소 `output/prologue-militia` |
| `maps/forest-layers/` | 프롤로그 맵 9구역 숲 레이어판 (`background.png`, `floor.png`, `layers.ora`, 요소 조각, `layout.json`) | 구 저장소 `output/prologue-maps-v3-forest-layers` |
| `maps/forest-layers/<구역>/animation/` | 9구역 움직이는 배경 완성본 (2026-12-12). 구역마다 `background.png`·`floor.png`·`layout.json`(바닥 경계선 `seam`, 보행 깊이 `walkYWorld`, 영웅 조명 `heroLighting`)과 미리보기 GIF. 01은 MP4도 있다. 09에는 호송 마차(`convoy.png`, `wagon-parts.png`)와 민병대 4종 AutoSprite 시트(`militia/`)가 함께 있다 | 구 프로젝트 폴더 같은 경로 (커밋 `9fff9f0` + 미커밋 수정분) |
| `maps/resistance-camp/` | 민병대 저항군 야영지 배경 v1~v3, 지휘 천막 브리핑 | 구 저장소 `output/militia-resistance-camp` (태그 이후 커밋 `f4e4a4e`에 있음, `legacy-final`에는 없음) |

## 구 도구 — `tools/legacy/`

| 파일 | 용도 |
|---|---|
| `heroes/build-hero-movesets.py` | AutoSprite ZIP + 수정본으로 `frames.json`과 `art/*.webp`를 만든다 (클립별 원본 장 번호·발 기준선 표 포함) |
| `heroes/build-barel-rika.py`, `export-godot-rika.cjs`, `barel-rika.js`, `barel-rika-data.js` | 바렐 회전 베기·견제 찌르기·흑월참 아틀라스와 타임라인 |
| `heroes/build-hero-scroll-cast.py`, `viesa-ult-strip-arrows.py` | 두루마리 시전 시트, 흑월 난사 화살 정리 |
| `heroes/godot/*.gd` | 구 Godot의 무브셋 재생 코드 (참고용) |
| `prologue/split_prologue_layers.cjs`, `split_prologue_elements.cjs`, `prologue-layer-masks/` | 프롤로그 맵 레이어·요소 분리 |
| `prologue/animate_prologue_approach.py`(01), `animate_village_gate.py`(02), `animate_riverside_escape.py`(08), `animate_moon_field.py`·`moon_field_grain.py`(09) | 구역별 배경 애니메이션 생성 |
| `prologue/apply_prologue_polish.py`, `clean_prologue_enemies.py`, `prologue_dirt_detail.py` | 배경 마감 보정, 배경 속 적 지우기, 흙길 디테일 |

주민 v2 스프라이트를 만든 스크립트는 구 저장소에서 찾지 못했다.

## 소리 — `assets/audio/` (2026-12-12)

구 프로젝트 `legacy-final`의 Godot판 `godot/port_assets/audio/`에서 옮겼다. 목록과 재생 규칙은 `assets/audio/audio.json`(구 `port_assets/catalogs/audio.json`에서 만듦)과 `scripts/autoload/audio.gd`에 있다.

| 폴더 | 내용 | 출처 | 구 프로젝트 경로 |
|---|---|---|---|
| `music/*_loop.ogg`, `*_intro.wav` | BGM 12곡: 스테이지 1~5, 보스 1~5, 승리(인트로+루프), 엔딩(인트로+루프). 곡 이름은 `audio.json` | 구 게임 `score.js`가 실시간 합성하던 곡을 녹음한 것. 직접 만든 것이라 권리 문제 없음 | `port_assets/audio/music/` (같은 곡의 무압축 WAV `pcm/` 89MB는 옮기지 않음) |
| `music/boss_theme.mp3` | 구 게임 "보스전 기본 곡" (5보스 공통) | **무료/구매 효과음·음악 사이트에서 받음. 사이트 미기록** | `port_assets/audio/original/boss.mp3` = 웹판 `assets/bgm/boss.mp3` |
| `sfx/<이름>_<0~2>.wav` | 합성 효과음 43종 × 변형 3 | 구 게임 `audio.js`의 합성음을 녹음한 것 (× 0.5로 담겨 재생할 때 2배). 권리 문제 없음 | `port_assets/audio/sfx/` |
| `samples/barel/*.mp3` | swordHit, barelCombo, barelFinalHit, barelSlam, barelWave, hurt | **무료/구매 효과음 사이트. 사이트 미기록** | `port_assets/audio/original/barel/` = 웹판 `assets/sfx/barel/` (sword-hit, special-combo, special-final-hit, p-h-impact, wave, hurt) |
| `samples/viesa/*.mp3` | viesaArrow, viesaSnipe, viesaUltimate, viesaVolley | 같음 | `port_assets/audio/original/viesa/` = 웹판 `assets/sfx/viesa/` (화살 사운드, 장거리 저격, 궁극기). viesaVolley는 웹판 `연속 화살.mp3`(Godot판에는 없었음, 앞쪽 무음 길이 미측정) |
| `samples/death/mobdie.mp3` | 적 쓰러짐 | 같음 | `port_assets/audio/original/death/` = 웹판 `assets/sfx/hit.mp3` |

옮기지 않은 것: 고라스·아우렐리온 전용 샘플(`original/gorath/`, `original/aurelion/`). 구 보스를 쓰지 않으므로 뺐다.
샘플 MP3와 `boss_theme.mp3`는 출시 전에 받은 사이트와 라이선스를 찾아 여기에 적어야 한다 (`docs/RELEASE_PLAN.md` 권리 확인).

## 글꼴 — `assets/fonts/` (2026-12-12)

모두 SIL Open Font License 1.1. 라이선스 전문을 같은 폴더에 두었다 (출시 빌드에 함께 넣는다).

| 파일 | 라이선스 파일 | 쓰는 곳 | 구 프로젝트 경로 |
|---|---|---|---|
| `NotoSansKR.ttf` (가변 글꼴, 굵기 400/700으로 씀) | `OFL-NotoSansKR.txt` | 기본 UI 글꼴 (`GameState.make_font`) | `godot/phase13/fonts/` |
| `NotoSansSymbols2.ttf`, `NotoEmoji.ttf` | `OFL-NotoSansSymbols2.txt`, `OFL-NotoEmoji.txt` | 기본 글꼴의 기호·이모지 대체 | `godot/phase13/fonts/` |
| `NanumMyeongjo-ExtraBold.ttf` | `OFL-nanummyeongjo.txt` | 아직 안 씀 (구 캐릭터 선택·튜토리얼 제목체) | `godot/phase4/character_select/fonts/` |
| `Cinzel.ttf` | `OFL-cinzel.txt` | 아직 안 씀 (구 영문 제목체) | `godot/phase4/character_select/fonts/` |
