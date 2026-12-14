extends GutTest

var _nav: ZoomNavigator
var _tour: AutoTour


func before_each() -> void:
	GameState.reset()
	_nav = ZoomNavigator.new()
	_nav.graph = load("res://tests/fixtures/ring_graph.tres") as WorldGraph
	_nav.transition_duration = 0.02
	add_child_autofree(_nav)
	_nav.start(_nav.graph.start)
	# The tour resets GameState; as in main.gd, closing the loop is what grants the outer.
	_nav.loop_closed.connect(func() -> void: GameState.set_flag(GameFlags.ENDING_REACHED))
	_tour = AutoTour.new()
	_tour.nav = _nav
	_tour.loop_portals = [&"a_to_b", &"b_to_c", &"c_to_a"] as Array[StringName]
	_tour.cycles = 1
	_tour.write_csv = false
	add_child_autofree(_tour)


func after_each() -> void:
	await wait_process_frames(1)


func test_one_cycle_records_six_transitions_and_returns_to_start() -> void:
	var ok: bool = await _tour.start()
	assert_true(ok)
	assert_eq(_tour.rows.size(), 6)
	assert_eq(_nav.current_id(), &"f_a")
	assert_eq(_tour.rows[2]["to"], &"f_a")
	assert_eq(_tour.rows[0]["kind"], &"in")
	assert_eq(_tour.rows[5]["kind"], &"out")


func test_start_sets_open_flags() -> void:
	_tour.open_flags = [&"test.open"] as Array[StringName]
	var ok: bool = await _tour.start()
	assert_true(ok)
	assert_true(GameState.get_flag(&"test.open"), "set after the tour's own reset")


func test_refuses_to_start_away_from_start_frame() -> void:
	_nav.zoom_in(&"a_to_b", true)
	var ok: bool = await _tour.start()
	assert_false(ok)
	assert_push_warning_count(1)
	assert_eq(_tour.rows.size(), 0)
	assert_false(_tour.is_running())


func test_refused_step_aborts_with_empty_finished_and_no_hang() -> void:
	_tour.loop_portals = [&"a_to_b", &"no_such_portal"] as Array[StringName]
	watch_signals(_tour)
	var ok: bool = await _tour.start()
	assert_false(ok)
	assert_signal_emitted_with_parameters(_tour, "finished", [""])
	assert_eq(_tour.rows.size(), 1)
	assert_false(_tour.is_running())
	assert_push_error_count(1)


func test_refused_start_does_not_reset_game_state() -> void:
	_nav.zoom_in(&"a_to_b", true)
	GameState.set_flag(GameFlags.ENDING_REACHED, true)
	await _tour.start()
	assert_true(bool(GameState.get_flag(GameFlags.ENDING_REACHED)))
	assert_push_warning_count(1)
