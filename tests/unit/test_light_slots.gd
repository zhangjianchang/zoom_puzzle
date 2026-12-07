extends GutTest

const F_B := preload("res://frames/f_b/frame.tscn")


func test_mask_values() -> void:
	assert_eq(LightSlots.mask_for(0), 2)
	assert_eq(LightSlots.mask_for(4), 32)


func test_apply_sets_masks() -> void:
	var f_b := F_B.instantiate() as Frame
	add_child_autofree(f_b)
	var probe := Sprite2D.new()
	f_b.get_portal(&"b_to_c").add_child(probe)
	LightSlots.apply(f_b, 1)
	var light := f_b.get_node("Interactables/WarmLight") as PointLight2D
	assert_eq(light.range_item_cull_mask, 4)
	assert_eq(light.shadow_item_cull_mask, 4)
	assert_eq((f_b.get_node("Interactables/Occluder") as LightOccluder2D).occluder_light_mask, 4)
	assert_eq((f_b.get_node("Art/Back") as CanvasItem).light_mask, 4)
	assert_eq((f_b.get_node("Art/Front") as CanvasItem).light_mask, 4)
	assert_eq(probe.light_mask, 1, "portal subtrees belong to another slot")
