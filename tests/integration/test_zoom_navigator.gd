extends GutTest

const GRAPH_PATH := "res://tests/fixtures/ring_graph.tres"
const EPS := 1e-4

var _nav: ZoomNavigator


func before_each() -> void:
	GameState.reset()
	GameState.set_flag(GameFlags.ENDING_REACHED)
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


func _count_frames(node: Node) -> int:
	var n: int = 1 if node is Frame else 0
	for c: Node in node.get_children():
		n += _count_frames(c)
	return n


func _nav_stack_size() -> int:
	return (_nav.get(&"_stack") as NavStack).size()


func test_start_identity() -> void:
	_nav.start(&"f_a")
	assert_lt(_transform_error(_nav.current_frame().global_transform), EPS)
	assert_eq(_nav.live_frame_count(), 3)
	assert_eq(_nav.current_id(), &"f_a")
	assert_eq(_nav.outer_id(), &"f_c")


func test_zoom_in_reroots() -> void:
	_nav.start(&"f_a")
	assert_true(_nav.zoom_in(&"a_to_b", true))
	assert_eq(_nav.current_id(), &"f_b")
	assert_eq(_nav.outer_id(), &"f_a")
	assert_lt(_transform_error(_nav.current_frame().global_transform), EPS)


func test_full_loop_emits_loop_closed() -> void:
	_nav.start(&"f_a")
	watch_signals(_nav)
	assert_true(_nav.zoom_in(&"a_to_b", true))
	assert_true(_nav.zoom_in(&"b_to_c", true))
	assert_true(_nav.zoom_in(&"c_to_a", true))
	assert_signal_emit_count(_nav, "loop_closed", 1)
	assert_eq(_nav.current_id(), &"f_a")
	assert_eq(_nav_stack_size(), 0)


func test_zoom_out_follows_stack() -> void:
	_nav.start(&"f_a")
	assert_true(_nav.zoom_in(&"a_to_b", true))
	assert_true(_nav.zoom_out(true))
	assert_eq(_nav.current_id(), &"f_a")
	assert_eq(_nav.outer_id(), &"f_c")
	assert_lt(_transform_error(_nav.current_frame().global_transform), EPS)


func test_zoom_out_without_outer_returns_false() -> void:
	var root := FrameDef.new()
	root.id = &"f_a"
	root.scene = load("res://frames/f_a/frame.tscn") as PackedScene
	var g := WorldGraph.new()
	g.start = &"f_a"
	g.frames = [root]
	var nav := _make_nav(g)
	nav.start(&"f_a")
	assert_false(nav.zoom_out(true))
	assert_false(nav.zoom_out())
	assert_false(nav.is_transitioning())
	assert_eq(nav.current_id(), &"f_a")
	assert_eq(nav.outer_id(), &"")
	assert_eq(nav.live_frame_count(), 1)
	assert_lt(_transform_error(nav.current_frame().global_transform), EPS)


func test_input_ignored_while_transitioning() -> void:
	_nav.start(&"f_a")
	assert_true(_nav.zoom_in(&"a_to_b"))
	assert_true(_nav.is_transitioning())
	assert_false(_nav.zoom_in(&"a_to_b"))
	assert_false(_nav.zoom_out())
	await wait_for_signal(_nav.transition_finished, 3.0)
	assert_false(_nav.is_transitioning())
	assert_eq(_nav.current_id(), &"f_b")
	var cam: Camera2D = _nav.get_node(^"Camera2D")
	assert_almost_eq(cam.position, ZoomConst.FRAME_SIZE * 0.5, Vector2(EPS, EPS))
	assert_eq(cam.zoom, Vector2.ONE)
	assert_lt(_transform_error(_nav.current_frame().global_transform), EPS)


func test_portal_visibility_reacts_to_flag() -> void:
	GameState.set_flag(GameFlags.ENDING_REACHED, false)  # a_secret is hidden until the ending
	_nav.start(&"f_a")
	var secret: ZoomPortal = _nav.current_frame().get_portal(&"a_secret")
	assert_eq(secret.content_kind(), &"cover")
	GameState.set_flag(GameFlags.ENDING_REACHED)
	assert_eq(secret.content_kind(), &"snapshot")


