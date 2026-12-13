class_name ViewSymbol
extends RefCounted
## Geometry of the mill view's symbol in f_mill frame coordinates, shared by the exterior's scenery
## layers (ViewSymbolPart) and the gearbox lid. Static and pure.
##
## A big circle (the water wheel) and a small one (the saw crank) centred on the water line. Above
## the water the far layer holds the big circle's upper-left and the small circle's upper-right
## quarter, the mid layer the other two quarters (plus, in the belt variant, the upper outer tangent);
## the near layer holds the clockwise turn arrows, one round the big circle and two round the small
## one (none in the belt variant). The reflection mirrors far and mid only, completing the circles
## without doubling or reversing the arrows.

const WATER_Y := 760.0
const BIG_CENTER := Vector2(700.0, WATER_Y)
const BIG_RADIUS := 120.0
const SMALL_CENTER := Vector2(930.0, WATER_Y)
const SMALL_RADIUS := 60.0
## Arcs are sampled at most this many degrees apart, both ends included.
const ARC_STEP_DEG := 4.0
## The turn arrows, all clockwise (screen angles grow clockwise): centre, radius, and the angles in
## degrees where the arc starts and where its head's tip is.
const ARROW_CENTERS: PackedVector2Array = [BIG_CENTER, SMALL_CENTER, SMALL_CENTER]
const ARROW_RADII: PackedFloat32Array = [170.0, 100.0, 100.0]
const ARROW_FROM_DEG: PackedFloat32Array = [-150.0, -150.0, -85.0]
const ARROW_TO_DEG: PackedFloat32Array = [-30.0, -95.0, -30.0]
## An arrow's head is a pointed leaf: its tip is the end of the arc and its midrib runs back along
## the arc for this length; half width at its widest. The same size as the near tree's other leaves
## (ViewSymbolPart.LEAF), so off the aligned point a head does not stand out among them; the stroke
## round it (the near layer's width) makes it show about 5 px longer and wider.
const LEAF_LENGTH := 18.0
const LEAF_HALF_WIDTH := 5.5
## Leaf outline: half width (as a fraction of LEAF_HALF_WIDTH) at fractions of the length from the
## base (0) to the tip (1). Widest near the base, so it reads as an arrowhead.
const LEAF_AT: PackedFloat32Array = [0.2, 0.4, 0.6, 0.8]
const LEAF_WIDTH: PackedFloat32Array = [0.8, 1.0, 0.8, 0.45]


## Points along the circle from `from_deg` to `to_deg`, at most ARC_STEP_DEG apart, both ends included.
static func arc(center: Vector2, radius: float, from_deg: float, to_deg: float) -> PackedVector2Array:
	var steps := maxi(1, ceili(absf(to_deg - from_deg) / ARC_STEP_DEG))
	var out := PackedVector2Array()
	for i: int in steps + 1:
		out.append(_polar(center, radius, lerpf(from_deg, to_deg, float(i) / steps)))
	return out


## The outline of arrow i's head: the tip, back down the outer side to the base, up the inner side.
## The midrib follows the arrow's arc. `size` is the head's length and half width (a leaf's unless
## given); `ahead` moves the whole head that far on along the arc, past the arrow's end.
static func arrow_leaf(i: int, size: Vector2 = Vector2(LEAF_LENGTH, LEAF_HALF_WIDTH), ahead: float = 0.0) -> PackedVector2Array:
	var c := ARROW_CENTERS[i]
	var r := ARROW_RADII[i]
	var tip_deg := ARROW_TO_DEG[i] + rad_to_deg(ahead / r)
	var length_deg := rad_to_deg(size.x / r)
	var out := PackedVector2Array([_polar(c, r, tip_deg)])
	for k: int in range(LEAF_AT.size() - 1, -1, -1):
		out.append(_polar(c, r + size.y * LEAF_WIDTH[k], tip_deg - (1.0 - LEAF_AT[k]) * length_deg))
	out.append(_polar(c, r, tip_deg - length_deg))
	for k: int in LEAF_AT.size():
		out.append(_polar(c, r - size.y * LEAF_WIDTH[k], tip_deg - (1.0 - LEAF_AT[k]) * length_deg))
	return out


