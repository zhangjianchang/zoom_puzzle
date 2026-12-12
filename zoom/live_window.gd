class_name LiveWindow
extends RefCounted
## The live window of frames: outer, current and the current frame's live inner frames.
## Assigns live / snapshot / cover content per LivePlan and instantiates missing live frames
## (the pending queue: planned live slots without an instance) one per flush_one() call.
## ZoomNavigator owns re-rooting: it rewires the slot state below, then calls apply().

var graph: WorldGraph
## Snapshot provider. Null = placeholders. Its snapshot_updated triggers refresh_snapshots().
var snapshots: SnapshotCache = null:
	set(value):
		if snapshots != null and snapshots.snapshot_updated.is_connected(refresh_snapshots):
			snapshots.snapshot_updated.disconnect(refresh_snapshots)
		snapshots = value
		if snapshots != null:
			snapshots.snapshot_updated.connect(refresh_snapshots)
## Parent of the top frame (the outer, or the current frame when there is no outer instance).
var world: Node2D

# Slot state (rewired by ZoomNavigator while re-rooting).
var current: Frame = null
var current_id: StringName = &""
var outer: Frame = null
var outer_id: StringName = &""
var outer_portal: StringName = &""
## Current frame's portal id -> live inner frame.
var inner: Dictionary[StringName, Frame] = {}

var _plan: LivePlan = null
## Current frame id `_plan` was built for. ZoomNavigator re-roots (zoom-out) before the
## apply() that re-plans, so in between the slots no longer match `_plan`.
var _plan_current: StringName = &""


func _init(p_world: Node2D) -> void:
	world = p_world


func live_frame_count() -> int:
	return (1 if current != null else 0) + (1 if outer != null else 0) + inner.size()


## Sets the logical outer from [outer_frame, portal_id], or clears it for [].
func set_outer(entry: Array) -> void:
	outer_id = entry[0] if not entry.is_empty() else &""
	outer_portal = entry[1] if not entry.is_empty() else &""


## Re-plans the live window. Frames in `pool` (detached or not) are reused where they fit
## and freed otherwise. Never instantiates; missing live frames are left for flush_one().
func apply(pool: Array[Frame]) -> void:
	_plan = LivePlanner.plan(graph, current_id, outer_id, outer_portal, is_visible)
	_plan_current = current_id
	for pid: StringName in inner.keys():
		var inst: Frame = inner[pid]
		if _plan.live_inner.get(pid, &"") != inst.frame_id:
			inner.erase(pid)
			pool.append(inst)
	for pid: StringName in _plan.live_inner:
		if not inner.has(pid) and current.get_portal(pid) != null:
			var inst := take(pool, _plan.live_inner[pid])
			if inst != null:
				_attach_inner(pid, inst)
	if outer == null and outer_id != &"":
		var inst := take(pool, outer_id)
		if inst != null:
			install_outer(inst)
	for inst: Frame in pool:
		detach(inst)
		inst.queue_free()
	_refresh_fills()
	_apply_light_slots()


## Instantiates at most one missing live frame (inner slots first, then the outer).
func flush_one() -> bool:
	if current == null or _plan == null:
		return false
	for pid: StringName in _plan.live_inner:
		if inner.has(pid) or current.get_portal(pid) == null:
			continue
		var inst := instantiate(_plan.live_inner[pid])
		if inst != null:
			_attach_inner(pid, inst)
			_fill_frame(inst, &"")
			_apply_light_slots()
			return true
	if outer == null and outer_id != &"":
		var inst := instantiate(outer_id)
		if inst != null:
			install_outer(inst)
			if outer != null:
				_fill_frame(outer, outer_portal)
			_apply_light_slots()
			return true
	return false


func flush_all() -> void:
	while flush_one():
		pass


## Puts `inst` under the world as the outer and moves the current frame into its holding portal.
func install_outer(inst: Frame) -> void:
	var holder := inst.get_portal(outer_portal)
	if holder == null:
		push_error("LiveWindow: frame '%s' has no portal '%s'" % [outer_id, outer_portal])
		inst.queue_free()
		set_outer([])
		return
	outer = inst
	world.add_child(inst)
	inst.transform = ZoomMath.outer_transform_for(holder.rect)
	holder.attach_live(current)


