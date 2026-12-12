# 게임에 적용한 석상 HUD

기준 해상도 1280×720에서 한 명의 HUD는 약 196×68px이다. `scripts/ui/player_hud.gd`가 체력, 마나, 레벨, 목숨, 스킬의 사용 가능 여부와 재사용 대기 시간을 그린다. 프롤로그에서는 바렐과 비에사가 같은 레이아웃을 쓰며 두 번째 조작 주체를 AI 또는 2P로 구분한다.

- [바렐·비에사 전투 화면](prologue-in-game.png)
- [프로토타입 전투 화면](prototype-in-game.png)
- [최종 시안](04-gothic-no-outline.png)

## 게임 리소스

- `assets/ui/player/portraits.png`와 `classes.png`는 내장 이미지 생성 도구로 만든 투명 초상화다. 순서대로 바렐·비에사와 철퇴수·마법사다. 프로토타입 전사와 궁수는 각각 바렐과 비에사의 초상화를 사용한다.
- `assets/ui/player/skills.png`는 `godot --headless --path . --script tools/build_hud_icons.gd`로 최종 시안의 여섯 스킬 그림을 추출한다. 프로토타입에서는 여러 직업의 유사한 동작에 같은 아이콘을 사용한다.
- `assets/ui/player/numerals.svg`에는 고딕 숫자 0~9와 ∞를 128px 간격으로 그렸다.

## 초상화 생성 프롬프트

### 바렐과 비에사

Precise production cutout of the two stone bust illustrations from the supplied game HUD artwork. Return a transparent, wide 2:1 sprite sheet with ONLY the two portraits on it as two separate isolated transparent cutouts. Arrange them SIDE BY SIDE at matching heights, each centered in its own half of the image on an identical horizontal baseline. On the left, extract the original right-facing Barel knight helmet and upper shoulder in warm ivory limestone, keeping the entire curved crest. On the right, extract the original right-facing Viesa pointed-ear elven woman with flowing curled hair, neck and shoulder in warm ivory limestone. Preserve the original artwork, faces, expression, scale, shapes, proportions, soft cel shading, warm highlights, linework and direction as closely as possible. Reconstruct the little missing shoulder parts behind the 24 and create a clean flat cut at the lower edge of each bust as in the reference. They are small in-game portraits so keep the original high-contrast warm creams, sepias and deep dark shadows. NO exterior stroke, no outer border, no pedestal, no plinth, no glow or cast shadow. No digits, letters, bars, background, symbols, UI or other elements whatsoever. Leave clear transparent margin on all sides and a gap between them. True alpha background.

### 철퇴수와 마법사

Create a second transparent sprite sheet in the EXACT style, colors, framing and size of the two supplied stone busts, but depicting two NEW fantasy classes. Two busts at the same scale side by side, pure right-facing profile, each fitted in a nearly square area, exactly like the reference. Left half: a muscular adult male fantasy brawler, bare-headed with a close-shaved scalp, heavy brow, short squared sculpted beard and one chunky plate shoulder guard, stern. Right half: a mysterious robed adult wizard wearing a large soft folded pointed wizard hat bent backward, with a shadowed face, nose and flowing sculpted beard and a high robe collar. Strongly differentiated silhouettes, both face right. Both made of the SAME warm creamy ivory carved limestone, polished 2D illustrated cel shading, sepia shadows and highlights as reference. Each flat cut at bottom under shoulder, identical baseline. Upper shoulders only, no plinth or props, NO exterior outlines, no glow, no words or numbers, no UI, no additional elements. Keep both entirely within the frame and separated by a transparent gap. Actual transparent background, landscape 2:1.
