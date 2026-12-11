extends GutTest


func before_each() -> void:
	GameState.reset()


func _make() -> SolveCue:
	var cue := SolveCue.new()
	cue.out_cue_flags = [&"sawmill.sluice.solved", &"sawmill.gears.solved"]
	add_child_autofree(cue)
	return cue


func test_is_solve_flag() -> void:
	assert_true(SolveCue.is_solve_flag(&"sawmill.sluice.solved", true))
	assert_false(SolveCue.is_solve_flag(&"sawmill.sluice.stone1", 2))
	assert_false(SolveCue.is_solve_flag(&"sawmill.sluice.solved", false))
	assert_false(SolveCue.is_solve_flag(&"game.ending.reached", true))


func test_view_solve_flashes_without_out_cue() -> void:
	var cue := _make()
	assert_false(cue.is_flashing())
	GameState.set_flag(&"sawmill.view.solved", true)
	assert_true(cue.is_flashing())
	assert_false(cue.is_cueing_out())


func test_sluice_solve_cues_out_until_cleared() -> void:
	var cue := _make()
	GameState.set_flag(&"sawmill.sluice.solved", true)
	assert_true(cue.is_cueing_out())
	cue.clear_out_cue()
	assert_false(cue.is_cueing_out())


func test_flash_ends_after_a_second() -> void:
	var cue := _make()
	GameState.set_flag(&"sawmill.view.solved", true)
	await wait_seconds(1.0)
	assert_false(cue.is_flashing())


func test_overlays_do_not_block_the_mouse() -> void:
	var cue := _make()
	GameState.set_flag(&"sawmill.sluice.solved", true)
	for node: Node in cue.find_children("*", "Control", true, false):
		assert_eq((node as Control).mouse_filter, Control.MOUSE_FILTER_IGNORE)


func test_out_cue_clears_only_when_frame_changes() -> void:
	var cue := _make()
	GameState.set_flag(&"sawmill.sluice.solved", true)
	cue._cue_frame = &"f_sluice"
	cue._on_transition_finished(&"f_sluice")  # scrub sprang back
	assert_true(cue.is_cueing_out())
	cue._on_transition_finished(&"f_mill")
	assert_false(cue.is_cueing_out())
