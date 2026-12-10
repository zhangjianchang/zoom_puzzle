extends GutTest

const GRAPH_PATH := "res://tests/fixtures/ring_graph.tres"
const EPS := 1e-4

var _nav: ZoomNavigator


func before_each() -> void:
	GameState.reset()
	_nav = _make_nav(load(GRAPH_PATH) as WorldGraph)


func after_each() -> void:
	await wait_process_frames(1)  # let replaced frames/fills finish queue_free (no orphans)


func _make_nav(graph: WorldGraph) -> ZoomNavigator:
	var nav := ZoomNavigator.new()
	nav.graph = graph
	add_child_autofree(nav)
	return nav


func _transform_error(t: Transform2D) -> float:
	var d: Vector2 = (t.x - Vector2.RIGHT).abs() + (t.y - Vector2.DOWN).abs() + t.origin.abs()
	return maxf(d.x, d.y)


func test_start_without_ending_has_no_outer() -> void:
	_nav.start(&"f_a")
	assert_eq(_nav.outer_id(), &"")
	assert_eq(_nav.live_frame_count(), 2)  # f_a + live inner f_b
	assert_false(_nav.zoom_out(true))


func test_start_after_ending_has_outer() -> void:
	GameState.set_flag(GameFlags.ENDING_REACHED)
	_nav.start(&"f_a")
	assert_eq(_nav.outer_id(), &"f_c")
	assert_true(_nav.zoom_out(true))
	assert_eq(_nav.current_id(), &"f_c")


func test_zoom_back_to_f_a_without_ending_keeps_no_outer() -> void:
	_nav.start(&"f_a")
	assert_true(_nav.zoom_in(&"a_to_b", true))
	assert_true(_nav.zoom_out(true))
	assert_eq(_nav.current_id(), &"f_a")
	assert_eq(_nav.outer_id(), &"")


func test_loop_entry_keeps_outer_once_ending_set() -> void:
	_nav.start(&"f_a")
	_nav.loop_closed.connect(func() -> void: GameState.set_flag(GameFlags.ENDING_REACHED))
	assert_true(_nav.zoom_in(&"a_to_b", true))
	assert_true(_nav.zoom_in(&"b_to_c", true))
	assert_true(_nav.zoom_in(&"c_to_a", true))
	assert_eq(_nav.nav_depth(), 0)
	assert_true(_nav.zoom_out(true))
	assert_eq(_nav.current_id(), &"f_c")


func test_outer_follows_flag_at_empty_stack() -> void:
	_nav.start(&"f_a")
	GameState.set_flag(GameFlags.ENDING_REACHED)
	(_nav.get(&"_win") as LiveWindow).flush_all()  # instantiates the new outer
	assert_eq(_nav.outer_id(), &"f_c")
	assert_eq(_nav.live_frame_count(), 3)
	GameState.set_flag(GameFlags.ENDING_REACHED, false)
	assert_eq(_nav.outer_id(), &"")
	assert_eq(_nav.live_frame_count(), 2)
	assert_eq(_nav.current_frame().get_parent().name, &"World")
	assert_lt(_transform_error(_nav.current_frame().global_transform), EPS)
	await wait_process_frames(1)
	assert_no_new_orphans()