## Arrow i as one stroke: its arc up to the base of its leaf, once round the leaf (up the outer side
## to the tip, back down the inner side), then along the midrib to the tip. Going round from the
## base rather than from the tip keeps a wide stroke from drawing a long spike past the tip.
static func arrow(i: int) -> PackedVector2Array:
	var c := ARROW_CENTERS[i]
	var r := ARROW_RADII[i]
	var base_deg := ARROW_TO_DEG[i] - rad_to_deg(LEAF_LENGTH / r)
	var out := arc(c, r, ARROW_FROM_DEG[i], base_deg)
	var head := arrow_leaf(i)
	var n := LEAF_AT.size()
	for j: int in range(n, -1, -1):  # the outer side from the base up to the tip
		out.append(head[j])
	for j: int in range(head.size() - 1, n, -1):  # the inner side back down to the base
		out.append(head[j])
	out.append_array(arc(c, r, base_deg, ARROW_TO_DEG[i]).slice(1))
	return out


## A leaf outline from arrow_leaf (or a leaf of the same shape) as a closed line that starts and
## ends at its base, so a wide stroke joins at the tip the way it does along an arrow.
static func round_from_base(leaf: PackedVector2Array) -> PackedVector2Array:
	var n := leaf.size() / 2
	var out := leaf.slice(n)
	out.append_array(leaf.slice(0, n + 1))
	return out


## The belt over both wheels above the water: the two circles' upper outer tangent, as its two
## tangent points (big circle first).
static func belt_upper() -> PackedVector2Array:
	var d := SMALL_CENTER - BIG_CENTER
	var u := d.normalized()
	# The radius to each tangent point is the same unit normal n, with n . d = BIG_RADIUS - SMALL_RADIUS.
	var cos_t := (BIG_RADIUS - SMALL_RADIUS) / d.length()
	var sin_t := sqrt(1.0 - cos_t * cos_t)
	var n_a := u * cos_t + u.orthogonal() * sin_t
	var n_b := u * cos_t - u.orthogonal() * sin_t
	var n := n_a if n_a.y < n_b.y else n_b
	return PackedVector2Array([BIG_CENTER + n * BIG_RADIUS, SMALL_CENTER + n * SMALL_RADIUS])


## The symbol strokes layer `part` (a ViewSymbolPart.Part) carries above the water.
static func strokes(part: int, belt: bool) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	match part:
		ViewSymbolPart.Part.FAR:
			out.append(arc(BIG_CENTER, BIG_RADIUS, 180.0, 270.0))
			out.append(arc(SMALL_CENTER, SMALL_RADIUS, 270.0, 360.0))
		ViewSymbolPart.Part.MID:
			out.append(arc(BIG_CENTER, BIG_RADIUS, 270.0, 360.0))
			out.append(arc(SMALL_CENTER, SMALL_RADIUS, 180.0, 270.0))
			if belt:
				out.append(belt_upper())
		ViewSymbolPart.Part.NEAR:
			if not belt:
				for i: int in ARROW_RADII.size():
					out.append(arrow(i))
	return out


## The whole symbol as it reads once aligned with water: the three layers plus the far and mid
## layers mirrored in the water. 11 strokes with arrows, 10 with the belt.
static func full(belt: bool) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for part: int in [ViewSymbolPart.Part.FAR, ViewSymbolPart.Part.MID, ViewSymbolPart.Part.NEAR]:
		out.append_array(strokes(part, belt))
	for part: int in [ViewSymbolPart.Part.FAR, ViewSymbolPart.Part.MID]:
		for s: PackedVector2Array in strokes(part, belt):
			out.append(mirror(s))
	return out


## `p` reflected about the water line.
static func mirror(p: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for v: Vector2 in p:
		out.append(Vector2(v.x, 2.0 * WATER_Y - v.y))
	return out


static func _polar(center: Vector2, radius: float, deg: float) -> Vector2:
	return center + Vector2.from_angle(deg_to_rad(deg)) * radius
