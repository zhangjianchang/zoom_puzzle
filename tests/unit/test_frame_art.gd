extends GutTest
## Rule checks for the painted art of every frame listed in ART_FRAMES (the replaceable PNGs
## under frames/<id>/art/).

const ART_FRAMES: Array[StringName] = [&"f_a", &"f_b", &"f_c"]
## Which layers of each frame may hold clue red (art-direction.md section 3): "back", "front"
## and/or "cover" (any cover of the frame). Every other layer must have none. Frames not listed
## here are not checked by test_clue_red_only_in_allowed_layers.
const RED_LAYERS: Dictionary[StringName, Array] = {
	&"f_a": ["cover"],
	&"f_b": ["front"],
	&"f_c": ["front"],
}
const GRAPH_PATH := "res://data/world_graph.tres"


func _frame(id: StringName) -> FrameDef:
	var graph := load(GRAPH_PATH) as WorldGraph
	return graph.get_frame(id)


func _image(path: String) -> Image:
	if not FileAccess.file_exists(path):
		return null
	return Image.load_from_file(ProjectSettings.globalize_path(path))


## red_bbox scans every other pixel of a 3840x2400 image; cache it per path within a run.
static var _red_cache: Dictionary[String, Rect2i] = {}


func _red(path: String, img: Image) -> Rect2i:
	if not _red_cache.has(path):
		_red_cache[path] = ArtCheck.red_bbox(img)
	return _red_cache[path]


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


## Village frames ship five files (art-direction.md section 10). Frames without a back_wash are
## not wash frames and are skipped; none exist yet.
func test_wash_art() -> void:
	var graph := load(GRAPH_PATH) as WorldGraph
	var checked := 0
	for fd: FrameDef in graph.frames:
		var id := fd.id
		if not FileAccess.file_exists(ArtPaths.back_wash_path(id)):
			continue
		checked += 1
		var back_wash := _image(ArtPaths.back_wash_path(id))
		var front_wash := _image(ArtPaths.front_wash_path(id))
		var mask := _image(ArtPaths.wash_mask_path(id))
		assert_not_null(front_wash, "%s front_wash exists" % id)
		assert_not_null(mask, "%s wash_mask exists" % id)
		if back_wash == null or front_wash == null or mask == null:
			continue
		var v := ArtCheck.check_layers(back_wash, front_wash, _rects(fd))
		v.append_array(ArtCheck.check_wash_mask(mask))
		for path: String in [ArtPaths.back_wash_path(id), ArtPaths.front_wash_path(id)]:
			v.append_array(ArtCheck.check_import(path))
			v.append_array(ArtCheck.check_file_size(path))
		v.append_array(ArtCheck.check_file_size(ArtPaths.wash_mask_path(id)))
		v.append_array(ArtCheck.check_mask_import(ArtPaths.wash_mask_path(id)))
		assert_eq(v.size(), 0, "%s wash art: %s" % [id, v])
	if checked == 0:
		pass_test("no wash layers yet")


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
			if p.cover != null:
				assert_eq(p.cover.resource_path, path, "%s/%s cover resource" % [id, p.id])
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
		# Mipmaps are only sampled with a mipmap filter; Art sets it, its sprites inherit
		# (live frames and the snapshot SubViewport instances alike).
		var art := frame.get_node_or_null("Art") as CanvasItem
		assert_not_null(art, "%s has an Art node" % id)
		if art != null:
			assert_eq(art.texture_filter, CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS,
					"%s Art texture_filter" % id)
		for node_path: String in ["Art/Back", "Art/Front"]:
			var s := frame.get_node_or_null(node_path) as Sprite2D
			assert_not_null(s, "%s %s is a Sprite2D" % [id, node_path])
			if s == null:
				continue
			assert_eq(s.scale, Vector2(0.5, 0.5), "%s %s scale" % [id, node_path])
			assert_false(s.centered, "%s %s centered" % [id, node_path])
			assert_not_null(s.texture, "%s %s texture" % [id, node_path])
			assert_eq(s.texture_filter, CanvasItem.TEXTURE_FILTER_PARENT_NODE,
					"%s %s inherits Art's texture_filter" % [id, node_path])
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
				boxes.append(_red(path, img))
		for p: PortalDef in fd.portals:
			if p.visible_when.is_empty():
				continue
			var cover_path := ArtPaths.cover_path(id, p.id)
			var cover := _image(cover_path)
			if cover == null:
				continue
			var b := _red(cover_path, cover)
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


## The red rule per layer: clue red appears only in the layers RED_LAYERS allows for a frame
## (f_a: the secret cover; f_b and f_c: the front layer). Missing images are reported by
## test_layers / test_covers, so they are skipped here.
func test_clue_red_only_in_allowed_layers() -> void:
	for id: StringName in ART_FRAMES:
		if not RED_LAYERS.has(id):
			continue
		var allowed: Array = RED_LAYERS[id]
		var fd := _frame(id)
		if fd == null:
			fail_test("frame %s missing from world graph" % id)
			continue
		var layers: Dictionary[String, String] = {
			"back": ArtPaths.back_path(id),
			"front": ArtPaths.front_path(id),
		}
		for p: PortalDef in fd.portals:
			if p.cover != null:
				assert_eq(p.cover.resource_path, ArtPaths.cover_path(id, p.id),
						"%s/%s cover resource" % [id, p.id])
			if p.cover != null or FileAccess.file_exists(ArtPaths.cover_path(id, p.id)):
				layers["cover:%s" % p.id] = ArtPaths.cover_path(id, p.id)
		for layer: String in layers:
			var kind := layer.get_slice(":", 0)
			if allowed.has(kind):
				continue
			var path: String = layers[layer]
			var img := _image(path)
			if img == null:
				continue
			var b := _red(path, img)
			assert_false(b.has_area(), "%s %s must not contain clue red, found at %s" % [id, layer, b])
