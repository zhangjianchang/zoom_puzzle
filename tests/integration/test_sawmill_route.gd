extends GutTest

const GRAPH_PATH := "res://data/world_graph.tres"
const KNOT_DIAL := &"sawmill.knot.dial"
const BACK_TO_KNOT: Array[StringName] = [&"a_to_b", &"town_to_mill", &"mill_to_bench", &"bench_to_logend", &"logend_to_knot"]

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
	GameState.set_flag(GameFlags.TOWN_PASTURE_OPEN, true)
	watch_signals(_nav)
	_nav.start(&"f_a")
	for portal: StringName in [&"a_to_b", &"town_to_pasture", &"b_to_c", &"c_to_a"]:
		assert_true(_nav.zoom_in(portal, true))
	assert_signal_emitted(_nav, "loop_closed")
	assert_eq(_nav.current_id(), &"f_a")


func test_pasture_door_stays_shut_in_demo() -> void:
	_nav.start(&"f_a")
	assert_true(_nav.zoom_in(&"a_to_b", true))
	assert_eq(_nav.current_id(), &"f_town")
	assert_false(_nav.zoom_in(&"town_to_pasture", true), "the pasture does not open in the demo")
	assert_eq(_nav.current_id(), &"f_town")
	var door := _nav.current_frame().get_node(^"Portals/town_to_pasture") as ZoomPortal
	assert_eq(door.content_kind(), &"empty", "nothing drawn over the panorama's pasture")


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
	var water := _nav.current_frame().get_node(^"Art/ChannelWater") as FlagVisible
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


# --- gearbox --------------------------------------------------------------------------------

func _gears() -> GearTrain:
	_nav.start(&"f_a")
	_walk_to([&"a_to_b", &"town_to_mill"])
	GameState.set_flag(GameFlags.SAWMILL_VIEW_SOLVED, true)
	_walk_to([&"mill_to_gears"])
	assert_eq(_nav.current_id(), &"f_gears")
	return _nav.current_frame().get_node(^"Interactables/Train") as GearTrain


func _gear(train: GearTrain, teeth: int) -> Draggable:
	return train.get_node(train.gears[GearRules.GEAR_TEETH.find(teeth)]) as Draggable


func _all_gears(train: GearTrain) -> Array[Draggable]:
	var out: Array[Draggable] = []
	for t: int in GearRules.GEAR_TEETH:
		out.append(_gear(train, t))
	return out


func _solve_gears(train: GearTrain) -> void:
	_drag(_gear(train, 16), 5)
	_drag(_gear(train, 12), 9)


func test_gears_portal_hidden_until_view_solved() -> void:
	_nav.start(&"f_a")
	_walk_to([&"a_to_b", &"town_to_mill"])
	assert_false(_nav.zoom_in(&"mill_to_gears", true))
	GameState.set_flag(GameFlags.SAWMILL_VIEW_SOLVED, true)
	assert_true(_nav.zoom_in(&"mill_to_gears", true))
	assert_eq(_nav.current_id(), &"f_gears")


func test_solving_gears_sets_flag_locks_and_runs_mill() -> void:
	var train := _gears()
	assert_false(GameState.get_flag(GameFlags.SAWMILL_GEARS_SOLVED))
	_solve_gears(train)
	assert_true(GameState.get_flag(GameFlags.SAWMILL_GEARS_SOLVED))
	for gear: Draggable in _all_gears(train):
		assert_true(gear.locked)
	assert_true(_nav.zoom_out(true))
	assert_eq(_nav.current_id(), &"f_mill")
	var machinery := _nav.current_frame().get_node(^"Art/Machinery") as MillMachinery
	assert_true(machinery.is_running())


