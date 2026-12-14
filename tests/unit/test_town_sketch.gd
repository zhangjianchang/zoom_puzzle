extends GutTest
## The town panorama's ink sketch around the mill portal: every mill line that reaches the mill's
## canvas edge is picked up outside the portal at a third of its width, nothing in the panorama runs
## into the portal, the lines are uniformly thin, the red flag is the one red and sits outside every
## portal, the church square is left open and the river colours with the sluice up to a bridge.
## docs/superpowers/specs/2026-12-14-town-panorama-design.md §5.1–5.7.

const FRAME := "res://frames/f_town/frame.tscn"
const EDGE_EPS := 0.01
const JOIN := 1.0
const PASTURE := Rect2(1380, 190, 480, 300)
const RED_NEAR := 0.26
const SLUICE_STONES: Dictionary[StringName, int] = {
	&"sawmill.sluice.stone1": 3, &"sawmill.sluice.stone2": 0, &"sawmill.sluice.stone3": 1,
}


func before_each() -> void:
	GameState.reset()


static func _map(p: Vector2) -> Vector2:
	return TownSketchBack.MILL_RECT.position + p * TownSketchBack.MILL_SCALE


static func _on_mill_edge(p: Vector2) -> bool:
	var size := ZoomConst.FRAME_SIZE
	return absf(p.x) <= EDGE_EPS or absf(p.x - size.x) <= EDGE_EPS or absf(p.y) <= EDGE_EPS or absf(p.y - size.y) <= EDGE_EPS


static func _strictly_inside(r: Rect2, p: Vector2) -> bool:
	return p.x > r.position.x and p.x < r.end.x and p.y > r.position.y and p.y < r.end.y


## Every mill stroke end on the mill canvas edge, as {point (in panorama coords), width, color}.
static func _mill_joins() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s: SketchStroke in MillSketchBack.strokes():
		for p: Vector2 in [s.points[0], s.points[s.points.size() - 1]]:
			if _on_mill_edge(p):
				out.append({"point": _map(p), "width": s.width, "color": s.color})
	return out


static func _seg_distance(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))


func test_joins_every_mill_edge_point() -> void:
	var joins := _mill_joins()
	assert_eq(joins.size(), 12, "5 left + 7 right mill edge ends")
	var town := TownSketchBack.strokes()
	for j: Dictionary in joins:
		var target: Vector2 = j["point"]
		var found := false
		for s: SketchStroke in town:
			var n := s.points.size()
			for end: int in [0, n - 1]:
				if s.points[end].distance_to(target) > JOIN:
					continue
				if absf(s.width - (j["width"] as float) * TownSketchBack.MILL_SCALE) > 0.01:
					continue
				var c: Color = j["color"]
				if absf(s.color.r - c.r) > 0.01 or absf(s.color.g - c.g) > 0.01 or absf(s.color.b - c.b) > 0.01 or absf(s.color.a - c.a) > 0.01:
					continue
				var next := s.points[1] if end == 0 else s.points[n - 2]
				assert_false(_strictly_inside(TownSketchBack.MILL_RECT, next), "the join at %s heads out of the portal" % target)
				found = true
		assert_true(found, "a panorama stroke picks up the mill line at %s (width %s)" % [target, j["width"]])


func test_nothing_dead_ends_at_mill_rect() -> void:
	var r := TownSketchBack.MILL_RECT
	var joins := _mill_joins()
	for s: SketchStroke in TownSketchBack.strokes():
		for i: int in s.points.size():
			var p := s.points[i]
			assert_false(_strictly_inside(r, p), "point %s inside the mill portal" % p)
			var near_x := (absf(p.x - r.position.x) <= 0.5 or absf(p.x - r.end.x) <= 0.5) and p.y >= r.position.y - 0.5 and p.y <= r.end.y + 0.5
			var near_y := (absf(p.y - r.position.y) <= 0.5 or absf(p.y - r.end.y) <= 0.5) and p.x >= r.position.x - 0.5 and p.x <= r.end.x + 0.5
			if near_x or near_y:
				var joined := false
				for j: Dictionary in joins:
					if p.distance_to(j["point"] as Vector2) <= JOIN:
						joined = true
				assert_true(joined, "point %s stops on the portal's edge where no mill line meets it" % p)
			if i > 0:
				var mid := (s.points[i - 1] + p) * 0.5
				assert_false(_strictly_inside(r, mid), "segment through %s cuts the portal" % mid)


func test_lines_are_thin() -> void:
	for s: SketchStroke in TownSketchBack.strokes():
		assert_between(s.width, 2.0 / 3.0 - 0.01, 4.0 / 3.0 + 0.01, "stroke width %s" % s.width)


