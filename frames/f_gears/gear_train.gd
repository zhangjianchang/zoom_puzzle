class_name GearTrain
extends Node2D
## Gearbox puzzle: five loose gears go onto a pegboard between the water wheel's gear and the
## saw's crank axle. Solved when the saw turns twice as fast as the wheel, in the same
## direction. Graybox drawing; the gears are Draggable siblings drawn from here. The pegboard and
## tray under them are Art/Board (GearsBoard), the blade the crank drives is Art/SawBlade.
##
## Sketch marks for reading the turns: a broad stripe of white paint on the wheel's gear (axle to
## tooth root) and on the saw's crank arm shows at a glance which way and how fast each turns; a
## fixed tick on the board above the wheel's gear counts one turn each time the wheel's paint
## sweeps past it. The other gears keep their thin pointer.

## Seconds per wheel revolution.
const WHEEL_PERIOD := 4.0
const TOOTH_LEN := 10.0
const TOOTH_WIDTH := 9.0
const CRANK_LEN := 110.0

const INK := Color(0.15, 0.13, 0.12)
const WOOD := Color(0.5, 0.36, 0.22)
const WOOD_LIGHT := Color(0.78, 0.64, 0.45)
const BRASS := Color(0.74, 0.6, 0.3)
const IRON := Color(0.55, 0.57, 0.6)
## The white paint: its colour, the stripe's width and the ink edge round it.
const PAINT := Color(0.97, 0.96, 0.92)
const PAINT_WIDTH := 14.0
const PAINT_EDGE := 2.5
## The tick over the wheel's gear: a small triangle pointing down at it, its base width and height,
## with its point this far above the tips of the gear's teeth.
const TICK_SIZE := Vector2(24, 18)
const TICK_GAP := 6.0

## The five gear Draggables, in GearRules.GEAR_TEETH order.
@export var gears: Array[NodePath] = []

var _gears: Array[Draggable] = []
var _angles: Array[float] = []
var _wheel_angle: float = 0.0
var _state: Dictionary = {}


func _ready() -> void:
	_gears.clear()
	_angles.clear()
	for path: NodePath in gears:
		var gear := get_node(path) as Draggable
		_gears.append(gear)
		_angles.append(0.0)
		gear.snapped.connect(_on_changed.unbind(1))
	_state = current_state()
	if GameState.get_flag(GameFlags.SAWMILL_GEARS_SOLVED) and GearRules.is_solution(placed()):
		_lock()


func placed() -> Dictionary[int, int]:
	var out: Dictionary[int, int] = {}
	for i: int in _gears.size():
		out[_gears[i].index()] = GearRules.GEAR_TEETH[i]
	return out


func current_state() -> Dictionary:
	return GearRules.evaluate(placed())


func _on_changed() -> void:
	_state = current_state()
	if GearRules.is_solution(placed()):
		GameState.set_flag(GameFlags.SAWMILL_GEARS_SOLVED, true)
		_lock()
	queue_redraw()


func _lock() -> void:
	for gear: Draggable in _gears:
		gear.locked = true


func _process(delta: float) -> void:
	var spin: Dictionary = _state["spin"]
	var step := TAU * delta / WHEEL_PERIOD
	if not _state["jammed"]:
		_wheel_angle += step
	for i: int in _gears.size():
		var point := _gears[i].index()
		if spin.has(point):
			_angles[i] += float(spin[point]) * step
	queue_redraw()


# --- graybox drawing --------------------------------------------------------------------------

func _draw() -> void:
	_draw_gear(GearRules.WHEEL_POS, GearRules.WHEEL_TEETH, _wheel_angle, BRASS, false, true)
	_draw_tick()
	# Big gears first so small ones stay visible on top.
	var order: Array[int] = []
	for i: int in _gears.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool: return GearRules.GEAR_TEETH[a] > GearRules.GEAR_TEETH[b])
	var dim: bool = _state["jammed"]
	for i: int in order:
		var on_board := _gears[i].index() >= GearRules.FIRST_HOLE
		_draw_gear(_gears[i].position, GearRules.GEAR_TEETH[i], _angles[i], IRON, dim and on_board, false)
	_draw_crank()
	_draw_label(GearRules.WHEEL_POS, GearRules.WHEEL_TEETH)
	for i: int in _gears.size():
		_draw_label(_gears[i].position, GearRules.GEAR_TEETH[i])


