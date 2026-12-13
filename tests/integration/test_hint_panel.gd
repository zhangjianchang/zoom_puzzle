extends GutTest
## The hint button and panel on the main scene: what each level shows, that reading hints never
## touches puzzle state, and that clicks on the button or panel never reach the frame underneath.

const MAIN := "res://main.tscn"
const TO_MILL: Array[StringName] = [&"a_to_b", &"town_to_mill"]
const TO_SLUICE: Array[StringName] = [&"a_to_b", &"town_to_mill", &"mill_to_sluice"]
const ALL_SOLVED: Array[StringName] = [
	GameFlags.SAWMILL_SLUICE_SOLVED, GameFlags.SAWMILL_VIEW_SOLVED, GameFlags.SAWMILL_GEARS_SOLVED,
	GameFlags.SAWMILL_BENCH_SOLVED, GameFlags.SAWMILL_KNOT_SOLVED,
]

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
	_main = (load(MAIN) as PackedScene).instantiate()
	add_child_autofree(_main)
	await wait_process_frames(2)
	_nav = _main.get_node(^"ZoomNavigator") as ZoomNavigator
	_svc = _main.get_node(^"HintService") as HintService
	_panel = _main.get_node(^"HintPanel") as HintPanel
	assert_eq(_nav.current_id(), &"f_a")


func _walk_to(portals: Array[StringName]) -> void:
	for portal: StringName in portals:
		assert_true(_nav.zoom_in(portal, true))


func _puzzle(id: StringName) -> PuzzleDef:
	for p: PuzzleDef in _svc.puzzles:
		if p.id == id:
			return p
	return null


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
	_push_key(false)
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
	var box := _panel.find_children("*", "PanelContainer", true, false)[0] as PanelContainer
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
	var labels := _panel.find_children("*", "Label", true, false)
	assert_eq(labels.size(), 1)
	for label: Node in labels:
		assert_eq((label as Label).mouse_filter, Control.MOUSE_FILTER_IGNORE)
		assert_ne((label as Label).autowrap_mode, TextServer.AUTOWRAP_OFF)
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
	var box := _panel.find_children("*", "PanelContainer", true, false)[0] as PanelContainer
	var c := box.get_global_rect().get_center()
	assert_eq(_nav.portal_at_screen(c), &"mill_to_bench", "the panel sits over the bench door at %s" % c)
	_push_left(c, true)
	_push_left(c, false)
	assert_true(_panel.is_open())
	assert_eq(_nav.current_id(), &"f_mill")
	assert_false(_nav.is_transitioning())
