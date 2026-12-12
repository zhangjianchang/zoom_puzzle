extends GutTest
## Headless runs use the dummy renderer: these tests cover structure and scheduling only.
## Pixel output is verified on the GPU by tools/capture_m0.gd (docs/m0/snapshot.png).

const GRAPH_PATH := "res://tests/fixtures/ring_graph.tres"
const MAX_DRAIN_FRAMES := 200

var _cache: SnapshotCache


func before_each() -> void:
	GameState.reset()
	GameState.set_flag(GameFlags.ENDING_REACHED)
	_cache = SnapshotCache.new()
	_cache.graph = load(GRAPH_PATH) as WorldGraph
	add_child_autofree(_cache)


func after_each() -> void:
	await wait_process_frames(1)  # let freed snapshot instances/fills finish queue_free


## Waits (one process frame at a time) until no jobs are pending; returns frames waited.
func _drain() -> int:
	var frames := 0
	while _cache.pending_jobs() > 0 and frames < MAX_DRAIN_FRAMES:
		await wait_process_frames(1)
		frames += 1
	return frames


func _fill_texture(portal: ZoomPortal) -> Texture2D:
	for c: Node in portal.get_children():
		var sprite := c as Sprite2D
		if sprite != null and not sprite.is_queued_for_deletion():
			return sprite.texture
	return null


func test_request_returns_texture() -> void:
	var tex := _cache.request(&"f_c")
	assert_not_null(tex)
	assert_eq(tex.get_size(), Vector2(ZoomConst.SNAPSHOT_SIZE))
	assert_eq(_cache.entry_count(), 1)
	assert_eq(_cache.request(&"f_c"), tex, "same front texture until a swap")
	assert_eq(_cache.entry_count(), 1)


func test_snapshot_render_leaves_bare_hidden_portal_empty() -> void:
	GameState.set_flag(GameFlags.ENDING_REACHED, false)  # a_secret is hidden until the ending
	var g := (load(GRAPH_PATH) as WorldGraph).duplicate(true) as WorldGraph
	g.get_portal(&"f_a", &"a_secret").bare_when_hidden = true
	_cache.graph = g
	_cache.request(&"f_a")
	var frames := 0
	while frames < MAX_DRAIN_FRAMES and not (is_instance_valid(_cache.get(&"_job_inst")) and _cache.get(&"_job_id") == &"f_a"):
		await wait_process_frames(1)
		frames += 1
	var inst := _cache.get(&"_job_inst") as Frame
	assert_not_null(inst, "a render job for f_a started")
	if inst != null:
		assert_eq(inst.get_portal(&"a_secret").content_kind(), &"empty")
		assert_eq(inst.get_portal(&"a_secret").get_child_count(), 0)
		assert_ne(inst.get_portal(&"a_to_b").content_kind(), &"empty")


func test_request_unknown_frame_returns_null() -> void:
	assert_null(_cache.request(&"no_such_frame"))
	assert_eq(_cache.entry_count(), 0)
	assert_eq(_cache.pending_jobs(), 0)


func test_self_recursive_ok() -> void:
	# f_a -> a_to_b -> f_b -> b_to_c -> f_c -> c_to_a -> f_a: f_a contains itself.
	_cache.request(&"f_a")
	assert_gt(_cache.pending_jobs(), 0)
	await _drain()
	assert_eq(_cache.pending_jobs(), 0, "all jobs processed, no endless re-scheduling")
	assert_eq(_cache.entry_count(), 3, "f_a, f_b and f_c each have one entry")
	await wait_process_frames(3)
	assert_eq(_cache.pending_jobs(), 0, "stays idle")


func test_swap_changes_front_and_emits() -> void:
	var before := _cache.request(&"f_c")
	# Record the first emission as it happens (GUT resumes signal waits a few frames later).
	var first: Dictionary = {}
	_cache.snapshot_updated.connect(func(id: StringName) -> void:
		first[&"id"] = id
		first[&"front"] = _cache.request(id)
	, CONNECT_ONE_SHOT)
	await wait_for_signal(_cache.snapshot_updated, 2.0)
	assert_eq(first.get(&"id"), &"f_c")
	assert_ne(first.get(&"front"), before, "front buffer swapped")


func test_one_job_per_frame() -> void:
	_cache.request(&"f_a")
	await _drain()
	_cache.invalidate_all()
	var before := _cache.pending_jobs()
	assert_eq(before, SnapshotCache.REFRESH_PASSES * _cache.entry_count())
	await get_tree().process_frame  # exactly one _process pass of the cache
	assert_eq(_cache.pending_jobs(), before - 1)
	# GUT's frame waits span a varying number of _process passes; count them instead.
	var start_frame := Engine.get_process_frames()
	var start_pending := _cache.pending_jobs()
	await wait_process_frames(3)
	var ran := Engine.get_process_frames() - start_frame
	assert_eq(start_pending - _cache.pending_jobs(), ran, "one job per process frame")


