extends GutTest


func before_each() -> void:
	GameState.reset()


func _make(flags: Array[StringName]) -> FlagVisible:
	var node := FlagVisible.new()
	node.visible_when = flags
	return node


func test_hidden_until_all_flags_set() -> void:
	var node := _make([&"a.b.one", &"a.b.two"])
	add_child_autofree(node)
	assert_false(node.visible)
	GameState.set_flag(&"a.b.one", true)
	assert_false(node.visible)
	GameState.set_flag(&"a.b.two", true)
	assert_true(node.visible)


func test_shown_at_once_when_flags_already_set() -> void:
	GameState.set_flag(&"a.b.one", true)
	var node := _make([&"a.b.one"])
	add_child_autofree(node)
	assert_true(node.visible)


func test_reattach_after_flag_change_while_detached() -> void:
	var node := _make([&"a.b.one"])
	add_child_autofree(node)
	assert_false(node.visible)
	remove_child(node)
	GameState.set_flag(&"a.b.one", true)
	add_child(node)
	assert_true(node.visible)


func test_empty_flags_always_visible() -> void:
	var node := _make([])
	add_child_autofree(node)
	assert_true(node.visible)


func test_reattach_does_not_double_connect() -> void:
	var node := _make([&"a.b.one"])
	add_child_autofree(node)
	remove_child(node)
	add_child(node)
	var mine: int = 0
	for conn: Dictionary in GameState.flag_changed.get_connections():
		if (conn["callable"] as Callable).get_object() == node:
			mine += 1
	assert_eq(mine, 1)
