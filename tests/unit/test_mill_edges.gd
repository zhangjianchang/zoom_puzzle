extends GutTest
## The mill exterior seen through the town panorama's portal: every still line that reaches the
## canvas edge stops exactly on it (the panorama picks it up outside the portal), no still line enters
## a portal's frame, the moving scenery layers never reach an edge at any boat slot or factor set, and
## the river colours with the sluice, edge to edge. docs/superpowers/specs/2026-12-14-town-panorama-design.md §5.2–5.4.

const FRAME := "res://frames/f_mill/frame.tscn"
const EDGE_EPS := 0.01
## The mill's portal rects (data/frames/f_mill.tres) and the graybox frame drawn around each.
const PORTALS: Array[Rect2] = [Rect2(80, 120, 480, 300), Rect2(1360, 140, 480, 300), Rect2(1360, 800, 480, 300)]
const FRAME_RING := 40.0
## The boat's two end slots (x 300 and x 1300) and each part's factor, default and F7 wide.
const BOAT_ENDS: Array[float] = [300.0, 1300.0]
const FACTORS: Array = [[0.04, 0.02], [0.12, 0.2], [0.25, 0.32]]
const SLUICE_STONES: Dictionary[StringName, int] = {
	&"sawmill.sluice.stone1": 3, &"sawmill.sluice.stone2": 0, &"sawmill.sluice.stone3": 1,
}


func before_each() -> void:
	GameState.reset()


