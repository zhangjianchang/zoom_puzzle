class_name ZoomNavigator
extends Node2D
## Owns the single Camera2D, the zoom tween, re-rooting and the nav stack. Zooms through
## portals with a tweened camera, then re-roots so the current frame always sits at global
## IDENTITY. Live/snapshot/cover content and deferred instantiation live in LiveWindow.
## Tree: World -> outer Frame -> Portals/<p> -> current Frame -> Portals/<q> -> inner Frames.

signal transition_started(kind: StringName)
signal transition_finished(current: StringName)
signal loop_closed()
## Zoom-out was requested at a root frame (no outer); the camera plays a small bounce instead.
signal zoom_out_blocked()

enum InputMode { CLICK, SCRUB }

@export var graph: WorldGraph:
	set(value):
		graph = value
		if _win != null:
			_win.graph = value
@export var transition_duration: float = 0.75

## Snapshot provider for portals without a live frame. Null = placeholder fills. Paused for
## the length of every transition (snapshot jobs instantiate and render: idle frames only).
@export var snapshots: SnapshotCache = null:
	set(value):
		if _transitioning and snapshots != null:
			snapshots.set_paused(false)
		snapshots = value
		if _transitioning and snapshots != null:
			snapshots.set_paused(true)
		if _win != null:
			_win.snapshots = value

var _camera: Camera2D
var _win: LiveWindow
var _stack := NavStack.new()
## Inner frames of the frame being zoomed out of; kept alive until the tween ends.
var _stale: Array[Frame] = []
var _transitioning := false
var _tween: Tween = null
var _bounce: Tween = null
var _scrub := ScrubState.new()
## Raw entry popped by the scrub-out re-root ([] when the stack was empty); restored on spring-back.
var _popped: Array = []

var input_mode: InputMode = InputMode.CLICK


func _init() -> void:
	_camera = Camera2D.new()
	_camera.name = "Camera2D"
	add_child(_camera)
	var world := Node2D.new()
	world.name = "World"
	add_child(world)
	_win = LiveWindow.new(world)
	_win.graph = graph
	_win.snapshots = snapshots
	_reset_camera()


func _ready() -> void:
	_camera.make_current()
	GameState.flag_changed.connect(_on_flag_changed)


func _exit_tree() -> void:
	_set_cache_paused(false)  # never leave a shared cache paused by an unfinished transition


func _process(_delta: float) -> void:
	if not _transitioning:
		_win.flush_one()


func start(frame_id: StringName) -> void:
	_clear_all()
	var inst := _win.instantiate(frame_id)
	if inst == null:
		push_error("ZoomNavigator.start: cannot instantiate frame '%s'" % frame_id)
		return
	_win.current = inst
	_win.current_id = frame_id
	_win.world.add_child(inst)
	_win.set_outer(_default_outer(frame_id))
	_win.apply([])
	_win.flush_all()


func zoom_in(portal_id: StringName, instant: bool = false) -> bool:
	var def := _in_def(portal_id)
	if def == null:
		return false
	_begin(&"in")
	if instant or transition_duration <= 0.0:
		_finish_in(def, instant)
	else:
		_run_tween(0.0, 1.0, def.rect, _finish_in.bind(def, false))
	return true


func zoom_out(instant: bool = false) -> bool:
	if _transitioning or _win.current == null:
		return false
	var def := _reroot_out()
	if def == null:
		_play_bounce()
		return false
	_begin(&"out")
	if instant or transition_duration <= 0.0:
		_finish_out(instant)
	else:
		_run_tween(1.0, 0.0, def.rect, _finish_out.bind(false))
	return true


# --- scrub (wheel-driven zoom; t is driven by hand, end_scrub animates the rest) ----------------

func begin_scrub_in(portal_id: StringName) -> bool:
	var def := _in_def(portal_id)
	if def == null:
		return false
	_begin(&"in")
	_scrub.begin(&"in", def, 0.0)
	return true


func begin_scrub_out() -> bool:
	if _transitioning or _win.current == null:
		return false
	var def := _reroot_out()
	if def == null:
		_play_bounce()
		return false
	_begin(&"out")
	_scrub.begin(&"out", def, 1.0)
	return true


## Positive delta always moves toward the inner frame (t = 1).
func scrub_by(delta: float) -> void:
	if _scrub.active:
		_scrub.nudge(delta)
		_set_pose(_scrub.t, _scrub.def.rect)


func is_scrubbing() -> bool:
	return _scrub.active


func end_scrub() -> void:
	if not _scrub.active:
		return
	var def := _scrub.def
	var commit := _scrub.commits()
	var done: Callable
	if _scrub.kind == &"in":
		done = _finish_in.bind(def, false) if commit else _spring_back_in
	else:
		done = _finish_out.bind(false) if commit else _undo_reroot_out.bind(def)
	var from := _scrub.t
	var to := _scrub.target()
	_scrub.active = false
	var duration := absf(to - from) * transition_duration
	if duration <= 0.0:
		_set_pose(to, def.rect)
		done.call()
	else:
		_run_tween(from, to, def.rect, done, duration)


