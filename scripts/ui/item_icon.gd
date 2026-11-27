class_name ItemIcon
extends Control
## 메뉴용 아이템 아이콘.

var item_id := ""


func _init(id: String = "") -> void:
	item_id = id
	custom_minimum_size = Vector2(36, 36)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.02, 0.04, 0.8))
	Fig.item_icon(self, item_id, size * 0.5, minf(size.x, size.y) * 0.85)