func test_wrong_direction_does_not_solve() -> void:
	var train := _gears()
	_drag(_gear(train, 36), 6)
	_drag(_gear(train, 8), 7)
	_drag(_gear(train, 12), 9)
	assert_false(GameState.get_flag(GameFlags.SAWMILL_GEARS_SOLVED))
	var state := train.current_state()
	assert_eq(state["saw_ratio"], 2.0)
	assert_false(state["saw_same_direction"])
	for gear: Draggable in _all_gears(train):
		assert_false(gear.locked)


func test_rebuilt_gears_restore_and_stay_locked() -> void:
	var old := _gears()
	_solve_gears(old)
	for expected: StringName in [&"f_mill", &"f_town", &"f_a"]:
		assert_true(_nav.zoom_out(true))
		assert_eq(_nav.current_id(), expected)
	await wait_process_frames(1)
	assert_false(is_instance_valid(old), "f_gears left the live window and was freed")
	var train := _gears()
	assert_eq(_gear(train, 16).index(), 5)
	assert_eq(_gear(train, 12).index(), 9)
	for gear: Draggable in _all_gears(train):
		assert_true(gear.locked)


func test_mill_machinery_runs_when_mill_is_live_inner() -> void:
	GameState.set_flag(GameFlags.SAWMILL_GEARS_SOLVED, true)
	_nav.start(&"f_a")
	_walk_to([&"a_to_b"])
	assert_eq(_nav.current_id(), &"f_town")
	var mill: Frame = null
	for child: Node in _nav.current_frame().get_portal(&"town_to_mill").get_children():
		if child is Frame:
			mill = child as Frame
	assert_not_null(mill, "f_mill is live inside f_town")
	var machinery := mill.get_node(^"Art/Machinery") as MillMachinery
	assert_true(machinery.can_process())
	assert_true(machinery.is_running())


# --- bench ----------------------------------------------------------------------------------

func _bench() -> BenchPuzzle:
	GameState.set_flag(GameFlags.SAWMILL_GEARS_SOLVED, true)
	_nav.start(&"f_a")
	_walk_to([&"a_to_b", &"town_to_mill", &"mill_to_bench"])
	assert_eq(_nav.current_id(), &"f_bench")
	return _nav.current_frame().get_node(^"Interactables/Bench") as BenchPuzzle


func _boards(bench: BenchPuzzle) -> Array[Draggable]:
	var out: Array[Draggable] = []
	for path: NodePath in bench.boards:
		out.append(bench.get_node(path) as Draggable)
	return out


## Puts `board` into bench slot `slot` (0-4) at turn step `turn`, the way a pointer would. A
## board already in that slot is not dragged: a press there that does not move is a click,
## which would turn it.
func _place(board: Draggable, slot: int, turn: int) -> void:
	if board.index() != BenchRules.FIRST_SLOT + slot:
		var to := BenchRules.slot_point(slot)
		assert_true(board.begin_drag(board.position))
		board.drag_to(to)
		board.release(to)
	assert_eq(board.index(), BenchRules.FIRST_SLOT + slot)
	if board.turn_index() != turn:
		board.turn()


## Upright: board k in slot k. Flipped: the whole log turned 180 degrees, board k turned in
## slot 4 - k.
func _solve_bench(bench: BenchPuzzle, flipped: bool) -> void:
	var b := _boards(bench)
	for k: int in BenchRules.BOARD_COUNT:
		if flipped:
			_place(b[k], BenchRules.BOARD_COUNT - 1 - k, 1)
		else:
			_place(b[k], k, 0)


func test_world_graph_is_valid() -> void:
	assert_eq((load(GRAPH_PATH) as WorldGraph).validate(), PackedStringArray())


func test_board_snap_points_match_rules() -> void:
	var boards := _boards(_bench())
	assert_eq(boards.size(), BenchRules.BOARD_COUNT)
	for board: Draggable in boards:
		assert_eq(board.snap_points, BenchRules.snap_points())


