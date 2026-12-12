extends SceneTree
## godot --headless --path . --script tools/build_hud_icons.gd
## 최종 목업에서 금색 테두리 안쪽의 스킬 원화를 원본 해상도로 패킹한다.
const SOURCE := "res://docs/player-hud-mockups/compact/04-gothic-no-outline.png"
const OUTPUT := "res://assets/ui/player/skills.png"

func _initialize() -> void:
	var src := Image.load_from_file(SOURCE)
	if src == null or src.get_size() != Vector2i(1983, 793):
		push_error("HUD 목업의 경로와 해상도를 확인하세요.")
		quit(1)
		return
	# 96×96 그림을 128×128 칸에 배치해 축소할 때 이웃 그림이 섞이지 않게 한다.
	var sheet := Image.create_empty(384, 256, false, src.get_format())
	sheet.fill(Color("0d0911"))
	for row in 2:
		for col in 3:
			var origin := Vector2i([790, 902, 1016][col], [260, 635][row])
			sheet.blit_rect(src, Rect2i(origin, Vector2i(96, 96)), Vector2i(col, row) * 128 + Vector2i(16, 16))
	quit(sheet.save_png(OUTPUT))
