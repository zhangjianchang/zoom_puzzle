class_name TownSketchBack
extends Node2D
## The town panorama as an ink sketch on paper, seen from across the river: the town climbs a slope
## from the sawmill at the lower left to the pasture at the upper right, distant mountains behind it,
## the river across the lower part, a strip of our own bank at the bottom. Around the mill portal the
## sketch picks up every line of the mill exterior that reaches its canvas edge, at a third of its
## width, so the portal shows no edge. All lines are thin, as thin as the mill seen at a third of its
## size. The red flag on the mill's roof, outside the portal, is the frame's one red.
## docs/superpowers/specs/2026-12-14-town-panorama-design.md §5.1–5.7.

const PAPER := MillSketchBack.PAPER
const INK := MillSketchBack.INK
## The mill portal (town_to_mill) and its scale: a mill point p is MILL_RECT.position + p * MILL_SCALE.
const MILL_RECT := Rect2(100, 600, 640, 400)
const MILL_SCALE := 640.0 / 1920.0
## Where the church square's portal will go; its lower middle is open, sloping ground (§5.6).
const SQUARE_RECT := Rect2(900, 500, 480, 300)
## The pasture portal (town_to_pasture): fences, a tree and the painter's hut, shown bare.
const PASTURE_RECT := Rect2(1380, 190, 480, 300)
## The bridge downstream of the mill; the river's colour (Art/RiverWash) stops at its upstream rail.
const BRIDGE_X := 1130.0
## The flag on the mill house's roof, on the ridge outside the portal (ridge y = 600 + 70 / 3).
const FLAG_FOOT := Vector2(772.0, 600.0 + 70.0 / 3.0)
const FLAG: PackedVector2Array = [Vector2(773, 585), Vector2(801, 591), Vector2(773, 598)]
const FLAG_TOP_Y := 584.0
## Line widths: the mill's ink (4), faint (3) and thin (2) lines at a third of their size.
const W_INK := 4.0 / 3.0
const W_FAINT := 1.0
const W_THIN := 2.0 / 3.0
## The mill house's right wall, mirroring its left wall (mill x 1300) about the roof's ends.
const HOUSE_RIGHT_X := 800.0
## The river's banks at the right edge: the river widens downstream.
const FAR_BANK_RIGHT_Y := 905.0
const NEAR_BANK_RIGHT_Y := 1010.0


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, ZoomConst.FRAME_SIZE), PAPER)
	SketchStroke.draw_all(self, strokes())
	draw_colored_polygon(FLAG, ArtPaths.CLUE_RED)


static func strokes() -> Array[SketchStroke]:
	var out: Array[SketchStroke] = []
	out.append_array(_left_of_mill())
	out.append_array(_mill_house())
	out.append_array(_river())
	var hill := _hill()
	out.append(SketchStroke.new(hill, W_FAINT, INK))
	out.append(SketchStroke.new(_mountains(hill), W_FAINT, _faint()))
	out.append_array(_square_and_church())
	out.append_array(_town())
	out.append_array(_pasture())
	out.append_array(_our_bank())
	return out


## A mill point in panorama coordinates.
static func _m(p: Vector2) -> Vector2:
	return MILL_RECT.position + p * MILL_SCALE


static func _y(mill_y: float) -> float:
	return MILL_RECT.position.y + mill_y * MILL_SCALE


static func _faint() -> Color:
	return Color(INK, MillSketchBack.FAINT)


static func _line(a: Vector2, b: Vector2, width: float, color: Color) -> SketchStroke:
	return SketchStroke.new(PackedVector2Array([a, b]), width, color)


static func _poly(points: Array[Vector2], width: float, color: Color) -> SketchStroke:
	return SketchStroke.new(PackedVector2Array(points), width, color)


## `line` followed by `more`, whose first point (the shared joint) is dropped.
static func _joined(line: PackedVector2Array, more: PackedVector2Array) -> PackedVector2Array:
	var out := line.duplicate()
	out.append_array(more.slice(1))
	return out


