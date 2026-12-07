class_name ZoomNavigator
extends Node2D
## Owns the single Camera2D and the live window of frames. Zooms through portals with a
## tweened camera, then re-roots so the current frame always sits at global IDENTITY.
## Tree: World -> outer Frame -> Portals/<p> -> current Frame -> Portals/<q> -> inner Frames.

signal transition_started(kind: StringName)
signal transition_finished(current: StringName)
signal loop_closed()

@export var graph: WorldGraph
@export var transition_duration: float = 0.75

## Snapshot provider (Task 9). Duck-typed: `request(frame_id) -> Texture2D`. Null = placeholders.
var snapshots: Node = null

var _camera: Camera2D
var _world: Node2D
var _stack := NavStack.new()
var _plan: LivePlan = null
var _current: Frame = null
var _current_id: StringName = &""
var _outer: Frame = null
var _outer_id: StringName = &""
var _outer_portal: StringName = &""
## Current frame's portal id -> live inner frame.
var _inner: Dictionary[StringName, Frame] = {}
## Inner frames of the frame being zoomed out of; kept alive until the tween ends.
var _stale: Array[Frame] = []
var _transitioning := false
var _tween: Tween = null


func _init() -> void:
	_camera = Camera2D.new()
	_camera.name = "Camera2D"
	add_child(_camera)
	_world = Node2D.new()
	_world.name = "World"
	add_child(_world)
	_reset_camera()


func _ready() -> void:
	_camera.make_current()
	GameState.flag_changed.connect(_on_flag_changed)


func _process(_delta: float) -> void:
	if not _transitioning and _current != null:
		_flush_one()


func start(frame_id: StringName) -> void:
	_clear_all()
	var inst := _instantiate(frame_id)
	if inst == null:
		push_error("ZoomNavigator.start: cannot instantiate frame '%s'" % frame_id)
		return
	_current = inst
	_current_id = frame_id
	_world.add_child(inst)
	_set_outer(_default_outer(frame_id))
	_sync([])
	_flush_all()


func zoom_in(portal_id: StringName, instant: bool = false) -> bool:
	if _transitioning or _current == null:
		return false
	var def := graph.get_portal(_current_id, portal_id)
	if def == null or not _is_available(def) or _current.get_portal(portal_id) == null:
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
	if _transitioning or _current == null:
		return false
	var entry := _resolve(_stack.pop())
	if entry.is_empty():
		return false
	var outer_id: StringName = entry[0]
	var portal_id: StringName = entry[1]
	if not _ensure_outer(outer_id, portal_id):
		return false
	_begin(&"out")
	# Instant re-root: the outer becomes the current frame at identity, the camera jumps to
	# the matching pose, so nothing changes on screen.
	var rect := _outer.get_portal(portal_id).rect
	_stale.assign(_inner.values())
	_inner.clear()
	_inner[portal_id] = _current
	_current = _outer
	_current_id = outer_id
	_current.transform = Transform2D.IDENTITY
	_outer = null
	_set_outer([])
	_set_pose(1.0, rect)
	if instant or transition_duration <= 0.0:
		_finish_out(instant)
	else:
		_run_tween(1.0, 0.0, rect, _finish_out.bind(false))
	return true


func is_transitioning() -> bool:
	return _transitioning


func current_id() -> StringName:
	return _current_id


func outer_id() -> StringName:
	return _outer_id


func current_frame() -> Frame:
	return _current


func live_frame_count() -> int:
	return (1 if _current != null else 0) + (1 if _outer != null else 0) + _inner.size()


## Id of the available (visible and enabled) current-frame portal under `screen_pos`, else &"".
func portal_at_screen(screen_pos: Vector2) -> StringName:
	if _current == null or _transitioning:
		return &""
	var world_pos := get_viewport().get_canvas_transform().affine_inverse() * screen_pos
	var local := _current.to_local(world_pos)
	for p: PortalDef in graph.get_frame(_current_id).portals:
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
	var child: Frame = _inner.get(def.id, null)
	if child != null and child.frame_id != def.target:
		child = null
	for inst: Frame in _inner.values():
		if inst != child:
			pool.append(inst)
	_inner.clear()
	var old := _current
	var old_id := _current_id
	_detach(old)
	if _outer != null:
		pool.append(_outer)
		_outer = null
	if child == null:
		child = _take(pool, def.target)
	if child == null:
		child = _instantiate(def.target)
	var holder := old.get_portal(def.id)
	_world.add_child(old)
	old.transform = ZoomMath.outer_transform_for(holder.rect)
	holder.attach_live(child)
	_stack.push(old_id, def.id, def.target)
	_outer = old
	_set_outer([old_id, def.id])
	_current = child
	_current_id = def.target
	_sync(pool)
	_end(instant)
	if _current_id == graph.start:
		loop_closed.emit()


func _finish_out(instant: bool) -> void:
	var pool: Array[Frame] = _stale.duplicate()
	_stale.clear()
	_set_outer(_resolve(_stack.peek()))
	_sync(pool)
	_end(instant)


func _end(instant: bool) -> void:
	_reset_camera()
	_tween = null
	_transitioning = false
	if instant:
		_flush_all()
	transition_finished.emit(_current_id)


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
	return _default_outer(_current_id)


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


func _set_outer(entry: Array) -> void:
	_outer_id = entry[0] if not entry.is_empty() else &""
	_outer_portal = entry[1] if not entry.is_empty() else &""


