class_name Frame
extends Node2D
## Root of a frame scene. Fixed children: Art/Back, Art/Front, Interactables, Portals.

@export var frame_id: StringName


func get_portal(id: StringName) -> ZoomPortal:
	for p: ZoomPortal in portals():
		if p.portal_id == id:
			return p
	return null


func portals() -> Array[ZoomPortal]:
	var result: Array[ZoomPortal] = []
	var holder := get_node_or_null("Portals")
	if holder == null:
		return result
	for c: Node in holder.get_children():
		if c is ZoomPortal:
			result.append(c as ZoomPortal)
	return result


## Enables or disables input/processing for everything under Interactables.
func set_interactive(on: bool) -> void:
	var node := get_node_or_null("Interactables")
	if node != null:
		node.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