## Left of the portal: the lean-to's eave runs on to its last post, the horizon seen under it rises
## into a low ridge, and the ground and the river's banks run to the edge.
static func _left_of_mill() -> Array[SketchStroke]:
	var x0 := MILL_RECT.position.x
	var faint := _faint()
	# The mill's eave runs (22, 508)-(318, 484) and meets the mill's left edge at this y.
	var eave_slope := (484.0 - 508.0) / (318.0 - 22.0)
	var eave_y := _y(508.0 - 22.0 * eave_slope)
	var post_x := 42.0
	var post_top := Vector2(post_x, eave_y + (post_x - x0) * eave_slope)
	var ground_y := _y(MillSketchBack.CHANNEL.position.y)
	var horizon := SketchStroke.bezier(Vector2(x0, _y(MillSketchBack.HORIZON_LEFT_Y)), Vector2(70, 777.6),
		Vector2(45, 777.8), Vector2(0, 760))
	var out: Array[SketchStroke] = [
		_line(Vector2(x0, eave_y), post_top, W_INK, INK),
		_line(post_top, Vector2(post_x, ground_y), W_INK, INK),
		SketchStroke.new(horizon, W_FAINT, faint),
		_line(Vector2(x0, ground_y), Vector2(0, ground_y), W_INK, INK),
		_line(Vector2(x0, _y(MillSketchBack.RIVER.position.y - 2.0)), Vector2(0, _y(MillSketchBack.RIVER.position.y - 2.0)), W_INK, INK),
		_line(Vector2(x0, _y(MillSketchBack.RIVER.end.y + 2.0)), Vector2(0, _y(MillSketchBack.RIVER.end.y + 2.0)), W_INK, INK),
	]
	# A small tree on the ridge.
	out.append_array(_tree(Vector2(18, 764), 26.0, 12.0))
	return out


## Right of the portal: the rest of the mill house. The ridge and the wall boards run on to the house's
## right end, whose roof slope and wall mirror its left end inside the portal; the flag's pole stands
## on the ridge.
static func _mill_house() -> Array[SketchStroke]:
	var x1 := MILL_RECT.end.x
	var ridge_y := _y(MillSketchBack.RIDGE_Y)
	var eave_y := _y(182.0)
	# Inside the portal the roof's left slope rises from x 512 (eave) to 548.67 (ridge), the wall at 533.33.
	var ridge_end := HOUSE_RIGHT_X - (_m(Vector2(1346, 0)).x - _m(Vector2(MillSketchBack.HOUSE_X, 0)).x)
	var eave_end := HOUSE_RIGHT_X + (_m(Vector2(MillSketchBack.HOUSE_X, 0)).x - _m(Vector2(1236, 0)).x)
	var far_bank := _y(MillSketchBack.RIVER.position.y - 2.0)
	var out: Array[SketchStroke] = [
		_poly([Vector2(x1, ridge_y), Vector2(ridge_end, ridge_y), Vector2(eave_end, eave_y), Vector2(HOUSE_RIGHT_X, eave_y)], W_INK, INK),
		_line(Vector2(HOUSE_RIGHT_X, eave_y), Vector2(HOUSE_RIGHT_X, far_bank), W_INK, INK),
		_line(FLAG_FOOT, Vector2(FLAG_FOOT.x, FLAG_TOP_Y), W_THIN, INK),
	]
	for y: float in [520.0, 580.0, 640.0, 700.0]:
		out.append(_line(Vector2(x1, _y(y)), Vector2(HOUSE_RIGHT_X, _y(y)), MillSketchBack.THIN * MILL_SCALE, _faint()))
	return out


## The far bank at x, right of the portal: from the mill's bank line to FAR_BANK_RIGHT_Y at the edge.
static func far_bank_y(x: float) -> float:
	var y0 := _y(MillSketchBack.RIVER.position.y - 2.0)
	return lerpf(y0, FAR_BANK_RIGHT_Y, (x - MILL_RECT.end.x) / (ZoomConst.FRAME_SIZE.x - MILL_RECT.end.x))


static func near_bank_y(x: float) -> float:
	var y0 := _y(MillSketchBack.RIVER.end.y + 2.0)
	return lerpf(y0, NEAR_BANK_RIGHT_Y, (x - MILL_RECT.end.x) / (ZoomConst.FRAME_SIZE.x - MILL_RECT.end.x))


## The river's banks downstream of the mill, and the bridge: two rails from bank to bank, a few
## planks, and the path up from it to the square and down to our bank.
static func _river() -> Array[SketchStroke]:
	var x1 := MILL_RECT.end.x
	var w := ZoomConst.FRAME_SIZE.x
	var faint := _faint()
	var out: Array[SketchStroke] = [
		_line(Vector2(x1, far_bank_y(x1)), Vector2(w, far_bank_y(w)), W_INK, INK),
		_line(Vector2(x1, near_bank_y(x1)), Vector2(w, near_bank_y(w)), W_INK, INK),
		# The bridge's rails: the upstream one hugs BRIDGE_X, the near end opens toward us.
		_line(Vector2(BRIDGE_X + 3.0, 912), Vector2(BRIDGE_X, 992), W_INK, INK),
		_line(Vector2(BRIDGE_X + 33.0, 912), Vector2(BRIDGE_X + 40.0, 992), W_INK, INK),
	]
	for y: float in [930.0, 950.0, 970.0]:
		var t := (y - 912.0) / 80.0
		out.append(_line(Vector2(BRIDGE_X + 3.0 - 3.0 * t, y), Vector2(BRIDGE_X + 33.0 + 7.0 * t, y), W_THIN, faint))
	# The path: up from the bridge to the square's front edge, down from it onto our bank.
	out.append(_poly([Vector2(BRIDGE_X + 3.0, 912), Vector2(BRIDGE_X - 8.0, 860), Vector2(BRIDGE_X, 792)], W_FAINT, faint))
	out.append(_poly([Vector2(BRIDGE_X + 33.0, 912), Vector2(BRIDGE_X + 42.0, 860), Vector2(BRIDGE_X + 32.0, 792)], W_FAINT, faint))
	out.append(_line(Vector2(BRIDGE_X, 992), Vector2(BRIDGE_X - 18.0, 1080), W_FAINT, faint))
	out.append(_line(Vector2(BRIDGE_X + 40.0, 992), Vector2(BRIDGE_X + 60.0, 1080), W_FAINT, faint))
	return out