## The turn of the gear on the saw axle (the crank's angle); 0 with no gear there.
func saw_angle() -> float:
	for i: int in _gears.size():
		if _gears[i].index() == GearRules.SAW_INDEX:
			return _angles[i]
	return 0.0


## Where the crank pin is with the crank at `angle`.
static func crank_pin(angle: float) -> Vector2:
	return GearRules.SAW_POS + Vector2.from_angle(angle) * CRANK_LEN


## A stripe of white paint with an ink edge from `from` to `to`, `width` wide, on `canvas` (call
## from its _draw). The ink runs a little past `to` so the end has an edge too.
static func draw_paint(canvas: CanvasItem, from: Vector2, to: Vector2, width: float = PAINT_WIDTH) -> void:
	var dir := (to - from).normalized()
	canvas.draw_line(from, to + dir * PAINT_EDGE, INK, width + 2.0 * PAINT_EDGE)
	canvas.draw_line(from, to, PAINT, width)


## The tick on the board straight above the wheel's gear, pointing down at it.
func _draw_tick() -> void:
	var tip := GearRules.WHEEL_POS - Vector2(0.0, GearRules.radius(GearRules.WHEEL_TEETH) + 4.0 + TICK_GAP)
	var tick := PackedVector2Array([
		tip, tip + Vector2(TICK_SIZE.x * 0.5, -TICK_SIZE.y), tip + Vector2(-TICK_SIZE.x * 0.5, -TICK_SIZE.y)])
	draw_colored_polygon(tick, PAINT)
	tick.append(tip)
	draw_polyline(tick, INK, PAINT_EDGE, true)


## The crank arm rides on the gear sitting on the saw axle; with none there it hangs still. Its arm
## is painted white like the wheel's gear.
func _draw_crank() -> void:
	var tip := crank_pin(saw_angle())
	draw_paint(self, GearRules.SAW_POS, tip)
	draw_circle(tip, 14.0, INK)
	draw_circle(tip, 8.0, WOOD_LIGHT)
	draw_circle(GearRules.SAW_POS, 10.0, WOOD_LIGHT)


## A pitch-circle disc with one dark radial tooth per tooth and a spoke showing the angle: a thin
## pointer, or with `painted` a broad stripe of white paint from the axle to the tooth root.
func _draw_gear(center: Vector2, teeth: int, angle: float, color: Color, dimmed: bool, painted: bool) -> void:
	if dimmed:
		color = color.darkened(0.55)
	var tooth_color := color.darkened(0.6)
	var r := GearRules.radius(teeth)
	for k: int in teeth:
		var dir := Vector2.from_angle(angle + TAU * float(k) / float(teeth))
		draw_line(center + dir * (r - TOOTH_LEN), center + dir * (r + 4.0), tooth_color, TOOTH_WIDTH)
	draw_circle(center, r - 5.0, color)
	draw_arc(center, r - 5.0, 0.0, TAU, 64, INK, 3.0)
	var spoke := Vector2.from_angle(angle)
	if painted:
		draw_paint(self, center, center + spoke * (r - TOOTH_LEN))
	else:
		draw_line(center, center + spoke * (r - TOOTH_LEN * 1.5), INK, 5.0)
	draw_circle(center, 7.0, INK)


## Tooth count, drawn last so nothing covers it: inside big gears (above the hub), just below small ones.
func _draw_label(center: Vector2, teeth: int) -> void:
	var r := GearRules.radius(teeth)
	var label := str(teeth)
	var font_size := 28
	var width := ThemeDB.fallback_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var y := -r * 0.3 if r >= 60.0 else r + 30.0
	draw_string(ThemeDB.fallback_font, center + Vector2(-width * 0.5, y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, INK)
