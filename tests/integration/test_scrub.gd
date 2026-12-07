extends GutTest

const GRAPH_PATH := "res://data/world_graph.tres"
const EPS := 1e-4

var _nav: ZoomNavigator


func before_each() -> void:
	GameState.reset()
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
	GameState.set_flag(&"debug.secret_open", true)
	assert_true(_nav.zoom_in(&"a_secret", true))
	assert_true(_nav.zoom_out(true))
	assert_eq(_nav.current_id(), &"f_a")


func test_scrub_in_spring_back_applies_flag_change() -> void:
	assert_true(_nav.begin_scrub_in(&"a_to_b"))
	_nav.scrub_by(0.3)
	GameState.set_flag(&"debug.secret_open", true)
	_nav.end_scrub()
	await wait_for_signal(_nav.transition_finished, 3.0)
	assert_eq(_nav.current_id(), &"f_a")
	var portal := _nav.current_frame().get_portal(&"a_secret")
	assert_ne(portal.content_kind(), &"cover")