## The town's hill, from behind the mill house's right wall up to the right edge.
static func _hill() -> PackedVector2Array:
	var hill := SketchStroke.bezier(Vector2(HOUSE_RIGHT_X, 700), Vector2(860, 640), Vector2(940, 520), Vector2(1040, 440))
	hill = _joined(hill, SketchStroke.bezier(Vector2(1040, 440), Vector2(1140, 360), Vector2(1260, 290), Vector2(1400, 240)))
	hill = _joined(hill, SketchStroke.bezier(Vector2(1400, 240), Vector2(1560, 185), Vector2(1760, 160), Vector2(ZoomConst.FRAME_SIZE.x, 150)))
	return hill


## Distant mountains behind the hill, rising out of it right of the mill: nothing above the mill.
static func _mountains(hill: PackedVector2Array) -> PackedVector2Array:
	var start := hill[0]
	for p: Vector2 in hill:
		if p.x >= 950.0:
			start = p
			break
	var ridge := PackedVector2Array([start])
	ridge.append_array(PackedVector2Array([
		Vector2(1040, 400), Vector2(1110, 335), Vector2(1170, 322), Vector2(1260, 250), Vector2(1340, 196),
		Vector2(1400, 150), Vector2(1470, 182), Vector2(1560, 118), Vector2(1640, 146), Vector2(1730, 90),
		Vector2(1820, 118), Vector2(ZoomConst.FRAME_SIZE.x, 98),
	]))
	return ridge


## The church square: a sloping open ground tilted toward us, the church behind it.
static func _square_and_church() -> Array[SketchStroke]:
	var out: Array[SketchStroke] = [
		_poly([Vector2(1000, 655), Vector2(1280, 655), Vector2(1320, 790), Vector2(960, 790), Vector2(1000, 655)], W_THIN, INK),
		# The tower at the church's left end, with its spire.
		_poly([Vector2(1040, 655), Vector2(1040, 500), Vector2(1057.5, 452), Vector2(1075, 500), Vector2(1075, 655)], W_INK, INK),
		_line(Vector2(1040, 500), Vector2(1075, 500), W_THIN, INK),
		_line(Vector2(1057.5, 520), Vector2(1057.5, 545), W_THIN, INK),
		# The nave: its roof seen from the long side, its right wall, the door.
		_poly([Vector2(1075, 562), Vector2(1196, 562), Vector2(1220, 592), Vector2(1075, 592)], W_INK, INK),
		_line(Vector2(1212, 592), Vector2(1212, 655), W_INK, INK),
		_poly([Vector2(1132, 655), Vector2(1132, 630), Vector2(1142, 620), Vector2(1152, 630), Vector2(1152, 655)], W_THIN, INK),
	]
	for x: float in [1100.0, 1172.0]:
		out.append(_poly([Vector2(x, 625), Vector2(x, 605), Vector2(x + 10.0, 605), Vector2(x + 10.0, 625)], W_THIN, _faint()))
	return out


