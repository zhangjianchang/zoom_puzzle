extends GutTest


func before_each() -> void:
	GameState.reset()


func _stone() -> Array[int]:
	var out: Array[int] = []
	out.assign(KnotRules.stone_marks())
	return out


func test_stone_is_one_ring_run() -> void:
	assert_eq(_stone(), [2, 1, 1, 2, 2, 1, 2, 1, 2] as Array[int])
	var hits := KnotRules.runs_matching(KnotRules.stone_marks())
	assert_eq(hits.size(), 1)
	assert_eq(hits[0], 13)


func test_no_match_read_backwards_or_inverted() -> void:
	var stone := KnotRules.stone_marks()
	var reversed := PackedInt32Array()
	var inverted := PackedInt32Array()
	var both := PackedInt32Array()
	for i: int in stone.size():
		reversed.append(stone[stone.size() - 1 - i])
		inverted.append(3 - stone[i])
		both.append(3 - stone[stone.size() - 1 - i])
	assert_eq(KnotRules.runs_matching(reversed).size(), 0, "reversed")
	assert_eq(KnotRules.runs_matching(inverted).size(), 0, "inverted")
	assert_eq(KnotRules.runs_matching(both).size(), 0, "both")


func test_other_runs_differ_in_two_years() -> void:
	var stone := KnotRules.stone_marks()
	for start: int in range(0, BenchRules.ring_count() - KnotRules.STONE_LENGTH + 1):
		if start == KnotRules.STONE_FIRST:
			continue
		var diff := 0
		for i: int in KnotRules.STONE_LENGTH:
			if BenchRules.RING_WIDTHS[start + i] != stone[i]:
				diff += 1
		assert_gte(diff, 2, "run at k=%d" % start)


func test_answer_and_shortcut() -> void:
	assert_eq(KnotRules.answer(), 9)
	assert_eq(KnotRules.ring_from_bark(KnotRules.STONE_FIRST + KnotRules.STONE_LENGTH - 1), 3)
	assert_eq(KnotRules.STONE_LENGTH - KnotRules.MARKED, 7)
	assert_ne(KnotRules.STONE_LENGTH - KnotRules.MARKED, KnotRules.answer())
	assert_gt(KnotRules.answer(), 0)
	assert_lt(KnotRules.answer(), KnotRules.DIAL_STEPS)
