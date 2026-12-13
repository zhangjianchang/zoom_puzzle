extends GutTest
## The mill view's symbol geometry (ViewSymbol) and the scenery each layer hides its share in
## (ViewSymbolPart.scenery): every symbol stroke is a stretch of one scenery outline.

const FAR := ViewSymbolPart.Part.FAR
const MID := ViewSymbolPart.Part.MID
const NEAR := ViewSymbolPart.Part.NEAR
const PARTS: Array[int] = [ViewSymbolPart.Part.FAR, ViewSymbolPart.Part.MID, ViewSymbolPart.Part.NEAR]
## The boat's snap points run along x 300-1300 (frames/f_mill/frame.tscn).
const BOAT_MIN_X := 300.0
const BOAT_MAX_X := 1300.0
const PORTALS: Array[Rect2] = [Rect2(80, 120, 480, 300), Rect2(1360, 140, 480, 300), Rect2(1360, 800, 480, 300)]
## Everything drawn stays on the canvas and inside the band the window shows.
const VISIBLE := Rect2(0, 60, 1920, 1080)
## A scenery outline runs on at least this far past each end of the symbol stroke it carries.
const MIN_RUN_ON := 20.0
const FRAME := "res://frames/f_mill/frame.tscn"

## The viewpoint's offset factors as the frame scene sets them, indexed by part (far, mid, near, then
## the reflections): the default set and the F7 wide set.
var _factor_sets: Array[PackedFloat32Array] = []


func before_all() -> void:
	var frame := (load(FRAME) as PackedScene).instantiate()
	var viewpoint := frame.get_node(^"Interactables/Viewpoint") as MillViewpoint
	_factor_sets = [viewpoint.factors, viewpoint.wide_factors]
	frame.free()


func before_each() -> void:
	GameState.reset()


## The layer's offsets at both ends of the boat's range and at the aligned point, for every factor set.
func _offsets(part: int) -> PackedFloat32Array:
	var out := PackedFloat32Array([0.0])
	for factors: PackedFloat32Array in _factor_sets:
		assert_eq(factors.size(), 5, "the frame sets five factors")
		if factors.size() > part:
			out.append(MillViewpoint.layer_offset(BOAT_MIN_X, factors[part]))
			out.append(MillViewpoint.layer_offset(BOAT_MAX_X, factors[part]))
	return out


func _distance_to_polyline(p: Vector2, line: PackedVector2Array) -> float:
	if line.size() == 1:
		return p.distance_to(line[0])
	var best := INF
	for i: int in line.size() - 1:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])))
	return best


func _distance_to_any(p: Vector2, lines: Array[PackedVector2Array]) -> float:
	var best := INF
	for line: PackedVector2Array in lines:
		best = minf(best, _distance_to_polyline(p, line))
	return best


## Largest distance from a point of `stroke` to the polyline `line`.
func _max_distance(stroke: PackedVector2Array, line: PackedVector2Array) -> float:
	var worst := 0.0
	for p: Vector2 in stroke:
		worst = maxf(worst, _distance_to_polyline(p, line))
	return worst


## Largest distance of a point of `stroke` from the circle.
func _off_circle(stroke: PackedVector2Array, center: Vector2, radius: float) -> float:
	var worst := 0.0
	for p: Vector2 in stroke:
		worst = maxf(worst, absf(p.distance_to(center) - radius))
	return worst


func _on_a_circle(stroke: PackedVector2Array) -> bool:
	return (_off_circle(stroke, ViewSymbol.BIG_CENTER, ViewSymbol.BIG_RADIUS) <= 1.0
		or _off_circle(stroke, ViewSymbol.SMALL_CENTER, ViewSymbol.SMALL_RADIUS) <= 1.0)


func _is_arrow(stroke: PackedVector2Array) -> bool:
	var p := stroke[0]
	return (absf(p.distance_to(ViewSymbol.BIG_CENTER) - 170.0) <= 1.0
		or absf(p.distance_to(ViewSymbol.SMALL_CENTER) - 100.0) <= 1.0)


## A two-point stroke from the big circle to the small one.
func _is_tangent(stroke: PackedVector2Array) -> bool:
	return (stroke.size() == 2
		and absf(stroke[0].distance_to(ViewSymbol.BIG_CENTER) - ViewSymbol.BIG_RADIUS) <= 0.5
		and absf(stroke[1].distance_to(ViewSymbol.SMALL_CENTER) - ViewSymbol.SMALL_RADIUS) <= 0.5)


