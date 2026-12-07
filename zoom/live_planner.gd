class_name LivePlanner
extends RefCounted
## Decides live vs snapshot vs hidden portals. Priority: current > outer > inner.


## `is_visible` has signature `func(p: PortalDef) -> bool`.
static func plan(graph: WorldGraph, current: StringName, outer: StringName, outer_portal: StringName, is_visible: Callable) -> LivePlan:
	var result := LivePlan.new()
	var cur_def := graph.get_frame(current)
	var outer_def := graph.get_frame(outer) if outer != &"" else null

	# A frame id may appear only once in the live set.
	var claimed: Array[StringName] = [current]
	if outer_def != null:
		claimed.append(outer)

	if cur_def != null:
		for p: PortalDef in cur_def.portals:
			if not bool(is_visible.call(p)):
				result.hidden.append(p.id)
			elif claimed.has(p.target):
				result.snapshot_inner[p.id] = p.target
				_add_snapshot(result, p.target)
			else:
				claimed.append(p.target)
				result.live_inner[p.id] = p.target

	if outer_def != null:
		for p: PortalDef in outer_def.portals:
			if p.id == outer_portal or not bool(is_visible.call(p)):
				continue
			result.outer_snapshots[p.id] = p.target
			_add_snapshot(result, p.target)

	# Targets of each live inner frame's visible portals are snapshots.
	for portal_id: StringName in result.live_inner:
		var inner_def := graph.get_frame(result.live_inner[portal_id])
		if inner_def == null:
			continue
		for p: PortalDef in inner_def.portals:
			if bool(is_visible.call(p)):
				_add_snapshot(result, p.target)
	return result


static func _add_snapshot(result: LivePlan, frame_id: StringName) -> void:
	if not result.snapshot_frames.has(frame_id):
		result.snapshot_frames.append(frame_id)
