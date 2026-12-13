class_name MillMachinery
extends Node2D
## The mill's water wheel and saw, seen from outside. They stand still until the gearbox is
## solved. Lives under Art (not Interactables) so it keeps running while the mill is a
## live inner frame. Graybox drawing. One of the wheel's spokes and the saw's crank arm carry the
## gearbox's white paint (GearTrain.draw_paint), so the wheel and saw outside read as the same
## ones as in the box.

const WHEEL_CENTER := Vector2(1600, 620)
const WHEEL_RADIUS := 130.0
## Centre of the saw frame. The frame (outline included) spans y 490-750: clear of the gears
## portal ring above (bottom edge 480) and the bench portal ring below (top edge 760). Inside it
## at the top the saw's crank turns (its pin within y 504-568), and a rod from the pin drives the
## blade, which travels within 572-734.
const SAW_BASE := Vector2(1400, 620)
const SAW_FRAME_SIZE := Vector2(90, 250)
const SAW_FRAME_WIDTH := 10.0
const SAW_CRANK_HUB := Vector2(1400, 536)
const SAW_CRANK_LEN := 26.0
const SAW_CRANK_PAINT_WIDTH := 10.0
const SAW_PIN_RADIUS := 6.0
## From the crank pin straight down to the blade's top (the rod stays this tall as it swings).
const SAW_ROD_DROP := 62.0
const SAW_ROD_WIDTH := 5.0
const SAW_BLADE_SIZE := Vector2(24, 110)
const SAW_TOOTH_PITCH := 18.0
const WHEEL_PERIOD := 4.0
const SAW_PERIOD := 2.0

const INK := Color(0.15, 0.13, 0.12)
const WOOD := Color(0.5, 0.36, 0.22)
const IRON := Color(0.62, 0.64, 0.67)
## The rim's inner edge: the painted spoke runs from the hub to here.
const WHEEL_RIM := 18.0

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


## Eight spokes; the first is painted white from the hub to the rim.
func _draw_wheel() -> void:
	draw_circle(WHEEL_CENTER, WHEEL_RADIUS, WOOD)
	draw_circle(WHEEL_CENTER, WHEEL_RADIUS - WHEEL_RIM, Color(0.82, 0.9, 0.93))
	draw_arc(WHEEL_CENTER, WHEEL_RADIUS, 0.0, TAU, 64, INK, 6.0)
	for k: int in 8:
		var dir := Vector2.from_angle(_wheel_angle + TAU * float(k) / 8.0)
		draw_line(WHEEL_CENTER, WHEEL_CENTER + dir * WHEEL_RADIUS, INK, 8.0)
		var paddle := WHEEL_CENTER + dir * WHEEL_RADIUS
		draw_line(paddle - dir.orthogonal() * 22.0, paddle + dir.orthogonal() * 22.0, WOOD, 10.0)
	var painted := Vector2.from_angle(_wheel_angle)
	GearTrain.draw_paint(self, WHEEL_CENTER, WHEEL_CENTER + painted * (WHEEL_RADIUS - WHEEL_RIM))
	draw_circle(WHEEL_CENTER, 16.0, INK)


## The frame, the blade, the rod up to the crank pin, then the crank with its arm painted white. The
## crank turns with the saw's phase; the blade's top stays SAW_ROD_DROP below the pin.
func _draw_saw() -> void:
	var frame := Rect2(SAW_BASE - SAW_FRAME_SIZE * 0.5, SAW_FRAME_SIZE)
	draw_rect(frame, WOOD.darkened(0.2), false, SAW_FRAME_WIDTH)
	var pin := SAW_CRANK_HUB + Vector2.from_angle(_saw_phase) * SAW_CRANK_LEN
	var top := Vector2(SAW_BASE.x, pin.y + SAW_ROD_DROP)
	var blade := Rect2(top - Vector2(SAW_BLADE_SIZE.x * 0.5, 0.0), SAW_BLADE_SIZE)
	draw_rect(blade, IRON)
	draw_rect(blade, INK, false, 3.0)
	var teeth := int(SAW_BLADE_SIZE.y / SAW_TOOTH_PITCH) - 1
	for k: int in teeth:
		var y := blade.position.y + 14.0 + k * SAW_TOOTH_PITCH
		draw_line(Vector2(blade.position.x, y), Vector2(blade.position.x - 12.0, y + 9.0), INK, 4.0)
	draw_line(pin, top, INK, SAW_ROD_WIDTH + 4.0)
	draw_line(pin, top, WOOD, SAW_ROD_WIDTH)
	GearTrain.draw_paint(self, SAW_CRANK_HUB, pin, SAW_CRANK_PAINT_WIDTH)
	draw_circle(pin, SAW_PIN_RADIUS, INK)
	draw_circle(pin, SAW_PIN_RADIUS * 0.5, WOOD)
	draw_circle(SAW_CRANK_HUB, 5.0, INK)