func _all_above_water(stroke: PackedVector2Array) -> bool:
	for p: Vector2 in stroke:
		if p.y > ViewSymbol.WATER_Y + 0.01:
			return false
	return true


func _all_below_water(stroke: PackedVector2Array) -> bool:
	for p: Vector2 in stroke:
		if p.y < ViewSymbol.WATER_Y - 0.01:
			return false
	return true


func _segment_hits_rect(a: Vector2, b: Vector2, r: Rect2) -> bool:
	if r.has_point(a) or r.has_point(b):
		return true
	var corners := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	for i: int in 4:
		if Geometry2D.segment_intersects_segment(a, b, corners[i], corners[(i + 1) % 4]) != null:
			return true
	return false


## Everything a layer draws: outlines, decoration, leaves and paper fills.
func _all_lines(part: int, belt: bool) -> Array[PackedVector2Array]:
	var lines: Array[PackedVector2Array] = []
	lines.append_array(ViewSymbolPart.scenery(part, belt))
	lines.append_array(ViewSymbolPart.decor(part, belt))
	lines.append_array(ViewSymbolPart.leaves(part, belt))
	lines.append_array(ViewSymbolPart.fills(part, belt))
	return lines


## Path length along `line` from point index `from` to index `to`.
func _path_length(line: PackedVector2Array, from: int, to: int) -> float:
	var total := 0.0
	for i: int in range(mini(from, to), maxi(from, to)):
		total += line[i].distance_to(line[i + 1])
	return total


## One assert for a whole sweep of checks: passes when nothing was collected, else shows the first few.
func _assert_none(bad: PackedStringArray, what: String) -> void:
	assert_true(bad.is_empty(), "%s: %d failures, first: %s" % [what, bad.size(), "; ".join(bad.slice(0, 5))])


func _nearest_index(line: PackedVector2Array, p: Vector2) -> int:
	var best := 0
	for i: int in line.size():
		if line[i].distance_to(p) < line[best].distance_to(p):
			best = i
	return best


func test_geometry_unchanged() -> void:
	assert_eq(ViewSymbol.WATER_Y, 760.0)
	assert_eq(ViewSymbol.BIG_CENTER, Vector2(700, 760))
	assert_eq(ViewSymbol.BIG_RADIUS, 120.0)
	assert_eq(ViewSymbol.SMALL_CENTER, Vector2(930, 760))
	assert_eq(ViewSymbol.SMALL_RADIUS, 60.0)


func test_quarters_cover_both_circles() -> void:
	var circles: Array[Vector3] = [
		Vector3(ViewSymbol.BIG_CENTER.x, ViewSymbol.BIG_CENTER.y, ViewSymbol.BIG_RADIUS),
		Vector3(ViewSymbol.SMALL_CENTER.x, ViewSymbol.SMALL_CENTER.y, ViewSymbol.SMALL_RADIUS)]
	for belt: bool in [false, true]:
		var arcs: Array[PackedVector2Array] = []
		for part: int in [FAR, MID]:
			for s: PackedVector2Array in ViewSymbol.strokes(part, belt):
				if s != ViewSymbol.belt_upper():
					arcs.append(s)
		assert_eq(arcs.size(), 4, "belt=%s" % belt)
		var mirrored: Array[PackedVector2Array] = []
		for s: PackedVector2Array in arcs:
			assert_true(_on_a_circle(s), "every arc point lies on its circle")
			mirrored.append(ViewSymbol.mirror(s))
		var bad := PackedStringArray()
		for c: Vector3 in circles:
			var center := Vector2(c.x, c.y)
			for deg: int in range(180, 361, 2):
				var p := center + Vector2.from_angle(deg_to_rad(deg)) * c.z
				if _distance_to_any(p, arcs) >= 1.0:
					bad.append("r=%s at %d deg" % [c.z, deg])
			for deg: int in range(0, 181, 2):
				var p := center + Vector2.from_angle(deg_to_rad(deg)) * c.z
				if _distance_to_any(p, mirrored) >= 1.0:
					bad.append("mirrored r=%s at %d deg" % [c.z, deg])
		_assert_none(bad, "circles covered within 1 px, belt=%s" % belt)