## Number of entries on the nav stack.
func nav_depth() -> int:
	return _stack.size()


func is_transitioning() -> bool:
	return _transitioning


func is_bouncing() -> bool:
	return _bounce != null and _bounce.is_valid()


func current_id() -> StringName:
	return _win.current_id


func outer_id() -> StringName:
	return _win.outer_id


func current_frame() -> Frame:
	return _win.current


func live_frame_count() -> int:
	return _win.live_frame_count()


## Id of the available (visible and enabled) current-frame portal under `screen_pos`, else &"".
func portal_at_screen(screen_pos: Vector2) -> StringName:
	if _win.current == null or _transitioning:
		return &""
	var world_pos := get_viewport().get_canvas_transform().affine_inverse() * screen_pos
	var local := _win.current.to_local(world_pos)
	for p: PortalDef in graph.get_frame(_win.current_id).portals:
		if p.rect.has_point(local) and _is_available(p):
			return p.id
	return &""


# --- transitions -------------------------------------------------------------------------

func _begin(kind: StringName) -> void:
	_stop_bounce()
	_transitioning = true
	_set_cache_paused(true)
	# Freeze input (cancels held drags); every exit path ends in apply(), which re-enables current.
	if _win.current != null:
		_win.current.set_interactive(false)
	for inst: Frame in _win.inner.values():
		inst.set_interactive(false)
	transition_started.emit(kind)


## Root-frame feedback: zoom in a hair and back. Leaves transition state and the cache alone.
func _play_bounce() -> void:
	zoom_out_blocked.emit()
	if is_bouncing():
		return
	var peak := Vector2.ONE * ZoomConst.BOUNCE_ZOOM
	_bounce = create_tween()
	_bounce.tween_property(_camera, "zoom", peak, ZoomConst.BOUNCE_SEC * 0.5) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_bounce.tween_property(_camera, "zoom", Vector2.ONE, ZoomConst.BOUNCE_SEC * 0.5) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_bounce.finished.connect(_end_bounce)


func _end_bounce() -> void:
	_bounce = null
	_reset_camera()


func _stop_bounce() -> void:
	if _bounce == null:
		return
	_bounce.kill()
	_bounce = null
	_reset_camera()


func _run_tween(from: float, to: float, rect: Rect2, done: Callable, duration: float = -1.0) -> void:
	_tween = create_tween()
	_tween.tween_method(_set_pose.bind(rect), from, to, transition_duration if duration < 0.0 else duration) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.finished.connect(done)


func _finish_in(def: PortalDef, instant: bool, undo: bool = false) -> void:
	var pool: Array[Frame] = []
	if undo:
		# Scrub-out spring-back: the re-entered frame's old inner frames are still attached to
		# its portals; pool them so apply() reuses them instead of re-instantiating.
		pool.append_array(_stale)
		_stale.clear()
	var child: Frame = _win.inner.get(def.id, null)
	if child != null and child.frame_id != def.target:
		child = null
	for inst: Frame in _win.inner.values():
		if inst != child:
			pool.append(inst)
	_win.inner.clear()
	var old := _win.current
	var old_id := _win.current_id
	LiveWindow.detach(old)
	if _win.outer != null:
		pool.append(_win.outer)
		_win.outer = null
	if child == null:
		child = _win.take(pool, def.target)
	if child == null:
		child = _win.instantiate(def.target)
	if undo:
		_stack.restore(_popped)
	else:
		_stack.push(old_id, def.id, def.target)
	var top := _stack.peek()
	if top == [old_id, def.id]:
		var holder := old.get_portal(def.id)
		_win.world.add_child(old)
		old.transform = ZoomMath.outer_transform_for(holder.rect)
		holder.attach_live(child)
		_win.outer = old
		_win.set_outer(top)
	else:
		# The top entry is not [old_id, def.id] in two cases: (a) entering a frame already on
		# the path truncated the stack, so the outer is the path's previous frame, not the
		# frame we just left; (b) a scrub-out spring-back from an empty stack (undo with
		# nothing popped). An empty stack falls back to the default outer.
		LiveWindow.detach(child)
		_win.world.add_child(child)
		child.transform = Transform2D.IDENTITY
		pool.append(old)
		_win.set_outer(top if not top.is_empty() else _default_outer(def.target))
	_win.current = child
	_win.current_id = def.target
	_win.apply(pool)
	_end(instant)
	if _win.current_id == graph.start and not undo:
		loop_closed.emit()


## Validates a zoom-in through `portal_id`; returns its def, or null when not allowed now.
func _in_def(portal_id: StringName) -> PortalDef:
	if _transitioning or _win.current == null:
		return null
	var def := graph.get_portal(_win.current_id, portal_id)
	if def == null or not _is_available(def) or _win.current.get_portal(portal_id) == null:
		return null
	var target_def := graph.get_frame(def.target)
	if target_def == null or target_def.scene == null:
		return null
	return def


