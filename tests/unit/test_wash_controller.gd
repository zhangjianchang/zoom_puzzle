extends GutTest


func after_all() -> void:
	WashController.clear_cache()


func before_each() -> void:
	GameState.reset()


func _tex() -> ImageTexture:
	return ImageTexture.create_from_image(Image.create(16, 10, false, Image.FORMAT_RGBA8))


func _region(index: int, flag: StringName, origin: Vector2) -> WashRegion:
	var r := WashRegion.new()
	r.index = index
	r.flag = flag
	r.origin = origin
	return r


func _make_frame(spread := 0.2) -> Node2D:
	var root := Node2D.new()
	var art := Node2D.new()
	art.name = "Art"
	root.add_child(art)
	for n: String in ["Back", "BackWash", "FrontWash"]:
		var s := Sprite2D.new()
		s.name = n
		s.texture = _tex()
		art.add_child(s)
	var w := WashController.new()
	w.name = "Wash"
	w.mask = _tex()
	w.spread_sec = spread
	w.layers = [^"../Art/BackWash", ^"../Art/FrontWash"]
	w.regions = [_region(1, &"t.r1", Vector2(960, 600)), _region(2, &"t.r2", Vector2(0, 0))]
	root.add_child(w)
	return root


func test_initial_state_follows_flags() -> void:
	GameState.set_flag(&"t.r1")
	var f := _make_frame()
	add_child_autofree(f)
	var w := f.get_node(^"Wash") as WashController
	assert_eq(w.progress_of(1), 1.0)
	assert_eq(w.progress_of(2), 0.0)
	assert_eq((w.layer_material(0).get_shader_parameter(&"progress") as PackedFloat32Array)[1], 1.0)


func test_flag_on_spreads_over_time() -> void:
	var f := _make_frame(0.2)
	add_child_autofree(f)
	var w := f.get_node(^"Wash") as WashController
	GameState.set_flag(&"t.r1")
	assert_lt(w.progress_of(1), 1.0)
	await wait_seconds(0.35)
	assert_eq(w.progress_of(1), 1.0)


func test_flag_off_snaps_to_zero_and_stops_spread() -> void:
	var f := _make_frame(0.5)
	add_child_autofree(f)
	var w := f.get_node(^"Wash") as WashController
	GameState.set_flag(&"t.r1")
	await wait_seconds(0.1)
	GameState.set_flag(&"t.r1", false)
	assert_eq(w.progress_of(1), 0.0)
	await wait_seconds(0.6)
	assert_eq(w.progress_of(1), 0.0)


func test_reenter_after_detached_change_is_final() -> void:
	var f := _make_frame()
	add_child_autofree(f)
	var w := f.get_node(^"Wash") as WashController
	remove_child(f)
	GameState.set_flag(&"t.r1")
	add_child(f)
	assert_eq(w.progress_of(1), 1.0)


func test_reparent_mid_spread_keeps_spreading() -> void:
	var f := _make_frame(0.6)
	add_child_autofree(f)
	var w := f.get_node(^"Wash") as WashController
	GameState.set_flag(&"t.r1")
	await wait_seconds(0.2)
	remove_child(f)
	add_child(f)
	assert_gt(w.progress_of(1), 0.0)
	assert_lt(w.progress_of(1), 1.0)
	await wait_seconds(0.7)
	assert_eq(w.progress_of(1), 1.0)


func test_each_layer_gets_own_material() -> void:
	var f := _make_frame()
	add_child_autofree(f)
	var w := f.get_node(^"Wash") as WashController
	var a := w.layer_material(0)
	var b := w.layer_material(1)
	assert_ne(a, b)
	assert_eq(a.shader, preload("res://zoom/wash/wash.gdshader"))
	assert_eq((f.get_node(^"Art/BackWash") as Sprite2D).material, a)
	assert_eq(a.get_shader_parameter(&"region_mask"), w.mask)


func test_origins_are_frame_uv() -> void:
	var f := _make_frame()
	add_child_autofree(f)
	var o := (f.get_node(^"Wash") as WashController).layer_material(0).get_shader_parameter(&"origins") as PackedVector2Array
	assert_eq(o.size(), WashController.MAX_REGIONS)
	assert_eq(o[1], Vector2(0.5, 0.5))


func _validate_after(mutate: Callable) -> int:
	var f := _make_frame()
	var w := f.get_node(^"Wash") as WashController
	mutate.call(w, f)
	var n := w.validate().size()
	f.free()
	return n


func test_validate() -> void:
	var f := _make_frame()
	var w := f.get_node(^"Wash") as WashController
	assert_eq(w.validate(), PackedStringArray())
	f.free()
	assert_eq(_validate_after(func(w: WashController, _f: Node) -> void: w.regions[0].index = 0), 1, "index 0")
	assert_eq(_validate_after(func(w: WashController, _f: Node) -> void: w.regions[0].index = 8), 1, "index 8")
	assert_eq(_validate_after(func(w: WashController, _f: Node) -> void: w.regions[1].index = 1), 1, "duplicate")
	assert_eq(_validate_after(func(w: WashController, _f: Node) -> void: w.regions[0].flag = &""), 1, "empty flag")
	assert_eq(_validate_after(func(w: WashController, _f: Node) -> void: w.layers = [^"../Art/Back", ^"../Nope"]), 1, "not a sprite")
	assert_eq(_validate_after(func(w: WashController, _f: Node) -> void: w.mask = null), 1, "mask null")


func test_radii_follow_region_extent() -> void:
	var img := Image.create(16, 10, false, Image.FORMAT_RGBA8)
	img.fill(Color8(0, 0, 0, 255))
	for y: int in range(10):
		for x: int in range(8):
			img.set_pixel(x, y, Color8(32, 0, 0, 255))
	var root := Node2D.new()
	var art := Node2D.new()
	art.name = "Art"
	root.add_child(art)
	var s := Sprite2D.new()
	s.name = "BackWash"
	s.texture = _tex()
	art.add_child(s)
	var w := WashController.new()
	w.name = "Wash"
	w.mask = ImageTexture.create_from_image(img)
	w.layers = [^"../Art/BackWash"]
	w.regions = [_region(1, &"t.r1", Vector2(480, 600))]
	root.add_child(w)
	add_child_autofree(root)
	var radii := w.layer_material(0).get_shader_parameter(&"radii") as PackedFloat32Array
	var aspect := Vector2(1.6, 1.0)
	var origin := Vector2(0.25, 0.5) * aspect
	var corner := Vector2(0.0, 0.0) * aspect
	var expected := origin.distance_to(corner)
	assert_almost_eq(radii[1], expected, 1e-3)
	assert_lt(radii[1], aspect.length() * 0.6)
