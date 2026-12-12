class_name Rotatable
extends Node2D

## A ratchet dial: each click on its ring turns it one step clockwise. The step lives in a
## GameState flag. Presses inside `dead_radius` are left alone so something at the centre can take them.

## Emitted after the dial settles on `step`.
signal turned(step: int)

## Number of positions; each step is TAU / steps.
@export var steps: int = 16
## Int flag holding the current step.
@export var state_flag: StringName
## Step used when the flag does not exist or is out of range.
@export var initial_step: int = 0
## Pressing farther than `dead_radius` and no farther than `grab_radius` from the dial turns it.
@export var grab_radius: float = 180.0
@export var dead_radius: float = 0.0

var locked: bool = false

var _step: int = 0


func _ready() -> void:
	var stored: int = int(GameState.get_flag(state_flag, initial_step))
	_step = stored if stored >= 0 and stored < steps else initial_step
	rotation = _angle()


func step_index() -> int:
	return _step


## Advance one step (wrapping), persist it and emit `turned`.
func turn() -> void:
	if locked or steps <= 1:
		return
	_apply((_step + 1) % steps)


## Jump straight to `step`; works while locked. Out-of-range steps are ignored.
func set_step(step: int) -> void:
	if step < 0 or step >= steps:
		return
	_apply(step)


## True when `parent_pos` (in the parent's space) lies on the ring that grabs the dial.
func hits(parent_pos: Vector2) -> bool:
	var d: float = position.distance_to(parent_pos)
	return d > dead_radius and d <= grab_radius


func _apply(step: int) -> void:
	_step = step
	rotation = _angle()
	if state_flag != &"":
		GameState.set_flag(state_flag, _step)
	turned.emit(_step)


func _angle() -> float:
	return TAU * float(_step) / float(maxi(steps, 1))


func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT or not button.pressed or locked:
		return
	var pos: Vector2 = (get_parent() as CanvasItem).make_input_local(button).position
	if hits(pos):
		turn()
		get_viewport().set_input_as_handled()