func test_bench_portal_hidden_until_gears_solved() -> void:
	_nav.start(&"f_a")
	_walk_to([&"a_to_b", &"town_to_mill"])
	assert_false(_nav.zoom_in(&"mill_to_bench", true))
	GameState.set_flag(GameFlags.SAWMILL_GEARS_SOLVED, true)
	assert_true(_nav.zoom_in(&"mill_to_bench", true))
	assert_eq(_nav.current_id(), &"f_bench")


func test_logend_portal_is_bare_before_solved() -> void:
	_bench()
	assert_eq(_nav.current_frame().get_portal(&"bench_to_logend").content_kind(), &"empty")
	assert_true(_nav.zoom_out(true))
	assert_eq(_nav.current_id(), &"f_mill")
	var bench: Frame = null
	for child: Node in _nav.current_frame().get_portal(&"mill_to_bench").get_children():
		if child is Frame:
			bench = child as Frame
	assert_not_null(bench, "f_bench is live inside f_mill")
	assert_eq(bench.get_portal(&"bench_to_logend").content_kind(), &"empty")


func test_solving_bench_upright() -> void:
	var bench := _bench()
	_solve_bench(bench, false)
	assert_true(GameState.get_flag(GameFlags.SAWMILL_BENCH_SOLVED))
	assert_false(GameState.get_flag(GameFlags.SAWMILL_BENCH_FLIPPED))
	for board: Draggable in _boards(bench):
		assert_true(board.locked)
	assert_true(_nav.zoom_in(&"bench_to_logend", true))
	assert_eq(_nav.current_id(), &"f_logend")


func test_solving_bench_flipped() -> void:
	var bench := _bench()
	_solve_bench(bench, true)
	assert_true(GameState.get_flag(GameFlags.SAWMILL_BENCH_SOLVED))
	assert_true(GameState.get_flag(GameFlags.SAWMILL_BENCH_FLIPPED))
	for board: Draggable in _boards(bench):
		assert_true(board.locked)


func test_wrong_board_order_does_not_solve() -> void:
	var bench := _bench()
	var b := _boards(bench)
	_place(b[0], 0, 0)
	_place(b[1], 3, 1)
	_place(b[2], 2, 0)
	_place(b[3], 1, 1)
	_place(b[4], 4, 0)
	assert_false(GameState.get_flag(GameFlags.SAWMILL_BENCH_SOLVED))
	for board: Draggable in b:
		assert_false(board.locked)
	assert_false(_nav.zoom_in(&"bench_to_logend", true))


func test_click_turns_board_via_input() -> void:
	var bench := _bench()
	var board := _boards(bench)[2]
	_place(board, 2, 1)
	# The slot lies inside the logend portal's rect, which is hidden: the click still reaches the board.
	assert_true(_nav.current_frame().get_portal(&"bench_to_logend").rect.has_point(board.position))
	var at := board.position
	_push_left(board, true)
	assert_true(board.is_dragging(), "press grabs the board")
	_push_left(board, false)
	assert_false(board.is_dragging())
	assert_eq(board.turn_index(), 0)
	assert_eq(board.index(), BenchRules.FIRST_SLOT + 2)
	assert_eq(board.position, at)


func test_rebuilt_bench_restores_and_stays_locked() -> void:
	var old := _bench()
	_solve_bench(old, true)
	var slots := old.slots()
	var turns := old.turns()
	for expected: StringName in [&"f_mill", &"f_town", &"f_a"]:
		assert_true(_nav.zoom_out(true))
		assert_eq(_nav.current_id(), expected)
	await wait_process_frames(1)
	assert_false(is_instance_valid(old), "f_bench left the live window and was freed")
	var bench := _bench()
	assert_eq(bench.slots(), slots)
	assert_eq(bench.turns(), turns)
	var boards := _boards(bench)
	for board: Draggable in boards:
		assert_true(board.locked)
	boards[0].turn()
	assert_eq(boards[0].turn_index(), turns[0])


# --- solve feedback -------------------------------------------------------------------------

