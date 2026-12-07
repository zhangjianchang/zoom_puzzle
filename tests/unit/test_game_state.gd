extends GutTest

func before_each() -> void:
	GameState.reset()

func test_default_false() -> void:
	assert_false(GameState.get_flag(&"x"))

func test_set_emits_once() -> void:
	watch_signals(GameState)
	GameState.set_flag(&"x")
	assert_signal_emit_count(GameState, "flag_changed", 1)
	assert_signal_emitted_with_parameters(GameState, "flag_changed", [&"x", true])
	assert_true(GameState.get_flag(&"x"))

func test_same_value_no_emit() -> void:
	GameState.set_flag(&"x")
	watch_signals(GameState)
	GameState.set_flag(&"x", true)
	assert_signal_not_emitted(GameState, "flag_changed")

func test_setting_false_on_unset_no_emit() -> void:
	watch_signals(GameState)
	GameState.set_flag(&"x", false)
	assert_signal_not_emitted(GameState, "flag_changed")

func test_has_all() -> void:
	assert_false(GameState.has_all([&"x", &"y"]))
	GameState.set_flag(&"x")
	assert_false(GameState.has_all([&"x", &"y"]))
	GameState.set_flag(&"y")
	assert_true(GameState.has_all([&"x", &"y"]))

func test_reset_clears() -> void:
	GameState.set_flag(&"x")
	GameState.set_flag(&"y", 3)
	GameState.reset()
	assert_false(GameState.get_flag(&"x"))
	assert_false(GameState.get_flag(&"y"))
	assert_false(GameState.has_all([&"x"]))
