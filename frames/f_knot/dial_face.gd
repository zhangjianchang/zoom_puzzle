class_name DialFace
extends Node2D
## The knot dial's face, drawn in the dial's own space so the parent Rotatable's rotation turns
## it: a light wood disc with KnotRules.DIAL_STEPS ticks (tick 0, the start, longer and bolder,
## points up at step 0) and the knot core at the centre, drawn as an open dark hole once the knot
## is solved. Graybox drawing.

const RADIUS := 170.0
const WOOD := Color(0.94, 0.86, 0.69)
const INK := Color(0.15, 0.13, 0.12)
const CORE := Color(0.36, 0.23, 0.13)
const CORE_RING := Color(0.22, 0.13, 0.07)
const HOLE := Color(0.05, 0.04, 0.03)
const RIM_WIDTH := 4.0
## Ticks run inward from this far inside the rim.
const TICK_INSET := 12.0
const TICK_LENGTH := 28.0
const TICK_WIDTH := 4.0
const START_TICK_LENGTH := 60.0
const START_TICK_WIDTH := 10.0


func _ready() -> void:
	GameState.flag_changed.connect(_on_flag_changed)


func _on_flag_changed(key: StringName, _value: Variant) -> void:
	if key == GameFlags.SAWMILL_KNOT_SOLVED:
		queue_redraw()


func _draw() -> void:
	draw_circle(Vector2.ZERO, RADIUS, WOOD)
	draw_arc(Vector2.ZERO, RADIUS, 0.0, TAU, 96, INK, RIM_WIDTH, true)
	var outer := RADIUS - TICK_INSET
	for i: int in KnotRules.DIAL_STEPS:
		var dir := Vector2.from_angle(-PI / 2.0 + TAU * float(i) / float(KnotRules.DIAL_STEPS))
		var start := i == 0
		var length := START_TICK_LENGTH if start else TICK_LENGTH
		draw_line(dir * outer, dir * (outer - length), INK, START_TICK_WIDTH if start else TICK_WIDTH, true)
	var hub := KnotLock.HUB_RADIUS
	if GameState.get_flag(GameFlags.SAWMILL_KNOT_SOLVED):
		draw_circle(Vector2.ZERO, hub, CORE)
		draw_circle(Vector2.ZERO, hub * 0.8, HOLE)
	else:
		draw_circle(Vector2.ZERO, hub, CORE)
		draw_arc(Vector2.ZERO, hub * 0.65, 0.0, TAU, 48, CORE_RING, 5.0, true)
		draw_arc(Vector2.ZERO, hub * 0.35, 0.0, TAU, 32, CORE_RING, 5.0, true)
	draw_arc(Vector2.ZERO, hub, 0.0, TAU, 64, INK, 3.0, true)