## Makes sure the outer instance for (`id`, `portal_id`) exists, instantiating synchronously.
func _ensure_outer(id: StringName, portal_id: StringName) -> bool:
	if _outer != null and (_outer_id != id or _outer_portal != portal_id):
		var old := _outer
		_outer = null
		_detach(_current)
		_world.add_child(_current)
		_current.transform = Transform2D.IDENTITY
		_detach(old)
		old.queue_free()
	_set_outer([id, portal_id])
	if _outer == null:
		var inst := _instantiate(id)
		if inst == null:
			_set_outer([])
			return false
		_install_outer(inst)
	return _outer != null


## Puts `inst` under World as the outer and moves the current frame into its holding portal.
func _install_outer(inst: Frame) -> void:
	var holder := inst.get_portal(_outer_portal)
	if holder == null:
		push_error("ZoomNavigator: frame '%s' has no portal '%s'" % [_outer_id, _outer_portal])
		inst.queue_free()
		_set_outer([])
		return
	_outer = inst
	_world.add_child(inst)
	inst.transform = ZoomMath.outer_transform_for(holder.rect)
	holder.attach_live(_current)


# --- live window -----------------------------------------------------------------------------

## Re-plans the live window. Frames in `pool` (detached or not) are reused where they fit
## and freed otherwise. Never instantiates; missing live frames are left for _flush_one().
func _sync(pool: Array[Frame]) -> void:
	_plan = LivePlanner.plan(graph, _current_id, _outer_id, _outer_portal, _is_visible)
	for pid: StringName in _inner.keys():
		var inst: Frame = _inner[pid]
		if _plan.live_inner.get(pid, &"") != inst.frame_id:
			_inner.erase(pid)
			pool.append(inst)
	for pid: StringName in _plan.live_inner:
		if not _inner.has(pid) and _current.get_portal(pid) != null:
			var inst := _take(pool, _plan.live_inner[pid])
			if inst != null:
				_attach_inner(pid, inst)
	if _outer == null and _outer_id != &"":
		var inst := _take(pool, _outer_id)
		if inst != null:
			_install_outer(inst)
	for inst: Frame in pool:
		_detach(inst)
		inst.queue_free()
	_refresh_fills()


## Instantiates at most one missing live frame (inner slots first, then the outer).
func _flush_one() -> bool:
	for pid: StringName in _plan.live_inner:
		if _inner.has(pid) or _current.get_portal(pid) == null:
			continue
		var inst := _instantiate(_plan.live_inner[pid])
		if inst != null:
			_attach_inner(pid, inst)
			_fill_frame(inst, &"")
			return true
	if _outer == null and _outer_id != &"":
		var inst := _instantiate(_outer_id)
		if inst != null:
			_install_outer(inst)
			if _outer != null:
				_fill_frame(_outer, _outer_portal)
			return true
	return false


func _flush_all() -> void:
	while _flush_one():
		pass


func _attach_inner(pid: StringName, inst: Frame) -> void:
	_current.get_portal(pid).attach_live(inst)
	_inner[pid] = inst


## Snapshots/covers for every portal not showing a live frame; only current is interactive.
func _refresh_fills() -> void:
	for p: PortalDef in graph.get_frame(_current_id).portals:
		var node := _current.get_portal(p.id)
		if node == null or _inner.has(p.id):
			continue
		if _plan.hidden.has(p.id):
			node.show_cover(p.cover)
		else:
			node.attach_snapshot(_snapshot(p.target))
	for inst: Frame in _inner.values():
		_fill_frame(inst, &"")
		inst.set_interactive(false)
	if _outer != null:
		_fill_frame(_outer, _outer_portal)
		_outer.set_interactive(false)
	_current.set_interactive(true)


## Visible portals of `frame` (except `skip`) show snapshots, hidden ones their cover.
func _fill_frame(frame: Frame, skip: StringName) -> void:
	var def := graph.get_frame(frame.frame_id)
	if def == null:
		return
	for p: PortalDef in def.portals:
		var node := frame.get_portal(p.id)
		if p.id == skip or node == null:
			continue
		if _is_visible(p):
			node.attach_snapshot(_snapshot(p.target))
		else:
			node.show_cover(p.cover)


func _on_flag_changed(_key: StringName, _value: Variant) -> void:
	# Mid-transition changes are picked up by the _sync() at the end of the transition.
	if _current != null and not _transitioning:
		_sync([])


# --- helpers ---------------------------------------------------------------------------------

func _instantiate(frame_id: StringName) -> Frame:
	var def := graph.get_frame(frame_id)
	if def == null or def.scene == null:
		return null
	var node := def.scene.instantiate()
	var inst := node as Frame
	if inst == null:
		node.free()
		return null
	inst.frame_id = frame_id
	inst.set_interactive(false)
	return inst


## Removes and returns the first frame in `pool` with `frame_id`, detached from its parent.
func _take(pool: Array[Frame], frame_id: StringName) -> Frame:
	for i: int in range(pool.size()):
		if pool[i].frame_id == frame_id:
			var inst := pool[i]
			pool.remove_at(i)
			_detach(inst)
			return inst
	return null


func _detach(node: Node) -> void:
	var parent := node.get_parent()
	if parent is ZoomPortal:
		(parent as ZoomPortal).detach_content()
	elif parent != null:
		parent.remove_child(node)


func _clear_all() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null
	_transitioning = false
	for c: Node in _world.get_children():
		_world.remove_child(c)
		c.queue_free()
	_current = null
	_outer = null
	_inner.clear()
	_stale.clear()
	_stack.clear()
	_set_outer([])
	_current_id = &""
	_reset_camera()


func _snapshot(frame_id: StringName) -> Texture2D:
	if snapshots == null:
		return null
	return snapshots.call(&"request", frame_id) as Texture2D


func _is_visible(p: PortalDef) -> bool:
	return GameState.has_all(p.visible_when)


func _is_available(p: PortalDef) -> bool:
	return _is_visible(p) and GameState.has_all(p.enabled_when)