func test_bare_hidden_portal_shows_nothing() -> void:
	GameState.set_flag(GameFlags.ENDING_REACHED, false)  # a_secret is hidden until the ending
	var g := (load(GRAPH_PATH) as WorldGraph).duplicate(true) as WorldGraph
	g.get_portal(&"f_a", &"a_secret").bare_when_hidden = true
	var nav := _make_nav(g)
	nav.start(&"f_a")
	var secret: ZoomPortal = nav.current_frame().get_portal(&"a_secret")
	assert_eq(secret.content_kind(), &"empty")
	assert_eq(secret.get_child_count(), 0)
	assert_true(nav.zoom_in(&"a_to_b", true))
	assert_true(nav.zoom_out(true))
	secret = nav.current_frame().get_portal(&"a_secret")
	assert_eq(secret.content_kind(), &"empty")
	assert_eq(secret.get_child_count(), 0)


func test_portal_at_screen() -> void:
	GameState.set_flag(GameFlags.ENDING_REACHED, false)  # a_secret is hidden until the ending
	_nav.start(&"f_a")
	await wait_process_frames(1)
	var to_screen: Transform2D = _nav.get_viewport().get_canvas_transform()
	assert_eq(_nav.portal_at_screen(to_screen * Vector2(960, 600)), &"a_to_b")
	assert_eq(_nav.portal_at_screen(to_screen * Vector2(300, 250)), &"")
	assert_eq(_nav.portal_at_screen(to_screen * Vector2(1800, 1100)), &"")
	GameState.set_flag(GameFlags.ENDING_REACHED)
	assert_eq(_nav.portal_at_screen(to_screen * Vector2(300, 250)), &"a_secret")


func test_non_instant_instantiates_after_transition() -> void:
	GameState.set_flag(GameFlags.ENDING_REACHED)
	_nav.start(&"f_a")
	assert_true(_nav.zoom_in(&"a_secret", true))
	assert_eq(_nav.current_id(), &"f_c")
	assert_eq(_nav.outer_id(), &"f_a")
	# Record the state at the moment the transition finishes (GUT resumes awaits later).
	var at_finish: Dictionary = {}
	_nav.transition_finished.connect(func(cur: StringName) -> void:
		at_finish[&"current"] = cur
		at_finish[&"outer"] = _nav.outer_id()
		at_finish[&"live"] = _nav.live_frame_count()
		at_finish[&"kind"] = _nav.current_frame().get_portal(&"a_to_b").content_kind()
	, CONNECT_ONE_SHOT)
	assert_true(_nav.zoom_out())
	assert_eq(_nav.live_frame_count(), 2, "no instantiation during the tween")
	await wait_for_signal(_nav.transition_finished, 3.0)
	# f_c is reused as the outer; f_b (behind a_to_b) waits in the queue meanwhile.
	assert_eq(at_finish, {&"current": &"f_a", &"outer": &"f_c", &"live": 2, &"kind": &"snapshot"})
	var a_to_b: ZoomPortal = _nav.current_frame().get_portal(&"a_to_b")
	await wait_process_frames(2)
	assert_eq(_nav.live_frame_count(), 3)
	assert_eq(a_to_b.content_kind(), &"live")
	assert_eq(_count_frames(_nav), 3)


func test_light_slots_follow_reroot() -> void:
	_nav.start(&"f_a")
	var light := _nav.current_frame().get_portal(&"a_to_b").get_child(0).get_node("Interactables/WarmLight") as PointLight2D
	assert_eq(light.range_item_cull_mask, LightSlots.mask_for(LightSlots.INNER_0))
	assert_eq(light.range_item_cull_mask, 8)
	assert_true(_nav.zoom_in(&"a_to_b", true))
	assert_eq(light.range_item_cull_mask, LightSlots.mask_for(LightSlots.CURRENT))
	assert_eq(light.shadow_item_cull_mask, 4)