## The houses climbing the slope: a row along the far bank, rows up the hill right of the square, a
## few around the square and up behind the church.
static func _town() -> Array[SketchStroke]:
	var out: Array[SketchStroke] = []
	# Along the far bank, both sides of the bridge's path.
	for spec: Vector4 in [
		Vector4(836, 905, 56, 46), Vector4(915, 903, 64, 50), Vector4(1002, 902, 54, 44),
		Vector4(1196, 900, 62, 48), Vector4(1284, 898, 58, 44), Vector4(1382, 897, 66, 50),
		Vector4(1474, 896, 56, 44), Vector4(1566, 895, 70, 52), Vector4(1664, 894, 58, 46),
		Vector4(1758, 893, 66, 50), Vector4(1852, 892, 52, 42),
	]:
		out.append_array(_house(spec))
	# Up the hill, right of the square.
	for spec: Vector4 in [
		Vector4(1398, 800, 58, 44), Vector4(1496, 795, 62, 46), Vector4(1606, 790, 56, 42),
		Vector4(1712, 786, 64, 46), Vector4(1826, 782, 58, 44),
		Vector4(1436, 700, 54, 40), Vector4(1552, 694, 60, 42), Vector4(1674, 688, 54, 40), Vector4(1796, 682, 60, 42),
		Vector4(1414, 598, 50, 36), Vector4(1530, 592, 56, 38), Vector4(1652, 586, 50, 36), Vector4(1770, 580, 56, 38),
	]:
		out.append_array(_house(spec))
	# Left of the square, and around and behind the church.
	for spec: Vector4 in [
		Vector4(832, 812, 50, 42), Vector4(880, 728, 46, 38),
		Vector4(916, 650, 44, 38), Vector4(1292, 642, 50, 40), Vector4(1238, 540, 44, 34),
		Vector4(978, 584, 42, 32), Vector4(1300, 470, 44, 32),
	]:
		out.append_array(_house(spec))
	return out


## A house seen from the front: (x, foot y, width, wall height) with a gable roof, an eave line and a
## window.
static func _house(spec: Vector4) -> Array[SketchStroke]:
	var x := spec.x
	var y := spec.y
	var w := spec.z
	var h := spec.w
	var roof := w * 0.42
	var faint := _faint()
	var win := Vector2(x + w * 0.3, y - h * 0.62)
	return [
		_poly([Vector2(x, y), Vector2(x, y - h), Vector2(x + w * 0.5, y - h - roof), Vector2(x + w, y - h), Vector2(x + w, y)], W_FAINT, INK),
		_line(Vector2(x - 3.0, y - h + 2.0), Vector2(x + w + 3.0, y - h + 2.0), W_THIN, faint),
		_poly([win, win + Vector2(0, 10), win + Vector2(8, 10), win + Vector2(8, 0), win], W_THIN, faint),
	]


static func _tree(foot: Vector2, trunk: float, crown: float) -> Array[SketchStroke]:
	var top := foot - Vector2(0, trunk)
	var ring := PackedVector2Array()
	for i: int in 13:
		var a := TAU * float(i) / 12.0
		ring.append(top + Vector2(cos(a) * crown, sin(a) * crown * 0.9 - crown * 0.8))
	return [_line(foot, top, W_THIN, INK), SketchStroke.new(ring, W_THIN, INK)]


## The pasture on the high slope: two fences along it, a tree, the painter's hut.
static func _pasture() -> Array[SketchStroke]:
	var out: Array[SketchStroke] = []
	for fence: Array in [[Vector2(1396, 472), Vector2(1846, 418), 16.0], [Vector2(1430, 362), Vector2(1826, 300), 13.0]]:
		var a: Vector2 = fence[0]
		var b: Vector2 = fence[1]
		var post: float = fence[2]
		out.append(_line(a - Vector2(0, post * 0.7), b - Vector2(0, post * 0.7), W_THIN, INK))
		out.append(_line(a - Vector2(0, post * 0.3), b - Vector2(0, post * 0.3), W_THIN, INK))
		for i: int in 10:
			var p := a.lerp(b, float(i) / 9.0)
			out.append(_line(p, p - Vector2(0, post), W_THIN, INK))
	out.append_array(_tree(Vector2(1520, 430), 30.0, 16.0))
	out.append_array(_house(Vector4(1680, 400, 42, 28)))
	for p: Vector2 in [Vector2(1450, 420), Vector2(1610, 445), Vector2(1760, 380), Vector2(1560, 330), Vector2(1700, 270)]:
		out.append(_tuft(p, 0.6, _faint()))
	return out


## Our own bank below the river: a few tufts of grass.
static func _our_bank() -> Array[SketchStroke]:
	var out: Array[SketchStroke] = []
	for p: Vector2 in [
		Vector2(40, 1080), Vector2(180, 1112), Vector2(330, 1068), Vector2(520, 1100), Vector2(700, 1084),
		Vector2(900, 1106), Vector2(1050, 1074), Vector2(1280, 1110), Vector2(1430, 1080), Vector2(1600, 1100),
		Vector2(1760, 1076), Vector2(1884, 1106),
	]:
		out.append(_tuft(p, 1.0, INK))
	return out


## A tuft of grass: blades leaning out of a short stretch of ground, as one zigzag.
static func _tuft(p: Vector2, size: float, color: Color) -> SketchStroke:
	var blades: Array[Vector2] = [Vector2(-12, 0), Vector2(-14, -10), Vector2(-7, -1), Vector2(-3, -15),
		Vector2(1, -1), Vector2(7, -12), Vector2(9, 0)]
	var pts := PackedVector2Array()
	for b: Vector2 in blades:
		pts.append(p + b * size)
	return SketchStroke.new(pts, W_THIN, color)