func test_sluice_solve_cues_out_and_marks_channel() -> void:
	var cue := SolveCue.new()
	cue.nav = _nav
	cue.out_cue_flags = [&"sawmill.sluice.solved", &"sawmill.gears.solved"]
	add_child_autofree(cue)
	var lever := _sluice()
	_solve(lever)
	assert_true(cue.is_cueing_out())
	assert_true(_nav.zoom_out(true))
	assert_false(cue.is_cueing_out())
	assert_eq(_nav.current_id(), &"f_mill")
	var mark := _nav.current_frame().get_node(^"Interactables/ChannelMark") as NewMark
	assert_true(mark.is_showing())


func test_main_scene_wires_solve_cue() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	add_child_autofree(main)
	var cue := main.get_node(^"SolveCue") as SolveCue
	assert_not_null(cue)
	assert_eq(cue.nav, main.get_node(^"ZoomNavigator"))
	assert_eq(cue.out_cue_flags, [&"sawmill.sluice.solved", &"sawmill.gears.solved", &"sawmill.knot.solved"] as Array[StringName])


func test_main_scene_wires_hints() -> void:
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	add_child_autofree(main)
	var nav := main.get_node(^"ZoomNavigator") as ZoomNavigator
	var service := main.get_node(^"HintService") as HintService
	var panel := main.get_node(^"HintPanel") as HintPanel
	assert_not_null(service)
	assert_not_null(panel)
	var ids: Array[StringName] = []
	for p: PuzzleDef in service.puzzles:
		ids.append(p.id)
	assert_eq(ids, [&"sluice", &"view", &"gears", &"bench", &"knot"] as Array[StringName])
	assert_eq(service.graph, load(GRAPH_PATH))
	assert_eq(service.nav, nav)
	assert_eq(panel.layer, 6)
	assert_eq(panel.service, service)
	assert_eq(panel.nav, nav)


# --- log end grain and the small loop -------------------------------------------------------

func test_pith_follows_flip() -> void:
	var frame := (load("res://frames/f_logend/frame.tscn") as PackedScene).instantiate() as Frame
	add_child_autofree(frame)
	var art := frame.get_node(^"Art/LogEnd") as LogEndArt
	var door := (load("res://data/frames/f_logend.tres") as FrameDef).portals[0].rect
	assert_eq(art.pith(), Vector2(1032, 552))
	assert_true(door.has_point(art.pith()))
	GameState.set_flag(GameFlags.SAWMILL_BENCH_FLIPPED, true)
	assert_true(art.is_flipped())
	assert_eq(art.pith(), Vector2(888, 648))
	assert_true(door.has_point(art.pith()))


func test_small_loop_returns_to_mill() -> void:
	watch_signals(_nav)
	_solve_bench(_bench(), false)
	assert_true(_nav.zoom_in(&"bench_to_logend", true))
	assert_true(_nav.zoom_in(&"logend_to_mill", true))
	assert_eq(_nav.current_id(), &"f_mill")
	assert_eq(_nav.nav_depth(), 2)
	assert_eq(_nav.outer_id(), &"f_town")
	assert_signal_not_emitted(_nav, "loop_closed")
	assert_false(GameState.get_flag(GameFlags.ENDING_REACHED))
	assert_true(_nav.zoom_out(true))
	assert_eq(_nav.current_id(), &"f_town")


func test_loop_then_back_into_bench() -> void:
	_solve_bench(_bench(), false)
	assert_true(_nav.zoom_in(&"bench_to_logend", true))
	assert_true(_nav.zoom_in(&"logend_to_mill", true))
	assert_true(_nav.zoom_in(&"mill_to_bench", true))
	assert_true(_nav.zoom_in(&"bench_to_logend", true))
	assert_eq(_nav.current_id(), &"f_logend")
	assert_lte(_nav.nav_depth(), 4)


# --- knot dial ------------------------------------------------------------------------------

