class_name LightSlots
extends RefCounted
## Light isolation between live frames that share one canvas. Each slot owns one light-mask
## bit (bit 0 stays the default layer), so a frame's lights only affect its own content.

const OUTER := 0
const CURRENT := 1
const INNER_0 := 2


static func mask_for(slot: int) -> int:
	return 1 << (slot + 1)


## Assigns the slot's mask to everything under Art and Interactables. Portals are skipped:
## nested frames get their own slot. Light2D / LightOccluder2D are CanvasItems too, so their
## light_mask is set as well (harmless; keeps the walk uniform).
static func apply(frame: Frame, slot: int) -> void:
	var mask := mask_for(slot)
	for sub: String in ["Art", "Interactables"]:
		var root := frame.get_node_or_null(sub)
		if root != null:
			_apply_tree(root, mask)


static func _apply_tree(node: Node, mask: int) -> void:
	if node is CanvasItem:
		(node as CanvasItem).light_mask = mask
	if node is Light2D:
		var light := node as Light2D
		light.range_item_cull_mask = mask
		light.shadow_item_cull_mask = mask
	elif node is LightOccluder2D:
		(node as LightOccluder2D).occluder_light_mask = mask
	for c: Node in node.get_children():
		_apply_tree(c, mask)
