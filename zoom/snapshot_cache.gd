class_name SnapshotCache
extends Node
## Small rendered snapshots of frames, for portals that are too deep (or would duplicate a
## live frame) to show a live instance. Each entry ping-pongs two SubViewports: a job renders
## a fresh instance of the frame into the back buffer, its portals filled with the FRONT
## textures of their targets (possibly its own), then swaps. Recursion therefore deepens by
## one level per render; invalidate_all() schedules REFRESH_PASSES rounds over every entry.
## At most one job starts per process frame, and none while paused: ZoomNavigator pauses
## the cache for every transition so instantiation and renders happen in idle frames only.

## Emitted after an entry's buffers swap: textures from earlier request() calls for this
## frame now show the back buffer, so holders must re-request.
signal snapshot_updated(frame_id: StringName)

const REFRESH_PASSES := 3

enum _PostDraw { UNKNOWN, SIGNAL, FALLBACK }


class Entry:
	extends RefCounted
	var viewports: Array[SubViewport] = []
	var front: int = 0

	func front_texture() -> Texture2D:
		return viewports[front].get_texture()

	func back() -> SubViewport:
		return viewports[1 - front]


@export var graph: WorldGraph

var _entries: Dictionary[StringName, Entry] = {}
## Frame ids waiting to be rendered, in order (duplicates allowed: one per pass).
var _queue: Array[StringName] = []
## Set when a new entry appears: its holders were rendered against a blank front, so once
## the queue drains every entry gets a refresh.
var _needs_refresh := false
# In-flight job (at most one).
var _job_id: StringName = &""
var _job_inst: Frame = null
var _job_frame: int = -1
var _last_start_frame: int = -1
## Whether RenderingServer.frame_post_draw fires here (headless never draws, so it never
## does). Latched to FALLBACK the first time a job waits a whole frame without it (jobs then
## finish one process frame later); any later frame_post_draw switches back to SIGNAL.
var _post_draw := _PostDraw.UNKNOWN
## While set no job starts; requests and invalidations still queue. A job already in flight
## still finishes (its instantiation and render happened before the pause).
var _paused := false


func _enter_tree() -> void:
	if not GameState.flag_changed.is_connected(_on_flag_changed):
		GameState.flag_changed.connect(_on_flag_changed)
	if not RenderingServer.frame_post_draw.is_connected(_on_frame_post_draw):
		RenderingServer.frame_post_draw.connect(_on_frame_post_draw)


func _exit_tree() -> void:
	if GameState.flag_changed.is_connected(_on_flag_changed):
		GameState.flag_changed.disconnect(_on_flag_changed)
	if RenderingServer.frame_post_draw.is_connected(_on_frame_post_draw):
		RenderingServer.frame_post_draw.disconnect(_on_frame_post_draw)


func _process(_delta: float) -> void:
	var frame := Engine.get_process_frames()
	if _job_id != &"" and frame > _job_frame and _post_draw != _PostDraw.SIGNAL:
		# A whole frame passed without frame_post_draw: no real drawing here.
		_post_draw = _PostDraw.FALLBACK
		_finish_job()
	if _job_id == &"" and frame != _last_start_frame and not _paused:
		_start_next_job(frame)


## The frame's current front texture (blank until its first render). Creates the entry and
## schedules a render if it does not exist. Null for unknown frames.
func request(frame_id: StringName) -> Texture2D:
	var entry: Entry = _entries.get(frame_id, null)
	if entry == null:
		entry = _create_entry(frame_id)
		if entry == null:
			return null
	return entry.front_texture()


## Pauses (true) or resumes (false) starting jobs. Queued jobs run after the resume.
func set_paused(value: bool) -> void:
	_paused = value


func is_paused() -> bool:
	return _paused


## Marks every entry for re-render: REFRESH_PASSES rounds over all entries.
func invalidate_all() -> void:
	_needs_refresh = false
	_queue.clear()
	for i: int in range(REFRESH_PASSES):
		_queue.append_array(_entries.keys())


## Jobs still to start (queued renders plus a scheduled refresh), excluding one in flight.
func pending_jobs() -> int:
	return _queue.size() + (REFRESH_PASSES * _entries.size() if _needs_refresh else 0)


func entry_count() -> int:
	return _entries.size()


func _create_entry(frame_id: StringName) -> Entry:
	if graph == null:
		return null
	var def := graph.get_frame(frame_id)
	if def == null or def.scene == null:
		return null
	var entry := Entry.new()
	for i: int in range(2):
		var vp := SubViewport.new()
		vp.name = "%s_%d" % [frame_id, i]
		vp.size = ZoomConst.SNAPSHOT_SIZE
		vp.transparent_bg = false
		vp.disable_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(vp)
		entry.viewports.append(vp)
	_entries[frame_id] = entry
	_queue.append(frame_id)
	_needs_refresh = true
	return entry


func _start_next_job(frame: int) -> void:
	if _queue.is_empty():
		if not _needs_refresh:
			return
		invalidate_all()
	var frame_id: StringName = _queue.pop_front()
	var entry: Entry = _entries[frame_id]
	var def := graph.get_frame(frame_id)
	var inst := def.scene.instantiate() as Frame
	if inst == null:
		push_error("SnapshotCache: scene of frame '%s' has no Frame root" % frame_id)
		return
	_last_start_frame = frame
	inst.frame_id = frame_id
	inst.set_interactive(false)
	inst.scale = Vector2.ONE * (float(ZoomConst.SNAPSHOT_SIZE.x) / ZoomConst.FRAME_SIZE.x)
	var back := entry.back()
	back.add_child(inst)
	# Fill after entering the tree; request() may create entries (and the target may be
	# this very frame: its FRONT texture is used, never the back buffer being rendered).
	for p: PortalDef in def.portals:
		var node := inst.get_portal(p.id)
		if node == null:
			continue
		if LiveWindow.is_visible(p):
			node.attach_snapshot(request(p.target))
		else:
			node.show_cover(p.cover)
	back.render_target_update_mode = SubViewport.UPDATE_ONCE
	_job_id = frame_id
	_job_inst = inst
	_job_frame = frame


func _on_frame_post_draw() -> void:
	# Any real draw (re)enables signal mode, even after a fallback was latched.
	_post_draw = _PostDraw.SIGNAL
	if _job_id != &"":
		_finish_job()


func _finish_job() -> void:
	var frame_id := _job_id
	var inst := _job_inst
	_job_id = &""
	_job_inst = null
	var entry: Entry = _entries.get(frame_id, null)
	if is_instance_valid(inst):
		inst.queue_free()
	if entry == null:
		return
	entry.front = 1 - entry.front
	snapshot_updated.emit(frame_id)


func _on_flag_changed(_key: StringName, _value: Variant) -> void:
	invalidate_all()
