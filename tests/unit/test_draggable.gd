extends GutTest

const POINTS := [Vector2(100, 100), Vector2(300, 100), Vector2(500, 100), Vector2(700, 100)]


class Spy:
	extends Node
	var got: int = 0

	func _unhandled_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			got += 1


func before_each() -> void:
	GameState.reset()


func _make() -> Array[Draggable]:
	var parent := Node2D.new()
	add_child_autofree(parent)
	var out: Array[Draggable] = []
	for i: int in 3:
		var d := Draggable.new()
		d.snap_points = PackedVector2Array(POINTS)
		d.state_flag = StringName("t.d%d" % i)
		d.initial_index = i
		d.group = &"g"
		parent.add_child(d)
		out.append(d)
	return out


func _press(pos: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = pos
	get_viewport().push_input(ev, true)  # local coords: skip the window stretch transform


func test_ready_places_piece_at_flagged_point() -> void:
	GameState.set_flag(&"t.d0", 3)
	var p := _make()
	assert_eq(p[0].index(), 3)
	assert_eq(p[0].position, Vector2(700, 100))


func test_drop_near_free_point_snaps_and_writes_flag() -> void:
	var p := _make()
	assert_true(p[0].begin_drag(Vector2(105, 100)))
	p[0].drag_to(Vector2(690, 120))
	p[0].end_drag()
	assert_eq(p[0].index(), 3)
	assert_eq(GameState.get_flag(&"t.d0"), 3)


func test_drop_on_occupied_point_swaps() -> void:
	var p := _make()
	p[0].begin_drag(Vector2(100, 100))
	p[0].drag_to(Vector2(300, 100))
	p[0].end_drag()
	assert_eq(p[0].index(), 1)
	assert_eq(p[1].index(), 0)
	assert_eq(p[1].position, Vector2(100, 100))
	assert_eq(GameState.get_flag(&"t.d1"), 0)


func test_swap_emits_snapped_on_both() -> void:
	var p := _make()
	watch_signals(p[0])
	watch_signals(p[1])
	p[0].begin_drag(Vector2(100, 100))
	p[0].drag_to(Vector2(300, 100))
	p[0].end_drag()
	assert_signal_emit_count(p[0], "snapped", 1)
	assert_signal_emit_count(p[1], "snapped", 1)


func test_drop_far_from_points_returns_home() -> void:
	var p := _make()
	p[0].begin_drag(Vector2(100, 100))
	p[0].drag_to(Vector2(400, 600))
	p[0].end_drag()
	assert_eq(p[0].index(), 0)
	assert_eq(p[0].position, Vector2(100, 100))


func test_grab_outside_radius_or_locked_is_refused() -> void:
	var p := _make()
	assert_false(p[0].begin_drag(Vector2(200, 100)))
	p[0].locked = true
	assert_false(p[0].begin_drag(Vector2(100, 100)))


func test_cancel_drag_returns_home_without_flag() -> void:
	var p := _make()
	p[0].begin_drag(Vector2(100, 100))
	p[0].drag_to(Vector2(690, 100))
	p[0].cancel_drag()
	assert_eq(p[0].position, Vector2(100, 100))
	assert_eq(GameState.get_flag(&"t.d0", -1), -1)


func test_disabling_parent_mid_drag_cancels() -> void:
	var p := _make()
	p[0].begin_drag(Vector2(100, 100))
	p[0].drag_to(Vector2(690, 100))
	p[0].get_parent().process_mode = Node.PROCESS_MODE_DISABLED
	assert_false(p[0].is_dragging())
	assert_eq(p[0].position, Vector2(100, 100))
	assert_eq(p[0].z_index, 0, "no longer drawn as held")
	assert_eq(GameState.get_flag(&"t.d0", -1), -1)


func test_mouse_press_is_consumed_and_starts_drag() -> void:
	var spy := Spy.new()
	add_child_autofree(spy)  # before the pieces: unhandled input runs in reverse tree order
	var p := _make()
	_press(Vector2(100, 100))
	assert_true(p[0].is_dragging())
	assert_eq(spy.got, 0)


func test_press_off_piece_is_not_consumed() -> void:
	var spy := Spy.new()
	add_child_autofree(spy)
	var p := _make()
	_press(Vector2(1000, 900))
	assert_false(p[0].is_dragging())
	assert_eq(spy.got, 1)


func test_press_ignored_when_parent_not_interactive() -> void:
	var p := _make()
	p[0].get_parent().process_mode = Node.PROCESS_MODE_DISABLED
	_press(Vector2(100, 100))
	assert_false(p[0].is_dragging())


func _button(pos: Vector2, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = pos
	get_viewport().push_input(ev, true)


func _motion(pos: Vector2, mask: int) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.button_mask = mask
	get_viewport().push_input(ev, true)


func test_release_after_held_motion_is_consumed_and_commits() -> void:
	var spy := Spy.new()
	add_child_autofree(spy)
	var p := _make()
	_button(Vector2(100, 100), true)
	_motion(Vector2(700, 100), MOUSE_BUTTON_MASK_LEFT)
	_button(Vector2(700, 100), false)
	assert_false(p[0].is_dragging())
	assert_eq(p[0].index(), 3)
	assert_eq(GameState.get_flag(&"t.d0"), 3)
	assert_eq(spy.got, 0, "release consumed")


func test_motion_without_left_button_cancels_drag() -> void:
	var p := _make()
	_button(Vector2(100, 100), true)
	assert_true(p[0].is_dragging())
	_motion(Vector2(700, 100), 0)
	assert_false(p[0].is_dragging())
	assert_eq(p[0].index(), 0)
	assert_eq(p[0].position, Vector2(100, 100))


func test_horizontal_only_keeps_y() -> void:
	var parent := Node2D.new()
	add_child_autofree(parent)
	var d := Draggable.new()
	d.snap_points = PackedVector2Array([Vector2(100, 500), Vector2(300, 500)])
	d.state_flag = &"t.h"
	d.horizontal_only = true
	parent.add_child(d)
	assert_true(d.begin_drag(Vector2(100, 500)))
	d.drag_to(Vector2(290, 700))
	assert_eq(d.position, Vector2(290, 500))
	d.end_drag()
	assert_eq(d.index(), 1)


func test_snap_to_moves_writes_flag_and_emits() -> void:
	var p := _make()
	watch_signals(p[0])
	p[0].snap_to(2)
	assert_eq(p[0].index(), 2)
	assert_eq(p[0].position, Vector2(500, 100))
	assert_eq(GameState.get_flag(&"t.d0"), 2)
	assert_signal_emitted_with_parameters(p[0], "snapped", [2])


func _make_turnable() -> Array[Draggable]:
	var parent := Node2D.new()
	add_child_autofree(parent)
	var out: Array[Draggable] = []
	for i: int in 2:
		var d := Draggable.new()
		d.snap_points = PackedVector2Array(POINTS)
		d.state_flag = StringName("t.d%d" % i)
		d.initial_index = i
		d.group = &"g"
		d.turn_steps = 2
		d.turn_flag = StringName("t.turn%d" % i)
		parent.add_child(d)
		out.append(d)
	return out


func test_turn_cycles_and_persists() -> void:
	var p := _make_turnable()
	p[0].turn()
	assert_eq(p[0].turn_index(), 1)
	assert_almost_eq(p[0].rotation, PI, 0.001)
	assert_eq(GameState.get_flag(&"t.turn0"), 1)
	p[0].turn()
	assert_eq(p[0].turn_index(), 0)
	assert_eq(GameState.get_flag(&"t.turn0"), 0)


func test_turn_restored_from_flag() -> void:
	GameState.set_flag(&"t.turn0", 1)
	var p := _make_turnable()
	assert_eq(p[0].turn_index(), 1)
	assert_almost_eq(p[0].rotation, PI, 0.001)


func test_click_turns_in_place() -> void:
	var p := _make_turnable()
	var at: Vector2 = p[0].position
	p[0].begin_drag(at)
	p[0].drag_to(at + Vector2(5, 0))
	p[0].release(at + Vector2(5, 0))
	assert_eq(p[0].turn_index(), 1)
	assert_eq(p[0].index(), 0)
	assert_eq(p[0].position, Vector2(POINTS[0]))
	assert_false(p[0].is_dragging())


func test_drag_away_and_back_does_not_turn() -> void:
	var p := _make_turnable()
	var at: Vector2 = p[0].position
	p[0].begin_drag(at)
	p[0].drag_to(at + Vector2(40, 0))
	p[0].drag_to(at)
	p[0].release(at)
	assert_eq(p[0].turn_index(), 0)


func test_release_after_real_drag_snaps() -> void:
	var p := _make_turnable()
	p[0].begin_drag(p[0].position)
	p[0].drag_to(Vector2(POINTS[3]))
	p[0].release(Vector2(POINTS[3]))
	assert_eq(p[0].index(), 3)
	assert_eq(p[0].turn_index(), 0)


func test_locked_piece_does_not_turn() -> void:
	var p := _make_turnable()
	watch_signals(p[0])
	p[0].locked = true
	p[0].turn()
	assert_eq(p[0].turn_index(), 0)
	assert_signal_not_emitted(p[0], "turned")
	assert_eq(GameState.get_flag(&"t.turn0", -1), -1)


func test_swap_keeps_each_turn() -> void:
	var p := _make_turnable()
	p[0].turn()
	p[0].begin_drag(p[0].position)
	p[0].drag_to(Vector2(POINTS[1]))
	p[0].release(Vector2(POINTS[1]))
	assert_eq(p[0].index(), 1)
	assert_eq(p[1].index(), 0)
	assert_eq(p[0].turn_index(), 1)
	assert_eq(p[1].turn_index(), 0)


func test_grab_size_rect() -> void:
	var p := _make_turnable()
	for d: Draggable in p:
		d.grab_size = Vector2(96, 400)
		d.grab_radius = 10.0
	assert_true(p[0].begin_drag(p[0].position + Vector2(0, 180)))
	p[0].cancel_drag()
	assert_false(p[1].begin_drag(p[1].position + Vector2(60, 0)), "60 px out in x is past the rect's half width 48")
	assert_false(p[1].begin_drag(p[1].position + Vector2(0, 210)), "210 px out in y is past the rect's half height 200")


func test_non_turnable_click_behaves_as_before() -> void:
	var p := _make()
	p[0].turn_flag = &"t.turn0"
	p[0].rotation = 0.3
	watch_signals(p[0])
	p[0].begin_drag(p[0].position)
	p[0].release(p[0].position)
	assert_signal_emitted(p[0], "snapped")
	assert_signal_not_emitted(p[0], "turned")
	assert_eq(p[0].index(), 0)
	assert_almost_eq(p[0].rotation, 0.3, 0.001)
	assert_eq(GameState.get_flag(&"t.turn0", -1), -1)


func test_release_point_counts_toward_the_drag() -> void:
	var p := _make_turnable()
	p[0].begin_drag(p[0].position)
	# No motion reported between the press and the release: the release point alone moved far.
	p[0].release(Vector2(POINTS[3]))
	assert_eq(p[0].turn_index(), 0, "not a click")
	assert_eq(p[0].index(), 3)
	assert_eq(GameState.get_flag(&"t.d0"), 3)


func test_non_turnable_keeps_authored_rotation() -> void:
	var parent := Node2D.new()
	add_child_autofree(parent)
	var d := Draggable.new()
	d.snap_points = PackedVector2Array(POINTS)
	d.state_flag = &"t.r"
	d.rotation = 0.5
	parent.add_child(d)
	assert_almost_eq(d.rotation, 0.5, 0.001)


func test_turn_without_flag_name_writes_no_flag() -> void:
	var parent := Node2D.new()
	add_child_autofree(parent)
	var d := Draggable.new()
	d.snap_points = PackedVector2Array(POINTS)
	d.state_flag = &"t.e"
	d.turn_steps = 2
	parent.add_child(d)
	watch_signals(d)
	d.turn()
	assert_eq(d.turn_index(), 1)
	assert_almost_eq(d.rotation, PI, 0.001)
	assert_signal_emitted_with_parameters(d, "turned", [1])
	assert_eq(GameState.get_flag(&"", -1), -1, "no flag under an empty name")


## True when sibling `a` is drawn after (on top of) sibling `b`: a higher z_index, or the same
## z_index and later in the tree.
func _draws_above(a: CanvasItem, b: CanvasItem) -> bool:
	if a.z_index != b.z_index:
		return a.z_index > b.z_index
	return a.get_index() > b.get_index()


func test_held_piece_draws_above_later_siblings() -> void:
	var p := _make()
	assert_true(p[0].begin_drag(p[0].position))
	p[0].drag_to(p[1].position)  # held over an occupied point
	assert_true(_draws_above(p[0], p[1]), "above the occupant it is held over")
	assert_true(_draws_above(p[0], p[2]))
	p[0].end_drag()
	assert_false(_draws_above(p[0], p[1]), "back in authored order after the drop")
	assert_false(_draws_above(p[0], p[2]))
	assert_true(p[0].begin_drag(p[0].position))
	assert_true(_draws_above(p[0], p[2]))
	p[0].cancel_drag()
	assert_false(_draws_above(p[0], p[2]), "back in authored order after a cancel")


func test_input_click_without_motion_turns_in_place() -> void:
	var p := _make_turnable()
	var at: Vector2 = p[0].position
	for pressed: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = at
		p[0]._unhandled_input(ev)
	assert_eq(p[0].turn_index(), 1)
	assert_eq(p[0].index(), 0)
	assert_false(p[0].is_dragging())
