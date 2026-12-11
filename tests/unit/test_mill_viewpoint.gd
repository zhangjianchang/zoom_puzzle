extends GutTest

const FRAME := "res://frames/f_mill/frame.tscn"

var _frame: Node2D


func before_each() -> void:
	GameState.reset()


func _build() -> void:
	_frame = (load(FRAME) as PackedScene).instantiate() as Node2D
	add_child_autofree(_frame)


func _boat() -> Draggable:
	return _frame.get_node(^"Interactables/Boat") as Draggable


func _near() -> ViewSymbolPart:
	return _frame.get_node(^"Art/ViewNear") as ViewSymbolPart


func _drag_boat_to(x: float) -> void:
	var boat := _boat()
	assert_true(boat.begin_drag(boat.position))
	boat.drag_to(Vector2(x, 1040))


func test_layer_offset_math() -> void:
	assert_eq(MillViewpoint.layer_offset(860.0, 0.25), 0.0)
	assert_eq(MillViewpoint.layer_offset(300.0, 0.25), -140.0)
	assert_almost_eq(MillViewpoint.layer_offset(1300.0, 0.04), 17.6, 0.001)


func test_layers_offset_before_first_frame() -> void:
	GameState.set_flag(&"sawmill.view.boat", 0)
	_build()
	assert_eq(_near().position.x, -140.0)
	assert_almost_eq((_frame.get_node(^"Art/ViewFar") as Node2D).position.x, -22.4, 0.001)


func test_aligned_without_water_is_not_solved() -> void:
	GameState.set_flag(&"sawmill.view.boat", 28)
	_build()
	assert_false(GameState.get_flag(GameFlags.SAWMILL_VIEW_SOLVED))
	assert_false(_boat().locked)


func test_aligned_then_water_arrives_solves() -> void:
	GameState.set_flag(&"sawmill.view.boat", 28)
	_build()
	GameState.set_flag(GameFlags.SAWMILL_SLUICE_SOLVED, true)
	assert_true(GameState.get_flag(GameFlags.SAWMILL_VIEW_SOLVED))
	assert_true(_boat().locked)
	assert_true(_near().highlight)


func test_drag_to_aligned_point_with_water_solves() -> void:
	GameState.set_flag(GameFlags.SAWMILL_SLUICE_SOLVED, true)
	_build()
	_drag_boat_to(858.0)
	_boat().end_drag()
	assert_eq(_boat().index(), 28)
	assert_true(GameState.get_flag(GameFlags.SAWMILL_VIEW_SOLVED))
	assert_eq(_near().position.x, 0.0)
	assert_eq((_frame.get_node(^"Art/Reflection/ReflectMid") as Node2D).position.x, 0.0)


func test_layers_follow_boat_while_dragging_and_return_on_cancel() -> void:
	GameState.set_flag(GameFlags.SAWMILL_SLUICE_SOLVED, true)
	_build()
	_drag_boat_to(500.0)
	await wait_process_frames(1)
	assert_eq(_near().position.x, -90.0)
	_boat().cancel_drag()
	await wait_process_frames(1)
	assert_eq(_near().position.x, -140.0)


func test_layers_return_when_frame_disabled_mid_drag() -> void:
	GameState.set_flag(GameFlags.SAWMILL_SLUICE_SOLVED, true)
	_build()
	_drag_boat_to(500.0)
	await wait_process_frames(1)
	(_frame.get_node(^"Interactables") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	await wait_process_frames(1)
	assert_false(_boat().is_dragging())
	assert_eq(_near().position.x, -140.0)


func test_rebuilt_frame_keeps_alignment_and_lock() -> void:
	GameState.set_flag(&"sawmill.view.boat", 28)
	GameState.set_flag(GameFlags.SAWMILL_SLUICE_SOLVED, true)
	GameState.set_flag(GameFlags.SAWMILL_VIEW_SOLVED, true)
	_build()
	assert_true(_boat().locked)
	assert_eq(_near().position.x, 0.0)
	assert_true((_frame.get_node(^"Art/Reflection") as CanvasItem).visible)


func test_drop_within_tolerance_solves_and_centres_boat() -> void:
	for x: float in [840.0, 880.0]:
		GameState.reset()
		GameState.set_flag(GameFlags.SAWMILL_SLUICE_SOLVED, true)
		_build()
		_drag_boat_to(x)
		_boat().end_drag()
		assert_true(GameState.get_flag(GameFlags.SAWMILL_VIEW_SOLVED), "x=%s" % x)
		assert_eq(GameState.get_flag(&"sawmill.view.boat"), 28)
		assert_eq(_boat().index(), 28)
		assert_true(_boat().locked)
		assert_eq(_near().position.x, 0.0)
		assert_eq((_frame.get_node(^"Art/ViewFar") as Node2D).position.x, 0.0)
		_frame.free()


func test_drop_outside_tolerance_does_not_solve() -> void:
	GameState.set_flag(GameFlags.SAWMILL_SLUICE_SOLVED, true)
	_build()
	_drag_boat_to(800.0)
	_boat().end_drag()
	assert_eq(_boat().index(), 25)
	assert_false(GameState.get_flag(GameFlags.SAWMILL_VIEW_SOLVED))
	assert_false(_boat().locked)


func test_stale_solved_flag_moves_boat_to_aligned_point() -> void:
	GameState.set_flag(GameFlags.SAWMILL_VIEW_SOLVED, true)
	GameState.set_flag(&"sawmill.view.boat", 5)
	_build()
	assert_eq(_boat().index(), 28)
	assert_true(_boat().locked)
	assert_eq(_near().position.x, 0.0)
