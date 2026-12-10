extends GutTest

const GRAPH_PATH := "res://data/world_graph.tres"

var _nav: ZoomNavigator


func before_each() -> void:
	GameState.reset()
	_nav = ZoomNavigator.new()
	_nav.graph = load(GRAPH_PATH) as WorldGraph
	add_child_autofree(_nav)


func after_each() -> void:
	await wait_process_frames(1)  # let replaced frames/fills finish queue_free (no orphans)


func test_study_to_sluice_and_back() -> void:
	_nav.start(&"f_a")
	assert_true(_nav.zoom_in(&"a_to_b", true))
	assert_eq(_nav.current_id(), &"f_town")
	assert_true(_nav.zoom_in(&"town_to_mill", true))
	assert_eq(_nav.current_id(), &"f_mill")
	assert_true(_nav.zoom_in(&"mill_to_sluice", true))
	assert_eq(_nav.current_id(), &"f_sluice")
	for expected: StringName in [&"f_mill", &"f_town", &"f_a"]:
		assert_true(_nav.zoom_out(true))
		assert_eq(_nav.current_id(), expected)


func test_ending_loop_still_closes_through_town() -> void:
	watch_signals(_nav)
	_nav.start(&"f_a")
	for portal: StringName in [&"a_to_b", &"town_to_b", &"b_to_c", &"c_to_a"]:
		assert_true(_nav.zoom_in(portal, true))
	assert_signal_emitted(_nav, "loop_closed")
	assert_eq(_nav.current_id(), &"f_a")


# --- sluice lever ---------------------------------------------------------------------------

func _walk_to(portals: Array[StringName]) -> void:
	for portal: StringName in portals:
		assert_true(_nav.zoom_in(portal, true))


func _sluice() -> SluiceLever:
	_nav.start(&"f_a")
	_walk_to([&"a_to_b", &"town_to_mill", &"mill_to_sluice"])
	assert_eq(_nav.current_id(), &"f_sluice")
	return _nav.current_frame().get_node(^"Interactables/Lever") as SluiceLever


func _stones(lever: SluiceLever) -> Array[Draggable]:
	var out: Array[Draggable] = []
	for path: NodePath in lever.stones:
		out.append(lever.get_node(path) as Draggable)
	return out


## Drags a stone from where it sits onto a slot, the way a pointer would.
func _drag(stone: Draggable, slot: int) -> void:
	assert_true(stone.begin_drag(stone.position))
	stone.drag_to(stone.snap_points[slot])
	stone.end_drag()


func _solve(lever: SluiceLever) -> void:
	var s := _stones(lever)
	_drag(s[0], 3)
	_drag(s[1], 0)
	_drag(s[2], 1)


func test_solving_the_sluice_sets_flag_and_locks_stones() -> void:
	var lever := _sluice()
	assert_not_null(lever)
	assert_eq(lever.current_torque(), 14)
	assert_false(GameState.get_flag(GameFlags.SAWMILL_SLUICE_SOLVED))
	_solve(lever)
	var s := _stones(lever)
	assert_eq([s[0].index(), s[1].index(), s[2].index()], [3, 0, 1])
	assert_eq(lever.current_torque(), 12)
	assert_true(GameState.get_flag(GameFlags.SAWMILL_SLUICE_SOLVED))
	for stone: Draggable in s:
		assert_true(stone.locked)


func test_wrong_arrangement_does_not_solve() -> void:
	var lever := _sluice()
	var s := _stones(lever)
	_drag(s[2], 0)  # swaps with the weight-1 stone
	assert_eq([s[0].index(), s[1].index(), s[2].index()], [2, 1, 0])
	assert_eq(lever.current_torque(), 10)
	assert_false(GameState.get_flag(GameFlags.SAWMILL_SLUICE_SOLVED))
	for stone: Draggable in s:
		assert_false(stone.locked)


func test_rebuilt_sluice_restores_stones_and_lock() -> void:
	var old := _sluice()
	_solve(old)
	for expected: StringName in [&"f_mill", &"f_town", &"f_a"]:
		assert_true(_nav.zoom_out(true))
		assert_eq(_nav.current_id(), expected)
	await wait_process_frames(1)
	assert_false(is_instance_valid(old), "f_sluice left the live window and was freed")
	_walk_to([&"a_to_b", &"town_to_mill", &"mill_to_sluice"])
	var lever := _nav.current_frame().get_node(^"Interactables/Lever") as SluiceLever
	var s := _stones(lever)
	assert_eq([s[0].index(), s[1].index(), s[2].index()], [3, 0, 1])
	for stone: Draggable in s:
		assert_true(stone.locked)


func test_mill_channel_water_follows_sluice_flag() -> void:
	_nav.start(&"f_a")
	_walk_to([&"a_to_b", &"town_to_mill"])
	assert_eq(_nav.current_id(), &"f_mill")
	var water := _nav.current_frame().get_node(^"Interactables/ChannelWater") as FlagVisible
	assert_not_null(water)
	assert_false(water.visible)
	GameState.set_flag(GameFlags.SAWMILL_SLUICE_SOLVED, true)
	assert_true(water.visible)


# --- input during transitions ---------------------------------------------------------------

func _push_left(stone: Draggable, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = stone.get_global_transform_with_canvas().origin
	get_viewport().push_input(ev, true)


func test_transition_start_cancels_drag_and_blocks_grabs() -> void:
	var lever := _sluice()
	var s := _stones(lever)
	assert_true(s[0].begin_drag(s[0].position))
	s[0].drag_to(s[0].snap_points[1])
	assert_true(_nav.zoom_out(false))
	assert_true(_nav.is_transitioning())
	assert_false(s[0].is_dragging())
	assert_eq(s[0].index(), 0)
	assert_eq(s[0].position, s[0].snap_points[0])
	assert_eq(GameState.get_flag(&"sawmill.sluice.stone1", -1), -1)
	_push_left(s[1], true)
	assert_false(s[1].is_dragging(), "no new grab mid-tween")
	_push_left(s[1], false)
	assert_eq(GameState.get_flag(&"sawmill.sluice.stone2", -1), -1)
	await wait_for_signal(_nav.transition_finished, 3.0)
	assert_eq(_nav.current_id(), &"f_mill")


func test_sluice_shown_live_inside_mill_is_not_interactive() -> void:
	_nav.start(&"f_a")
	_walk_to([&"a_to_b", &"town_to_mill"])
	assert_eq(_nav.current_id(), &"f_mill")
	var sluice: Frame = null
	for child: Node in _nav.current_frame().get_portal(&"mill_to_sluice").get_children():
		if child is Frame:
			sluice = child as Frame
	assert_not_null(sluice, "f_sluice is live inside f_mill")
	var lever := sluice.get_node(^"Interactables/Lever") as SluiceLever
	var s := _stones(lever)
	for stone: Draggable in s:
		assert_false(stone.can_process())
	_push_left(s[0], true)
	assert_false(s[0].is_dragging())
	# Entering the sluice makes it interactive again.
	assert_true(_nav.zoom_in(&"mill_to_sluice", true))
	assert_true(s[0].can_process())


func test_solved_flag_with_wrong_torque_leaves_stones_unlocked() -> void:
	GameState.set_flag(GameFlags.SAWMILL_SLUICE_SOLVED, true)
	var lever := _sluice()
	assert_ne(lever.current_torque(), SluiceLever.TARGET)
	for stone: Draggable in _stones(lever):
		assert_false(stone.locked)