## Solves the bench (upright, or as the whole log turned 180 degrees) and walks through the log
## end into the knot.
func _knot(flipped: bool = false) -> KnotLock:
	_solve_bench(_bench(), flipped)
	_walk_to([&"bench_to_logend", &"logend_to_knot"])
	return _nav.current_frame().get_node(^"Interactables/Lock") as KnotLock


func _dial(lock: KnotLock) -> Rotatable:
	return lock.get_node(^"Dial") as Rotatable


func _turn(dial: Rotatable, times: int) -> void:
	for i: int in times:
		dial.turn()


## A left press and release at `offset` in `node`'s own space, the way a pointer would.
func _click(node: Node2D, offset: Vector2) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = node.get_global_transform_with_canvas() * offset
		get_viewport().push_input(ev, true)


## Zooms out from the knot to the study, checks the old knot was freed, and walks back in.
func _leave_and_return(old: KnotLock) -> KnotLock:
	for expected: StringName in [&"f_logend", &"f_bench", &"f_mill", &"f_town", &"f_a"]:
		assert_true(_nav.zoom_out(true))
		assert_eq(_nav.current_id(), expected)
	await wait_process_frames(1)
	assert_false(is_instance_valid(old), "f_knot left the live window and was freed")
	_walk_to(BACK_TO_KNOT)
	assert_eq(_nav.current_id(), &"f_knot")
	return _nav.current_frame().get_node(^"Interactables/Lock") as KnotLock


func test_knot_portal_always_open() -> void:
	_knot()
	assert_eq(_nav.current_id(), &"f_knot")


func test_shortcut_count_springs_back() -> void:
	var lock := _knot()
	var dial := _dial(lock)
	_turn(dial, 7)  # the saw mark counted from the stone's right end, not from the bark
	lock.press()
	assert_false(lock.is_solved())
	assert_false(GameState.get_flag(GameFlags.SAWMILL_KNOT_SOLVED))
	assert_eq(dial.step_index(), 0)
	assert_eq(GameState.get_flag(KNOT_DIAL), 0)
	assert_false(dial.locked)


func test_counting_from_bark_solves() -> void:
	var lock := _knot()
	var dial := _dial(lock)
	_turn(dial, 9)
	lock.press()
	assert_true(GameState.get_flag(GameFlags.SAWMILL_KNOT_SOLVED))
	assert_true(lock.is_solved())
	assert_true(dial.locked)
	dial.turn()
	lock.press()
	assert_eq(dial.step_index(), 9)
	assert_eq(GameState.get_flag(KNOT_DIAL), 9)


func test_dial_and_hub_via_input() -> void:
	var lock := _knot()
	var dial := _dial(lock)
	_click(dial, Vector2(0, -120))
	assert_eq(dial.step_index(), 1, "a click on the rim turns one step")
	_click(lock, Vector2.ZERO)
	assert_eq(dial.step_index(), 0, "a click on the hub tries the lock: wrong, so it springs back")
	assert_false(lock.is_solved())
	# Turn-then-try on one click would land on 9 and open the lock: neither click does both.
	_turn(dial, 8)
	_click(lock, Vector2.ZERO)
	assert_eq(dial.step_index(), 0, "the hub only tries")
	assert_false(lock.is_solved())
	_turn(dial, 8)
	_click(dial, Vector2(0, -120))
	assert_eq(dial.step_index(), 9)
	assert_false(lock.is_solved(), "the rim only turns")
	_click(lock, Vector2.ZERO)
	assert_true(lock.is_solved())
	assert_eq(dial.step_index(), 9)


func test_dial_count_survives_leaving() -> void:
	var old := _knot()
	_turn(_dial(old), 4)
	var lock: KnotLock = await _leave_and_return(old)
	assert_eq(_dial(lock).step_index(), 4)
	assert_false(_dial(lock).locked)


