extends GutTest

const LOGEND_DEF := "res://data/frames/f_logend.tres"
## The window crops the canvas to this vertical band.
const SAFE_TOP := 60.0
const SAFE_BOTTOM := 1140.0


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


## How many of the 360 one-degree rays out of the pith show every ring from the one inside the
## stone's first year out to the bark, and the band between each two: each crossing and each band
## midpoint lies on the canvas, inside the safe band and clear of every blocked rect.
func _countable_rays(art: LogEndArt, blocked: Array[Rect2]) -> int:
	var pith := art.pith()
	var count := 0
	for deg: int in 360:
		var dir := Vector2.from_angle(deg_to_rad(float(deg)))
		var points := PackedVector2Array()
		for j: int in range(KnotRules.STONE_FIRST - 1, BenchRules.ring_count()):
			# The pith is inside every ring circle, so the ray leaves it at the positive root.
			var from_center := pith - art.ring_center_view(j)
			var b := dir.dot(from_center)
			var c := from_center.length_squared() - art.ring_radius_view(j) * art.ring_radius_view(j)
			var hit := pith + dir * (-b + sqrt(b * b - c))
			if not points.is_empty():
				points.append((points[points.size() - 1] + hit) * 0.5)
			points.append(hit)
		if _all_visible(points, blocked):
			count += 1
	return count


func _all_visible(points: PackedVector2Array, blocked: Array[Rect2]) -> bool:
	for p: Vector2 in points:
		if p.x < 0.0 or p.x > ZoomConst.FRAME_SIZE.x or p.y < SAFE_TOP or p.y > SAFE_BOTTOM:
			return false
		for r: Rect2 in blocked:
			if r.has_point(p):
				return false
	return true


func test_stone_rings_countable_in_logend() -> void:
	var art := LogEndArt.new()  # the defaults are the log end as f_logend shows it
	add_child_autofree(art)
	var portals := (load(LOGEND_DEF) as FrameDef).portals
	assert_eq(portals.size(), 2, "the mill and knot portals both sit on the log end")
	var blocked: Array[Rect2] = []
	for p: PortalDef in portals:
		blocked.append(p.rect.grow(GrayboxFrameRing.WIDTH))
	for flipped: bool in [false, true]:
		GameState.set_flag(GameFlags.SAWMILL_BENCH_FLIPPED, flipped)
		var n := _countable_rays(art, blocked)
		assert_gte(n, 90, "countable rays with flipped=%s: %d" % [flipped, n])
