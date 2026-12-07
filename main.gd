extends Node2D
## M0 entry scene: mouse zoom controls over the ZoomNavigator, plus debug keys.

const SECRET_FLAG := &"debug.secret_open"

@onready var _nav: ZoomNavigator = $ZoomNavigator


func _ready() -> void:
	_nav.loop_closed.connect(_on_loop_closed)
	_nav.transition_started.connect(_on_transition_started)
	_nav.transition_finished.connect(_on_transition_finished)
	_nav.start(_nav.graph.start)


func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed:
		if button.button_index == MOUSE_BUTTON_LEFT:
			var portal_id := _nav.portal_at_screen(button.position)
			if portal_id != &"":
				_nav.zoom_in(portal_id)
		elif button.button_index == MOUSE_BUTTON_RIGHT:
			_nav.zoom_out()
		return
	var motion := event as InputEventMouseMotion
	if motion != null:
		_update_cursor(motion.position)
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_F3:
		GameState.set_flag(SECRET_FLAG, not bool(GameState.get_flag(SECRET_FLAG)))
		_update_cursor(get_viewport().get_mouse_position())


## M0 uses the cross cursor in place of a magnifier over available portals.
func _update_cursor(screen_pos: Vector2) -> void:
	var over_portal := _nav.portal_at_screen(screen_pos) != &""
	Input.set_default_cursor_shape(Input.CURSOR_CROSS if over_portal else Input.CURSOR_ARROW)


func _on_transition_started(_kind: StringName) -> void:
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)


func _on_transition_finished(_current: StringName) -> void:
	_update_cursor(get_viewport().get_mouse_position())


func _on_loop_closed() -> void:
	# TODO(Task 13): PlatformService.unlock_achievement(&"ACH_M0_LOOP")
	pass