func test_rebuilt_knot_stays_solved() -> void:
	var old := _knot()
	_turn(_dial(old), 9)
	old.press()
	assert_true(old.is_solved())
	var lock: KnotLock = await _leave_and_return(old)
	var dial := _dial(lock)
	assert_eq(dial.step_index(), 9)
	assert_true(dial.locked)
	dial.turn()
	lock.press()
	assert_eq(dial.step_index(), 9)


func test_live_knot_in_logend_is_not_interactive() -> void:
	_solve_bench(_bench(), false)
	_walk_to([&"bench_to_logend"])
	assert_eq(_nav.current_id(), &"f_logend")
	var knot: Frame = null
	for child: Node in _nav.current_frame().get_portal(&"logend_to_knot").get_children():
		if child is Frame:
			knot = child as Frame
	assert_not_null(knot, "f_knot is live inside f_logend")
	var lock := knot.get_node(^"Interactables/Lock") as KnotLock
	var dial := _dial(lock)
	assert_false(lock.can_process())
	assert_false(dial.can_process())
	_click(dial, Vector2(0, -120))
	assert_eq(dial.step_index(), 0)
	# Entering the knot makes it interactive again.
	assert_true(_nav.zoom_in(&"logend_to_knot", true))
	assert_true(lock.can_process())
	assert_true(dial.can_process())


func test_flipped_log_still_opens_the_knot() -> void:
	var lock := _knot(true)
	assert_true(GameState.get_flag(GameFlags.SAWMILL_BENCH_FLIPPED))
	assert_eq(_nav.current_id(), &"f_knot")
	var dial := _dial(lock)
	_turn(dial, 9)
	lock.press()
	assert_true(lock.is_solved())
	assert_true(dial.locked)


func test_knot_rings_continue_the_log_end() -> void:
	var log_frame := (load("res://frames/f_logend/frame.tscn") as PackedScene).instantiate() as Frame
	var knot_frame := (load("res://frames/f_knot/frame.tscn") as PackedScene).instantiate() as Frame
	add_child_autofree(log_frame)
	add_child_autofree(knot_frame)
	var log_end := log_frame.get_node(^"Art/LogEnd") as LogEndArt
	var rings := knot_frame.get_node(^"Art/Rings") as LogEndArt
	var door := (load(GRAPH_PATH) as WorldGraph).get_portal(&"f_logend", &"logend_to_knot").rect
	var zoom := ZoomConst.FRAME_SIZE.x / door.size.x
	for flipped: bool in [false, true]:
		GameState.set_flag(GameFlags.SAWMILL_BENCH_FLIPPED, flipped)
		for k: int in [10, 20]:
			var at := "flipped=%s k=%d" % [flipped, k]
			assert_almost_eq(rings.ring_center_view(k), (log_end.ring_center_view(k) - door.position) * zoom, Vector2(0.01, 0.01), at)
			assert_almost_eq(rings.ring_radius_view(k), log_end.ring_radius_view(k) * zoom, 0.01, at)


# --- water-level stone and spoons -----------------------------------------------------------

func _mill() -> Frame:
	_nav.start(&"f_a")
	_walk_to([&"a_to_b", &"town_to_mill"])
	assert_eq(_nav.current_id(), &"f_mill")
	return _nav.current_frame()


