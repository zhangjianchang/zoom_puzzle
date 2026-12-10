extends GutTest

const GRAPH_PATH := "res://tests/fixtures/ring_graph.tres"

var _nav: ZoomNavigator


func before_each() -> void:
	GameState.reset()
	_nav = ZoomNavigator.new()
	_nav.graph = load(GRAPH_PATH) as WorldGraph
	add_child_autofree(_nav)


func after_each() -> void:
	await wait_process_frames(1)


func _cam() -> Camera2D:
	return _nav.get_node(^"Camera2D") as Camera2D


func test_zoom_out_at_root_bounces() -> void:
	_nav.start(&"f_a")
	watch_signals(_nav)
	assert_false(_nav.zoom_out())
	assert_signal_emitted(_nav, "zoom_out_blocked")
	assert_signal_not_emitted(_nav, "transition_started")
	assert_true(_nav.is_bouncing())
	assert_false(_nav.is_transitioning())
	await wait_seconds(ZoomConst.BOUNCE_SEC * 0.5)
	assert_gt(_cam().zoom.x, 1.0)
	await wait_seconds(ZoomConst.BOUNCE_SEC)
	assert_false(_nav.is_bouncing())
	assert_eq(_cam().zoom, Vector2.ONE)
	assert_eq(_cam().position, ZoomConst.FRAME_SIZE * 0.5)


func test_scrub_out_at_root_bounces() -> void:
	_nav.start(&"f_a")
	watch_signals(_nav)
	assert_false(_nav.begin_scrub_out())
	assert_signal_emitted(_nav, "zoom_out_blocked")


func test_repeated_bounce_settles_at_identity() -> void:
	_nav.start(&"f_a")
	for i: int in range(5):
		_nav.zoom_out()
		await wait_process_frames(2)
	await wait_seconds(ZoomConst.BOUNCE_SEC * 2.0)
	assert_false(_nav.is_bouncing())
	assert_eq(_cam().zoom, Vector2.ONE)


func test_zoom_in_during_bounce() -> void:
	_nav.start(&"f_a")
	_nav.zoom_out()
	assert_true(_nav.zoom_in(&"a_to_b"))
	assert_false(_nav.is_bouncing())
	await wait_for_signal(_nav.transition_finished, 3.0)
	assert_eq(_nav.current_id(), &"f_b")
	assert_eq(_cam().zoom, Vector2.ONE)


func test_no_bounce_while_transitioning() -> void:
	_nav.start(&"f_a")
	assert_true(_nav.zoom_in(&"a_to_b"))
	watch_signals(_nav)
	assert_false(_nav.zoom_out())
	assert_signal_not_emitted(_nav, "zoom_out_blocked")
