class_name SluiceLever
extends Node2D

## Sluice counterweight puzzle: three stones on four slots of a lever. The gate side
## carries a fixed counterweight; when the stone side's torque matches it, the gate lifts
## exactly to the intake and the puzzle is solved. Graybox drawing; origin is the pivot.

const SLOT_DISTANCES: PackedInt32Array = [1, 2, 3, 4]
const STONE_WEIGHTS: PackedInt32Array = [1, 2, 3]
const GATE_WEIGHT := 4
const GATE_DISTANCE := 3
const TARGET := 12

## Pixels per lever distance unit on the gate side (the scene's slot snap points use the
## same spacing on the stone side: slot i sits at x = -UNIT * SLOT_DISTANCES[i]).
const UNIT := 150.0
const TILT_PER_TORQUE := deg_to_rad(2.5)
const MAX_TILT := deg_to_rad(15.0)
const BEAM_LEFT := -600.0
const BEAM_RIGHT := 600.0
## Cradle floor below a slot's snap point (stone bodies rest their bottom edge there).
const CRADLE_DROP := 40.0
const GROUND_Y := 440.0
const BANK_Y := 260.0
const CHANNEL_RIGHT := 960.0
const GATE_X := 600.0
const GATE_HALF_W := 15.0
const GATE_H := 260.0
const GATE_LIFT := 150.0
const UPSTREAM_LEFT := 500.0
const UPSTREAM_Y := 200.0
## Open trough through the downstream wall at intake height; water runs in once it reaches it.
const INTAKE_W := 80.0
const INTAKE_H := 34.0

const INK := Color(0.15, 0.13, 0.12)
const WOOD := Color(0.5, 0.36, 0.22)
const WOOD_LIGHT := Color(0.78, 0.64, 0.45)
const STONE := Color(0.55, 0.55, 0.53)
const WATER := Color(0.25, 0.5, 0.85, 0.85)
const BANK := Color(0.42, 0.38, 0.32)

## The three stone Draggables, in weight order 1, 2, 3.
@export var stones: Array[NodePath] = []

var _stones: Array[Draggable] = []


static func torque(slots: PackedInt32Array) -> int:
	var total := 0
	for i: int in slots.size():
		total += STONE_WEIGHTS[i] * SLOT_DISTANCES[slots[i]]
	return total


## How far the gate is open: 1.0 puts the water exactly level with the intake.
static func gate_open(t: int) -> float:
	return float(t) / TARGET


func _ready() -> void:
	_stones.clear()
	for path: NodePath in stones:
		var stone := get_node(path) as Draggable
		_stones.append(stone)
		stone.snapped.connect(_on_changed.unbind(1))
	if GameState.get_flag(GameFlags.SAWMILL_SLUICE_SOLVED):
		if current_torque() == TARGET:
			_lock()
		else:
			push_warning("SluiceLever: solved flag set but torque %d != %d; leaving stones unlocked" % [current_torque(), TARGET])


func current_torque() -> int:
	var slots := PackedInt32Array()
	for stone: Draggable in _stones:
		slots.append(stone.index())
	return torque(slots)


func _on_changed() -> void:
	queue_redraw()
	if current_torque() == TARGET:
		GameState.set_flag(GameFlags.SAWMILL_SLUICE_SOLVED, true)
		_lock()


func _lock() -> void:
	for stone: Draggable in _stones:
		stone.locked = true


# --- graybox drawing --------------------------------------------------------------------------

func _draw() -> void:
	var t := current_torque()
	var open := gate_open(t)
	# Positive rotation turns clockwise on screen, so a heavy stone side (left) needs a negative angle.
	var tilt := clampf(-float(t - TARGET) * TILT_PER_TORQUE, -MAX_TILT, MAX_TILT)
	_draw_ground()
	_draw_channel(open)
	_draw_gate(open, tilt)
	_draw_beam(tilt)
	_draw_slots(tilt)
	_draw_counterweight(tilt)


func _beam_y(x: float, tilt: float) -> float:
	return x * tan(tilt)


func _draw_ground() -> void:
	draw_rect(Rect2(BEAM_LEFT - 40.0, GROUND_Y, UPSTREAM_LEFT - BEAM_LEFT + 40.0, 24.0), BANK)
	# Pivot: a post from the ground up to a fulcrum wedge.
	draw_rect(Rect2(-18.0, 120.0, 36.0, GROUND_Y - 120.0), WOOD.darkened(0.2))
	draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(-60, 130), Vector2(60, 130)]), WOOD.darkened(0.35))


## The beam is a ruler: alternating one-unit bands out from the pivot on both sides, so the
## player can count how far each slot and the counterweight sit from the pivot.
func _draw_beam(tilt: float) -> void:
	draw_set_transform(Vector2.ZERO, tilt)
	draw_rect(Rect2(BEAM_LEFT, -10.0, BEAM_RIGHT - BEAM_LEFT, 20.0), WOOD)
	for k: int in range(-SLOT_DISTANCES.size(), SLOT_DISTANCES.size()):
		var from := maxf(k * UNIT, BEAM_LEFT)
		var to := minf((k + 1) * UNIT, BEAM_RIGHT)
		var outward := k if k >= 0 else -k - 1
		if to > from and outward % 2 == 1:
			draw_rect(Rect2(from, -10.0, to - from, 20.0), WOOD_LIGHT)
		if k != 0:
			draw_line(Vector2(k * UNIT, -16.0), Vector2(k * UNIT, 16.0), INK, 3.0)
	draw_rect(Rect2(BEAM_LEFT, -10.0, BEAM_RIGHT - BEAM_LEFT, 20.0), INK, false, 3.0)
	draw_set_transform(Vector2.ZERO)
	draw_circle(Vector2.ZERO, 12.0, INK)


