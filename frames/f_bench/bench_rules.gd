class_name BenchRules
extends RefCounted
## Pure rules of the sawmill bench: the sawn log's five boards, the growth rings
## drawn on them, and the two ways the boards fit back together.
##
## Snap point indices: 0-2 and 3-4 are the wood piles (TRAY), 5-9 are the five slots.

const LOG_CENTER := Vector2(960, 600)
const LOG_RADIUS := 240.0
const PITH_OFFSET := Vector2(30, -20)
const BOARD_COUNT := 5
const BOARD_WIDTH := 96.0
## Ring widths from the pith outwards: 2 = wide year, 1 = narrow year.
const RING_WIDTHS: PackedInt32Array = [2, 2, 2, 1, 2, 2, 1, 1, 2, 1, 2, 2, 1, 2, 1, 1, 2, 2, 1, 2, 1, 2, 1, 2]
const TRAY: PackedVector2Array = [Vector2(180, 600), Vector2(320, 600), Vector2(460, 600), Vector2(1480, 600), Vector2(1620, 600)]
const FIRST_SLOT := 5

const _MAX_ARC_STEP := deg_to_rad(4.0)


static func slot_point(slot: int) -> Vector2:
	return LOG_CENTER + Vector2(-LOG_RADIUS + BOARD_WIDTH * (slot + 0.5), 0)


static func snap_points() -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.append_array(TRAY)
	for s: int in BOARD_COUNT:
		pts.append(slot_point(s))
	return pts


static func ring_count() -> int:
	return RING_WIDTHS.size()


static func ring_radius(k: int) -> float:
	var total := 0
	var upto := 0
	for i: int in RING_WIDTHS.size():
		total += RING_WIDTHS[i]
		if i <= k:
			upto += RING_WIDTHS[i]
	return LOG_RADIUS * float(upto) / float(total)


static func ring_center(k: int) -> Vector2:
	return PITH_OFFSET * (1.0 - ring_radius(k) / LOG_RADIUS)


static func board_outline(board: int) -> PackedVector2Array:
	var origin := slot_point(board)
	var xl := origin.x - BOARD_WIDTH * 0.5 - LOG_CENTER.x
	var xr := xl + BOARD_WIDTH
	var al := acos(clampf(xl / LOG_RADIUS, -1.0, 1.0))
	var ar := acos(clampf(xr / LOG_RADIUS, -1.0, 1.0))
	var pts := PackedVector2Array()
	# Top edge, left to right: angle -al .. -ar (y is negative).
	_sample_arc(pts, -al, -ar)
	# Bottom edge, right to left: angle ar .. al.
	_sample_arc(pts, ar, al)
	var out := PackedVector2Array()
	for p: Vector2 in pts:
		var q := LOG_CENTER + p - origin
		if out.is_empty() or not out[out.size() - 1].is_equal_approx(q):
			out.append(q)
	if out.size() > 1 and out[0].is_equal_approx(out[out.size() - 1]):
		out.remove_at(out.size() - 1)
	return out


static func _sample_arc(pts: PackedVector2Array, a0: float, a1: float) -> void:
	var n := maxi(1, ceili(absf(a1 - a0) / _MAX_ARC_STEP - 0.0001))
	for i: int in n + 1:
		var a := lerpf(a0, a1, float(i) / float(n))
		pts.append(LOG_RADIUS * Vector2(cos(a), sin(a)))


static func arcs_in_strip(center: Vector2, radius: float, x0: float, x1: float) -> PackedVector2Array:
	var u0 := (x0 - center.x) / radius
	var u1 := (x1 - center.x) / radius
	var out := PackedVector2Array()
	if u0 > 1.0 or u1 < -1.0:
		return out
	var a0 := acos(clampf(u1, -1.0, 1.0))
	var a1 := acos(clampf(u0, -1.0, 1.0))
	var left_open := u0 <= -1.0
	var right_open := u1 >= 1.0
	if left_open and right_open:
		out.append(Vector2(0.0, TAU))
	elif left_open:
		out.append(Vector2(a0, TAU - a0))
	elif right_open:
		out.append(Vector2(TAU - a1, TAU + a1))
	else:
		out.append(Vector2(a0, a1))
		out.append(Vector2(TAU - a1, TAU - a0))
	return out


## 0 = boards upright in order, 1 = whole log turned 180 degrees, -1 = anything else.
static func solved_turn(slots: PackedInt32Array, turns: PackedInt32Array) -> int:
	if slots.size() != BOARD_COUNT or turns.size() != BOARD_COUNT:
		return -1
	var upright := true
	var half := true
	for k: int in BOARD_COUNT:
		if slots[k] != FIRST_SLOT + k or turns[k] != 0:
			upright = false
		if slots[k] != FIRST_SLOT + BOARD_COUNT - 1 - k or turns[k] != 1:
			half = false
	if upright:
		return 0
	if half:
		return 1
	return -1
