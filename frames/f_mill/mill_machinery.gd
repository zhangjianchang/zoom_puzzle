class_name MillMachinery
extends Node2D
## The mill's water wheel and saw, seen from outside. They stand still until the gearbox is
## solved. Lives under Art (not Interactables) so it keeps running while the mill is a
## live inner frame. Graybox drawing.

const WHEEL_CENTER := Vector2(1600, 620)
const WHEEL_RADIUS := 130.0
## Centre of the saw frame and of the blade's travel. The frame (outline included) spans
## y 490-750 and the blade travels within 503.5-736.5: clear of the gears portal ring above
## (bottom edge 480) and the bench portal ring below (top edge 760).
const SAW_BASE := Vector2(1400, 620)
const SAW_FRAME_SIZE := Vector2(90, 250)
const SAW_FRAME_WIDTH := 10.0
const SAW_BLADE_SIZE := Vector2(24, 130)
const SAW_TOOTH_PITCH := 18.0
## The blade moves this far up and down from centre.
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
	var frame := Rect2(SAW_BASE - SAW_FRAME_SIZE * 0.5, SAW_FRAME_SIZE)
	draw_rect(frame, WOOD.darkened(0.2), false, SAW_FRAME_WIDTH)
	var blade := Rect2(SAW_BASE - SAW_BLADE_SIZE * 0.5 + Vector2(0.0, lift), SAW_BLADE_SIZE)
	draw_rect(blade, IRON)
	draw_rect(blade, INK, false, 3.0)
	var teeth := int(SAW_BLADE_SIZE.y / SAW_TOOTH_PITCH) - 1
	for k: int in teeth:
		var y := blade.position.y + 14.0 + k * SAW_TOOTH_PITCH
		draw_line(Vector2(blade.position.x, y), Vector2(blade.position.x - 12.0, y + 9.0), INK, 4.0)
