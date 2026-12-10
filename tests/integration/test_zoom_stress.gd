extends GutTest
## Navigator + real SnapshotCache. The cache's snapshot_updated re-enters the live window
## asynchronously (C1 in the final review): a refresh landing mid zoom-out must neither free
## the stale inner frames nor reveal hidden portals. Includes a seeded randomized stress.

const GRAPH_PATH := "res://tests/fixtures/ring_graph.tres"
const SECRET := GameFlags.ENDING_REACHED
const MAX_LIVE := 5
const MAX_STACK := 32
const STRESS_SEEDS: Array[int] = [11, 12, 2]
const STRESS_STEPS := 120

var _cache: SnapshotCache
var _nav: ZoomNavigator
var _rng := RandomNumberGenerator.new()


func before_each() -> void:
	GameState.reset()
	GameState.set_flag(GameFlags.ENDING_REACHED)
	_cache = SnapshotCache.new()
	_cache.graph = load(GRAPH_PATH) as WorldGraph
	add_child_autofree(_cache)
	_nav = ZoomNavigator.new()
	_nav.graph = _cache.graph
	_nav.snapshots = _cache
	_nav.transition_duration = 0.5
	add_child_autofree(_nav)


func after_each() -> void:
	await wait_process_frames(2)  # let replaced frames/fills finish queue_free


func _win() -> LiveWindow:
	return _nav.get(&"_win") as LiveWindow


func _stale() -> Array[Frame]:
	return _nav.get(&"_stale")


static func _alive(n: Variant) -> bool:
	return is_instance_valid(n) and not (n as Node).is_queued_for_deletion()


## Re-emits snapshot_updated for every frame, as a burst of finishing jobs would.
func _emit_all_updates() -> void:
	for def: FrameDef in _cache.graph.frames:
		_cache.snapshot_updated.emit(def.id)


## Starts at f_a and waits until a snapshot job is in flight, so one finishes mid-transition.
func _start_with_job_in_flight() -> void:
	_nav.start(&"f_a")
	var waited := 0
	while _cache.get(&"_job_id") == &"" and waited < 10:
		await get_tree().process_frame
		waited += 1
	assert_ne(_cache.get(&"_job_id"), &"", "a snapshot job is in flight")


func test_zoom_out_during_snapshot_refresh_keeps_stale_frames() -> void:
	await _start_with_job_in_flight()
	assert_true(_nav.zoom_out())
	var stale: Array[Frame] = _stale().duplicate()
	assert_gt(stale.size(), 0, "old current frame had live inner frames")
	var freed := 0
	var revealed := 0
	while _nav.is_transitioning():
		_emit_all_updates()
		await get_tree().process_frame
		for s: Frame in stale:
			if not _alive(s):
				freed += 1
		if freed == 0:
			revealed += _uncovered_hidden_portals("mid zoom-out")
	assert_eq(freed, 0, "stale live frames must not be freed mid zoom-out")
	assert_eq(revealed, 0, "hidden portals keep their cover during zoom-out")
	assert_eq(_nav.current_id(), &"f_c")
	assert_true(_alive(_nav.current_frame()))
	await wait_process_frames(2)
	assert_eq(_check("after zoom-out"), 0)


func test_hidden_portal_stays_covered_after_zoom_out_refresh() -> void:
	GameState.set_flag(GameFlags.ENDING_REACHED, false)  # a_secret is hidden until the ending
	_nav.start(&"f_a")
	assert_true(_nav.zoom_in(&"a_to_b", true))
	await wait_process_frames(2)
	_cache.invalidate_all()
	assert_true(_nav.zoom_out())
	var revealed := false
	while _nav.is_transitioning():
		_emit_all_updates()
		await get_tree().process_frame
		var sec := _nav.current_frame().get_portal(&"a_secret")
		if sec != null and sec.content_kind() != &"cover":
			revealed = true
	assert_false(revealed, "hidden a_secret got a snapshot during zoom-out")
	await wait_process_frames(2)
	assert_eq(_nav.current_id(), &"f_a")
	assert_eq(_nav.current_frame().get_portal(&"a_secret").content_kind(), &"cover")
	assert_eq(_check("after zoom-out"), 0)


func test_randomized_stress_with_snapshots() -> void:
	_nav.transition_duration = 0.05
	var bad := 0
	for s: int in STRESS_SEEDS:
		bad += await _run(s, STRESS_STEPS)
	assert_eq(bad, 0, "invariant violations (details printed above)")