func test_water_stone_reads_as_the_ring_run() -> void:
	var stone := _mill().get_node(^"Art/WaterStone") as WaterStone
	assert_not_null(stone)
	var marks := KnotRules.stone_marks()
	assert_eq(stone.bar_count(), 9)
	for i: int in stone.bar_count():
		var top := stone.bar_top(i)
		var level := WaterStone.HIGH if marks[i] == 2 else WaterStone.LOW
		assert_eq(top.y, WaterStone.BASELINE - level, "bar %d: high water = wide ring" % i)
		assert_true(WaterStone.BODY.has_point(top), "bar %d is cut into the stone" % i)
		if i > 0:
			assert_gt(top.x, stone.bar_top(i - 1).x, "bar %d: earliest on the left" % i)
			assert_gt(stone.bar_alpha(i), stone.bar_alpha(i - 1), "bar %d: later marks are clearer" % i)
	assert_almost_eq(stone.bar_alpha(0), 0.3, 0.001)
	assert_almost_eq(stone.bar_alpha(stone.bar_count() - 1), 1.0, 0.001)
	assert_eq(stone.saw_bar(), 2)
	assert_lt(WaterStone.SAW_TEETH * WaterStone.SAW_TOOTH.x, WaterStone.BAR_SPACING / 2.0 - WaterStone.BAR_WIDTH / 2.0,
			"the saw sign cannot reach toward a neighbouring groove")
	assert_eq(WaterStone.SAW_TEETH % 2, 1, "the middle tooth tip sits on the groove's axis")
	# Clear of the portal rings and the viewpoint layers.
	var body := Rect2(stone.position + WaterStone.BODY.position, WaterStone.BODY.size)
	assert_true(Rect2(640, 60, 640, 420).encloses(body), "stone body %s" % body)


func test_knot_dial_dead_radius_matches_hub() -> void:
	var knot_frame := (load("res://frames/f_knot/frame.tscn") as PackedScene).instantiate() as Frame
	add_child_autofree(knot_frame)
	var dial := knot_frame.get_node(^"Interactables/Lock/Dial") as Rotatable
	assert_eq(dial.dead_radius, KnotLock.HUB_RADIUS, "rim and hub are exclusive only while these agree")


func test_spoons_follow_knot_flag() -> void:
	var mill := _mill()
	var spoons := mill.get_node(^"Art/Spoons") as FlagVisible
	var mark := mill.get_node(^"Interactables/SpoonsMark") as NewMark
	assert_not_null(spoons)
	assert_not_null(mark)
	assert_false(spoons.visible)
	assert_false(mark.is_showing())
	GameState.set_flag(GameFlags.SAWMILL_KNOT_SOLVED, true)
	assert_true(spoons.visible)
	assert_true(mark.is_showing())
	# The rod and the four spoons hang inside the mark's outline, no lower than y 660.
	var shapes := spoons.get_children()
	assert_eq(shapes.size(), 5)
	var rod := shapes[0] as Polygon2D
	var bounds := Rect2(rod.transform * rod.polygon[0], Vector2.ZERO)
	for shape: Node in shapes:
		var poly := shape as Polygon2D
		for p: Vector2 in poly.polygon:
			bounds = bounds.expand(poly.transform * p)
	assert_true(mark.rect.encloses(bounds), "spoons %s" % bounds)
	assert_lte(bounds.end.y, 660.0)


func test_solving_knot_cues_out_and_spoons_wait_in_mill() -> void:
	watch_signals(_nav)
	var cue := SolveCue.new()
	cue.nav = _nav
	cue.out_cue_flags = [&"sawmill.sluice.solved", &"sawmill.gears.solved", &"sawmill.knot.solved"]
	add_child_autofree(cue)
	var lock := _knot()
	assert_false(cue.is_cueing_out(), "the gears cue was cleared on the way in")
	_turn(_dial(lock), 9)
	lock.press()
	assert_true(lock.is_solved())
	assert_true(cue.is_cueing_out())
	assert_signal_not_emitted(_nav, "loop_closed")
	assert_false(GameState.get_flag(GameFlags.ENDING_REACHED))
	for expected: StringName in [&"f_logend", &"f_bench", &"f_mill"]:
		assert_true(_nav.zoom_out(true))
		assert_eq(_nav.current_id(), expected)
	assert_false(cue.is_cueing_out())
	assert_true((_nav.current_frame().get_node(^"Art/Spoons") as FlagVisible).visible)
	var mark := _nav.current_frame().get_node(^"Interactables/SpoonsMark") as NewMark
	assert_true(mark.is_showing())
