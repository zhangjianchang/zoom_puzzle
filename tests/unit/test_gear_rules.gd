extends GutTest


func before_each() -> void:
	GameState.reset()


# GearRules takes Dictionary[int, int]; an untyped literal cannot be passed to it.
func _p(pairs: Dictionary) -> Dictionary[int, int]:
	var typed: Dictionary[int, int] = {}
	for k: int in pairs:
		typed[k] = pairs[k]
	return typed


func test_solution() -> void:
	assert_true(GearRules.is_solution(_p({5: 16, 9: 12})))


func test_direction_decoy_has_right_ratio_wrong_direction() -> void:
	var r := GearRules.evaluate(_p({6: 36, 7: 8, 9: 12}))
	assert_false(r["jammed"])
	assert_almost_eq(r["saw_ratio"], 2.0, 1e-6)
	assert_false(r["saw_same_direction"])


func test_ratio_decoy_has_right_direction_wrong_ratio() -> void:
	var r := GearRules.evaluate(_p({8: 18, 9: 8}))
	assert_false(r["jammed"])
	assert_almost_eq(r["saw_ratio"], 3.0, 1e-6)
	assert_true(r["saw_same_direction"])


func test_overlapping_gears_jam() -> void:
	# H1 and H3 are about 60 apart; a 16 and an 18 tooth gear press into each other.
	var r := GearRules.evaluate(_p({5: 16, 7: 18, 9: 12}))
	assert_true(r["jammed"])
	assert_true(r["spin"].is_empty())
	assert_false(GearRules.is_solution(_p({5: 16, 7: 18, 9: 12})))


func test_tray_gears_do_not_count() -> void:
	assert_true(GearRules.is_solution(_p({0: 36, 1: 18, 5: 16, 9: 12})))


func test_saw_alone_is_not_connected() -> void:
	var r := GearRules.evaluate(_p({9: 12}))
	assert_eq(r["saw_ratio"], 0.0)
	assert_false(r["saw_same_direction"])


func test_spin_is_signed_and_scaled() -> void:
	var r := GearRules.evaluate(_p({5: 16, 9: 12}))
	assert_almost_eq(r["spin"][5], -1.5, 1e-6)
	assert_almost_eq(r["spin"][9], 2.0, 1e-6)


func test_snap_points_layout() -> void:
	var pts := GearRules.snap_points()
	assert_eq(pts.size(), 10)
	assert_eq(pts[GearRules.FIRST_HOLE], GearRules.HOLES[0])
	assert_eq(pts[GearRules.SAW_INDEX], GearRules.SAW_POS)


func test_every_solution_is_h1_16_and_saw_12() -> void:
	var count := 0
	for assignment: Dictionary[int, int] in _all_placements():
		if GearRules.is_solution(assignment):
			count += 1
			assert_eq(assignment.get(5, 0), 16)
			assert_eq(assignment.get(9, 0), 12)
	assert_gt(count, 0)


# Every combination of the five gears each sitting in the tray (not placed) or on
# one of the points 5-9, no point used twice.
func _all_placements() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	_extend(0, {}, out)
	return out


func _extend(gear_i: int, placed: Dictionary, out: Array[Dictionary]) -> void:
	if gear_i == GearRules.GEAR_TEETH.size():
		out.append(_p(placed))
		return
	_extend(gear_i + 1, placed, out)
	for point: int in range(GearRules.FIRST_HOLE, GearRules.SAW_INDEX + 1):
		if placed.has(point):
			continue
		var next := placed.duplicate()
		next[point] = GearRules.GEAR_TEETH[gear_i]
		_extend(gear_i + 1, next, out)
