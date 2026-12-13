class_name HintRoute
extends RefCounted
## Finds the first step from one frame toward another: a portal id, or OUT (zoom out).

const OUT := &"<out>"


## Breadth first. Each frame's edges: enterable portals in `portals` order, then the way out.
## The start frame's way out is `from_outer` (empty: none); other frames use FrameDef.outer
## when `outer_when` holds. Returns &"" when from == to or `to` is unreachable.
static func first_step(graph: WorldGraph, from: StringName, to: StringName, from_outer: StringName) -> StringName:
	if from == to or graph == null:
		return &""
	var first: Dictionary = {from: &""}
	var queue: Array[StringName] = [from]
	while not queue.is_empty():
		var id: StringName = queue.pop_front()
		var f := graph.get_frame(id)
		if f == null:
			continue
		var edges: Array[Array] = []  # [step, target]
		for p: PortalDef in f.portals:
			if GameState.has_all(p.visible_when) and GameState.has_all(p.enabled_when):
				edges.append([p.id, p.target])
		var out_id: StringName = &""
		if id == from:
			out_id = from_outer
		elif f.outer != &"" and GameState.has_all(f.outer_when):
			out_id = f.outer
		if out_id != &"":
			edges.append([OUT, out_id])
		for e: Array in edges:
			var target: StringName = e[1]
			if first.has(target):
				continue
			var step: StringName = e[0] if id == from else (first[id] as StringName)
			if target == to:
				return step
			first[target] = step
			queue.append(target)
	return &""
