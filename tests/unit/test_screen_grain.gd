extends GutTest

var _main: Node


func before_each() -> void:
	_main = (load("res://main.tscn") as PackedScene).instantiate()


func after_each() -> void:
	_main.free()


func test_grain_is_direct_child_of_main() -> void:
	var grain := _main.get_node_or_null("ScreenGrain")
	assert_not_null(grain)
	assert_eq(grain.get_parent(), _main)


func test_grain_layer_below_perf_hud() -> void:
	var grain := _main.get_node("ScreenGrain") as CanvasLayer
	var hud := _main.get_node("PerfHud") as CanvasLayer
	assert_lt(grain.layer, hud.layer)


func test_grain_is_not_related_to_snapshot_or_navigator() -> void:
	var grain := _main.get_node("ScreenGrain")
	for n: String in ["SnapshotCache", "ZoomNavigator"]:
		var other := _main.get_node(n)
		assert_false(grain.is_ancestor_of(other))
		assert_false(other.is_ancestor_of(grain))


func test_rect_ignores_mouse() -> void:
	var rect := _main.get_node("ScreenGrain/Rect") as ColorRect
	assert_eq(rect.mouse_filter, Control.MOUSE_FILTER_IGNORE)


func test_disabling_hides_layer() -> void:
	var grain := _main.get_node("ScreenGrain") as ScreenGrain
	grain.enabled = false
	assert_false(grain.visible)
	grain.enabled = true
	assert_true(grain.visible)


func test_shader_is_static() -> void:
	var rect := _main.get_node("ScreenGrain/Rect") as ColorRect
	var mat := rect.material as ShaderMaterial
	assert_not_null(mat)
	assert_false(mat.shader.code.contains("TIME"))
