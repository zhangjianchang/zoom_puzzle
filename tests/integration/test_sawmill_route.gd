extends GutTest

const GRAPH_PATH := "res://data/world_graph.tres"

var _nav: ZoomNavigator


func before_each() -> void:
	GameState.reset()
	_nav = ZoomNavigator.new()
	_nav.graph = load(GRAPH_PATH) as WorldGraph
	add_child_autofree(_nav)


func after_each() -> void:
	await wait_process_frames(1)  # let replaced frames/fills finish queue_free (no orphans)


func test_study_to_sluice_and_back() -> void:
	_nav.start(&"f_a")
	assert_true(_nav.zoom_in(&"a_to_b", true))
	assert_eq(_nav.current_id(), &"f_town")
	assert_true(_nav.zoom_in(&"town_to_mill", true))
	assert_eq(_nav.current_id(), &"f_mill")
	assert_true(_nav.zoom_in(&"mill_to_sluice", true))
	assert_eq(_nav.current_id(), &"f_sluice")
	for expected: StringName in [&"f_mill", &"f_town", &"f_a"]:
		assert_true(_nav.zoom_out(true))
		assert_eq(_nav.current_id(), expected)


func test_ending_loop_still_closes_through_town() -> void:
	watch_signals(_nav)
	_nav.start(&"f_a")
	for portal: StringName in [&"a_to_b", &"town_to_b", &"b_to_c", &"c_to_a"]:
		assert_true(_nav.zoom_in(portal, true))
	assert_signal_emitted(_nav, "loop_closed")
	assert_eq(_nav.current_id(), &"f_a")
