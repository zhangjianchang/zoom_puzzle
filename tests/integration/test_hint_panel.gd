extends GutTest
## The hint button and panel on the main scene: what each level shows, that reading hints never
## touches puzzle state, that clicks on the button or panel never reach the frame underneath,
## the portal glow that leads the way, and the button's pulse when the player is stuck.

const MAIN := "res://main.tscn"
const TO_MILL: Array[StringName] = [&"a_to_b", &"town_to_mill"]
const TO_SLUICE: Array[StringName] = [&"a_to_b", &"town_to_mill", &"mill_to_sluice"]
const MAIN_LINE_SOLVED: Array[StringName] = [
	GameFlags.SAWMILL_SLUICE_SOLVED, GameFlags.SAWMILL_VIEW_SOLVED, GameFlags.SAWMILL_GEARS_SOLVED,
	GameFlags.SAWMILL_BENCH_SOLVED,
]
const ALL_SOLVED: Array[StringName] = [
	GameFlags.SAWMILL_SLUICE_SOLVED, GameFlags.SAWMILL_VIEW_SOLVED, GameFlags.SAWMILL_GEARS_SOLVED,
	GameFlags.SAWMILL_BENCH_SOLVED, GameFlags.SAWMILL_KNOT_SOLVED,
]
const NO_PORTALS: Array[StringName] = []
## Stone slots that balance the lever; a preset sluice solve without them makes SluiceLever warn.
const SLUICE_STONES: Dictionary[StringName, int] = {
	&"sawmill.sluice.stone1": 3, &"sawmill.sluice.stone2": 0, &"sawmill.sluice.stone3": 1,
}

## The game's screen. The headless window is 64×64, which keep_width stretches to a 1920×1920
## view: the bottom-right button would then sit below the frame instead of over the bench door.
const SCREEN := Vector2i(1920, 1080)
## GUT's own output panel, on CanvasLayer 128 over the right third of the screen: it would take
## a pushed click meant for the hint button.
const RUNNER_GUI := ^"GutRunner/GutLayer/GutScene"

var _locale: String = ""
var _window_size := Vector2i.ZERO
var _runner_gui: CanvasItem = null
var _runner_gui_visible := false
var _main: Node
var _nav: ZoomNavigator
var _svc: HintService
var _panel: HintPanel


func before_all() -> void:
	_locale = TranslationServer.get_locale()
	TextTable.install()
	_window_size = get_tree().root.size
	get_tree().root.size = SCREEN
	_runner_gui = get_tree().root.get_node_or_null(RUNNER_GUI) as CanvasItem
	if _runner_gui != null:
		_runner_gui_visible = _runner_gui.visible
		_runner_gui.visible = false


func after_all() -> void:
	TranslationServer.set_locale(_locale)
	get_tree().root.size = _window_size
	if _runner_gui != null:
		_runner_gui.visible = _runner_gui_visible


func before_each() -> void:
	GameState.reset()
	TranslationServer.set_locale("zh_CN")


func after_each() -> void:
	await wait_process_frames(1)  # let replaced frames and panel lines finish queue_free (no orphans)


## Sets `solved` first (a solve flag set later makes SolveCue flash), then starts the main scene at f_a.
func _start(solved: Array[StringName] = []) -> void:
	for flag: StringName in solved:
		GameState.set_flag(flag, true)
	if GameFlags.SAWMILL_SLUICE_SOLVED in solved:
		_balance_sluice_stones()
	_main = (load(MAIN) as PackedScene).instantiate()
	add_child_autofree(_main)
	await wait_process_frames(2)
	_nav = _main.get_node(^"ZoomNavigator") as ZoomNavigator
	_svc = _main.get_node(^"HintService") as HintService
	_panel = _main.get_node(^"HintPanel") as HintPanel
	assert_eq(_nav.current_id(), &"f_a")


func _balance_sluice_stones() -> void:
	for key: StringName in SLUICE_STONES:
		GameState.set_flag(key, SLUICE_STONES[key])