## Every stroke end lying on the canvas edge, with its stroke's width and colour.
static func _edge_ends(strokes: Array[SketchStroke]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s: SketchStroke in strokes:
		for p: Vector2 in [s.points[0], s.points[s.points.size() - 1]]:
			var side := _side(p)
			if side != &"":
				out.append({"side": side, "point": p, "width": s.width, "color": s.color})
	return out


static func _side(p: Vector2) -> StringName:
	if absf(p.x) <= EDGE_EPS:
		return &"left"
	if absf(p.x - ZoomConst.FRAME_SIZE.x) <= EDGE_EPS:
		return &"right"
	if absf(p.y) <= EDGE_EPS:
		return &"top"
	if absf(p.y - ZoomConst.FRAME_SIZE.y) <= EDGE_EPS:
		return &"bottom"
	return &""


func _on_side(side: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in _edge_ends(MillSketchBack.strokes()):
		if e["side"] == side:
			out.append(e)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["point"].y < b["point"].y)
	return out


func _assert_end(e: Dictionary, y: float, y_eps: float, width: float, color: Color, what: String) -> void:
	assert_almost_eq((e["point"] as Vector2).y, y, y_eps, "%s: y" % what)
	assert_almost_eq(e["width"] as float, width, 0.001, "%s: width" % what)
	assert_true((e["color"] as Color).is_equal_approx(color), "%s: colour %s" % [what, e["color"]])


func test_left_edge_points() -> void:
	var ends := _on_side(&"left")
	var faint := Color(MillSketchBack.INK, MillSketchBack.FAINT)
	assert_eq(ends.size(), 5, "left edge ends: %s" % [ends])
	if ends.size() != 5:
		return
	# Sorted by y: lean-to eave (509.78) sits above the horizon (520–540).
	_assert_end(ends[0], 509.78, 0.1, 4.0, MillSketchBack.INK, "lean-to eave")
	assert_between((ends[1]["point"] as Vector2).y, 520.0, 540.0, "horizon y")
	assert_almost_eq(ends[1]["width"] as float, 3.0, 0.001, "horizon width")
	assert_true((ends[1]["color"] as Color).is_equal_approx(faint), "horizon is faint ink")
	_assert_end(ends[2], 760.0, 0.01, 4.0, MillSketchBack.INK, "ground")
	_assert_end(ends[3], 988.0, 0.01, 4.0, MillSketchBack.INK, "river far bank")
	_assert_end(ends[4], 1112.0, 0.01, 4.0, MillSketchBack.INK, "river near bank")


func test_right_edge_points() -> void:
	var ends := _on_side(&"right")
	var faint := Color(MillSketchBack.INK, MillSketchBack.FAINT)
	assert_eq(ends.size(), 7, "right edge ends: %s" % [ends])
	if ends.size() != 7:
		return
	_assert_end(ends[0], 70.0, 0.01, 4.0, MillSketchBack.INK, "ridge")
	var boards: Array[float] = [520.0, 580.0, 640.0, 700.0]
	for i: int in boards.size():
		_assert_end(ends[1 + i], boards[i], 0.01, 2.0, faint, "board %d" % i)
	_assert_end(ends[5], 988.0, 0.01, 4.0, MillSketchBack.INK, "river far bank")
	_assert_end(ends[6], 1112.0, 0.01, 4.0, MillSketchBack.INK, "river near bank")


func test_no_edge_points_top_or_bottom() -> void:
	assert_eq(_on_side(&"top").size(), 0, "nothing ends on the top edge")
	assert_eq(_on_side(&"bottom").size(), 0, "nothing ends on the bottom edge")


## Sampled along every segment, so a line crossing a frame between two points is caught too.
func test_strokes_stay_clear_of_portal_frames() -> void:
	for s: SketchStroke in MillSketchBack.strokes():
		for i: int in s.points.size() - 1:
			for k: int in 33:
				var p := s.points[i].lerp(s.points[i + 1], float(k) / 32.0)
				for r: Rect2 in PORTALS:
					var ring := r.grow(FRAME_RING)
					var inside := p.x > ring.position.x and p.x < ring.end.x and p.y > ring.position.y and p.y < ring.end.y
					assert_false(inside, "stroke point %s enters the frame of %s" % [p, r])


func test_moving_layers_stay_off_edges() -> void:
	for part: int in 3:
		for belt: bool in [false, true]:
			var shapes: Array[PackedVector2Array] = []
			shapes.append_array(ViewSymbolPart.scenery(part, belt))
			shapes.append_array(ViewSymbolPart.decor(part, belt))
			shapes.append_array(ViewSymbolPart.leaves(part, belt))
			shapes.append_array(ViewSymbolPart.fills(part, belt))
			assert_gt(shapes.size(), 0, "part %d has shapes" % part)
			assert_eq((FACTORS[part] as Array).size(), 2, "part %d: default and wide factor" % part)
			for factor: float in FACTORS[part]:
				for boat_x: float in BOAT_ENDS:
					var dx := MillViewpoint.layer_offset(boat_x, factor)
					for shape: PackedVector2Array in shapes:
						for p: Vector2 in shape:
							var q := p + Vector2(dx, 0.0)
							if q.x < 10.0 or q.x > 1910.0 or q.y < 10.0 or q.y > 1190.0:
								fail_test("part %d belt %s factor %s boat %s: %s near the edge" % [part, belt, factor, boat_x, q])
								return
					pass_test("part %d belt %s factor %s: clear of the edges at both boat ends" % [part, belt, factor])


func test_river_wash_follows_sluice() -> void:
	var frame := (load(FRAME) as PackedScene).instantiate() as Node2D
	add_child_autofree(frame)
	assert_null(frame.get_node_or_null(^"Art/River"), "the always-blue river is gone")
	var wash := frame.get_node(^"Art/RiverWash") as FlagVisible
	assert_false(wash.visible, "the river is paper before the sluice")
	for key: StringName in SLUICE_STONES:
		GameState.set_flag(key, SLUICE_STONES[key])
	GameState.set_flag(GameFlags.SAWMILL_SLUICE_SOLVED, true)
	assert_true(wash.visible, "the river colours once the sluice is solved")
	var left := (wash.get_node(^"Left") as Polygon2D).polygon
	var right := (wash.get_node(^"Right") as Polygon2D).polygon
	assert_almost_eq(_min_x(left), 0.0, 0.01, "the wash reaches the left edge")
	assert_almost_eq(_max_x(right), 1920.0, 0.01, "the wash reaches the right edge")
	for poly: PackedVector2Array in [left, right]:
		var ys := poly.duplicate()
		var lo := INF
		var hi := -INF
		for p: Vector2 in ys:
			lo = minf(lo, p.y)
			hi = maxf(hi, p.y)
		assert_almost_eq(lo, 990.0, 0.01, "wash top")
		assert_almost_eq(hi, 1110.0, 0.01, "wash bottom")


static func _min_x(poly: PackedVector2Array) -> float:
	var out := INF
	for p: Vector2 in poly:
		out = minf(out, p.x)
	return out


static func _max_x(poly: PackedVector2Array) -> float:
	var out := -INF
	for p: Vector2 in poly:
		out = maxf(out, p.x)
	return out
