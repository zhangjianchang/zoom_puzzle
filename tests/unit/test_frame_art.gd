extends GutTest
## Rule checks for the painted art of every frame listed in ART_FRAMES (the replaceable PNGs
## under frames/<id>/art/). Tasks 6 and 7 append f_b and f_c.

const ART_FRAMES: Array[StringName] = [&"f_a"]
const GRAPH_PATH := "res://data/world_graph.tres"


func _frame(id: StringName) -> FrameDef:
	var graph := load(GRAPH_PATH) as WorldGraph
	return graph.get_frame(id)


func _image(path: String) -> Image:
	if not FileAccess.file_exists(path):
		return null
	return Image.load_from_file(ProjectSettings.globalize_path(path))


func _rects(fd: FrameDef) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for p: PortalDef in fd.portals:
		rects.append(p.rect)
	return rects


func test_layers() -> void:
	for id: StringName in ART_FRAMES:
		var fd := _frame(id)
		assert_not_null(fd, "frame %s in world graph" % id)
		if fd == null:
			continue
		var back := _image(ArtPaths.back_path(id))
		var front := _image(ArtPaths.front_path(id))
		assert_not_null(back, "%s back exists" % id)
		assert_not_null(front, "%s front exists" % id)
		if back == null or front == null:
			continue
		var v := ArtCheck.check_layers(back, front, _rects(fd))
		assert_eq(v.size(), 0, "%s layers: %s" % [id, v])


func test_import_and_size() -> void:
	for id: StringName in ART_FRAMES:
		for path: String in [ArtPaths.back_path(id), ArtPaths.front_path(id)]:
			var v := ArtCheck.check_import(path)
			v.append_array(ArtCheck.check_file_size(path))
			assert_eq(v.size(), 0, "%s: %s" % [path, v])


func test_covers() -> void:
	for id: StringName in ART_FRAMES:
		var fd := _frame(id)
		if fd == null:
			fail_test("frame %s missing from world graph" % id)
			continue
		for p: PortalDef in fd.portals:
			if p.visible_when.is_empty():
				continue
			assert_not_null(p.cover, "%s/%s has a cover" % [id, p.id])
			var path := ArtPaths.cover_path(id, p.id)
			var cover := _image(path)
			assert_not_null(cover, "%s exists" % path)
			if cover == null:
				continue
			var v := ArtCheck.check_cover(cover, p.rect)
			v.append_array(ArtCheck.check_import(path))
			v.append_array(ArtCheck.check_file_size(path))
			assert_eq(v.size(), 0, "%s: %s" % [path, v])


func test_scene_art_nodes_are_sprites() -> void:
	for id: StringName in ART_FRAMES:
		var fd := _frame(id)
		if fd == null:
			fail_test("frame %s missing from world graph" % id)
			continue
		var frame := fd.scene.instantiate()
		add_child_autofree(frame)
		for node_path: String in ["Art/Back", "Art/Front"]:
			var s := frame.get_node_or_null(node_path) as Sprite2D
			assert_not_null(s, "%s %s is a Sprite2D" % [id, node_path])
			if s == null:
				continue
			assert_eq(s.scale, Vector2(0.5, 0.5), "%s %s scale" % [id, node_path])
			assert_false(s.centered, "%s %s centered" % [id, node_path])
			assert_not_null(s.texture, "%s %s texture" % [id, node_path])
		var front := frame.get_node_or_null("Art/Front") as CanvasItem
		if front != null:
			assert_eq(front.z_index, 1, "%s Art/Front z_index" % id)


## Each frame has its clue red somewhere in front, back or a cover, and all of it lies inside
## the vertical safe band (the window crops logical y < 60 and y > 1140).
func test_clue_red_in_safe_band() -> void:
	for id: StringName in ART_FRAMES:
		var fd := _frame(id)
		if fd == null:
			fail_test("frame %s missing from world graph" % id)
			continue
		var boxes: Array[Rect2i] = []
		for path: String in [ArtPaths.back_path(id), ArtPaths.front_path(id)]:
			var img := _image(path)
			if img != null:
				boxes.append(ArtCheck.red_bbox(img))
		for p: PortalDef in fd.portals:
			if p.visible_when.is_empty():
				continue
			var cover := _image(ArtPaths.cover_path(id, p.id))
			if cover == null:
				continue
			var b := ArtCheck.red_bbox(cover)
			if b.has_area():
				# Cover pixels are 2x the portal rect; shift into 2x frame space.
				b.position += Vector2i(p.rect.position) * ArtPaths.SCALE
			boxes.append(b)
		var union := Rect2i()
		for b: Rect2i in boxes:
			if not b.has_area():
				continue
			union = b if not union.has_area() else union.merge(b)
		assert_true(union.has_area(), "%s has clue red" % id)
		if not union.has_area():
			continue
		assert_gte(union.position.y, ArtPaths.SAFE_Y.x, "%s red top %s" % [id, union])
		assert_lte(union.end.y, ArtPaths.SAFE_Y.y, "%s red bottom %s" % [id, union])