## Frees every frame and resets the slot state.
func clear() -> void:
	for c: Node in world.get_children():
		world.remove_child(c)
		c.queue_free()
	current = null
	current_id = &""
	outer = null
	inner.clear()
	set_outer([])
	_plan = null
	_plan_current = &""


func instantiate(frame_id: StringName) -> Frame:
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
func take(pool: Array[Frame], frame_id: StringName) -> Frame:
	for i: int in range(pool.size()):
		if pool[i].frame_id == frame_id:
			var inst := pool[i]
			pool.remove_at(i)
			detach(inst)
			return inst
	return null


static func detach(node: Node) -> void:
	var parent := node.get_parent()
	if parent is ZoomPortal:
		(parent as ZoomPortal).detach_content()
	elif parent != null:
		parent.remove_child(node)


static func is_visible(p: PortalDef) -> bool:
	return GameState.has_all(p.visible_when)


## outer -> OUTER, current -> CURRENT, live inner frames -> INNER_0 + index of their portal
## in the current frame's FrameDef.portals (stable, at most 3).
func _apply_light_slots() -> void:
	if current == null:
		return
	LightSlots.apply(current, LightSlots.CURRENT)
	if outer != null:
		LightSlots.apply(outer, LightSlots.OUTER)
	var portals := graph.get_frame(current_id).portals
	for i: int in range(portals.size()):
		var inst: Frame = inner.get(portals[i].id)
		if inst != null:
			LightSlots.apply(inst, LightSlots.INNER_0 + i)


func _attach_inner(pid: StringName, inst: Frame) -> void:
	current.get_portal(pid).attach_live(inst)
	inner[pid] = inst


## Targeted refresh after SnapshotCache swapped `frame_id`'s buffers: re-assigns only the
## snapshot fills showing `frame_id` (the texture they hold is now the back buffer).
## A no-op while the slots are re-rooted and no longer match `_plan` (mid zoom-out): the
## apply() that ends the transition re-fills everything anyway.
func refresh_snapshots(frame_id: StringName) -> void:
	if current == null or _plan == null or _plan_current != current_id:
		return
	_fill_current(frame_id)
	for inst: Frame in inner.values():
		_fill_frame(inst, &"", frame_id)
	if outer != null:
		_fill_frame(outer, outer_portal, frame_id)


## Snapshots/covers for every portal not showing a live frame; only current is interactive.
func _refresh_fills() -> void:
	_fill_current(&"")
	for inst: Frame in inner.values():
		_fill_frame(inst, &"")
		inst.set_interactive(false)
	if outer != null:
		_fill_frame(outer, outer_portal)
		outer.set_interactive(false)
	current.set_interactive(true)


## Current-frame portals without a live frame: cover if hidden, else snapshot. A non-empty
## `only_target` restricts this to visible portals leading to that frame. Never replaces
## live content (that would free a frame someone still holds).
func _fill_current(only_target: StringName) -> void:
	for p: PortalDef in graph.get_frame(current_id).portals:
		var node := current.get_portal(p.id)
		if node == null or inner.has(p.id) or node.content_kind() == &"live":
			continue
		if _plan.hidden.has(p.id):
			if only_target == &"":
				_show_hidden(node, p)
		elif only_target == &"" or p.target == only_target:
			node.attach_snapshot(_snapshot(p.target))


## Visible portals of `frame` (except `skip`) show snapshots, hidden ones their cover.
## A non-empty `only_target` restricts this to visible portals leading to that frame.
## Never replaces live content (that would free a frame someone still holds).
func _fill_frame(frame: Frame, skip: StringName, only_target: StringName = &"") -> void:
	var def := graph.get_frame(frame.frame_id)
	if def == null:
		return
	for p: PortalDef in def.portals:
		var node := frame.get_portal(p.id)
		if p.id == skip or node == null or node.content_kind() == &"live":
			continue
		if only_target != &"" and (p.target != only_target or not is_visible(p)):
			continue
		if is_visible(p):
			node.attach_snapshot(_snapshot(p.target))
		else:
			_show_hidden(node, p)


## What a hidden portal shows: its cover, or nothing when it is bare while hidden.
func _show_hidden(node: ZoomPortal, p: PortalDef) -> void:
	if p.bare_when_hidden:
		node.clear()
	else:
		node.show_cover(p.cover)


func _snapshot(frame_id: StringName) -> Texture2D:
	if snapshots == null:
		return null
	return snapshots.request(frame_id)
