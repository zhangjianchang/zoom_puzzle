extends GutTest


func _has(errors: PackedStringArray, keyword: String) -> bool:
	for e: String in errors:
		if e.contains(keyword):
			return true
	return false


func test_valid_graph_has_no_errors() -> void:
	assert_eq(GrayboxGraph.build().validate(), PackedStringArray())


func test_lookup() -> void:
	var g := GrayboxGraph.build()
	assert_eq(g.get_frame(&"f_b").id, &"f_b")
	assert_null(g.get_frame(&"nope"))
	assert_eq(g.get_portal(&"f_a", &"a_to_b").target, &"f_b")
	assert_null(g.get_portal(&"f_a", &"nope"))
	assert_null(g.get_portal(&"nope", &"a_to_b"))


func test_bad_aspect() -> void:
	var g := GrayboxGraph.build()
	g.get_portal(&"f_a", &"a_to_b").rect = Rect2(640, 400, 640, 360)
	assert_true(_has(g.validate(), "aspect"))


func test_ratio_over_4() -> void:
	var g := GrayboxGraph.build()
	g.get_portal(&"f_a", &"a_to_b").rect = Rect2(0, 0, 400, 250)
	var errors := g.validate()
	assert_true(_has(errors, "ratio"))
	assert_false(_has(errors, "aspect"))


func test_too_many_portals() -> void:
	var g := GrayboxGraph.build()
	var fa := g.get_frame(&"f_a")
	var extra := PortalDef.new()
	extra.id = &"a_extra"
	extra.rect = Rect2(0, 0, 640, 400)
	extra.target = &"f_b"
	fa.portals.append(extra)
	assert_eq(fa.portals.size(), 3)
	var extra2 := PortalDef.new()
	extra2.id = &"a_extra2"
	extra2.rect = Rect2(0, 0, 640, 400)
	extra2.target = &"f_b"
	fa.portals.append(extra2)
	assert_eq(fa.portals.size(), 4)
	assert_true(_has(g.validate(), "portals"))


func test_missing_target() -> void:
	var g := GrayboxGraph.build()
	g.get_portal(&"f_a", &"a_to_b").target = &"nope"
	assert_true(_has(g.validate(), "target"))


func test_missing_outer() -> void:
	var g := GrayboxGraph.build()
	g.get_frame(&"f_b").outer = &"nope"
	assert_true(_has(g.validate(), "outer"))


func test_empty_outer_is_allowed() -> void:
	var g := GrayboxGraph.build()
	g.get_frame(&"f_a").outer = &""
	assert_eq(g.validate(), PackedStringArray())


func test_unreachable() -> void:
	var g := GrayboxGraph.build()
	var d := FrameDef.new()
	d.id = &"f_d"
	g.frames.append(d)
	var errors := g.validate()
	assert_true(_has(errors, "unreachable"))
	assert_true(_has(errors, "f_d"))


func test_shipped_graph_valid() -> void:
	var g := load("res://data/world_graph.tres") as WorldGraph
	assert_not_null(g)
	assert_eq(g.validate(), PackedStringArray())


func test_scene_portals_match_defs() -> void:
	var g := load("res://data/world_graph.tres") as WorldGraph
	assert_eq(g.frames.size(), 10)
	for fd: FrameDef in g.frames:
		assert_not_null(fd.scene, "scene for %s" % fd.id)
		var frame := fd.scene.instantiate() as Frame
		add_child_autofree(frame)
		assert_eq(frame.frame_id, fd.id)
		assert_eq(frame.portals().size(), fd.portals.size())
		for pd: PortalDef in fd.portals:
			var zp := frame.get_portal(pd.id)
			assert_not_null(zp, "portal %s in %s" % [pd.id, fd.id])
			if zp != null:
				assert_eq(zp.rect, pd.rect)


func test_ring_fixture_valid_and_is_the_three_frame_ring() -> void:
	var g := load("res://tests/fixtures/ring_graph.tres") as WorldGraph
	assert_eq(g.validate(), PackedStringArray())
	assert_eq(g.start, &"f_a")
	assert_eq(g.get_portal(&"f_a", &"a_to_b").target, &"f_b")
	assert_eq(g.get_portal(&"f_b", &"b_to_c").target, &"f_c")
	assert_eq(g.get_portal(&"f_c", &"c_to_a").target, &"f_a")
	assert_eq(g.get_frame(&"f_a").outer_when, [GameFlags.ENDING_REACHED] as Array[StringName])
	assert_eq(g.get_portal(&"f_a", &"a_secret").visible_when, [GameFlags.ENDING_REACHED] as Array[StringName])


func test_shipped_graph_routes_study_through_town() -> void:
	var g := load("res://data/world_graph.tres") as WorldGraph
	assert_eq(g.get_portal(&"f_a", &"a_to_b").target, &"f_town")
	assert_eq(g.get_frame(&"f_town").outer, &"f_a")
	assert_eq(g.get_portal(&"f_town", &"town_to_mill").target, &"f_mill")
	assert_eq(g.get_portal(&"f_town", &"town_to_mill").rect, Rect2(100, 600, 640, 400))
	var pasture := g.get_portal(&"f_town", &"town_to_pasture")
	assert_not_null(pasture)
	assert_eq(pasture.target, &"f_b")
	assert_eq(pasture.visible_when, [GameFlags.TOWN_PASTURE_OPEN] as Array[StringName])
	assert_true(pasture.bare_when_hidden, "the hidden pasture shows the panorama's own lines")
	assert_null(g.get_portal(&"f_town", &"town_to_b"), "the study-to-hut shortcut is gone")
	assert_eq(g.validate().size(), 0, "graph checks: %s" % [g.validate()])
	assert_eq(g.get_frame(&"f_b").outer, &"f_town")
	assert_eq(g.get_portal(&"f_mill", &"mill_to_sluice").target, &"f_sluice")
	assert_eq(g.get_frame(&"f_sluice").outer, &"f_mill")


func test_shipped_graph_has_gears_behind_view() -> void:
	var g := load("res://data/world_graph.tres") as WorldGraph
	var portal := g.get_portal(&"f_mill", &"mill_to_gears")
	assert_not_null(portal)
	assert_eq(portal.target, &"f_gears")
	assert_eq(portal.visible_when, [GameFlags.SAWMILL_VIEW_SOLVED] as Array[StringName])
	assert_eq(g.get_frame(&"f_gears").outer, &"f_mill")
