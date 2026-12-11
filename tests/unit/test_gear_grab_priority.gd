extends GutTest

const FRAME := "res://frames/f_gears/frame.tscn"


func before_each() -> void:
	GameState.reset()


func test_press_picks_the_smaller_gear_drawn_on_top() -> void:
	GameState.set_flag(&"sawmill.gears.g36", 6)  # H2, 118 px from H1: inside its big grab radius
	GameState.set_flag(&"sawmill.gears.g16", 5)  # H1
	var frame := (load(FRAME) as PackedScene).instantiate() as Node2D
	add_child_autofree(frame)
	var train := frame.get_node(^"Interactables/Train") as GearTrain
	var g16 := train.get_node(train.gears[GearRules.GEAR_TEETH.find(16)]) as Draggable
	var g36 := train.get_node(train.gears[GearRules.GEAR_TEETH.find(36)]) as Draggable
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = GearRules.HOLES[0]
	get_viewport().push_input(ev, true)
	assert_true(g16.is_dragging())
	assert_false(g36.is_dragging())
