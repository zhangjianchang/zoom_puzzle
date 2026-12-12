class_name Draggable
extends Node2D

## A piece the player can drag onto snap points. Pieces under the same parent
## that share a non-empty `group` swap places when one is dropped on another's
## point. The snap index lives in a GameState flag.

signal snapped(index: int)
## Emitted after a click turns the piece to step `step`.
signal turned(step: int)

## A press that never strays farther than this from where it began is a click.
const CLICK_SLOP := 8.0

@export var snap_points: PackedVector2Array = PackedVector2Array()
## Drop within this distance of a snap point to snap to it.
@export var snap_radius: float = 80.0
## Press within this distance of the piece to grab it.
@export var grab_radius: float = 50.0
## Int flag holding the current snap point index.
@export var state_flag: StringName
## Index used when the flag does not exist yet.
@export var initial_index: int = 0
@export var group: StringName = &""
## When true, dragging only moves the piece along x; y stays as it was when the drag began.
@export var horizontal_only: bool = false
## When above 1 the piece can turn; each step is TAU / turn_steps.
@export var turn_steps: int = 1
## Int flag holding the current turn step.
@export var turn_flag: StringName
## Turn step used when the flag does not exist yet.
@export var initial_turn: int = 0
## When non-zero, pressing inside this rect centred on `position` grabs the piece (instead of `grab_radius`).
@export var grab_size: Vector2 = Vector2.ZERO

var locked: bool = false

var _index: int = 0
var _dragging: bool = false
var _grab_offset: Vector2 = Vector2.ZERO
var _drag_start_y: float = 0.0
var _turn: int = 0
var _press_pos: Vector2 = Vector2.ZERO
var _moved_past_slop: bool = false
## z_index the piece had before a drag raised it above its siblings.
var _rest_z: int = 0


func _ready() -> void:
	var stored: int = int(GameState.get_flag(state_flag, initial_index))
	_index = stored if stored >= 0 and stored < snap_points.size() else initial_index
	if _index >= 0 and _index < snap_points.size():
		position = snap_points[_index]
	var stored_turn: int = int(GameState.get_flag(turn_flag, initial_turn))
	_turn = stored_turn if stored_turn >= 0 and stored_turn < turn_steps else initial_turn
	if turn_steps > 1:
		rotation = _turn_angle()  # a piece that cannot turn keeps its authored rotation


func _notification(what: int) -> void:
	if what == NOTIFICATION_DISABLED:
		cancel_drag()


func index() -> int:
	return _index


func is_dragging() -> bool:
	return _dragging


func turn_index() -> int:
	return _turn


## Advance to the next turn step (wrapping), persist it and emit `turned`.
func turn() -> void:
	if turn_steps <= 1 or locked:
		return
	_turn = (_turn + 1) % turn_steps
	rotation = _turn_angle()
	if turn_flag != &"":
		GameState.set_flag(turn_flag, _turn)
	turned.emit(_turn)


## The pointer let go at `parent_pos` (which counts as a last drag_to): a click on a turnable
## piece turns it, anything else commits the drag.
func release(parent_pos: Vector2) -> void:
	if not _dragging:
		return
	drag_to(parent_pos)
	if turn_steps > 1 and not _moved_past_slop:
		cancel_drag()
		turn()
	else:
		end_drag()


func begin_drag(parent_pos: Vector2) -> bool:
	if locked or _dragging or not _hits(parent_pos):
		return false
	_dragging = true
	_press_pos = parent_pos
	_moved_past_slop = false
	_grab_offset = position - parent_pos
	_drag_start_y = position.y
	_raise()
	return true


func drag_to(parent_pos: Vector2) -> void:
	if _dragging:
		if parent_pos.distance_to(_press_pos) > CLICK_SLOP:
			_moved_past_slop = true
		position = parent_pos + _grab_offset
		if horizontal_only:
			position.y = _drag_start_y


func end_drag() -> void:
	if not _dragging:
		return
	_dragging = false
	_lower()
	var target: int = _nearest_point(position)
	if target < 0:
		target = _index
	var other: Draggable = _occupant(target)
	var old_index: int = _index
	if other != null:
		other._place(old_index)
	_place(target)
	GameState.set_flag(state_flag, _index)
	if other != null:
		GameState.set_flag(other.state_flag, other._index)
		other.snapped.emit(other._index)
	snapped.emit(_index)


## Put the piece on snap point `index` without a drag: persists the flag and emits `snapped`.
func snap_to(point_index: int) -> void:
	if point_index < 0 or point_index >= snap_points.size():
		return
	_place(point_index)
	GameState.set_flag(state_flag, _index)
	snapped.emit(_index)


func cancel_drag() -> void:
	if not _dragging:
		return
	_dragging = false
	_lower()
	position = snap_points[_index]


## The held piece draws above its siblings. A z lift, not a reorder: tree order is the input
## priority between siblings (e.g. small gears over big ones), and cancel_drag() runs while the
## parent is propagating its process mode, when the tree refuses move_child().
func _raise() -> void:
	_rest_z = z_index
	z_index = _rest_z + 1


func _lower() -> void:
	z_index = _rest_z


func _turn_angle() -> float:
	return TAU * float(_turn) / float(maxi(turn_steps, 1))


func _hits(parent_pos: Vector2) -> bool:
	if grab_size != Vector2.ZERO:
		var d: Vector2 = (parent_pos - position).abs()
		return d.x <= grab_size.x * 0.5 and d.y <= grab_size.y * 0.5
	return parent_pos.distance_to(position) <= grab_radius


func _place(point_index: int) -> void:
	_index = point_index
	position = snap_points[point_index]


func _nearest_point(pos: Vector2) -> int:
	var best: int = -1
	var best_dist: float = snap_radius
	for i: int in snap_points.size():
		var d: float = pos.distance_to(snap_points[i])
		if d <= best_dist:
			best = i
			best_dist = d
	return best


func _occupant(point_index: int) -> Draggable:
	if group == &"":
		return null
	for sibling: Node in get_parent().get_children():
		var other := sibling as Draggable
		if other != null and other != self and other.group == group and other._index == point_index:
			return other
	return null


func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		var pos: Vector2 = (get_parent() as CanvasItem).make_input_local(button).position
		if button.pressed:
			if begin_drag(pos):
				get_viewport().set_input_as_handled()
		elif _dragging:
			release(pos)
			get_viewport().set_input_as_handled()
		return
	var motion := event as InputEventMouseMotion
	if motion != null and _dragging:
		if motion.button_mask & MOUSE_BUTTON_MASK_LEFT == 0:
			cancel_drag()  # the release happened elsewhere (lost); don't stay glued to the cursor
			return
		drag_to((get_parent() as CanvasItem).make_input_local(motion).position)
		get_viewport().set_input_as_handled()
