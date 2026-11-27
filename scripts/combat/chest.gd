class_name Chest
extends Actor
## 부술 수 있는 보물상자. 3번 때리면 열려 금화·소모품·미감정 보물을 떨군다.

var hits_left := 3
var rich := false
var t := 0.0


func _init() -> void:
	team = 1
	is_prop = true
	radius = 28.0
	height = 44.0
	grabbable = false


func take_hit(info: Dictionary, _src) -> bool:
	if dead:
		return false
	hits_left -= 1
	flash = 0.12
	if stage != null:
		stage.spawn_fx("hit", position + Vector2(0, -26), {"color": Color(1.0, 0.85, 0.5)})
	if hits_left <= 0:
		_open()
	return true


func _open() -> void:
	dead = true
	if stage != null:
		var mul: float = stage.level_mul
		for i in randi_range(3, 5):
			stage.drop_pickup("gold", position, int(randf_range(8.0, 20.0) * mul), "")
		if randf() < 0.6:
			stage.drop_pickup("item", position, 1, DB.QUICK_ORDER.pick_random())
		if rich or randf() < 0.5:
			stage.drop_pickup("treasure", position, 1, "")
		stage.spawn_fx("sparkle", position, {"color": Color(1.0, 0.85, 0.4)})
	var tw := create_tween()
	tw.tween_interval(0.6)
	tw.tween_property(self, "modulate:a", 0.0, 0.4)
	tw.tween_callback(queue_free)


func _physics_process(delta: float) -> void:
	t += delta
	_tick_status(delta)
	queue_redraw()


func draw_body() -> void:
	var sh := Vector2(randf_range(-2, 2), 0) if flash > 0.0 else Vector2.ZERO
	var o := {"flash": flash * 6.0}
	var wood := Fig.tint(Color(0.35, 0.2, 0.1), o)
	var band := Fig.tint(Color(0.55, 0.45, 0.3) if not rich else Color(0.85, 0.7, 0.3), o)
	var b := Vector2(-26, -40) + sh
	if dead:
		draw_rect(Rect2(b + Vector2(0, 14), Vector2(52, 26)), wood)
		draw_rect(Rect2(b + Vector2(-4, -6), Vector2(14, 22)), wood.darkened(0.3))
		draw_circle(b + Vector2(26, 18), 14.0, Color(1.0, 0.85, 0.4, 0.3))
		return
	draw_rect(Rect2(b + Vector2(0, 14), Vector2(52, 26)), wood)
	draw_rect(Rect2(b, Vector2(52, 16)), wood.lightened(0.1))
	draw_rect(Rect2(b + Vector2(6, 0), Vector2(5, 40)), band)
	draw_rect(Rect2(b + Vector2(41, 0), Vector2(5, 40)), band)
	draw_rect(Rect2(b + Vector2(22, 12), Vector2(8, 10)), Color(0.95, 0.8, 0.3))
	if rich:
		draw_circle(b + Vector2(26, 6), 30.0, Color(1.0, 0.85, 0.4, 0.06 + 0.04 * sin(t * 4.0)))