func test_arcs_are_sampled_finely() -> void:
	var bad := PackedStringArray()
	for belt: bool in [false, true]:
		for s: PackedVector2Array in ViewSymbol.full(belt):
			if _is_tangent(s) or _is_tangent(ViewSymbol.mirror(s)):
				continue
			var center := ViewSymbol.BIG_CENTER if s[0].x < 815.0 else ViewSymbol.SMALL_CENTER
			if _is_arrow(s) or _is_arrow(ViewSymbol.mirror(s)):
				continue
			for i: int in s.size() - 1:
				var step := absf(rad_to_deg((s[i] - center).angle_to(s[i + 1] - center)))
				if step > 4.0 + 1e-3:
					bad.append("belt=%s %s: %.2f deg" % [belt, s[i], step])
	_assert_none(bad, "arc steps at most 4 deg")


func test_belt_is_upper_outer_tangent() -> void:
	var b := ViewSymbol.belt_upper()
	assert_eq(b.size(), 2)
	var p1 := b[0]
	var p2 := b[1]
	assert_almost_eq(p1.distance_to(ViewSymbol.BIG_CENTER), ViewSymbol.BIG_RADIUS, 0.5)
	assert_almost_eq(p2.distance_to(ViewSymbol.SMALL_CENTER), ViewSymbol.SMALL_RADIUS, 0.5)
	var t := p2 - p1
	var r1 := p1 - ViewSymbol.BIG_CENTER
	var r2 := p2 - ViewSymbol.SMALL_CENTER
	assert_lt(absf(r1.dot(t)), 1e-3 * r1.length() * t.length())
	assert_lt(absf(r2.dot(t)), 1e-3 * r2.length() * t.length())
	assert_lt(p1.y, ViewSymbol.WATER_Y)
	assert_lt(p2.y, ViewSymbol.WATER_Y)
	# Both centres on the same side of the line: an outer tangent, so the belt does not cross.
	var side_big := t.cross(ViewSymbol.BIG_CENTER - p1)
	var side_small := t.cross(ViewSymbol.SMALL_CENTER - p1)
	assert_gt(side_big * side_small, 0.0)


func test_layers_per_variant() -> void:
	assert_eq(ViewSymbol.strokes(NEAR, false).size(), 3)
	assert_eq(ViewSymbol.strokes(NEAR, true).size(), 0)
	assert_eq(ViewSymbol.strokes(MID, true).size(), ViewSymbol.strokes(MID, false).size() + 1)
	var far_arrows := ViewSymbol.strokes(FAR, false)
	var far_belt := ViewSymbol.strokes(FAR, true)
	assert_eq(far_belt.size(), far_arrows.size())
	for i: int in far_arrows.size():
		assert_eq(far_belt[i], far_arrows[i])


func test_full_symbol_counts() -> void:
	for belt: bool in [false, true]:
		var upper := 0
		var lower := 0
		var arrows := 0
		var tangents := 0
		var full := ViewSymbol.full(belt)
		for s: PackedVector2Array in full:
			if _on_a_circle(s) and s.size() > 2:
				if _all_above_water(s):
					upper += 1
				elif _all_below_water(s):
					lower += 1
			elif _is_arrow(s):
				assert_true(_all_above_water(s), "arrows stay above the water")
				arrows += 1
			elif _is_tangent(s) or _is_tangent(ViewSymbol.mirror(s)):
				tangents += 1
		assert_eq(upper, 4, "quarter arcs, belt=%s" % belt)
		assert_eq(lower, 4, "mirrored arcs, belt=%s" % belt)
		assert_eq(arrows, 0 if belt else 3, "arrows, belt=%s" % belt)
		assert_eq(tangents, 2 if belt else 0, "tangents, belt=%s" % belt)
		assert_eq(full.size(), 10 if belt else 11, "belt=%s" % belt)


