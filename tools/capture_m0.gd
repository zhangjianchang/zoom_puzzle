extends SceneTree
## GPU check for M0 snapshots (needs a real window, not --headless):
##   Godot --path . -s tools/capture_m0.gd
## Runs main.tscn, zooms into f_b (instant), waits for snapshot jobs to settle, then saves
## docs/m0/snapshot.png (the window) and docs/m0/snapshot_f_c.png (f_c's front buffer, i.e.
## the texture after its render instance was freed). Prints checks and read-back timings.
## Project classes are used untyped: a -s script compiles before autoloads (GameState) exist.

const OUT_DIR := "res://docs/m0"
const SETTLE_TIMEOUT_FRAMES := 600
const READBACK_SAMPLES := 10


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	var nav: Node = main.get_node(^"ZoomNavigator")
	var cache: Node = main.get_node(^"SnapshotCache")
	await process_frame
	# Light slot isolation (Task 10). Snapshots must be settled first or the two captures differ
	# for unrelated reasons.
	await _settle(cache)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	await _grab("lights.png")  # current = f_a, default layout
	# Stress probe + control (capture-only; production code untouched): move f_b's warm light
	# to f_b's top-left corner so its radius reaches f_a's art outside the portal, then capture
	# with isolation and again with every mask reset to the default layer.
	var warm: Node2D = _find_warm_light(nav.current_frame())
	var home := warm.position
	warm.position = Vector2(0, 0)
	var iso := await _grab("lights_edge_isolated.png")
	_reset_masks(main)
	var raw := await _grab("lights_no_isolation.png")
	var box := _diff_box(iso, raw)
	print("capture_m0: isolation diff (isolated vs none) bbox=%s changed_px=%d" % [box[0], box[1]])
	for r: Rect2i in [Rect2i(540, 280, 100, 100), Rect2i(560, 360, 70, 120), Rect2i(300, 300, 280, 100)]:
		print("capture_m0: mean luminance rect %s isolated=%.4f none=%.4f" % [r, _lum(iso, r), _lum(raw, r)])
	warm.position = home  # the zoom below re-applies the slot masks
	if not nav.zoom_in(&"a_to_b", true):
		_fail("zoom_in(a_to_b) refused")
		return
	var frames := await _settle(cache)
	for i: int in range(3):
		await RenderingServer.frame_post_draw
	print("capture_m0: current=%s settled after %d frames, entries=%d, post_draw_mode=%d (1=SIGNAL, 2=FALLBACK)" % [
		nav.current_id(), frames, cache.entry_count(), cache.get(&"_post_draw")])

	# Each SubViewport has its own World2D (canvas), so lights in snapshots stay there.
	var vp: SubViewport = cache.get_child(0) as SubViewport
	print("capture_m0: snapshot viewport world_2d is own = %s" % (vp.world_2d != root.world_2d))
	var live_instances := 0
	for c: Node in cache.get_children():
		live_instances += c.get_child_count()
	print("capture_m0: render instances still inside snapshot viewports = %d" % live_instances)

	await _grab("lights_in_fb.png")
	print("capture_m0: wrote lights_in_fb.png (current=%s)" % nav.current_id())
	var shot := root.get_texture().get_image()
	shot.save_png(OUT_DIR + "/snapshot.png")

	# f_c's front texture: its render instance was queue_freed after the swap.
	var tex: Texture2D = cache.request(&"f_c")
	var times: Array[float] = []
	var img: Image = null
	for i: int in range(READBACK_SAMPLES):
		var t0 := Time.get_ticks_usec()
		img = tex.get_image()
		times.append((Time.get_ticks_usec() - t0) / 1000.0)
	img.save_png(OUT_DIR + "/snapshot_f_c.png")
	times.sort()
	print("capture_m0: f_c front %s, distinct colors in 8x8 grid = %d" % [img.get_size(), _distinct(img)])
	print("capture_m0: get_image() read-back ms min=%.3f median=%.3f max=%.3f (n=%d)" % [
		times[0], times[int(times.size() / 2.0)], times[-1], times.size()])
	print("capture_m0: wrote %s/snapshot.png and snapshot_f_c.png" % OUT_DIR)
	quit(0)


func _distinct(img: Image) -> int:
	var seen: Dictionary = {}
	for ix: int in range(8):
		for iy: int in range(8):
			var c := img.get_pixel(ix * int(img.get_width() / 8.0), iy * int(img.get_height() / 8.0))
			seen[c.to_html()] = true
	return seen.size()


func _fail(msg: String) -> void:
	push_error("capture_m0: " + msg)
	quit(1)


func _grab(file: String) -> Image:
	for i: int in range(3):
		await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(OUT_DIR + "/" + file)
	print("capture_m0: wrote %s/%s" % [OUT_DIR, file])
	return img


func _reset_masks(node: Node) -> void:
	if node is CanvasItem:
		(node as CanvasItem).light_mask = 1
	if node is Light2D:
		node.range_item_cull_mask = 1
		node.shadow_item_cull_mask = 1
	elif node is LightOccluder2D:
		node.occluder_light_mask = 1
	for c: Node in node.get_children():
		_reset_masks(c)


func _lum(img: Image, r: Rect2i) -> float:
	var sum := 0.0
	for x: int in range(r.position.x, r.end.x):
		for y: int in range(r.position.y, r.end.y):
			sum += img.get_pixel(x, y).get_luminance()
	return sum / float(r.size.x * r.size.y)


func _diff_box(a: Image, b: Image) -> Array:
	var box := Rect2i()
	var n := 0
	for x: int in range(a.get_width()):
		for y: int in range(a.get_height()):
			if a.get_pixel(x, y).is_equal_approx(b.get_pixel(x, y)):
				continue
			n += 1
			box = Rect2i(x, y, 1, 1) if n == 1 else box.expand(Vector2i(x, y))
	return [box, n]


func _settle(cache: Node) -> int:
	var frames := 0
	while (cache.pending_jobs() > 0 or cache.get(&"_job_id") != &"") and frames < SETTLE_TIMEOUT_FRAMES:
		await process_frame
		frames += 1
	return frames


func _find_warm_light(frame: Node) -> Node2D:
	return frame.get_node("Portals/a_to_b").get_child(0).get_node("Interactables/WarmLight") as Node2D
