extends GutTest

const GRAPH_PATH := "res://tests/fixtures/ring_graph.tres"
const EPS := 1e-4

var _nav: ZoomNavigator


func before_each() -> void:
	GameState.reset()
	GameState.set_flag(GameFlags.ENDING_REACHED)
	_nav = ZoomNavigator.new()
	_nav.graph = load(GRAPH_PATH) as WorldGraph
	_nav.transition_duration = 0.2
	add_child_autofree(_nav)
	_nav.start(&"f_a")


func after_each() -> void:
	await wait_process_frames(1)


func _transform_error(t: Transform2D) -> float:
	var d: Vector2 = (t.x - Vector2.RIGHT).abs() + (t.y - Vector2.DOWN).abs() + t.origin.abs()
	return maxf(d.x, d.y)


func _scrub_t() -> float:
	return (_nav.get(&"_scrub") as ScrubState).t


func _camera_zoom() -> float:
	return (_nav.get(&"_camera") as Camera2D).zoom.x


func test_scrub_commit() -> void:
	assert_true(_nav.begin_scrub_in(&"a_to_b"))
	assert_true(_nav.is_scrubbing())
	_nav.scrub_by(0.6)
	_nav.end_scrub()
	await wait_for_signal(_nav.transition_finished, 3.0)
	assert_eq(_nav.current_id(), &"f_b")
	assert_false(_nav.is_scrubbing())


func test_scrub_spring_back() -> void:
	assert_true(_nav.begin_scrub_in(&"a_to_b"))
	_nav.scrub_by(0.3)
	_nav.end_scrub()
	await wait_for_signal(_nav.transition_finished, 3.0)
	assert_eq(_nav.current_id(), &"f_a")
	assert_lt(_transform_error(_nav.current_frame().global_transform), EPS)
	assert_false(_nav.is_transitioning())


func test_scrub_clamps_and_reverses() -> void:
	assert_true(_nav.begin_scrub_in(&"a_to_b"))
	for d: float in [0.9, 0.9, -2.5]:
		_nav.scrub_by(d)
		if d == 0.9:
			assert_true(_scrub_t() > 0.0)
		var z := _camera_zoom()
		assert_true(z >= 1.0 - EPS and z <= 3.0 + EPS, "zoom %f in [1,3]" % z)
	assert_almost_eq(_scrub_t(), 0.0, EPS)


func test_scrub_out_commit() -> void:
	assert_true(_nav.zoom_in(&"a_to_b", true))
	assert_true(_nav.begin_scrub_out())
	_nav.scrub_by(-0.7)
	_nav.end_scrub()
	await wait_for_signal(_nav.transition_finished, 3.0)
	assert_eq(_nav.current_id(), &"f_a")


func test_scrub_out_spring_back() -> void:
	assert_true(_nav.zoom_in(&"a_to_b", true))
	assert_true(_nav.begin_scrub_out())
	_nav.scrub_by(-0.3)
	_nav.end_scrub()
	await wait_for_signal(_nav.transition_finished, 3.0)
	assert_eq(_nav.current_id(), &"f_b")
	assert_eq(_nav.outer_id(), &"f_a")
	assert_lt(_transform_error(_nav.current_frame().global_transform), EPS)
	assert_true(_nav.zoom_out(true))
	assert_eq(_nav.current_id(), &"f_a")


func test_click_rejected_while_scrubbing() -> void:
	assert_true(_nav.begin_scrub_in(&"a_to_b"))
	assert_false(_nav.zoom_in(&"a_to_b"))
	assert_false(_nav.zoom_out())
	assert_false(_nav.begin_scrub_in(&"a_to_b"))
	assert_false(_nav.begin_scrub_out())


func test_begin_rejections_and_noop() -> void:
	assert_false(_nav.begin_scrub_in(&"nope"))
	_nav.scrub_by(0.5)  # no-op while idle
	assert_false(_nav.is_scrubbing())


func test_scrub_out_spring_back_from_empty_stack() -> void:
	assert_eq(_nav.nav_depth(), 0)
	assert_true(_nav.begin_scrub_out())
	_nav.scrub_by(-0.3)
	_nav.end_scrub()
	await wait_for_signal(_nav.transition_finished, 3.0)
	assert_eq(_nav.current_id(), &"f_a")
	assert_eq(_nav.nav_depth(), 0, "spring-back must not push a stack entry")
	assert_true(_nav.zoom_in(&"a_secret", true))
	assert_true(_nav.zoom_out(true))
	assert_eq(_nav.current_id(), &"f_a")


func test_scrub_in_spring_back_applies_flag_change() -> void:
	GameState.set_flag(GameFlags.ENDING_REACHED, false)  # a_secret starts hidden
	assert_true(_nav.begin_scrub_in(&"a_to_b"))
	_nav.scrub_by(0.3)
	GameState.set_flag(GameFlags.ENDING_REACHED, true)
	_nav.end_scrub()
	await wait_for_signal(_nav.transition_finished, 3.0)
	assert_eq(_nav.current_id(), &"f_a")
	var portal := _nav.current_frame().get_portal(&"a_secret")
	assert_ne(portal.content_kind(), &"cover")


func test_scrub_out_spring_back_keeps_inner_frames_live() -> void:
	assert_true(_nav.zoom_in(&"a_to_b", true))
	var b_to_c := _nav.current_frame().get_portal(&"b_to_c")
	assert_eq(b_to_c.content_kind(), &"live")
	var f_c: Frame = b_to_c.get_child(0) as Frame
	assert_true(_nav.begin_scrub_out())
	_nav.scrub_by(-0.3)
	# Record the state as the transition ends, before any deferred flush_one() can run.
	var seen: Dictionary = {}
	_nav.transition_finished.connect(func(_id: StringName) -> void:
		var portal := _nav.current_frame().get_portal(&"b_to_c")
		seen[&"kind"] = portal.content_kind()
		seen[&"same"] = portal.get_child_count() > 0 and portal.get_child(0) == f_c
		seen[&"tracked"] = (_nav.get(&"_win") as LiveWindow).inner.get(&"b_to_c") == f_c
	, CONNECT_ONE_SHOT)
	_nav.end_scrub()
	await wait_for_signal(_nav.transition_finished, 3.0)
	assert_eq(_nav.current_id(), &"f_b")
	assert_eq(seen.get(&"kind"), &"live", "inner portal stays live right after the spring-back")
	assert_eq(seen.get(&"same"), true, "the stale inner frame is reused, not re-instantiated")
	assert_eq(seen.get(&"tracked"), true, "the reused frame is the window's live inner frame")
	await wait_process_frames(3)
	assert_eq(_nav.current_frame().get_portal(&"b_to_c").get_child(0), f_c, "no later re-instantiation")
	assert_eq(_nav.live_frame_count(), 3)
