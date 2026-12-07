extends GutTest
## Headless runs use the dummy renderer: these tests cover structure and scheduling only.
## Pixel output is verified on the GPU by tools/capture_m0.gd (docs/m0/snapshot.png).

const GRAPH_PATH := "res://data/world_graph.tres"
const MAX_DRAIN_FRAMES := 200

var _cache: SnapshotCache


func before_each() -> void:
	GameState.reset()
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
	_cache.request(&"f_a")
	await _drain()
	assert_eq(_cache.pending_jobs(), 0)
	GameState.set_flag(&"debug.secret_open")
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