func test_stress_200_cycles() -> void:
	_nav.start(&"f_a")
	var ok := true
	for i: int in range(200):
		for pid: StringName in [&"a_to_b", &"b_to_c", &"c_to_a"]:
			ok = _nav.zoom_in(pid, true) and ok
		for j: int in range(3):
			ok = _nav.zoom_out(true) and ok
		await wait_process_frames(1)
		var live := _nav.live_frame_count()
		var err := _transform_error(_nav.current_frame().global_transform)
		if not ok or live > 5 or _count_frames(_nav) != live or err >= EPS:
			fail_test("cycle %d: ok=%s live=%d frames=%d err=%f" % [i, ok, live, _count_frames(_nav), err])
			return
	assert_eq(_nav.current_id(), &"f_a")
	assert_true(ok, "all 1200 zooms accepted; per-cycle invariants held")


# --- entering a frame already on the nav path --------------------------------------------------

## The live outer instance: the Frame whose portal holds the current frame, or null.
func _outer_frame() -> Frame:
	var holder := _nav.current_frame().get_parent() as ZoomPortal
	if holder == null:
		return null
	return holder.get_parent().get_parent() as Frame


## f_b -> f_c -> f_a -> (a_secret) f_c: entering f_c again truncates the stack to
## [f_b, b_to_c], so the outer is the path's f_b, not the f_a just left.
func _assert_in_f_c_under_f_b() -> void:
	assert_eq(_nav.current_id(), &"f_c")
	assert_eq(_nav.outer_id(), &"f_b")
	assert_eq(_nav.nav_depth(), 1)
	assert_lt(_transform_error(_nav.current_frame().global_transform), EPS)
	var outer := _outer_frame()
	assert_not_null(outer, "the current frame sits in a live outer")
	if outer != null:
		assert_eq(outer.frame_id, &"f_b")
		assert_eq((_nav.current_frame().get_parent() as ZoomPortal).portal_id, &"b_to_c")
	assert_eq(_count_frames(_nav), _nav.live_frame_count(), "no stray frames in the world")


func test_entering_frame_on_path_takes_outer_from_path() -> void:
	watch_signals(_nav)
	_nav.start(&"f_b")
	for pid: StringName in [&"b_to_c", &"c_to_a", &"a_secret"]:
		assert_true(_nav.zoom_in(pid, true))
	assert_signal_emit_count(_nav, "loop_closed", 1, "only reaching f_a (the start) closes the loop")
	await wait_process_frames(1)  # let replaced frames finish queue_free
	_assert_in_f_c_under_f_b()
	assert_true(_nav.zoom_out(true))
	assert_eq(_nav.current_id(), &"f_b")
	assert_eq(_nav.nav_depth(), 0)
	assert_lt(_transform_error(_nav.current_frame().global_transform), EPS)
	await wait_process_frames(1)
	assert_eq(_count_frames(_nav), _nav.live_frame_count())


func test_entering_frame_on_path_animated() -> void:
	_nav.start(&"f_b")
	assert_true(_nav.zoom_in(&"b_to_c", true))
	assert_true(_nav.zoom_in(&"c_to_a", true))
	assert_true(_nav.zoom_in(&"a_secret"))
	await wait_for_signal(_nav.transition_finished, 3.0)
	await wait_process_frames(3)  # deferred instantiation fills the rest of the live window
	_assert_in_f_c_under_f_b()
	assert_true(_nav.zoom_out())
	await wait_for_signal(_nav.transition_finished, 3.0)
	assert_eq(_nav.current_id(), &"f_b")
	assert_lt(_transform_error(_nav.current_frame().global_transform), EPS)


func test_zoom_in_rejects_hidden_portal() -> void:
	GameState.set_flag(GameFlags.ENDING_REACHED, false)  # a_secret is hidden until the ending
	_nav.start(&"f_a")
	assert_false(_nav.zoom_in(&"a_secret", true))
	assert_false(_nav.zoom_in(&"no_such_portal", true))
	assert_eq(_nav.current_id(), &"f_a")


func test_main_scene_starts_at_graph_start() -> void:
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	add_child_autofree(main)
	var nav: ZoomNavigator = main.get_node(^"ZoomNavigator")
	assert_eq(nav.current_id(), &"f_a")
	assert_eq(nav.live_frame_count(), 3)
