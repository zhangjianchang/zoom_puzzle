class_name ViewSymbolPart
extends Node2D
## One scenery layer of the mill exterior's viewpoint puzzle, an ink sketch in frame coordinates (the
## node sits at the frame origin; only position.x shifts it). The layer's share of the symbol
## (ViewSymbol.strokes) is a stretch of one of its scenery outlines. Every outline runs on past both
## ends of its piece, except an arrow's head, where the leaf ends the branch; so away from the aligned point the arcs are just a hill, a drying rack or a
## branch:
## - Far: a wooded hill, then a round hill whose shoulder is the big circle's upper-left quarter, a
##   ridge up to a summit; a low mound whose right flank is the small circle's upper-right quarter,
##   a small tree on its top (its left flank, which would fall inside the small wheel, is not drawn).
## - Mid: a drying shed in front of the house, boards hanging under its roof; its two arched racks are
##   the other two quarters. With the belt variant the roof's beam is the belt (the two circles'
##   upper tangent).
## - Near: a low fence on the near bank, canes arching up from the bank and a tree's drooping twig;
##   with arrows each of the three ends in a pointed leaf and is one turn arrow. Every leaf, the
##   arrows' heads among them, is the same size and drawn the same way: ink filled and outlined.
## `mirrored` flips the drawing about the water line and clips it to the channel: the reflection.
## `highlight` (set when the puzzle is solved) retraces the symbol strokes; the scenery stays ink.
## A lit arrow gets a broad head (LIT_HEAD) so its direction reads at a glance.

enum Part { FAR, MID, NEAR }

const HIGHLIGHT_COLOR := Color(1.0, 0.86, 0.3)
const HIGHLIGHT_WIDTH := 10.0
## A lit arrow's head: length and half width. It is a plain fill (with a hairline to smooth its
## edge) whose tip reaches LIT_TIP_AHEAD past the arrow's end, beyond the point the ink leaf's
## outline draws there, so no ink shows round it. Its shaft stops LIT_SHAFT_STOP of the head's
## length behind the lit tip, inside the head, so the head keeps its point.
const LIT_HEAD := Vector2(30.0, 14.0)
const LIT_TIP_AHEAD := 6.0
const LIT_SHAFT_STOP := 0.5
const LIT_EDGE_WIDTH := 1.5
## Outline width of each layer, nearer is bolder; decoration (trunks, posts, boards) is thinner.
const WIDTHS: PackedFloat32Array = [3.0, 4.0, 5.0]
const DECOR_WIDTH := 2.5
## The reflection's ink is a little faded.
const REFLECTION_ALPHA := 0.75
## Paper fills (which hide what stands behind) stop just above the water line, clear of the bank.
const FILL_FLOOR := ViewSymbol.WATER_Y - 2.0
## A leaf: length and half width, the same as an arrow's head.
const LEAF := Vector2(ViewSymbol.LEAF_LENGTH, ViewSymbol.LEAF_HALF_WIDTH)
## Far: the small tree on the mound, standing where the mound's flank meets the small circle's top.
const MOUND_TREE_TRUNK := 10.0
const MOUND_TREE_CROWN := 8.0
## Mid, with arrows: the drying shed's left and right post tops (its beam joins them).
const SHED_LEFT := Vector2(500, 540)
const SHED_RIGHT := Vector2(1160, 645)
## Mid, with arrows: the small rack's strut leaves its top at this angle above the horizontal.
const STRUT_DEG := 30.0
## Mid, belt variant: the post the roof beam rests on, and how high above the ground the roof
## stops on the right.
const BELT_POST_X := 538.0
const BELT_EAVE_RISE := 18.0
## Mid: the roof is a band this thick standing this far above its beam line, overhanging the beam's
## ends; a hatch line every ROOF_HATCH along it.
const ROOF_THICKNESS := 12.0
const ROOF_LIFT := 3.0
const ROOF_OVERHANG := 22.0
const ROOF_HATCH := 26.0
## Mid: boards hanging under the roof to dry, as (x of the left edge, length); all clear of the
## symbol at the aligned point.
const BOARD_WIDTH := 10.0
const BOARDS: PackedVector2Array = [Vector2(508, 64), Vector2(522, 78), Vector2(536, 56),
	Vector2(1074, 70), Vector2(1088, 56), Vector2(1102, 80), Vector2(1116, 62)]