func test_flag_is_the_only_red_and_outside_portals() -> void:
	for p: Vector2 in TownSketchBack.FLAG:
		for r: Rect2 in [TownSketchBack.MILL_RECT, PASTURE, TownSketchBack.SQUARE_RECT]:
			assert_false(r.has_point(p), "flag point %s inside %s" % [p, r])
	var foot := TownSketchBack.FLAG_FOOT
	assert_gt(foot.x, 740.0)
	assert_lt(foot.x, 800.0)
	var ridge_end := _map(Vector2(1920, 70))
	var ridge: SketchStroke = null
	for s: SketchStroke in TownSketchBack.strokes():
		if s.points[0].distance_to(ridge_end) <= JOIN or s.points[s.points.size() - 1].distance_to(ridge_end) <= JOIN:
			ridge = s
	assert_not_null(ridge, "the ridge is picked up outside the portal")
	if ridge == null:
		return
	var best := INF
	for i: int in ridge.points.size() - 1:
		best = minf(best, _seg_distance(foot, ridge.points[i], ridge.points[i + 1]))
	assert_lt(best, 2.0, "the flag stands on the ridge")
	var red := ArtPaths.CLUE_RED
	for s: SketchStroke in TownSketchBack.strokes():
		var d := Vector3(s.color.r - red.r, s.color.g - red.g, s.color.b - red.b).length()
		assert_gt(d, RED_NEAR, "a stroke coloured near the clue red: %s" % s.color)


func test_square_left_open() -> void:
	var sq := TownSketchBack.SQUARE_RECT
	var ground := Rect2(sq.position.x + 140, sq.position.y + 170, 200, 100)
	for s: SketchStroke in TownSketchBack.strokes():
		for i: int in s.points.size() - 1:
			for k: int in 17:
				var p := s.points[i].lerp(s.points[i + 1], float(k) / 16.0)
				assert_false(ground.has_point(p), "the square's open ground has a line at %s" % p)


func test_river_wash_continues_the_mill_river() -> void:
	var frame := (load(FRAME) as PackedScene).instantiate() as Node2D
	add_child_autofree(frame)
	var wash := frame.get_node(^"Art/RiverWash") as FlagVisible
	assert_false(wash.visible, "the river is paper before the sluice")
	for key: StringName in SLUICE_STONES:
		GameState.set_flag(key, SLUICE_STONES[key])
	GameState.set_flag(GameFlags.SAWMILL_SLUICE_SOLVED, true)
	assert_true(wash.visible, "the river colours with the sluice")
	var left := (wash.get_node(^"Left") as Polygon2D).polygon
	var right := (wash.get_node(^"Right") as Polygon2D).polygon
	assert_true(_has_vertex(left, Vector2(100, 930)) and _has_vertex(left, Vector2(100, 970)), "left wash meets the portal at the mill river: %s" % [left])
	assert_true(_has_vertex(right, Vector2(740, 930)) and _has_vertex(right, Vector2(740, 970)), "right wash meets the portal at the mill river: %s" % [right])
	var min_x := INF
	for p: Vector2 in left:
		min_x = minf(min_x, p.x)
	var max_x := -INF
	for p: Vector2 in right:
		max_x = maxf(max_x, p.x)
	assert_almost_eq(min_x, 0.0, 0.01, "the wash runs to the left edge")
	assert_almost_eq(max_x, TownSketchBack.BRIDGE_X, 0.01, "the wash stops at the bridge")
	assert_between(TownSketchBack.BRIDGE_X, 1000.0, 1300.0)
	var bridge := false
	for s: SketchStroke in TownSketchBack.strokes():
		var lo := INF
		var hi := -INF
		var near := true
		for p: Vector2 in s.points:
			near = near and absf(p.x - TownSketchBack.BRIDGE_X) <= 30.0
			lo = minf(lo, p.y)
			hi = maxf(hi, p.y)
		if near and lo <= 930.0 and hi >= 970.0:
			bridge = true
	assert_true(bridge, "a bridge crosses the river at BRIDGE_X")


static func _has_vertex(poly: PackedVector2Array, v: Vector2) -> bool:
	for p: Vector2 in poly:
		if p.distance_to(v) <= 0.5:
			return true
	return false


func test_whole_town_in_view() -> void:
	var strokes := TownSketchBack.strokes()
	assert_gte(strokes.size(), 40, "houses, church, pasture and hills are drawn")
	for s: SketchStroke in strokes:
		for p: Vector2 in s.points:
			assert_true(Rect2(Vector2.ZERO, ZoomConst.FRAME_SIZE).grow(0.01).has_point(p), "point %s off the canvas" % p)
