extends GutTest

var _parent: Node2D
var _dial: Rotatable


class Spy:
	extends Node
	var got: int = 0

	func _unhandled_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			got += 1


func before_each() -> void:
	GameState.reset()


func _make(add_spy: bool = false) -> Spy:
	var spy := Spy.new()
	if add_spy:
		add_child_autofree(spy)  # before the parent: unhandled input reaches later nodes first, so the spy only sees what the dial left
	else:
		spy.free()
	_parent = Node2D.new()
	add_child_autofree(_parent)
	_dial = Rotatable.new()
	_dial.steps = 4
	_dial.state_flag = &"t.dial"
	_dial.grab_radius = 100.0
	_dial.dead_radius = 30.0
	_dial.position = Vector2(500, 300)
	return spy


func _click(pos: Vector2, pressed: bool = true) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = pos
	get_viewport().push_input(ev, true)  # local coords: skip the window stretch transform


func test_turn_advances_wraps_and_persists() -> void:
	_make()
	_parent.add_child(_dial)
	for i: int in 3:
		_dial.turn()
	assert_eq(_dial.step_index(), 3)
	assert_eq(GameState.get_flag(&"t.dial"), 3)
	assert_almost_eq(_dial.rotation, 3.0 * TAU / 4.0, 0.001)
	_dial.turn()
	assert_eq(_dial.step_index(), 0)
	assert_eq(GameState.get_flag(&"t.dial"), 0)


func test_restored_from_flag() -> void:
	GameState.set_flag(&"t.dial", 2)
	_make()
	_parent.add_child(_dial)
	assert_eq(_dial.step_index(), 2)
	assert_almost_eq(_dial.rotation, PI, 0.001)


func test_bad_flag_uses_initial() -> void:
	GameState.set_flag(&"t.dial", 9)
	_make()
	_dial.initial_step = 1
	_parent.add_child(_dial)
	assert_eq(_dial.step_index(), 1)


func test_set_step() -> void:
	_make()
	_parent.add_child(_dial)
	watch_signals(_dial)
	_dial.set_step(3)
	assert_eq(_dial.step_index(), 3)
	assert_eq(GameState.get_flag(&"t.dial"), 3)
	assert_signal_emitted_with_parameters(_dial, "turned", [3])
	_dial.set_step(4)
	assert_eq(_dial.step_index(), 3)
	assert_signal_emit_count(_dial, "turned", 1)


func test_locked_does_not_turn() -> void:
	_make()
	_parent.add_child(_dial)
	_dial.locked = true
	watch_signals(_dial)
	_dial.turn()
	assert_eq(_dial.step_index(), 0)
	assert_signal_not_emitted(_dial, "turned")
	_dial.set_step(2)
	assert_eq(_dial.step_index(), 2)


func test_press_on_ring_turns_and_is_consumed() -> void:
	var spy := _make(true)
	_parent.add_child(_dial)
	_click(Vector2(500, 240))
	assert_eq(_dial.step_index(), 1)
	assert_eq(spy.got, 0)


func test_press_in_centre_or_outside_is_ignored() -> void:
	var spy := _make(true)
	_parent.add_child(_dial)
	_click(Vector2(500, 300))
	_click(Vector2(500, 150))
	assert_eq(_dial.step_index(), 0)
	assert_eq(spy.got, 2)


func test_release_does_not_turn() -> void:
	_make()
	_parent.add_child(_dial)
	_click(Vector2(500, 240), false)
	assert_eq(_dial.step_index(), 0)