## Slot cradles stay level where the stones snap; a post links each to the beam below it.
func _draw_slots(tilt: float) -> void:
	if _stones.is_empty():
		return
	var points := _stones[0].snap_points
	for i: int in mini(points.size(), SLOT_DISTANCES.size()):
		var x := points[i].x
		var floor_y := points[i].y + CRADLE_DROP
		var cradle := PackedVector2Array([
			Vector2(x - 58, floor_y - 70), Vector2(x - 58, floor_y),
			Vector2(x + 58, floor_y), Vector2(x + 58, floor_y - 70)])
		draw_polyline(cradle, INK, 5.0)
		draw_line(Vector2(x, floor_y), Vector2(x, _beam_y(x, tilt)), INK, 4.0)


func _draw_counterweight(tilt: float) -> void:
	var x := UNIT * GATE_DISTANCE
	var top := _beam_y(x, tilt)
	draw_line(Vector2(x, top), Vector2(x, top + 70.0), INK, 4.0)
	var block := Rect2(x - 45.0, top + 70.0, 90.0, 90.0)
	draw_rect(block, STONE.darkened(0.2))
	draw_rect(block, INK, false, 3.0)
	_draw_notches(block.position + Vector2(45.0, 20.0), GATE_WEIGHT, 50.0)


func _draw_gate(open: float, tilt: float) -> void:
	var bottom := GROUND_Y - minf(open, 1.6) * GATE_LIFT
	var gate := Rect2(GATE_X - GATE_HALF_W, bottom - GATE_H, GATE_HALF_W * 2.0, GATE_H)
	var end := Vector2(BEAM_RIGHT, 0).rotated(tilt)
	draw_line(end, Vector2(GATE_X, gate.position.y), INK, 4.0)
	draw_rect(gate, WOOD.darkened(0.1))
	draw_rect(gate, INK, false, 3.0)


func _draw_channel(open: float) -> void:
	# Upstream pool, held back by the gate.
	draw_rect(Rect2(UPSTREAM_LEFT, UPSTREAM_Y, GATE_X - UPSTREAM_LEFT, GROUND_Y - UPSTREAM_Y), WATER)
	# Downstream basin: its water rises with the gate, level with the intake at open == 1.
	var level := GROUND_Y - minf(open, 1.0) * (GROUND_Y - BANK_Y)
	draw_rect(Rect2(GATE_X, level, CHANNEL_RIGHT - GATE_X, GROUND_Y - level), WATER)
	# Banks: upstream wall, floor, downstream wall (its top is the intake height).
	draw_polyline(PackedVector2Array([
		Vector2(UPSTREAM_LEFT, UPSTREAM_Y - 40.0), Vector2(UPSTREAM_LEFT, GROUND_Y + 12.0),
		Vector2(CHANNEL_RIGHT, GROUND_Y + 12.0), Vector2(CHANNEL_RIGHT, BANK_Y)]), BANK, 24.0)
	# Intake: an open trough leading out over the top of the downstream wall.
	var trough := Rect2(CHANNEL_RIGHT - 12.0, BANK_Y - INTAKE_H, INTAKE_W + 12.0, INTAKE_H)
	if open >= 1.0:
		draw_rect(trough, WATER)
	draw_polyline(PackedVector2Array([
		Vector2(trough.position.x, trough.end.y), trough.end,
		Vector2(trough.end.x, trough.position.y)]), BANK, 12.0)
	if open > 1.0:
		# Overflow: water heaped above the bank, pouring over the wall to the ground.
		var over := minf(open - 1.0, 0.6)
		var heap := 20.0 + over * 120.0
		var spill := 30.0 + over * 120.0
		var wall := CHANNEL_RIGHT + 12.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(GATE_X, BANK_Y - heap), Vector2(wall, BANK_Y - heap),
			Vector2(wall + spill, BANK_Y + 40.0), Vector2(wall + spill, GROUND_Y + 24.0),
			Vector2(wall, GROUND_Y + 24.0), Vector2(wall, BANK_Y), Vector2(GATE_X, BANK_Y)]), WATER)
	# Intake height: dashed level line across the downstream basin.
	var x := GATE_X + GATE_HALF_W
	while x < CHANNEL_RIGHT + 60.0:
		draw_line(Vector2(x, BANK_Y), Vector2(minf(x + 24.0, CHANNEL_RIGHT + 60.0), BANK_Y), INK, 4.0)
		x += 40.0


## `count` short vertical tally marks centred on `at`.
func _draw_notches(at: Vector2, count: int, length: float) -> void:
	var gap := 12.0
	var x0 := at.x - gap * (count - 1) * 0.5
	for i: int in count:
		var x := x0 + gap * i
		draw_line(Vector2(x, at.y), Vector2(x, at.y + length), INK, 4.0)