func _walk_to(portals: Array[StringName]) -> void:
	for portal: StringName in portals:
		assert_true(_nav.zoom_in(portal, true))


func _puzzle(id: StringName) -> PuzzleDef:
	for p: PuzzleDef in _svc.puzzles:
		if p.id == id:
			return p
	return null


func _cue() -> SolveCue:
	return _main.get_node(^"SolveCue") as SolveCue


## The panel box above the button.
func _box() -> PanelContainer:
	return _panel.get_node(^"Box") as PanelContainer


## The text lines in the panel box, top to bottom.
func _labels() -> Array[Label]:
	var out: Array[Label] = []
	for child: Node in _panel.get_node(^"Box/Column/Lines").get_children():
		out.append(child as Label)
	return out


func _door(portal_id: StringName) -> ZoomPortal:
	return _nav.current_frame().get_portal(portal_id)


## Ids of the current frame's portals that glow, in node order.
func _glowing() -> Array[StringName]:
	var out: Array[StringName] = []
	for p: ZoomPortal in _nav.current_frame().portals():
		if p.has_hint_glow():
			out.append(p.portal_id)
	return out


func _lines(keys: Array[String]) -> PackedStringArray:
	var out := PackedStringArray()
	for key: String in keys:
		out.append(tr(key))
	return out


func _push_key(pressed: bool, echo: bool = false) -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_H
	ev.pressed = pressed
	ev.echo = echo
	get_viewport().push_input(ev, true)


