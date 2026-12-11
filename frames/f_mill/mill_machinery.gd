class_name MillMachinery
extends Node2D
## The mill's water wheel and saw, seen from outside. They stand still until the gearbox is
## solved. Lives under Art (not Interactables) so it keeps running while the mill is a
## live inner frame. Graybox drawing.

const WHEEL_CENTER := Vector2(1600, 720)
const WHEEL_RADIUS := 130.0
const SAW_BASE := Vector2(1240, 560)
const SAW_STROKE := 50.0
const WHEEL_PERIOD := 4.0
const SAW_PERIOD := 2.0

const INK := Color(0.15, 0.13, 0.12)
const WOOD := Color(0.5, 0.36, 0.22)
const IRON := Color(0.62, 0.64, 0.67)

var _wheel_angle: float = 0.0
var _saw_phase: float = 0.0


func is_running() -> bool:
	return GameState.get_flag(GameFlags.SAWMILL_GEARS_SOLVED)


func _process(delta: float) -> void:
	if is_running():
		_wheel_angle += TAU * delta / WHEEL_PERIOD
		_saw_phase += TAU * delta / SAW_PERIOD
		queue_redraw()


func _ready() -> void:
	GameState.flag_changed.connect(_on_flag_changed)


func _on_flag_changed(key: StringName, _value: Variant) -> void:
	if key == GameFlags.SAWMILL_GEARS_SOLVED:
		queue_redraw()


func _draw() -> void:
	_draw_wheel()
	_draw_saw()


func _draw_wheel() -> void:
	draw_circle(WHEEL_CENTER, WHEEL_RADIUS, WOOD)
	draw_circle(WHEEL_CENTER, WHEEL_RADIUS - 18.0, Color(0.82, 0.9, 0.93))
	draw_arc(WHEEL_CENTER, WHEEL_RADIUS, 0.0, TAU, 64, INK, 6.0)
	for k: int in 8:
		var dir := Vector2.from_angle(_wheel_angle + TAU * float(k) / 8.0)
		draw_line(WHEEL_CENTER, WHEEL_CENTER + dir * WHEEL_RADIUS, INK, 8.0)
		var paddle := WHEEL_CENTER + dir * WHEEL_RADIUS
		draw_line(paddle - dir.orthogonal() * 22.0, paddle + dir.orthogonal() * 22.0, WOOD, 10.0)
	draw_circle(WHEEL_CENTER, 16.0, INK)


func _draw_saw() -> void:
	var lift := sin(_saw_phase) * SAW_STROKE
	var frame := Rect2(SAW_BASE.x - 60.0, SAW_BASE.y - 110.0, 120.0, 260.0)
	draw_rect(frame, WOOD.darkened(0.2), false, 10.0)
	var blade := Rect2(SAW_BASE.x - 12.0, SAW_BASE.y - 90.0 + lift, 24.0, 200.0)
	draw_rect(blade, IRON)
	draw_rect(blade, INK, false, 3.0)
	for k: int in 10:
		var y := blade.position.y + 14.0 + k * 18.0
		draw_line(Vector2(blade.position.x, y), Vector2(blade.position.x - 12.0, y + 9.0), INK, 4.0)
