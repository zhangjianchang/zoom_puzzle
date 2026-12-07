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
