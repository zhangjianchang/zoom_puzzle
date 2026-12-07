class_name ZoomNavigator
extends Node2D
## Owns the single Camera2D, the zoom tween, re-rooting and the nav stack. Zooms through
## portals with a tweened camera, then re-roots so the current frame always sits at global
## IDENTITY. Live/snapshot/cover content and deferred instantiation live in LiveWindow.
## Tree: World -> outer Frame -> Portals/<p> -> current Frame -> Portals/<q> -> inner Frames.

signal transition_started(kind: StringName)
signal transition_finished(current: StringName)
signal loop_closed()

@export var graph: WorldGraph:
	set(value):
		graph = value
		if _win != null:
			_win.graph = value
@export var transition_duration: float = 0.75

## Snapshot provider (Task 9). Duck-typed: `request(frame_id) -> Texture2D`. Null = placeholders.
var snapshots: Node = null:
	set(value):
		snapshots = value
		if _win != null:
			_win.snapshots = value

var _camera: Camera2D
var _win: LiveWindow
var _stack := NavStack.new()
## Inner frames of the frame being zoomed out of; kept alive until the tween ends.
var _stale: Array[Frame] = []
var _transitioning := false
var _tween: Tween = null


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
	if _transitioning or _win.current == null:
		return false
	var def := graph.get_portal(_win.current_id, portal_id)
	if def == null or not _is_available(def) or _win.current.get_portal(portal_id) == null:
		return false
	var target_def := graph.get_frame(def.target)
	if target_def == null or target_def.scene == null:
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
	var entry := _resolve(_stack.pop())
	if entry.is_empty():
		return false
	var outer_id: StringName = entry[0]
	var portal_id: StringName = entry[1]
	# Known gap: if the outer's FrameDef has no scene this fails after pop(); the entry is lost.
	if not _ensure_outer(outer_id, portal_id):
		return false
	_begin(&"out")
	# Instant re-root: the outer becomes the current frame at identity, the camera jumps to
	# the matching pose, so nothing changes on screen.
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
	if instant or transition_duration <= 0.0:
		_finish_out(instant)
	else:
		_run_tween(1.0, 0.0, rect, _finish_out.bind(false))
	return true


func is_transitioning() -> bool:
	return _transitioning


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
	_transitioning = true
	transition_started.emit(kind)


func _run_tween(from: float, to: float, rect: Rect2, done: Callable) -> void:
	_tween = create_tween()
	_tween.tween_method(_set_pose.bind(rect), from, to, transition_duration) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.finished.connect(done)


func _finish_in(def: PortalDef, instant: bool) -> void:
	var pool: Array[Frame] = []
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
	var holder := old.get_portal(def.id)
	_win.world.add_child(old)
	old.transform = ZoomMath.outer_transform_for(holder.rect)
	holder.attach_live(child)
	_stack.push(old_id, def.id, def.target)
	_win.outer = old
	_win.set_outer([old_id, def.id])
	_win.current = child
	_win.current_id = def.target
	_win.apply(pool)
	_end(instant)
	if _win.current_id == graph.start:
		loop_closed.emit()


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
	if def == null or def.outer == &"":
		return []
	var outer_def := graph.get_frame(def.outer)
	if outer_def == null:
		return []
	for p: PortalDef in outer_def.portals:
		if p.target == frame_id:
			return [def.outer, p.id]
	return []


## Makes sure the outer instance for (`id`, `portal_id`) exists, instantiating synchronously.
func _ensure_outer(id: StringName, portal_id: StringName) -> bool:
	if _win.outer != null and (_win.outer_id != id or _win.outer_portal != portal_id):
		var old := _win.outer
		_win.outer = null
		LiveWindow.detach(_win.current)
		_win.world.add_child(_win.current)
		_win.current.transform = Transform2D.IDENTITY
		LiveWindow.detach(old)
		old.queue_free()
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
		_win.apply([])


func _clear_all() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	_transitioning = false
	_stale.clear()
	_stack.clear()
	_win.clear()
	_reset_camera()


func _is_available(p: PortalDef) -> bool:
	return LiveWindow.is_visible(p) and GameState.has_all(p.enabled_when)