# --- stress helpers ------------------------------------------------------------------------

func _tree_frames(n: Node) -> Array[Frame]:
	var out: Array[Frame] = []
	if n is Frame and not n.is_queued_for_deletion():
		out.append(n as Frame)
	for c: Node in n.get_children():
		out.append_array(_tree_frames(c))
	return out


## Returns the number of violated invariants (each one is printed).
func _check(tag: String) -> int:
	var bad := 0
	var win := _win()
	# No freed (or queued-for-deletion) frame held by the navigator or its window.
	var held: Array = []
	held.append_array(win.inner.values())
	held.append_array(_stale())
	held.append(win.current)
	if typeof(win.outer) != TYPE_NIL:  # null means no outer; a freed object is still TYPE_OBJECT
		held.append(win.outer)
	for f: Variant in held:
		if not _alive(f):
			gut.p("%s: holds a freed frame" % tag)
			bad += 1
	if bad > 0:
		return bad  # the remaining checks would dereference freed frames
	var frames := _tree_frames(_nav)
	if _nav.live_frame_count() > MAX_LIVE or frames.size() > MAX_LIVE:
		gut.p("%s: live %d, frames in tree %d" % [tag, _nav.live_frame_count(), frames.size()])
		bad += 1
	if _nav.nav_depth() > MAX_STACK:
		gut.p("%s: nav depth %d" % [tag, _nav.nav_depth()])
		bad += 1
	if _nav.is_transitioning():
		return bad
	var ids: Dictionary[StringName, bool] = {}
	for f: Frame in frames:
		if ids.has(f.frame_id):
			gut.p("%s: duplicate live frame %s" % [tag, f.frame_id])
			bad += 1
		ids[f.frame_id] = true
	var cur := _nav.current_frame()
	var t := cur.global_transform
	if t.origin.length() > 1e-3 or absf(t.x.x - 1.0) > 1e-4 or absf(t.y.y - 1.0) > 1e-4:
		gut.p("%s: current not at identity %s" % [tag, t])
		bad += 1
	bad += _uncovered_hidden_portals(tag)
	return bad


## Hidden portals (visible_when unmet) of every live frame in the tree must show their cover,
## except the outer's holder of the current frame: the player is already inside it, and the
## ending flag (which reveals a_secret) can be cleared while there.
func _uncovered_hidden_portals(tag: String) -> int:
	var bad := 0
	for f: Frame in _tree_frames(_nav):
		for p: PortalDef in _cache.graph.get_frame(f.frame_id).portals:
			var node := f.get_portal(p.id)
			if f == _win().outer and p.id == _win().outer_portal:
				continue
			if node != null and not LiveWindow.is_visible(p) and node.content_kind() != &"cover":
				gut.p("%s: hidden %s.%s shows %s" % [tag, f.frame_id, p.id, node.content_kind()])
				bad += 1
	return bad


func _random_portal() -> StringName:
	var ps := _cache.graph.get_frame(_nav.current_id()).portals
	return ps[_rng.randi_range(0, ps.size() - 1)].id


func _run(seed_value: int, steps: int) -> int:
	_rng.seed = seed_value
	_nav.start(&"f_a")
	var bad := 0
	for i: int in range(steps):
		var r := _rng.randi_range(0, 9)
		if r <= 3:
			_nav.zoom_in(_random_portal(), _rng.randf() < 0.3)
		elif r <= 5:
			_nav.zoom_out(_rng.randf() < 0.3)
		elif r == 6:
			GameState.set_flag(SECRET, not bool(GameState.get_flag(SECRET)))
		elif r == 7:
			if _nav.begin_scrub_in(_random_portal()):
				_nav.scrub_by(_rng.randf())
				_nav.end_scrub()
		elif r == 8:
			if _nav.begin_scrub_out():
				_nav.scrub_by(-_rng.randf())
				_nav.end_scrub()
		for k: int in range(_rng.randi_range(0, 4)):
			await get_tree().process_frame
			bad += _check("seed %d step %d" % [seed_value, i])
			if bad > 0:
				return bad  # first violation is enough; later ones cascade
	while _nav.is_transitioning():
		await get_tree().process_frame
	await wait_process_frames(3)
	bad += _check("seed %d final" % seed_value)
	GameState.reset()
	return bad
