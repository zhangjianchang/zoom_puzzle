extends GutTest

var _nav: ZoomNavigator
var _tour: AutoTour


func before_each() -> void:
	GameState.reset()
	_nav = ZoomNavigator.new()
	_nav.graph = load("res://data/world_graph.tres") as WorldGraph
	_nav.transition_duration = 0.02
	add_child_autofree(_nav)
	_nav.start(_nav.graph.start)
	_tour = AutoTour.new()
	_tour.nav = _nav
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


func test_refuses_to_start_away_from_start_frame() -> void:
	_nav.zoom_in(&"a_to_b", true)
	var ok: bool = await _tour.start()
	assert_false(ok)
	assert_push_warning_count(1)
	assert_eq(_tour.rows.size(), 0)
	assert_false(_tour.is_running())
