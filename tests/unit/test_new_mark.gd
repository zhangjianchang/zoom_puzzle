extends GutTest

const SOLVED := &"a.b.solved"
const SEEN := &"a.b.seen"


func before_each() -> void:
	GameState.reset()


func _make(parent: Node) -> NewMark:
	var mark := NewMark.new()
	mark.rect = Rect2(0, 0, 100, 50)
	mark.appears_when = [SOLVED]
	mark.seen_flag = SEEN
	parent.add_child(mark)
	return mark


func test_hidden_until_condition_met() -> void:
	var holder := Node2D.new()
	add_child_autofree(holder)
	var mark := _make(holder)
	assert_false(mark.is_showing())
	assert_false(mark.visible)
	GameState.set_flag(SOLVED, true)
	assert_true(mark.is_showing())
	assert_true(mark.visible)


func test_marks_itself_seen_after_a_while() -> void:
	var holder := Node2D.new()
	add_child_autofree(holder)
	var mark := _make(holder)
	GameState.set_flag(SOLVED, true)
	await wait_seconds(NewMark.SEEN_SEC + 0.5)
	assert_true(GameState.get_flag(SEEN))
	assert_false(mark.is_showing())
	assert_false(mark.visible)


func test_never_seen_while_parent_is_paused() -> void:
	var holder := Node2D.new()
	holder.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(holder)
	var mark := _make(holder)
	GameState.set_flag(SOLVED, true)
	await wait_seconds(NewMark.SEEN_SEC + 0.5)
	assert_false(GameState.get_flag(SEEN))
	assert_true(mark.is_showing())