func test_arrows_turn_clockwise() -> void:
	var near := ViewSymbol.strokes(NEAR, false)
	var centers: Array[Vector2] = [ViewSymbol.BIG_CENTER, ViewSymbol.SMALL_CENTER, ViewSymbol.SMALL_CENTER]
	var radii: Array[float] = [170.0, 100.0, 100.0]
	var spans: Array[Vector2] = [Vector2(-150, -30), Vector2(-150, -95), Vector2(-85, -30)]
	for i: int in 3:
		var s := near[i]
		var start := centers[i] + Vector2.from_angle(deg_to_rad(spans[i].x)) * radii[i]
		var tip := centers[i] + Vector2.from_angle(deg_to_rad(spans[i].y)) * radii[i]
		assert_lt(s[0].distance_to(start), 0.01, "arrow %d starts at %s deg" % [i, spans[i].x])
		assert_lt(s[s.size() - 1].distance_to(tip), 0.01, "arrow %d ends at its tip, %s deg" % [i, spans[i].y])
		# The leaf lies behind the tip: every point is at most at the tip's angle.
		var bad := PackedStringArray()
		for p: Vector2 in s:
			if rad_to_deg((p - centers[i]).angle()) > spans[i].y + 0.01:
				bad.append(str(p))
		_assert_none(bad, "arrow %d stays behind its tip" % i)


func test_symbol_pieces_lie_on_scenery() -> void:
	for part: int in PARTS:
		for belt: bool in [false, true]:
			var scenery := ViewSymbolPart.scenery(part, belt)
			for k: int in ViewSymbol.strokes(part, belt).size():
				var s := ViewSymbol.strokes(part, belt)[k]
				var best := INF
				for line: PackedVector2Array in scenery:
					best = minf(best, _max_distance(s, line))
				assert_lte(best, 1.5, "part %d stroke %d, belt=%s" % [part, k, belt])


func test_scenery_runs_past_symbol_ends() -> void:
	# An outline does not stop where its symbol stroke stops; the one exception is an arrow's
	# head, which is the leaf at the end of its branch.
	for part: int in PARTS:
		for belt: bool in [false, true]:
			var scenery := ViewSymbolPart.scenery(part, belt)
			for k: int in ViewSymbol.strokes(part, belt).size():
				var s := ViewSymbol.strokes(part, belt)[k]
				var host := PackedVector2Array()
				for line: PackedVector2Array in scenery:
					if _max_distance(s, line) <= 1.5:
						host = line
						break
				if host.is_empty():
					continue  # reported by test_symbol_pieces_lie_on_scenery
				var first := _nearest_index(host, s[0])
				var last := _nearest_index(host, s[s.size() - 1])
				var before := _path_length(host, 0, mini(first, last))
				var after := _path_length(host, maxi(first, last), host.size() - 1)
				var tail := before if first <= last else after
				var head := after if first <= last else before
				var what := "part %d stroke %d, belt=%s" % [part, k, belt]
				assert_gte(tail, MIN_RUN_ON, "runs on before the start: " + what)
				if not _is_arrow(s):
					assert_gte(head, MIN_RUN_ON, "runs on past the end: " + what)


func test_offsets_cover_both_factor_sets() -> void:
	assert_eq(_factor_sets.size(), 2)
	# Near reaches about -179 / +141 with the wide set, -140 / +110 with the default one.
	var near := _offsets(NEAR)
	assert_almost_eq(Array(near).min(), (BOAT_MIN_X - MillViewpoint.ALIGNED_X) * 0.32, 0.01)
	assert_almost_eq(Array(near).max(), (BOAT_MAX_X - MillViewpoint.ALIGNED_X) * 0.32, 0.01)
	assert_true(near.has(MillViewpoint.layer_offset(BOAT_MIN_X, _factor_sets[0][NEAR])))


func test_scenery_avoids_portals() -> void:
	var bad := PackedStringArray()
	for part: int in PARTS:
		for belt: bool in [false, true]:
			for dx: float in _offsets(part):
				for line: PackedVector2Array in _all_lines(part, belt):
					for i: int in line.size():
						var a := line[i] + Vector2(dx, 0.0)
						var b := line[mini(i + 1, line.size() - 1)] + Vector2(dx, 0.0)
						for r: Rect2 in PORTALS:
							if _segment_hits_rect(a, b, r):
								bad.append("part %d, belt=%s, offset %s: %s-%s enters %s" % [part, belt, dx, a, b, r])
	_assert_none(bad, "nothing drawn enters a portal")


func test_scenery_stays_on_canvas() -> void:
	var bad := PackedStringArray()
	for part: int in PARTS:
		for belt: bool in [false, true]:
			for dx: float in _offsets(part):
				for line: PackedVector2Array in _all_lines(part, belt):
					for p: Vector2 in line:
						var q := p + Vector2(dx, 0.0)
						if not VISIBLE.has_point(q):
							bad.append("part %d, belt=%s, offset %s: %s" % [part, belt, dx, q])
	_assert_none(bad, "everything drawn stays on the visible canvas")