const BELT_BOARDS: PackedVector2Array = [Vector2(556, 50), Vector2(570, 62), Vector2(584, 46)]
## Near: where the canes carrying the first two arrows stand on the bank.
const CANE_FEET: PackedVector2Array = [Vector2(515, 985), Vector2(842, 985)]
## Near: how long the cane's last bend runs straight into its arrow (a smaller value turns later).
const CANE_REACH: PackedFloat32Array = [90.0, 20.0]

@export var part: Part = Part.FAR:
	set(value):
		part = value
		queue_redraw()
@export var mirrored: bool = false:
	set(value):
		mirrored = value
		_update_clip()
		queue_redraw()
## Set once the puzzle is solved: the symbol strokes are retraced, brighter and thicker.
var highlight: bool = false:
	set(value):
		highlight = value
		queue_redraw()

## True once the drawing has been clipped to the channel (the layer is, or was, a reflection).
var _clipped: bool = false


func _ready() -> void:
	set_notify_local_transform(true)
	_update_clip()
	GameState.flag_changed.connect(_on_flag_changed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_LOCAL_TRANSFORM_CHANGED:
		_update_clip()


func is_belt() -> bool:
	return GameState.get_flag(GameFlags.SKETCH_BELT)


func _on_flag_changed(key: StringName, _value: Variant) -> void:
	if key == GameFlags.SKETCH_BELT:
		queue_redraw()


## A reflection only shows inside the channel's water, wherever the layer has been shifted to.
func _update_clip() -> void:
	var item := get_canvas_item()
	if mirrored:
		var water := Rect2(MillSketchBack.CHANNEL.position - position, MillSketchBack.CHANNEL.size)
		RenderingServer.canvas_item_set_custom_rect(item, true, water)
		RenderingServer.canvas_item_set_clip(item, true)
		_clipped = true
	elif _clipped:
		# Widen the custom rect to the canvas rather than turn it off: turning it off hides the
		# item (Godot 4.7, Compatibility renderer).
		RenderingServer.canvas_item_set_custom_rect(item, true, Rect2(-position, ZoomConst.FRAME_SIZE))
		RenderingServer.canvas_item_set_clip(item, false)


func _draw() -> void:
	var belt := is_belt()
	var ink := MillSketchBack.INK
	if mirrored:
		draw_set_transform(Vector2(0.0, 2.0 * ViewSymbol.WATER_Y), 0.0, Vector2(1.0, -1.0))
		ink.a = REFLECTION_ALPHA
	else:
		for fill: PackedVector2Array in fills(part, belt):
			draw_colored_polygon(fill, MillSketchBack.PAPER)
	for line: PackedVector2Array in scenery(part, belt):
		draw_polyline(line, ink, WIDTHS[part], true)
	for line: PackedVector2Array in decor(part, belt):
		draw_polyline(line, ink, DECOR_WIDTH, true)
	for leaf: PackedVector2Array in leaves(part, belt):
		draw_colored_polygon(leaf, ink)
		draw_polyline(ViewSymbol.round_from_base(leaf), ink, WIDTHS[part], true)
	if not highlight:
		return
	if part == Part.NEAR and not belt:
		for i: int in ViewSymbol.ARROW_RADII.size():
			var lit := lit_arrow(i)
			draw_polyline(lit[0], HIGHLIGHT_COLOR, HIGHLIGHT_WIDTH, true)
			draw_colored_polygon(lit[1], HIGHLIGHT_COLOR)
			draw_polyline(ViewSymbol.round_from_base(lit[1]), HIGHLIGHT_COLOR, LIT_EDGE_WIDTH, true)
		return
	for s: PackedVector2Array in ViewSymbol.strokes(part, belt):
		draw_polyline(s, HIGHLIGHT_COLOR, HIGHLIGHT_WIDTH, true)


## Arrow i lit: its shaft, which stops inside the head, then the outline of the broad head to fill
## (both drawn over the ink arrow, the head covering the ink leaf).
static func lit_arrow(i: int) -> Array[PackedVector2Array]:
	var r := ViewSymbol.ARROW_RADII[i]
	var stop_deg := ViewSymbol.ARROW_TO_DEG[i] + rad_to_deg((LIT_TIP_AHEAD - LIT_HEAD.x * LIT_SHAFT_STOP) / r)
	return [ViewSymbol.arc(ViewSymbol.ARROW_CENTERS[i], r, ViewSymbol.ARROW_FROM_DEG[i], stop_deg),
		ViewSymbol.arrow_leaf(i, LIT_HEAD, LIT_TIP_AHEAD)]


## The layer's scenery outlines, drawn in ink at the layer's width; each of the layer's symbol
## strokes is a stretch of one of them.
static func scenery(p: int, belt: bool) -> Array[PackedVector2Array]:
	match p:
		Part.FAR:
			return _far_scenery()
		Part.MID:
			return _mid_scenery(belt)
	return _near_scenery(belt)


## Thin decoration that carries no part of the symbol: trees on the far hills, the shed's roof and
## drying boards, fence posts, the near tree's trunk.
static func decor(p: int, belt: bool) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	match p:
		Part.FAR:
			var ridge := _far_scenery()[0]
			for t: Vector2 in [Vector2(398, 11), Vector2(424, 14), Vector2(452, 10), Vector2(878, 12), Vector2(908, 15), Vector2(938, 11)]:
				out.append_array(_tree(Vector2(t.x, _y_at(ridge, t.x)), t.y))
		Part.MID:
			var roof := _roof(belt)
			var closed := roof.duplicate()
			closed.append(roof[0])
			out.append(closed)
			var x := roof[0].x + ROOF_HATCH * 0.5
			while x < roof[1].x:
				var low := roof[0].lerp(roof[1], (x - roof[0].x) / (roof[1].x - roof[0].x))
				out.append(PackedVector2Array([low, low - Vector2(0, ROOF_THICKNESS)]))
				x += ROOF_HATCH
			for board: PackedVector2Array in _boards(belt):
				var outline := board.duplicate()
				outline.append(board[0])
				out.append(outline)
		Part.NEAR:
			for x: int in range(342, 1211, 87):
				out.append(PackedVector2Array([Vector2(x, 912), Vector2(x, 978)]))
			out.append_array(_trunk_edges())
	return out


## Filled ink shapes of the layer, outlined at its width: leaves, the arrowheads among them (whose
## outline is also the end of their branch).
static func leaves(p: int, belt: bool) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	if p != Part.NEAR:
		return out
	if not belt:
		for i: int in ViewSymbol.ARROW_RADII.size():
			out.append(ViewSymbol.arrow_leaf(i))
	out.append(_leaf(Vector2(946, 563), Vector2(-0.85, 0.52)))
	out.append(_leaf(Vector2(1188, 526), Vector2(1.0, -0.06)))
	out.append(_leaf(Vector2(1121, 512), Vector2(-0.08, -1.0)))
	out.append(_leaf(Vector2(1158, 553), Vector2(0.12, 1.0)))
	out.append(_leaf(Vector2(1047, 573), Vector2(0.07, 1.0)))
	out.append(_leaf(Vector2(1018, 530), Vector2(-0.3, -1.0)))
	out.append(_leaf(Vector2(975, 572), Vector2(-0.2, 1.0)))
	out.append(_leaf(Vector2(1066, 527), Vector2(0.25, -1.0)))
	out.append(_leaf(Vector2(1140, 505), Vector2(0.35, -1.0)))
	out.append(_leaf(Vector2(1180, 550), Vector2(0.4, 1.0)))
	out.append(_leaf(Vector2(352, 790), Vector2(-0.6, 0.8)))
	if belt:
		out.append(_leaf(Vector2(468, 712), Vector2(-0.85, 0.53)))
		out.append(_leaf(Vector2(997, 628), Vector2(0.1, 1.0)))
	return out


## Paper shapes under the layer's outlines that hide what stands behind them: the far hills (over the
## distant horizon), the shed's roof and boards, the near tree's trunk. None of them covers a
## farther layer's symbol stroke at the aligned point. The reflection draws none.
static func fills(p: int, belt: bool) -> Array[PackedVector2Array]:
	match p:
		Part.FAR:
			return _fill_under(_far_scenery()[0], FILL_FLOOR)
		Part.MID:
			var out: Array[PackedVector2Array] = [_roof(belt)]
			out.append_array(_boards(belt))
			return out
		Part.NEAR:
			var edges := _trunk_edges()
			var trunk := edges[0].duplicate()
			var right := edges[1].duplicate()
			right.reverse()
			trunk.append_array(right)
			return [trunk]
	return []


static func _far_scenery() -> Array[PackedVector2Array]:
	var s := ViewSymbol.strokes(Part.FAR, false)
	# A wooded hill down to the bank, the round hill's shoulder (big circle), on over its top and up to
	# the summit, then down towards the house.
	var ridge := _chain([
		_bezier(Vector2(340, 672), Vector2(362, 630), Vector2(392, 598), Vector2(428, 596)),
		_bezier(Vector2(428, 596), Vector2(470, 594), Vector2(482, 752), Vector2(524, 760)),
		s[0],
		_bezier(Vector2(700, 640), Vector2(745, 640), Vector2(770, 615), Vector2(815, 598)),
		_bezier(Vector2(815, 598), Vector2(850, 584), Vector2(870, 572), Vector2(905, 572)),
		_bezier(Vector2(905, 572), Vector2(950, 572), Vector2(995, 585), Vector2(1035, 605)),
		_bezier(Vector2(1035, 605), Vector2(1100, 637), Vector2(1190, 712), Vector2(1262, 760))])
	# A low mound on the bank, its right flank the small circle's quarter: from the crown of the small
	# tree on its top, down the trunk and the flank to the ground.
	var foot := s[1][0]
	var trunk_top := foot - Vector2(0, MOUND_TREE_TRUNK)
	var crown_center := trunk_top - Vector2(0, MOUND_TREE_CROWN)
	var crown := PackedVector2Array()
	for k: int in 25:
		crown.append(crown_center + Vector2.from_angle(PI / 2.0 + TAU * k / 24.0) * MOUND_TREE_CROWN)
	var mound := _chain([crown, PackedVector2Array([foot]), s[1], PackedVector2Array([Vector2(1050, 760)])])
	return [ridge, mound]


static func _mid_scenery(belt: bool) -> Array[PackedVector2Array]:
	var s := ViewSymbol.strokes(Part.MID, belt)
	var ground := ViewSymbol.WATER_Y
	if belt:
		# A lean-to: the roof beam rests on a post on the left and on the ground on the right and
		# touches the tops of both arched racks; its stretch between the two wheels is the belt.
		var b := s[2]
		var dir := (b[1] - b[0]).normalized()
		var foot := b[0] + dir * ((ground - b[0].y) / dir.y)
		var beam := PackedVector2Array([Vector2(BELT_POST_X, ground), _on_line(b[0], dir, BELT_POST_X), b[0], b[1], foot])
		var big_rack := _chain([
			PackedVector2Array([_on_line(b[0], dir, 660.0), _on_line(b[0], dir, 700.0)]),
			s[0],
			PackedVector2Array([Vector2(844, ground)])])
		var small_rack := _chain([
			PackedVector2Array([Vector2(846, ground)]),
			s[1],
			PackedVector2Array([_on_line(b[0], dir, 930.0), _on_line(b[0], dir, 975.0)])])
		return [beam, big_rack, small_rack]
	# A shed on two posts under a sloping beam. The big rack hangs from the left post by an arm, the
	# small one is braced up to the beam by a strut.
	var shed := PackedVector2Array([Vector2(SHED_LEFT.x, ground), SHED_LEFT, SHED_RIGHT, Vector2(SHED_RIGHT.x, ground)])
	var big_rack := _chain([
		PackedVector2Array([Vector2(SHED_LEFT.x, 562)]),
		s[0],
		PackedVector2Array([Vector2(842, ground)])])
	var top := s[1][s[1].size() - 1]
	var strut_end: Vector2 = Geometry2D.line_intersects_line(
		top, Vector2.from_angle(deg_to_rad(-STRUT_DEG)), SHED_LEFT, SHED_RIGHT - SHED_LEFT)
	var small_rack := _chain([PackedVector2Array([Vector2(848, ground)]), s[1], PackedVector2Array([strut_end])])
	return [shed, big_rack, small_rack]


## The shed's beam line: the line the roof sits on (with the belt, the belt's line) and the x range of
## the roof along it.
static func _beam(belt: bool) -> PackedVector2Array:
	if belt:
		var b := ViewSymbol.belt_upper()
		var dir := (b[1] - b[0]).normalized()
		var eave_x := b[0].x + dir.x * ((ViewSymbol.WATER_Y - BELT_EAVE_RISE - b[0].y) / dir.y)
		return PackedVector2Array([_on_line(b[0], dir, BELT_POST_X - ROOF_OVERHANG), _on_line(b[0], dir, eave_x)])
	var d := (SHED_RIGHT - SHED_LEFT).normalized()
	return PackedVector2Array([
		_on_line(SHED_LEFT, d, SHED_LEFT.x - ROOF_OVERHANG), _on_line(SHED_LEFT, d, SHED_RIGHT.x + ROOF_OVERHANG)])


## The roof: a band standing on the beam line (lower edge first, left to right, then the upper edge
## back).
static func _roof(belt: bool) -> PackedVector2Array:
	var beam := _beam(belt)
	var lift := Vector2(0, ROOF_LIFT)
	var up := Vector2(0, ROOF_LIFT + ROOF_THICKNESS)
	return PackedVector2Array([beam[0] - lift, beam[1] - lift, beam[1] - up, beam[0] - up])


## Boards hanging from the beam, each a closed rectangle.
static func _boards(belt: bool) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	var beam := _beam(belt)
	var dir := (beam[1] - beam[0]).normalized()
	for board: Vector2 in (BELT_BOARDS if belt else BOARDS):
		var top := _on_line(beam[0], dir, board.x).y
		out.append(PackedVector2Array([Vector2(board.x, top), Vector2(board.x + BOARD_WIDTH, top),
			Vector2(board.x + BOARD_WIDTH, top + board.y), Vector2(board.x, top + board.y)]))
	return out


static func _near_scenery(belt: bool) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	# The fence's two rails.
	out.append(PackedVector2Array([Vector2(330, 930), Vector2(1210, 930)]))
	out.append(PackedVector2Array([Vector2(330, 958), Vector2(1210, 958)]))
	# The near tree's boughs: one reaching left over the scene (it carries the hanging twig), one up to
	# the right, and a sprig.
	var bough := _bezier(Vector2(1092, 566), Vector2(1062, 548), Vector2(1030, 546), Vector2(1004, 552))
	out.append(_bezier(Vector2(1004, 552), Vector2(984, 548), Vector2(964, 552), Vector2(946, 563)))
	out.append(_bezier(Vector2(1094, 566), Vector2(1120, 540), Vector2(1152, 528), Vector2(1188, 526)))
	out.append(_bezier(Vector2(1044, 548), Vector2(1046, 556), Vector2(1047, 562), Vector2(1047, 573)))
	# A short cane at the left end of the fence, drooping away from the scene.
	out.append(_bezier(Vector2(380, 985), Vector2(380, 860), Vector2(392, 790), Vector2(352, 790)))
	if belt:
		# No arrows: a cane drooping away from the big wheel, a twig hanging straight down.
		out.append(_bezier(Vector2(515, 985), Vector2(515, 800), Vector2(520, 680), Vector2(468, 712)))
		out.append(_chain([bough, _bezier(Vector2(1004, 552), Vector2(996, 575), Vector2(992, 600), Vector2(997, 628))]))
		return out
	# Each arrow is a branch ending in a pointed leaf: two canes arching up from the bank and over
	# (the big wheel's arrow, then the small wheel's first), and the tree's twig, which hangs down,
	# kinks and curls over the small wheel (its second arrow).
	for i: int in 2:
		var a := ViewSymbol.arrow(i)
		var heading := _clockwise(ViewSymbol.ARROW_FROM_DEG[i])
		var foot := CANE_FEET[i]
		out.append(_chain([_bezier(foot, foot + Vector2(0, -115), a[0] - heading * CANE_REACH[i], a[0]), a]))
	var twig := ViewSymbol.arrow(2)
	var hang := Vector2(-0.5, 0.866)
	out.append(_chain([bough, _bezier(Vector2(1004, 552), Vector2(992, 575), twig[0] - hang * 40.0, twig[0]), twig]))
	return out


## The near tree's trunk as its two edges, from the bank up to where the boughs leave it.
static func _trunk_edges() -> Array[PackedVector2Array]:
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i: int in 13:
		var t := float(i) / 12.0
		var c := Vector2(1136, 988).bezier_interpolate(Vector2(1132, 860), Vector2(1108, 690), Vector2(1093, 566), t)
		var half := lerpf(14.0, 6.0, t)
		left.append(c - Vector2(half, 0))
		right.append(c + Vector2(half, 0))
	return [left, right]


## Unit direction a clockwise arc runs in at `deg`.
static func _clockwise(deg: float) -> Vector2:
	var a := deg_to_rad(deg)
	return Vector2(-sin(a), cos(a))


## The point at `x` on the line through `p` along `dir`.
static func _on_line(p: Vector2, dir: Vector2, x: float) -> Vector2:
	return p + dir * ((x - p.x) / dir.x)


## A pointed leaf with its tip at `tip`, lying back along `-forward`.
static func _leaf(tip: Vector2, forward: Vector2) -> PackedVector2Array:
	var f := forward.normalized()
	var side := f.orthogonal()
	var out := PackedVector2Array([tip])
	for k: int in range(ViewSymbol.LEAF_AT.size() - 1, -1, -1):
		out.append(tip - f * LEAF.x * (1.0 - ViewSymbol.LEAF_AT[k]) + side * LEAF.y * ViewSymbol.LEAF_WIDTH[k])
	out.append(tip - f * LEAF.x)
	for k: int in ViewSymbol.LEAF_AT.size():
		out.append(tip - f * LEAF.x * (1.0 - ViewSymbol.LEAF_AT[k]) - side * LEAF.y * ViewSymbol.LEAF_WIDTH[k])
	return out


## A small far tree standing at `foot`: a trunk and a round crown of radius `crown`.
static func _tree(foot: Vector2, crown: float) -> Array[PackedVector2Array]:
	var top := foot - Vector2(0, crown)
	var centre := top - Vector2(0, crown * 0.9)
	var ring := PackedVector2Array()
	for k: int in 25:
		ring.append(centre + Vector2.from_angle(TAU * k / 24.0) * crown)
	return [PackedVector2Array([foot, top]), ring]


## The polyline's height at `x` (where it first crosses that x; its first point's if never).
static func _y_at(line: PackedVector2Array, x: float) -> float:
	for i: int in line.size() - 1:
		var a := line[i]
		var b := line[i + 1]
		if (a.x - x) * (b.x - x) <= 0.0 and a.x != b.x:
			return lerpf(a.y, b.y, (x - a.x) / (b.x - a.x))
	return line[0].y


## Closed shapes between the polyline and the level `floor_y`, wherever the line runs above it.
static func _fill_under(line: PackedVector2Array, floor_y: float) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	var run := PackedVector2Array()
	for i: int in line.size():
		var p := line[i]
		if p.y < floor_y:
			if run.is_empty():
				run.append(_cross(line[i - 1], p, floor_y) if i > 0 else Vector2(p.x, floor_y))
			run.append(p)
		elif not run.is_empty():
			run.append(_cross(line[i - 1], p, floor_y))
			out.append(run)
			run = PackedVector2Array()
	if not run.is_empty():
		run.append(Vector2(run[run.size() - 1].x, floor_y))
		out.append(run)
	return out


## Where the segment a-b crosses the level y.
static func _cross(a: Vector2, b: Vector2, y: float) -> Vector2:
	return a.lerp(b, (y - a.y) / (b.y - a.y))


## Cubic Bezier from p0 to p3 in `steps` segments, both ends included.
static func _bezier(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, steps: int = 16) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in steps + 1:
		out.append(p0.bezier_interpolate(p1, p2, p3, float(i) / steps))
	return out


## The pieces end to end as one polyline, dropping a point that repeats the one before it.
static func _chain(pieces: Array[PackedVector2Array]) -> PackedVector2Array:
	var out := PackedVector2Array()
	for piece: PackedVector2Array in pieces:
		for p: Vector2 in piece:
			if out.is_empty() or not out[out.size() - 1].is_equal_approx(p):
				out.append(p)
	return out