## Instant re-root for zoom-out: the outer becomes the current frame at identity and the
## camera jumps to the matching pose (t=1), so nothing changes on screen. Returns the outer's
## portal def toward the old current frame, or null when there is no (usable) outer.
func _reroot_out() -> PortalDef:
	_popped = _stack.pop()
	var entry := _resolve(_popped)
	if entry.is_empty():
		return null
	var outer_id: StringName = entry[0]
	var portal_id: StringName = entry[1]
	# Known gap: if the outer's FrameDef has no scene this fails after pop(); the entry is lost.
	if not _ensure_outer(outer_id, portal_id):
		return null
	var rect := _win.outer.get_portal(portal_id).rect
	_stale.assign(_win.inner.values())
	_win.inner.clear()
	_win.inner[portal_id] = _win.current
	_win.current = _win.outer
	_win.current_id = outer_id
	_win.current.transform = Transform2D.IDENTITY
	_win.outer = null
	_win.set_outer([])
	_set_pose(1.0, rect)
	return graph.get_portal(outer_id, portal_id)


## Scrub-in spring-back: nothing was re-rooted, but flag changes made meanwhile need applying.
func _spring_back_in() -> void:
	_win.apply([])
	_end(false)


## Scrub-out spring-back: re-enter the frame the early re-root left, restoring the outer and
## the exact popped nav stack entry (nothing when it was empty); no loop signal.
func _undo_reroot_out(def: PortalDef) -> void:
	_finish_in(def, false, true)


func _finish_out(instant: bool) -> void:
	var pool: Array[Frame] = _stale.duplicate()
	_stale.clear()
	_win.set_outer(_resolve(_stack.peek()))
	_win.apply(pool)
	_end(instant)


func _end(instant: bool) -> void:
	_reset_camera()
	_tween = null
	_transitioning = false
	_set_cache_paused(false)
	if instant:
		_win.flush_all()
	transition_finished.emit(_win.current_id)


func _set_pose(t: float, rect: Rect2) -> void:
	var pose := ZoomMath.camera_at(t, rect)
	_camera.position = pose.position
	_camera.zoom = Vector2(pose.zoom, pose.zoom)


func _reset_camera() -> void:
	_camera.position = ZoomConst.FRAME_SIZE * 0.5
	_camera.zoom = Vector2.ONE


# --- outer resolution ----------------------------------------------------------------------

## Returns `entry` ([outer_frame, portal_id]) if it names an existing portal, else the
## current frame's FrameDef.outer with its first portal targeting the current frame, else [].
func _resolve(entry: Array) -> Array:
	if not entry.is_empty() and graph.get_portal(entry[0], entry[1]) != null:
		return entry
	return _default_outer(_win.current_id)


func _default_outer(frame_id: StringName) -> Array:
	var def := graph.get_frame(frame_id)
	if def == null or def.outer == &"" or not GameState.has_all(def.outer_when):
		return []
	var outer_def := graph.get_frame(def.outer)
	if outer_def == null:
		return []
	for p: PortalDef in outer_def.portals:
		if p.target == frame_id:
			return [def.outer, p.id]
	return []


## Frees the outer instance (if any), putting the current frame back under the world at identity.
func _drop_outer() -> void:
	if _win.outer == null:
		return
	var old := _win.outer
	_win.outer = null
	LiveWindow.detach(_win.current)
	_win.world.add_child(_win.current)
	_win.current.transform = Transform2D.IDENTITY
	LiveWindow.detach(old)
	old.queue_free()


## Makes sure the outer instance for (`id`, `portal_id`) exists, instantiating synchronously.
func _ensure_outer(id: StringName, portal_id: StringName) -> bool:
	if _win.outer != null and (_win.outer_id != id or _win.outer_portal != portal_id):
		_drop_outer()
	_win.set_outer([id, portal_id])
	if _win.outer == null:
		var inst := _win.instantiate(id)
		if inst == null:
			_win.set_outer([])
			return false
		_win.install_outer(inst)
	return _win.outer != null


# --- misc --------------------------------------------------------------------------------------

func _on_flag_changed(_key: StringName, _value: Variant) -> void:
	# Mid-transition changes are picked up by the apply() at the end of the transition.
	if _win.current != null and not _transitioning:
		if _stack.size() == 0:
			_sync_default_outer()
		_win.apply([])


## At an empty nav stack the outer is the current frame's default outer, which may depend on
## flags. Swaps it when it changed; the new instance is created by the following apply/flush.
func _sync_default_outer() -> void:
	var entry := _default_outer(_win.current_id)
	var old: Array = [] if _win.outer_id == &"" else [_win.outer_id, _win.outer_portal]
	if entry == old:
		return
	_drop_outer()
	_win.set_outer(entry)


func _clear_all() -> void:
	_stop_bounce()
	if _tween != null:
		_tween.kill()
		_tween = null
	_transitioning = false
	_set_cache_paused(false)
	_stale.clear()
	_scrub.active = false
	_stack.clear()
	_win.clear()
	_reset_camera()


func _set_cache_paused(value: bool) -> void:
	if snapshots != null:
		snapshots.set_paused(value)


func _is_available(p: PortalDef) -> bool:
	return LiveWindow.is_visible(p) and GameState.has_all(p.enabled_when)
