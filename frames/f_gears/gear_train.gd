class_name GearTrain
extends Node2D
## Gearbox puzzle: five loose gears go onto a pegboard between the water wheel's gear and the
## saw's crank axle. Solved when the saw turns twice as fast as the wheel, in the same
## direction. Graybox drawing; the gears are Draggable siblings drawn from here.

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
	_draw_board()
	_draw_gear(GearRules.WHEEL_POS, GearRules.WHEEL_TEETH, _wheel_angle, BRASS, false)
	# Big gears first so small ones stay visible on top.
	var order: Array[int] = []
	for i: int in _gears.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool: return GearRules.GEAR_TEETH[a] > GearRules.GEAR_TEETH[b])
	var dim: bool = _state["jammed"]
	for i: int in order:
		var on_board := _gears[i].index() >= GearRules.FIRST_HOLE
		_draw_gear(_gears[i].position, GearRules.GEAR_TEETH[i], _angles[i], IRON, dim and on_board)
	_draw_crank()
	_draw_label(GearRules.WHEEL_POS, GearRules.WHEEL_TEETH)
	for i: int in _gears.size():
		_draw_label(_gears[i].position, GearRules.GEAR_TEETH[i])


func _draw_board() -> void:
	var board := PackedVector2Array([
		Vector2(400, 380), Vector2(820, 380), Vector2(820, 780), Vector2(400, 780)])
	draw_colored_polygon(board, WOOD_LIGHT)
	draw_polyline(PackedVector2Array([board[0], board[1], board[2], board[3], board[0]]), INK, 6.0)
	# Tray: a plank under the loose gears.
	draw_rect(Rect2(1120, 80, 680, 960), WOOD.lightened(0.3))
	draw_rect(Rect2(1120, 80, 680, 960), INK, false, 6.0)
	for hole: Vector2 in GearRules.HOLES:
		draw_circle(hole, 9.0, INK)
	# Saw axle.
	draw_circle(GearRules.SAW_POS, 14.0, INK)


## The crank arm rides on the gear sitting on the saw axle; with none there it hangs still.
func _draw_crank() -> void:
	var angle := 0.0
	for i: int in _gears.size():
		if _gears[i].index() == GearRules.SAW_INDEX:
			angle = _angles[i]
	var tip := GearRules.SAW_POS + Vector2.from_angle(angle) * CRANK_LEN
	draw_line(GearRules.SAW_POS, tip, INK, 14.0)
	draw_line(GearRules.SAW_POS, tip, WOOD, 8.0)
	draw_circle(tip, 14.0, INK)
	draw_circle(tip, 8.0, WOOD_LIGHT)
	draw_circle(GearRules.SAW_POS, 10.0, WOOD_LIGHT)


## A pitch-circle disc with one dark radial tooth per tooth and a spoke showing the angle.
func _draw_gear(center: Vector2, teeth: int, angle: float, color: Color, dimmed: bool) -> void:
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
