extends GutTest

var _graph: WorldGraph


func before_each() -> void:
	GameState.reset()
	_graph = GrayboxGraph.build()


func _visible(p: PortalDef) -> bool:
	return GameState.has_all(p.visible_when)


func test_basic_window() -> void:
	var plan := LivePlanner.plan(_graph, &"f_a", &"f_c", &"c_to_a", _visible)
	assert_eq(plan.live_inner, {&"a_to_b": &"f_b"})
	assert_eq(plan.hidden, [&"a_secret"] as Array[StringName])
	assert_eq(plan.snapshot_inner.size(), 0)
	assert_eq(plan.outer_snapshots.size(), 0)
	assert_true(plan.snapshot_frames.has(&"f_c"))


func test_conflict_outer_vs_inner_uses_snapshot() -> void:
	GameState.set_flag(&"debug.secret_open", true)
	var plan := LivePlanner.plan(_graph, &"f_a", &"f_c", &"c_to_a", _visible)
	assert_eq(plan.snapshot_inner, {&"a_secret": &"f_c"})
	assert_false(plan.live_inner.has(&"a_secret"))
	assert_eq(plan.live_inner, {&"a_to_b": &"f_b"})
	assert_true(plan.hidden.is_empty())


func test_live_count_le_5() -> void:
	for secret: bool in [false, true]:
		GameState.reset()
		GameState.set_flag(&"debug.secret_open", secret)
		for f: FrameDef in _graph.frames:
			var outer_def := _graph.get_frame(f.outer)
			var outer_portal: StringName = &""
			for p: PortalDef in outer_def.portals:
				if p.target == f.id:
					outer_portal = p.id
					break
			var plan := LivePlanner.plan(_graph, f.id, f.outer, outer_portal, _visible)
			assert_true(2 + plan.live_inner.size() <= 5, "%s secret=%s" % [f.id, secret])
			var seen: Array[StringName] = [f.id, f.outer]
			for t: StringName in plan.live_inner.values():
				assert_false(seen.has(t), "duplicate live frame %s" % t)
				seen.append(t)


func test_root_without_outer() -> void:
	var plan := LivePlanner.plan(_graph, &"f_a", &"", &"", _visible)
	assert_eq(plan.outer_snapshots.size(), 0)
	assert_eq(plan.live_inner, {&"a_to_b": &"f_b"})
	var plan2 := LivePlanner.plan(_graph, &"f_a", &"nope", &"", _visible)
	assert_eq(plan2.outer_snapshots.size(), 0)
