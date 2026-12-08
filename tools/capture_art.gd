extends SceneTree
## Art captures (needs a real window, not --headless):
##   Godot --path . -s tools/capture_art.gd -- f_a [f_b ...]
## For each frame id: start there, let snapshots settle, save docs/art/captures/<id>.png (zoom 1,
## hidden portals show their cover); then for each visible portal scrub halfway in and save
## <id>_to_<target short>_mid.png (f_a -> f_b gives f_a_to_b_mid.png), and scrub back out.
## ScreenGrain stays on. Project classes and GameState are used untyped: a -s script compiles
## before autoloads exist.

const OUT_DIR := "res://docs/art/captures"
const WINDOW_SIZE := Vector2i(1920, 1080)
const SETTLE_TIMEOUT_FRAMES := 600
const MID := 0.5


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var ids: Array[StringName] = []
	for a: String in OS.get_cmdline_user_args():
		ids.append(StringName(a))
	if ids.is_empty():
		_fail("usage: Godot --path . -s tools/capture_art.gd -- <frame_id>...")
		return
	DisplayServer.window_set_size(WINDOW_SIZE)
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	var nav: Node = main.get_node(^"ZoomNavigator")
	var cache: Node = main.get_node(^"SnapshotCache")
	var game_state: Node = root.get_node(^"GameState")
	await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var graph: Resource = nav.get(&"graph")
	for id: StringName in ids:
		var fd: Resource = graph.call(&"get_frame", id)
		if fd == null:
			_fail("unknown frame '%s'" % id)
			return
		nav.start(id)
		await _settle(cache)
		await _grab("%s.png" % id)
		for p: Resource in fd.get(&"portals"):
			if not game_state.call(&"has_all", p.get(&"visible_when")):
				continue
			if not nav.begin_scrub_in(p.get(&"id")):
				_fail("begin_scrub_in(%s) refused" % p.get(&"id"))
				return
			nav.scrub_by(MID)
			await _grab("%s_to_%s_mid.png" % [id, String(p.get(&"target")).trim_prefix("f_")])
			nav.scrub_by(-MID)
			nav.end_scrub()
			while nav.is_transitioning():
				await process_frame
			await _settle(cache)
	quit(0)


func _grab(file: String) -> Image:
	for i: int in range(3):
		await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img.get_size() != WINDOW_SIZE:
		push_warning("capture_art: %s is %s, expected %s" % [file, img.get_size(), WINDOW_SIZE])
	img.save_png(OUT_DIR + "/" + file)
	print("capture_art: wrote %s/%s %s" % [OUT_DIR, file, img.get_size()])
	return img


func _settle(cache: Node) -> int:
	var frames := 0
	while (cache.pending_jobs() > 0 or cache.get(&"_job_id") != &"") and frames < SETTLE_TIMEOUT_FRAMES:
		await process_frame
		frames += 1
	return frames


func _fail(msg: String) -> void:
	push_error("capture_art: " + msg)
	quit(1)