func test_flag_invalidates() -> void:
	GameState.set_flag(GameFlags.ENDING_REACHED, false)
	_cache.request(&"f_a")
	await _drain()
	assert_eq(_cache.pending_jobs(), 0)
	GameState.set_flag(GameFlags.ENDING_REACHED)
	assert_gt(_cache.pending_jobs(), 0)


func test_navigator_portals_track_front_texture() -> void:
	var nav := ZoomNavigator.new()
	nav.graph = _cache.graph
	nav.snapshots = _cache
	add_child_autofree(nav)
	nav.start(&"f_a")
	await _drain()
	# Live inner f_b shows f_c's snapshot behind b_to_c; it must be the current front buffer.
	var f_b: Frame = nav.current_frame().get_portal(&"a_to_b").get_child(0) as Frame
	assert_not_null(f_b)
	var b_to_c := f_b.get_portal(&"b_to_c")
	assert_eq(b_to_c.content_kind(), &"snapshot")
	assert_eq(_fill_texture(b_to_c), _cache.request(&"f_c"))
	_cache.invalidate_all()
	await _drain()
	assert_eq(_fill_texture(b_to_c), _cache.request(&"f_c"), "re-assigned after each swap")


func test_paused_cache_starts_no_jobs() -> void:
	_cache.request(&"f_a")
	_cache.set_paused(true)
	assert_true(_cache.is_paused())
	var before := _cache.pending_jobs()
	await wait_process_frames(5)
	assert_eq(_cache.pending_jobs(), before, "no job starts while paused")
	assert_eq(_cache.get(&"_job_id"), &"")
	_cache.set_paused(false)
	await _drain()
	assert_eq(_cache.pending_jobs(), 0, "queued jobs drain after resume")


func _make_nav() -> ZoomNavigator:
	var nav := ZoomNavigator.new()
	nav.graph = _cache.graph
	nav.snapshots = _cache
	nav.transition_duration = 0.2
	add_child_autofree(nav)
	return nav


## Counts Frame instances entering the cache's subtree (one per snapshot job started).
func _count_cache_instantiations(counter: Dictionary) -> Callable:
	var cb := func(node: Node) -> void:
		if node is Frame and _cache.is_ancestor_of(node):
			counter[&"n"] = int(counter.get(&"n", 0)) + 1
	get_tree().node_added.connect(cb)
	return cb


func test_no_snapshot_jobs_during_transition() -> void:
	var nav := _make_nav()
	nav.start(&"f_a")
	assert_gt(_cache.pending_jobs(), 0)
	var counter: Dictionary = {}
	var cb := _count_cache_instantiations(counter)
	assert_true(nav.zoom_in(&"a_to_b"))
	assert_true(_cache.is_paused())
	var pending := _cache.pending_jobs()
	var frames := 0
	while nav.is_transitioning():
		await get_tree().process_frame
		frames += 1
		assert_true(_cache.pending_jobs() >= pending, "pending jobs never decrease mid-transition")
		pending = _cache.pending_jobs()
	assert_gt(frames, 2, "the transition spanned several process frames")
	get_tree().node_added.disconnect(cb)
	assert_eq(int(counter.get(&"n", 0)), 0, "no frame instantiated by the cache mid-transition")
	assert_false(_cache.is_paused(), "resumed when the transition ends")
	await _drain()
	assert_eq(_cache.pending_jobs(), 0, "queued jobs drain after the transition")


func test_scrub_pauses_until_released() -> void:
	var nav := _make_nav()
	nav.start(&"f_a")
	assert_true(nav.begin_scrub_in(&"a_to_b"))
	nav.scrub_by(0.4)
	var pending := _cache.pending_jobs()
	await wait_process_frames(5)  # the player holds the scrub
	assert_true(_cache.is_paused())
	assert_eq(_cache.pending_jobs(), pending, "no jobs while the scrub is held")
	nav.end_scrub()
	await wait_for_signal(nav.transition_finished, 3.0)
	assert_false(_cache.is_paused())
	await _drain()
	assert_eq(_cache.pending_jobs(), 0)


func test_instant_transition_and_restart_leave_cache_running() -> void:
	var nav := _make_nav()
	nav.start(&"f_a")
	assert_true(nav.zoom_in(&"a_to_b", true))
	assert_false(_cache.is_paused(), "instant transitions do not leave the cache paused")
	assert_true(nav.zoom_out())
	assert_true(_cache.is_paused())
	nav.start(&"f_a")  # aborts the running transition
	assert_false(_cache.is_paused(), "start() resumes a cache paused by an aborted transition")
	assert_true(nav.zoom_in(&"a_to_b"))
	nav.free()  # navigator gone mid-transition
	assert_false(_cache.is_paused(), "a freed navigator does not leave the cache paused")
