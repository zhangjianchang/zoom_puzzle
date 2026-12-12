extends GutTest


func before_each() -> void:
	GameState.reset()


func _bbox(pts: PackedVector2Array) -> Rect2:
	var r := Rect2(pts[0], Vector2.ZERO)
	for p: Vector2 in pts:
		r = r.expand(p)
	return r


func _area(pts: PackedVector2Array) -> float:
	var a := 0.0
	for i: int in pts.size():
		var p: Vector2 = pts[i]
		var q: Vector2 = pts[(i + 1) % pts.size()]
		a += p.x * q.y - q.x * p.y
	return absf(a) * 0.5


func _turned(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Vector2 in pts:
		out.append(-p)
	return out


func _ints(a: Array) -> PackedInt32Array:
	return PackedInt32Array(a)


func test_slot_points() -> void:
	assert_eq(BenchRules.slot_point(0), Vector2(768, 600))
	assert_eq(BenchRules.slot_point(4), Vector2(1152, 600))
	assert_eq(BenchRules.snap_points().size(), 10)
	assert_eq(BenchRules.snap_points()[5], BenchRules.slot_point(0))


func test_rings_nest_and_reach_bark() -> void:
	assert_eq(BenchRules.ring_count(), 24)
	assert_almost_eq(BenchRules.ring_radius(23), 240.0, 0.001)
	for k: int in range(1, BenchRules.ring_count()):
		var gap: float = BenchRules.ring_center(k - 1).distance_to(BenchRules.ring_center(k))
		assert_lt(gap + BenchRules.ring_radius(k - 1), BenchRules.ring_radius(k), "ring %d" % k)


func test_arcs_in_strip() -> void:
	var full := BenchRules.arcs_in_strip(Vector2.ZERO, 100.0, -200.0, 200.0)
	assert_eq(full.size(), 1)
	assert_almost_eq(full[0].y - full[0].x, TAU, 0.001)
	assert_eq(BenchRules.arcs_in_strip(Vector2.ZERO, 100.0, 150.0, 200.0).size(), 0)
	var two := BenchRules.arcs_in_strip(Vector2.ZERO, 100.0, 0.0, 50.0)
	assert_eq(two.size(), 2)
	var total := 0.0
	for a: Vector2 in two:
		assert_lt(a.x, a.y)
		total += a.y - a.x
	assert_almost_eq(total, 2.0 * (acos(0.0) - acos(0.5)), 0.001)


func test_outline_arc_steps_are_small() -> void:
	for b: int in 5:
		var pts := BenchRules.board_outline(b)
		for i: int in pts.size():
			var p: Vector2 = pts[i] + BenchRules.slot_point(b) - BenchRules.LOG_CENTER
			var q: Vector2 = pts[(i + 1) % pts.size()] + BenchRules.slot_point(b) - BenchRules.LOG_CENTER
			# The straight saw cuts are vertical chords; only the arcs are limited.
			if absf(p.length() - 240.0) < 0.01 and absf(q.length() - 240.0) < 0.01 and absf(p.x - q.x) > 0.01:
				assert_lt(absf(angle_difference(p.angle(), q.angle())), deg_to_rad(4.0) + 0.0001)


func test_outer_board_turned_matches_other_outer() -> void:
	for pair: Vector2i in [Vector2i(0, 4), Vector2i(1, 3), Vector2i(4, 0), Vector2i(3, 1)]:
		var a := _turned(BenchRules.board_outline(pair.x))
		var b := BenchRules.board_outline(pair.y)
		var ra := _bbox(a)
		var rb := _bbox(b)
		assert_almost_eq(ra.position, rb.position, Vector2(0.01, 0.01))
		assert_almost_eq(ra.size, rb.size, Vector2(0.01, 0.01))
		assert_almost_eq(_area(a), _area(b), 0.5)


func test_solved_turn() -> void:
	assert_eq(BenchRules.solved_turn(_ints([5, 6, 7, 8, 9]), _ints([0, 0, 0, 0, 0])), 0)
	assert_eq(BenchRules.solved_turn(_ints([9, 8, 7, 6, 5]), _ints([1, 1, 1, 1, 1])), 1)
	assert_eq(BenchRules.solved_turn(_ints([5, 6, 7, 8, 9]), _ints([0, 0, 1, 0, 0])), -1)
	assert_eq(BenchRules.solved_turn(_ints([5, 8, 7, 6, 9]), _ints([0, 1, 0, 1, 0])), -1)
	assert_eq(BenchRules.solved_turn(_ints([5, 6, 7, 8, 2]), _ints([0, 0, 0, 0, 0])), -1)


func _perms(items: Array, cur: Array, out: Array) -> void:
	if items.is_empty():
		out.append(cur.duplicate())
		return
	for i: int in items.size():
		var rest := items.duplicate()
		rest.remove_at(i)
		var nxt := cur.duplicate()
		nxt.append(items[i])
		_perms(rest, nxt, out)


func test_only_two_solutions() -> void:
	var perms: Array = []
	_perms([5, 6, 7, 8, 9], [], perms)
	assert_eq(perms.size(), 120)
	var hits := 0
	for p: Array in perms:
		for mask: int in 32:
			var t := PackedInt32Array()
			for k: int in 5:
				t.append((mask >> k) & 1)
			if BenchRules.solved_turn(_ints(p), t) != -1:
				hits += 1
	assert_eq(hits, 2)