func test_far_and_mid_stay_above_the_water() -> void:
	# They stand behind the channel: only the reflection reaches into it.
	for part: int in [FAR, MID]:
		for belt: bool in [false, true]:
			for line: PackedVector2Array in _all_lines(part, belt):
				assert_true(_all_above_water(line), "part %d, belt=%s" % [part, belt])


func test_fills_never_hide_a_farther_symbol() -> void:
	# Layers draw far to near; at the aligned point a nearer layer's paper must not cover a farther
	# layer's share of the symbol (or its highlight).
	var bad := PackedStringArray()
	for belt: bool in [false, true]:
		var behind: Array[PackedVector2Array] = []
		for part: int in PARTS:
			for fill: PackedVector2Array in ViewSymbolPart.fills(part, belt):
				for s: PackedVector2Array in behind:
					for p: Vector2 in s:
						if Geometry2D.is_point_in_polygon(p, fill):
							bad.append("part %d, belt=%s: fill covers %s" % [part, belt, p])
			behind.append_array(ViewSymbol.strokes(part, belt))
	_assert_none(bad, "no fill covers a farther layer's symbol")


func test_frame_uses_the_sketch() -> void:
	var frame := (load("res://frames/f_mill/frame.tscn") as PackedScene).instantiate() as Node2D
	add_child_autofree(frame)
	assert_true(frame.get_node(^"Art/Back") is MillSketchBack)
	assert_true(frame.get_node(^"Interactables/Boat/Eye") is Node2D)
	assert_false((frame.get_node(^"Art/ViewNear") as ViewSymbolPart).is_belt())
	GameState.set_flag(GameFlags.SKETCH_BELT, true)
	assert_true((frame.get_node(^"Art/Reflection/ReflectMid") as ViewSymbolPart).is_belt())


func test_nothing_else_inside_the_wheels() -> void:
	# At the aligned point the two wheels read clean: no layer draws anything inside either circle
	# (on it is the symbol itself; the reflection is the same picture mirrored).
	const MARGIN := 2.0
	var circles: Array[Vector3] = [
		Vector3(ViewSymbol.BIG_CENTER.x, ViewSymbol.BIG_CENTER.y, ViewSymbol.BIG_RADIUS),
		Vector3(ViewSymbol.SMALL_CENTER.x, ViewSymbol.SMALL_CENTER.y, ViewSymbol.SMALL_RADIUS)]
	var bad := PackedStringArray()
	for part: int in PARTS:
		for belt: bool in [false, true]:
			var lines: Array[PackedVector2Array] = []
			lines.append_array(ViewSymbolPart.scenery(part, belt))
			lines.append_array(ViewSymbolPart.decor(part, belt))
			lines.append_array(ViewSymbolPart.leaves(part, belt))
			for line: PackedVector2Array in lines:
				for i: int in line.size():
					var a := line[i]
					var b := line[mini(i + 1, line.size() - 1)]
					for c: Vector3 in circles:
						var center := Vector2(c.x, c.y)
						var q := Geometry2D.get_closest_point_to_segment(center, a, b)
						if q.distance_to(center) < c.z - MARGIN:
							bad.append("part %d, belt=%s: %s inside r=%s" % [part, belt, q, c.z])
	_assert_none(bad, "nothing drawn inside a wheel")


## Length (tip to base) and largest half width of a leaf outline from ViewSymbol.arrow_leaf or
## ViewSymbolPart.leaves: the tip first, the base halfway round.
func _leaf_size(leaf: PackedVector2Array) -> Vector2:
	var tip := leaf[0]
	var base := leaf[leaf.size() / 2]
	var half := 0.0
	for p: Vector2 in leaf:
		half = maxf(half, absf((base - tip).normalized().cross(p - tip)))
	return Vector2(tip.distance_to(base), half)