func _push_left(at: Vector2, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = at
	get_viewport().push_input(ev, true)  # local coords: skip the window stretch transform


func test_open_elsewhere_shows_where_only() -> void:
	await _start()
	_panel.open()
	assert_true(_panel.is_open())
	assert_eq(_panel.shown_lines(), _lines(["hint.sluice.where"]))
	assert_eq(_puzzle(&"sluice").revealed(), 0)
	assert_true(_panel.more_button().visible)


func test_open_in_puzzle_frame_gives_first_level() -> void:
	await _start()
	_walk_to(TO_SLUICE)
	_panel.open()
	assert_eq(_panel.shown_lines(), _lines(["hint.sluice.1"]))
	assert_eq(_puzzle(&"sluice").revealed(), 1)


func test_more_reveals_up_to_three() -> void:
	await _start()
	_walk_to(TO_SLUICE)
	_panel.open()
	var keys: Array[String] = ["hint.sluice.1", "hint.sluice.2", "hint.sluice.3"]
	for i: int in 4:
		_panel.more()
		var n := mini(i + 2, 3)
		assert_eq(_panel.shown_lines(), _lines(keys.slice(0, n)), "after more() #%d" % (i + 1))
	assert_false(_panel.more_button().visible)
	assert_eq(_puzzle(&"sluice").revealed(), 3)


func test_levels_survive_close_and_leaving() -> void:
	await _start()
	_walk_to(TO_SLUICE)
	_panel.open()
	_panel.more()
	assert_eq(_puzzle(&"sluice").revealed(), 2)
	_panel.close()
	assert_false(_panel.is_open())
	assert_true(_nav.zoom_out(true))
	assert_eq(_nav.current_id(), &"f_mill")
	_walk_to([&"mill_to_sluice"])
	_panel.open()
	assert_eq(_panel.shown_lines(), _lines(["hint.sluice.1", "hint.sluice.2"]))
	assert_eq(_puzzle(&"sluice").revealed(), 2)


func test_revealing_never_solves_or_flashes() -> void:
	await _start()
	_walk_to(TO_SLUICE)
	var written: Array[StringName] = []
	var record := func(key: StringName, _value: Variant) -> void: written.append(key)
	GameState.flag_changed.connect(record)
	_panel.open()
	_panel.more()
	_panel.more()
	GameState.flag_changed.disconnect(record)
	var sluice := _puzzle(&"sluice")
	assert_eq(sluice.revealed(), 3)
	assert_eq(written, [sluice.level_flag(), sluice.level_flag(), sluice.level_flag()] as Array[StringName])
	assert_false(GameState.get_flag(GameFlags.SAWMILL_SLUICE_SOLVED))
	var cue := _main.get_node(^"SolveCue") as SolveCue
	assert_false(cue.is_flashing())
	assert_false(cue.is_cueing_out())


func test_solving_while_open_switches_puzzle() -> void:
	await _start()
	_walk_to(TO_SLUICE)
	_panel.open()
	_panel.more()
	_panel.more()
	assert_eq(_puzzle(&"sluice").revealed(), 3)
	GameState.set_flag(GameFlags.SAWMILL_SLUICE_SOLVED, true)
	var shown := _panel.shown_lines()
	assert_eq(shown, _lines(["hint.view.where"]))
	var sluice := _puzzle(&"sluice")
	for key: String in [sluice.where_key] + Array(sluice.hint_keys):
		assert_false(shown.has(tr(key)), "%s still shown" % key)


func test_walking_in_while_open_gives_first_level() -> void:
	await _start()
	_walk_to(TO_MILL)
	_panel.open()
	assert_eq(_panel.shown_lines(), _lines(["hint.sluice.where"]))
	_walk_to([&"mill_to_sluice"])
	assert_eq(_panel.shown_lines(), _lines(["hint.sluice.1"]))
	assert_eq(_puzzle(&"sluice").revealed(), 1)


func test_all_done_shows_none() -> void:
	await _start(ALL_SOLVED)
	_panel.open()
	assert_eq(_panel.shown_lines(), _lines(["ui.hint.none"]))
	assert_false(_panel.more_button().visible)


func test_h_key_toggles() -> void:
	await _start()
	_push_key(true)
	assert_true(_panel.is_open())
	assert_true(get_viewport().is_input_handled(), "H is consumed")
	_push_key(false)
	assert_false(get_viewport().is_input_handled(), "a release is left alone")
	_push_key(true, true)
	assert_true(_panel.is_open(), "release and key repeat do not toggle")
	_push_key(true)
	assert_false(_panel.is_open())


func test_layout() -> void:
	await _start()
	var button := _panel.hint_button()
	assert_eq(_panel.layer, 6)
	assert_eq(button.text, tr("ui.hint.button"))
	assert_eq(_panel.more_button().text, tr("ui.hint.more"))
	var view := _panel.get_viewport().get_visible_rect().size
	var b := button.get_global_rect()
	assert_eq(b.size, Vector2(160, 64))
	assert_eq(b.end, view - Vector2(24, 24))
	var box := _box()
	assert_false(box.visible, "closed: no panel")
	_panel.open()
	await wait_process_frames(2)
	assert_true(box.visible)
	assert_true(button.visible)
	var r := box.get_global_rect()
	assert_eq(r.size.x, 760.0)
	assert_eq(r.end, Vector2(b.end.x, b.position.y - 16))
	assert_eq(button.mouse_filter, Control.MOUSE_FILTER_STOP)
	assert_eq(box.mouse_filter, Control.MOUSE_FILTER_STOP)
	assert_eq(_panel.more_button().mouse_filter, Control.MOUSE_FILTER_STOP)
	# Space/Enter on a focused button would re-fire it after a click.
	assert_eq(button.focus_mode, Control.FOCUS_NONE)
	assert_eq(_panel.more_button().focus_mode, Control.FOCUS_NONE)
	var labels := _labels()
	assert_eq(labels.size(), 1)
	for label: Label in labels:
		assert_eq(label.mouse_filter, Control.MOUSE_FILTER_IGNORE)
		assert_ne(label.autowrap_mode, TextServer.AUTOWRAP_OFF)
	var font := TextTable.font_for("zh_CN")
	if font != null:  # else the theme font, and Godot's own fallback, as before
		for c: Control in [button, labels[0], _panel.more_button()] as Array[Control]:
			assert_same(c.get_theme_font(&"font"), font, "%s uses the CJK system font" % c.name)
	_panel.close()
	assert_false(box.visible)
	assert_true(button.visible)


func test_button_click_does_not_reach_the_portal() -> void:
	await _start([GameFlags.SAWMILL_VIEW_SOLVED, GameFlags.SAWMILL_GEARS_SOLVED])
	_walk_to(TO_MILL)
	assert_eq(_nav.current_id(), &"f_mill")
	var c := _panel.hint_button().get_global_rect().get_center()
	assert_eq(_nav.portal_at_screen(c), &"mill_to_bench", "the button sits over the bench door at %s" % c)
	_push_left(c, true)
	_push_left(c, false)
	assert_true(_panel.is_open())
	assert_eq(_nav.current_id(), &"f_mill")
	assert_false(_nav.is_transitioning())


func test_panel_click_does_not_reach_the_portal() -> void:
	await _start([GameFlags.SAWMILL_VIEW_SOLVED, GameFlags.SAWMILL_GEARS_SOLVED])
	_walk_to(TO_MILL)
	_panel.open()
	await wait_process_frames(2)
	var c := _box().get_global_rect().get_center()
	assert_eq(_nav.portal_at_screen(c), &"mill_to_bench", "the panel sits over the bench door at %s" % c)
	_push_left(c, true)
	_push_left(c, false)
	assert_true(_panel.is_open())
	assert_eq(_nav.current_id(), &"f_mill")
	assert_false(_nav.is_transitioning())
	assert_eq(_puzzle(&"sluice").revealed(), 0, "a click on the panel reveals nothing")


func _push_wheel(at: Vector2, up: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN
	ev.pressed = true
	ev.position = at
	get_viewport().push_input(ev, true)


## In scrub mode the wheel scrubs into the portal under the cursor; over the button or the open
## panel box (its centre, a label whose own filter ignores the mouse) and over "more" it must not.
func test_wheel_over_hint_ui_does_not_scrub() -> void:
	await _start([GameFlags.SAWMILL_VIEW_SOLVED, GameFlags.SAWMILL_GEARS_SOLVED])
	_walk_to(TO_MILL)
	_nav.input_mode = ZoomNavigator.InputMode.SCRUB
	var button_at := _panel.hint_button().get_global_rect().get_center()
	assert_eq(_nav.portal_at_screen(button_at), &"mill_to_bench", "the button sits over the bench door")
	for up: bool in [true, false]:
		_push_wheel(button_at, up)
		assert_false(_nav.is_scrubbing(), "wheel over the button, up=%s" % up)
		assert_eq(_nav.current_id(), &"f_mill")
	_panel.open()
	await wait_process_frames(2)
	var box_at := _box().get_global_rect().get_center()
	assert_eq(_nav.portal_at_screen(box_at), &"mill_to_bench", "the panel box sits over the bench door")
	for up: bool in [true, false]:
		_push_wheel(box_at, up)
		assert_false(_nav.is_scrubbing(), "wheel over the box, up=%s" % up)
		assert_eq(_nav.current_id(), &"f_mill")
	var more_at := _panel.more_button().get_global_rect().get_center()
	for up: bool in [true, false]:
		_push_wheel(more_at, up)
		assert_false(_nav.is_scrubbing(), "wheel over more, up=%s" % up)
		assert_eq(_nav.current_id(), &"f_mill")


func test_guidance_lights_each_step_to_the_sluice() -> void:
	await _start()
	_panel.open()
	assert_eq(_glowing(), [&"a_to_b"] as Array[StringName])
	assert_eq(_panel.guiding(), &"sluice")
	var study_door := _door(&"a_to_b")
	_walk_to([&"a_to_b"])
	assert_eq(_nav.current_id(), &"f_town")
	assert_eq(_glowing(), [&"town_to_mill"] as Array[StringName])
	assert_false(is_instance_valid(study_door) and study_door.has_hint_glow(), "the study door went dark")
	var town_door := _door(&"town_to_mill")
	_walk_to([&"town_to_mill"])
	assert_eq(_glowing(), [&"mill_to_sluice"] as Array[StringName])
	assert_false(is_instance_valid(town_door) and town_door.has_hint_glow(), "the town door went dark")
	var mill_door := _door(&"mill_to_sluice")
	_walk_to([&"mill_to_sluice"])
	assert_eq(_panel.guiding(), &"")
	assert_eq(_glowing(), NO_PORTALS)
	assert_false(is_instance_valid(mill_door) and mill_door.has_hint_glow(), "the sluice door went dark")


func test_guidance_out_uses_the_edge_cue() -> void:
	await _start([GameFlags.SAWMILL_SLUICE_SOLVED])
	_walk_to(TO_SLUICE)
	var cue := _cue()
	assert_false(cue.is_cueing_out())
	_panel.open()
	assert_eq(_panel.guiding(), &"view")
	assert_true(cue.is_cueing_out())
	assert_false(cue.is_flashing(), "pointing the way is not a solve")
	assert_true(_nav.zoom_out(true))
	assert_eq(_nav.current_id(), &"f_mill")
	assert_eq(_panel.guiding(), &"")
	assert_false(cue.is_cueing_out())
	assert_eq(_glowing(), NO_PORTALS)


func test_leaving_another_way_clears_the_glow() -> void:
	await _start()
	GameState.set_flag(GameFlags.TOWN_PASTURE_OPEN, true)
	_walk_to([&"a_to_b"])
	_panel.open()
	assert_eq(_glowing(), [&"town_to_mill"] as Array[StringName])
	var door := _door(&"town_to_mill")
	assert_true(_nav.zoom_in(&"town_to_pasture"))  # animated, so there is a moment between start and finish
	assert_true(_nav.is_transitioning())
	assert_false(door.has_hint_glow(), "dark as soon as the zoom starts")
	await wait_for_signal(_nav.transition_finished, 3.0)
	assert_eq(_nav.current_id(), &"f_b")
	assert_false(is_instance_valid(door) and door.has_hint_glow(), "the town door went dark")
	assert_eq(_panel.guiding(), &"sluice")
	assert_eq(_glowing(), NO_PORTALS)
	assert_true(_cue().is_cueing_out(), "from f_b the way to the sluice is out")


func test_guidance_stops_when_another_puzzle_takes_over() -> void:
	await _start()
	_walk_to([&"a_to_b"])
	_panel.open()
	assert_eq(_panel.guiding(), &"sluice")
	_panel.close()  # an open panel would switch to the new puzzle instead
	_balance_sluice_stones()
	GameState.set_flag(GameFlags.SAWMILL_SLUICE_SOLVED, true)  # e.g. a debug key; view is next
	_walk_to([&"town_to_mill"])
	assert_eq(_panel.guiding(), &"")
	assert_eq(_glowing(), NO_PORTALS)


func test_solving_while_open_guides_to_the_next_puzzle() -> void:
	await _start()
	_walk_to(TO_MILL)
	_panel.open()
	var door := _door(&"mill_to_sluice")
	assert_true(door.has_hint_glow())
	_walk_to([&"mill_to_sluice"])
	assert_eq(_panel.guiding(), &"", "arrived at the sluice")
	_balance_sluice_stones()
	GameState.set_flag(GameFlags.SAWMILL_SLUICE_SOLVED, true)
	assert_eq(_panel.shown_lines(), _lines(["hint.view.where"]))
	assert_eq(_panel.guiding(), &"view")
	assert_true(_cue().is_cueing_out(), "from f_sluice the way to f_mill is out")
	assert_false(is_instance_valid(door) and door.has_hint_glow(), "the sluice door stays dark")
	assert_eq(_glowing(), NO_PORTALS)
	assert_true(_nav.zoom_out(true))
	assert_eq(_panel.guiding(), &"", "arrived at the river bank")


func test_guidance_follows_the_real_outer() -> void:
	await _start(MAIN_LINE_SOLVED)
	_walk_to([&"a_to_b", &"town_to_mill", &"mill_to_bench", &"bench_to_logend", &"logend_to_mill"])
	assert_eq(_nav.current_id(), &"f_mill")
	assert_eq(_nav.outer_id(), &"f_town", "the small loop truncates the stack")
	_panel.open()
	assert_eq(_svc.current().id, &"knot")
	assert_eq(_panel.guiding(), &"knot")
	assert_eq(_glowing(), [&"mill_to_bench"] as Array[StringName])
	assert_false(_cue().is_cueing_out())
	assert_true(_nav.zoom_out(true))
	assert_eq(_nav.current_id(), &"f_town")
	assert_eq(_glowing(), [&"town_to_mill"] as Array[StringName])


func test_stuck_pulse() -> void:
	await _start()
	_walk_to(TO_SLUICE)
	# Only the calls below advance the clock; opening zeroes what the frames _start waited for counted.
	_panel.set_process(false)
	_panel.open()
	_panel.close()
	_panel._process(299.0)
	assert_false(_panel.is_pulsing(), "299 s")
	_panel._process(2.0)
	assert_true(_panel.is_pulsing(), "301 s")
	_panel._process(0.4)
	assert_ne(_panel.hint_button().modulate, Color.WHITE, "a quarter period into the pulse")
	_panel.open()
	assert_false(_panel.is_pulsing(), "opening the panel stops it")
	assert_eq(_panel.hint_button().modulate, Color.WHITE)
	_panel._process(400.0)
	assert_false(_panel.is_pulsing(), "an open panel holds the clock at zero")
	_panel.close()
	_panel._process(299.0)
	assert_false(_panel.is_pulsing(), "the clock restarted when the panel opened")
	_panel.pulse_when_stuck = false
	_panel._process(400.0)
	assert_false(_panel.is_pulsing(), "switched off")
	_panel.pulse_when_stuck = true
	GameState.set_flag(GameFlags.SAWMILL_SLUICE_SOLVED, true)
	_panel._process(0.0)
	assert_false(_panel.is_pulsing(), "a new puzzle restarts the clock")
	_panel._process(299.0)
	assert_false(_panel.is_pulsing())
	_panel._process(2.0)
	assert_true(_panel.is_pulsing())


func test_no_pulse_when_all_done() -> void:
	await _start(ALL_SOLVED)
	_panel._process(1000.0)
	_panel._process(1000.0)
	assert_false(_panel.is_pulsing())


func test_closing_keeps_guidance() -> void:
	await _start()
	_walk_to([&"a_to_b"])
	_panel.open()
	assert_true(_door(&"town_to_mill").has_hint_glow())
	_panel.close()
	_walk_to([&"town_to_mill"])
	assert_eq(_panel.guiding(), &"sluice")
	assert_true(_door(&"mill_to_sluice").has_hint_glow())
	assert_eq(_glowing(), [&"mill_to_sluice"] as Array[StringName])


func test_no_pulse_for_optional_puzzle() -> void:
	await _start(MAIN_LINE_SOLVED)
	assert_eq(_svc.current().id, &"knot")
	assert_true(_svc.current().optional)
	_panel.set_process(false)
	_panel._process(1000.0)
	_panel._process(1000.0)
	assert_false(_panel.is_pulsing(), "the optional knot never nags")
	_panel.open()
	assert_eq(_panel.shown_lines().size(), 1, "opening still works")


func test_no_pulse_while_unfocused() -> void:
	await _start()
	_walk_to(TO_SLUICE)
	_panel.set_process(false)
	_panel.open()
	_panel.close()
	_panel.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_panel._process(400.0)
	assert_false(_panel.is_pulsing(), "the clock stands still while unfocused")
	_panel.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	_panel._process(301.0)
	assert_true(_panel.is_pulsing(), "back in focus it runs again")
