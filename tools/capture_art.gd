extends SceneTree
## Art captures (needs a real window, not --headless):
##   Godot --path . -s tools/capture_art.gd -- <frame_id> [--secret] [--open-hint] [--set=<key>=<value>]...
## One frame id per invocation (several ids in one run have hung after the first frame).
## --secret: set game.ending.reached first and save only <id>_secret_open.png (no portal scrubs).
## --set=<key>=<value> (repeatable): write a GameState flag before starting at the frame;
## <value> is `true` or an integer (e.g. --set=sawmill.sluice.stone1=3; hint levels read so far
## are --set=hint.<puzzle id>.level=<0..3>).
## --open-hint: once the frame has settled and a --set solve's flash is over, clear the
## "zoom out" edge cue those solves lit (it would read as guidance), then open the main scene's
## HintPanel before the grabs; its guidance lights the edges again if the next step is out.
## For each frame id: start there, let snapshots settle, save docs/art/captures/<id>.png (zoom 1,
## hidden portals show their cover); then for each visible portal scrub halfway in and save
## <id>_to_<target short>_mid.png (f_a -> f_b gives f_a_to_b_mid.png), and scrub back out.
## ScreenGrain stays on; the SolveCue flash that a --set solve flag starts is waited out before
## each grab. Project classes and GameState are used untyped: a -s script compiles before
## autoloads exist.

const OUT_DIR := "res://docs/art/captures"
const WINDOW_SIZE := Vector2i(1920, 1080)
const SETTLE_TIMEOUT_FRAMES := 600
const MID := 0.5
const TRANSITION_TIMEOUT_FRAMES := 600

var _cue: Node = null


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var ids: Array[StringName] = []
	var secret := false
	var open_hint := false
	var flags: Dictionary[StringName, Variant] = {}
	for a: String in OS.get_cmdline_user_args():
		if a == "--secret":
			secret = true
		elif a == "--open-hint":
			open_hint = true
		elif a.begins_with("--set="):
			var kv := a.trim_prefix("--set=").split("=")
			if kv.size() != 2 or kv[0].is_empty() or not (kv[1] == "true" or kv[1].is_valid_int()):
				_fail("bad %s: expected --set=<key>=<true|integer>" % a)
				return
			flags[StringName(kv[0])] = true if kv[1] == "true" else kv[1].to_int()
		else:
			ids.append(StringName(a))
	if ids.is_empty():
		_fail("usage: Godot --path . -s tools/capture_art.gd -- <frame_id>... [--secret] [--open-hint] [--set=<key>=<true|int>]...")
		return
	DisplayServer.window_set_size(WINDOW_SIZE)
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	current_scene = main
	var nav: Node = main.get_node(^"ZoomNavigator")
	var cache: Node = main.get_node(^"SnapshotCache")
	var game_state: Node = root.get_node(^"GameState")
	var hint_panel: Node = main.get_node(^"HintPanel")
	_cue = main.get_node_or_null(^"SolveCue")
	await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var graph: Resource = nav.get(&"graph")
	for id: StringName in ids:
		var fd: Resource = graph.call(&"get_frame", id)
		if fd == null:
			_fail("unknown frame '%s'" % id)
			return
		if secret:
			game_state.call(&"set_flag", &"game.ending.reached", true)
		for key: StringName in flags:
			game_state.call(&"set_flag", key, flags[key])
		nav.start(id)
		await _settle(cache)
		if open_hint:
			await _wait_out_flash()
			if _cue != null:
				_cue.call(&"clear_out_cue")
			hint_panel.call(&"open")
		if secret:
			await _grab("%s_secret_open.png" % id)
			continue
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
			var waited := 0
			while nav.is_transitioning():
				if waited >= TRANSITION_TIMEOUT_FRAMES:
					_fail("transition did not finish after %s scrub" % p.get(&"id"))
					return
				await process_frame
				waited += 1
			await _settle(cache)
	quit(0)


func _grab(file: String) -> Image:
	await _wait_out_flash()
	for i: int in range(3):
		await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img.get_size() != WINDOW_SIZE:
		push_warning("capture_art: %s is %s, expected %s" % [file, img.get_size(), WINDOW_SIZE])
	img.save_png(OUT_DIR + "/" + file)
	print("capture_art: wrote %s/%s %s" % [OUT_DIR, file, img.get_size()])
	return img


func _wait_out_flash() -> void:
	var waited := 0
	while _cue != null and _cue.call(&"is_flashing") and waited < SETTLE_TIMEOUT_FRAMES:
		await process_frame
		waited += 1


func _settle(cache: Node) -> int:
	var frames := 0
	while (cache.pending_jobs() > 0 or cache.get(&"_job_id") != &"") and frames < SETTLE_TIMEOUT_FRAMES:
		await process_frame
		frames += 1
	return frames


func _fail(msg: String) -> void:
	push_error("capture_art: " + msg)
	quit(1)
