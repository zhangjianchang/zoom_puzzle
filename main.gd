extends Node2D
## M0 entry scene: mouse zoom controls over the ZoomNavigator, plus debug keys.

## F3 toggles the ending flag (debug): reveals a_secret and enables the study's outer.
const SECRET_FLAG := GameFlags.ENDING_REACHED
const WHEEL_STEP := 0.08
const WHEEL_IDLE_SEC := 0.15

@onready var _nav: ZoomNavigator = $ZoomNavigator
@onready var _hud: PerfHUD = $PerfHud
@onready var _tour: AutoTour = $AutoTour
@onready var _wheel_timer: Timer = $WheelTimer


func _ready() -> void:
	TextTable.install()
	_nav.loop_closed.connect(_on_loop_closed)
	_nav.transition_started.connect(_on_transition_started)
	_nav.transition_finished.connect(_on_transition_finished)
	_wheel_timer.timeout.connect(_nav.end_scrub)
	_nav.start(_nav.graph.start)
	if "--auto-tour" in OS.get_cmdline_user_args():
		_tour.finished.connect(func(path: String) -> void: get_tree().quit(0 if path != "" else 1))
		if not await _tour.start():
			push_error("--auto-tour: tour did not complete")
			get_tree().quit(1)


func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed:
		if button.button_index == MOUSE_BUTTON_LEFT:
			var portal_id := _nav.portal_at_screen(button.position)
			if portal_id != &"":
				_nav.zoom_in(portal_id)
		elif button.button_index == MOUSE_BUTTON_RIGHT:
			_nav.zoom_out()
		elif _nav.input_mode == ZoomNavigator.InputMode.SCRUB:
			if button.button_index == MOUSE_BUTTON_WHEEL_UP:
				_wheel(true, button.position)
			elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_wheel(false, button.position)
		return
	var motion := event as InputEventMouseMotion
	if motion != null:
		_update_cursor(motion.position)
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_F3:
		GameState.set_flag(SECRET_FLAG, not bool(GameState.get_flag(SECRET_FLAG)))
		_update_cursor(get_viewport().get_mouse_position())
	elif key.keycode == KEY_F2:
		_toggle_mode()
	elif key.keycode == KEY_F1:
		_hud.toggle()
	elif key.keycode == KEY_F4 and not _tour.is_running() and not _nav.is_transitioning():
		_tour.start()
	# Sawmill 5a sketch toggles (debug): belt symbol, dry-channel hint, wide layer spread.
	elif key.keycode == KEY_F5:
		GameState.set_flag(GameFlags.SKETCH_BELT, not bool(GameState.get_flag(GameFlags.SKETCH_BELT)))
	elif key.keycode == KEY_F6:
		GameState.set_flag(GameFlags.SKETCH_DRY_HINT, not bool(GameState.get_flag(GameFlags.SKETCH_DRY_HINT)))
	elif key.keycode == KEY_F7:
		GameState.set_flag(GameFlags.SKETCH_WIDE, not bool(GameState.get_flag(GameFlags.SKETCH_WIDE)))


## One wheel tick: starts a scrub if none is active (up = in under the cursor, down = out),
## otherwise nudges it. The idle timer commits or springs back once the wheel stops.
func _wheel(up: bool, screen_pos: Vector2) -> void:
	if not _nav.is_scrubbing():
		var started := false
		if up:
			var portal_id := _nav.portal_at_screen(screen_pos)
			started = portal_id != &"" and _nav.begin_scrub_in(portal_id)
		else:
			started = _nav.begin_scrub_out()
		if not started:
			return
	_nav.scrub_by(WHEEL_STEP if up else -WHEEL_STEP)
	_wheel_timer.start(WHEEL_IDLE_SEC)


func _toggle_mode() -> void:
	if _nav.is_scrubbing():
		_wheel_timer.stop()
		_nav.end_scrub()
	var scrub := _nav.input_mode == ZoomNavigator.InputMode.CLICK
	_nav.input_mode = ZoomNavigator.InputMode.SCRUB if scrub else ZoomNavigator.InputMode.CLICK


## M0 uses the cross cursor in place of a magnifier over available portals.
func _update_cursor(screen_pos: Vector2) -> void:
	var over_portal := _nav.portal_at_screen(screen_pos) != &""
	Input.set_default_cursor_shape(Input.CURSOR_CROSS if over_portal else Input.CURSOR_ARROW)


func _on_transition_started(_kind: StringName) -> void:
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)


func _on_transition_finished(_current: StringName) -> void:
	_update_cursor(get_viewport().get_mouse_position())


func _on_loop_closed() -> void:
	GameState.set_flag(GameFlags.ENDING_REACHED)
	PlatformService.unlock_achievement(&"ACH_M0_LOOP")