func test_arrow_heads_look_like_the_leaves() -> void:
	# Off the aligned point an arrow's head must not stand out from the near tree's other leaves.
	var decor := ViewSymbolPart.leaves(NEAR, true)
	assert_gt(decor.size(), 0)
	var leaf := _leaf_size(decor[0])
	for i: int in decor.size():
		assert_almost_eq(_leaf_size(decor[i]), leaf, Vector2(0.01, 0.01), "decor leaf %d" % i)
	for i: int in ViewSymbol.ARROW_RADII.size():
		var head := _leaf_size(ViewSymbol.arrow_leaf(i))
		assert_almost_eq(head, leaf, Vector2(1.0, 1.0), "arrow %d's head is a leaf's size" % i)
	assert_eq(ViewSymbolPart.LEAF, Vector2(ViewSymbol.LEAF_LENGTH, ViewSymbol.LEAF_HALF_WIDTH))


func test_lit_arrows_keep_their_point() -> void:
	# Solved, each arrow is lit as a shaft and a broad head: the shaft stops inside the head so the
	# head keeps its point, the head is clearly wider than the lit shaft, and it covers the ink leaf
	# under it, including the point its wide outline draws past the tip.
	var bad := PackedStringArray()
	for i: int in ViewSymbol.ARROW_RADII.size():
		var lit := ViewSymbolPart.lit_arrow(i)
		assert_eq(lit.size(), 2)
		var shaft := lit[0]
		var head := lit[1]
		var center := ViewSymbol.ARROW_CENTERS[i]
		var r := ViewSymbol.ARROW_RADII[i]
		var ink := ViewSymbol.arrow_leaf(i)
		var tip := ink[0]
		assert_lt(shaft[0].distance_to(ViewSymbol.arrow(i)[0]), 0.01, "arrow %d's lit shaft starts with it" % i)
		assert_true(Geometry2D.is_point_in_polygon(shaft[shaft.size() - 1], head), "arrow %d's shaft ends in its head" % i)
		assert_gt(shaft[shaft.size() - 1].distance_to(head[0]), 10.0, "arrow %d's shaft stops short of the lit tip" % i)
		assert_gte(_leaf_size(head).y, 2.5 * ViewSymbolPart.HIGHLIGHT_WIDTH / 2.0, "arrow %d's lit head is broad" % i)
		# The lit tip lies on the arc, ahead of the ink tip by more than the ink outline's point.
		var half_angle := absf((ink[1] - tip).angle_to(ink[ink.size() / 2] - tip))
		var ink_point := ViewSymbolPart.WIDTHS[ViewSymbolPart.Part.NEAR] * 0.5 / sin(half_angle)
		assert_almost_eq(head[0].distance_to(center), r, 0.01)
		assert_gt(head[0].distance_to(tip), ink_point + 1.0, "arrow %d's lit tip passes the ink point" % i)
		var ahead_deg := ViewSymbol.ARROW_TO_DEG[i] + rad_to_deg(ViewSymbolPart.LIT_TIP_AHEAD / r)
		for p: Vector2 in head:
			if rad_to_deg((p - center).angle()) > ahead_deg + 0.01:
				bad.append("arrow %d: lit head point %s ahead of its tip" % [i, p])
		for p: Vector2 in ink:
			if not Geometry2D.is_point_in_polygon(p, head):
				bad.append("arrow %d: ink leaf point %s outside the lit head" % [i, p])
	_assert_none(bad, "lit heads point the way and cover the ink leaves")


## The turn, in degrees, the line makes at point index i (0 straight on, 180 doubling back).
func _turn_deg(line: PackedVector2Array, i: int) -> float:
	return absf(rad_to_deg((line[i] - line[i - 1]).angle_to(line[i + 1] - line[i])))


func test_arrow_strokes_do_not_double_back_at_the_tip() -> void:
	# A wide stroke that doubles back draws a spike past the corner: an arrow's stroke reaches its
	# tip round the leaf's side, never straight off the arc and back.
	for i: int in ViewSymbol.ARROW_RADII.size():
		var s := ViewSymbol.arrow(i)
		var tip := s[s.size() - 1]
		var at := -1
		for k: int in range(1, s.size() - 1):
			if s[k].distance_to(tip) < 0.01:
				at = k
				break
		assert_gt(at, 0, "arrow %d passes its tip round the leaf" % i)
		if at > 0:
			assert_lt(_turn_deg(s, at), 120.0, "arrow %d's turn at the tip" % i)
		var leaf := ViewSymbol.round_from_base(ViewSymbol.arrow_leaf(i))
		assert_eq(leaf[0], leaf[leaf.size() - 1], "a closed outline")
		assert_eq(leaf[leaf.size() / 2], ViewSymbol.arrow_leaf(i)[0], "the tip halfway round")
