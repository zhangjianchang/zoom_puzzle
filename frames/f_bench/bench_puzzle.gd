class_name BenchPuzzle
extends Node2D
## Log-board bench: five boards sawn from one log go back into five slots so the growth rings
## run on across every seam. Any board fits any slot (boards swap); a click turns a board
## 180 degrees. Solved upright, or as the whole log turned 180 degrees (recorded in
## SAWMILL_BENCH_FLIPPED). The boards are Draggable children; this node draws the faint log
## outline under them. Graybox drawing.

const LOG_FILL := Color(0.96, 0.9, 0.78, 0.25)
const LOG_LINE := Color(0.96, 0.9, 0.78, 0.85)
const LOG_LINE_WIDTH := 4.0

## The five board Draggables, board 0 to 4 in order.
@export var boards: Array[NodePath] = []

var _boards: Array[Draggable] = []


func _ready() -> void:
	_boards.clear()
	for path: NodePath in boards:
		var board := get_node(path) as Draggable
		_boards.append(board)
		board.snapped.connect(_on_changed.unbind(1))
		board.turned.connect(_on_changed.unbind(1))
	if GameState.get_flag(GameFlags.SAWMILL_BENCH_SOLVED) and BenchRules.solved_turn(slots(), turns()) != -1:
		_lock()


## Snap point index of each board, board 0 to 4.
func slots() -> PackedInt32Array:
	var out := PackedInt32Array()
	for board: Draggable in _boards:
		out.append(board.index())
	return out


## Turn step of each board, board 0 to 4.
func turns() -> PackedInt32Array:
	var out := PackedInt32Array()
	for board: Draggable in _boards:
		out.append(board.turn_index())
	return out


func _on_changed() -> void:
	var solved_as := BenchRules.solved_turn(slots(), turns())
	if solved_as == -1:
		return
	# Flipped first: whatever reacts to the solved flag already sees which way the log lies.
	GameState.set_flag(GameFlags.SAWMILL_BENCH_FLIPPED, solved_as == 1)
	GameState.set_flag(GameFlags.SAWMILL_BENCH_SOLVED, true)
	_lock()


func _lock() -> void:
	for board: Draggable in _boards:
		board.locked = true


func _draw() -> void:
	draw_circle(BenchRules.LOG_CENTER, BenchRules.LOG_RADIUS, LOG_FILL)
	draw_arc(BenchRules.LOG_CENTER, BenchRules.LOG_RADIUS, 0.0, TAU, 96, LOG_LINE, LOG_LINE_WIDTH, true)
