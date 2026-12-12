class_name KnotLock
extends Node2D
## The dark knot below the log end's rings, with a ratchet dial set in it. Clicks on the dial's
## rim turn it; a press on the knot core at its centre tries the lock once: on step
## KnotRules.answer() (the saw-marked year counted in from the bark) the knot opens and the dial
## locks there; on any other step the dial springs back to 0. Graybox drawing: the knot and a fixed
## pointer above the dial; the dial's own face is DialFace.

## Presses this close to the centre try the lock; the dial leaves them alone (its dead_radius).
const HUB_RADIUS := 60.0
const KNOT_RADII := Vector2(320, 240)
## Darker growth rings inside the knot, as fractions of KNOT_RADII.
const KNOT_RINGS: PackedFloat32Array = [0.88, 0.76]
const KNOT := Color(0.33, 0.21, 0.12)
const KNOT_RING := Color(0.2, 0.12, 0.07)
const KNOT_RING_WIDTH := 6.0
const POINTER := Color(0.96, 0.92, 0.8)
const INK := Color(0.15, 0.13, 0.12)
## Gap between the dial's rim and the pointer's tip, and the pointer's height and half width.
const POINTER_GAP := 8.0
const POINTER_SIZE := Vector2(20, 40)
const ELLIPSE_POINTS := 96

## The Rotatable dial, relative to this node.
@export var dial: NodePath


func _ready() -> void:
	if is_solved():
		_dial().locked = true


func is_solved() -> bool:
	return GameState.get_flag(GameFlags.SAWMILL_KNOT_SOLVED)


## Try the lock with the dial's current step. Does nothing once solved.
func press() -> void:
	if is_solved():
		return
	var d := _dial()
	if d.step_index() == KnotRules.answer():
		d.locked = true
		GameState.set_flag(GameFlags.SAWMILL_KNOT_SOLVED, true)
	else:
		d.set_step(0)


func _dial() -> Rotatable:
	return get_node(dial) as Rotatable


func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT or not button.pressed:
		return
	var pos: Vector2 = (get_parent() as CanvasItem).make_input_local(button).position
	if position.distance_to(pos) <= HUB_RADIUS:
		press()
		get_viewport().set_input_as_handled()


func _draw() -> void:
	draw_colored_polygon(_ellipse(KNOT_RADII), KNOT)
	for f: float in KNOT_RINGS:
		var ring := _ellipse(KNOT_RADII * f)
		ring.append(ring[0])
		draw_polyline(ring, KNOT_RING, KNOT_RING_WIDTH, true)
	# Fixed pointer straight above the dial, tip down towards its rim.
	var tip := Vector2(0, -(DialFace.RADIUS + POINTER_GAP))
	var pointer := PackedVector2Array([
		tip,
		tip + Vector2(POINTER_SIZE.x, -POINTER_SIZE.y),
		tip + Vector2(-POINTER_SIZE.x, -POINTER_SIZE.y),
	])
	draw_colored_polygon(pointer, POINTER)
	pointer.append(tip)
	draw_polyline(pointer, INK, 3.0, true)


func _ellipse(radii: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i: int in ELLIPSE_POINTS:
		var a := TAU * float(i) / float(ELLIPSE_POINTS)
		pts.append(Vector2(cos(a) * radii.x, sin(a) * radii.y))
	return pts
