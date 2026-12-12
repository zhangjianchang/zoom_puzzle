class_name WaterStone
extends Node2D
## The stone outside the mill with one water level carved per year, left (earliest) to right
## (latest): a tall groove for a high-water year, a short one for a dry year. The run is
## KnotRules.stone_marks(), the log's growth rings k = STONE_FIRST onward (wide ring = high water).
## Older grooves are fainter and the two oldest carry moss, so the reading direction shows without
## words; a small saw sign sits above the marked year. Graybox drawing, relative to this node.

const BODY := Rect2(-260, -130, 520, 260)
const BAR_SPACING := 48.0
## Every groove rises from this line to its water level.
const BASELINE := 100.0
const HIGH := 150.0
const LOW := 75.0
const BAR_WIDTH := 10.0
## Groove opacity of the oldest (leftmost) and newest (rightmost) year.
const OLDEST_ALPHA := 0.3
const NEWEST_ALPHA := 1.0
## The body's corners are cut off by this much, so it reads as a stone rather than a panel.
const CORNER := 36.0
const EDGE_WIDTH := 6.0
## Moss blobs beside each of the two oldest grooves: offset from the groove's foot, and radius.
const MOSS_OFFSETS: PackedVector2Array = [Vector2(-16, -12), Vector2(15, -36), Vector2(-13, -62)]
const MOSS_RADII: PackedFloat32Array = [11.0, 8.0, 7.0]
const MOSSY_BARS := 2
## Saw sign: a blade with teeth pointing down, this far above the marked groove's top. An odd tooth
## count puts the middle tip on the groove's axis, and the sign stays narrower than the clear gap
## between grooves so it cannot be read as a neighbour's.
const SAW_GAP := 6.0
const SAW_TEETH := 3
const SAW_TOOTH := Vector2(6, 8)
const SAW_BACK := 8.0

const STONE := Color(0.62, 0.62, 0.6)
const STONE_EDGE := Color(0.4, 0.4, 0.39)
const GROOVE := Color(0.18, 0.18, 0.2)
const MOSS := Color(0.33, 0.5, 0.24)
const INK := Color(0.15, 0.13, 0.12)


func bar_count() -> int:
	return KnotRules.STONE_LENGTH


## Top of groove i (0 = leftmost, earliest).
func bar_top(i: int) -> Vector2:
	var x := (float(i) - float(bar_count() - 1) / 2.0) * BAR_SPACING
	var level := HIGH if KnotRules.stone_marks()[i] == 2 else LOW
	return Vector2(x, BASELINE - level)


## Older grooves are fainter: OLDEST_ALPHA on the left rising evenly to NEWEST_ALPHA on the right.
func bar_alpha(i: int) -> float:
	return lerpf(OLDEST_ALPHA, NEWEST_ALPHA, float(i) / float(bar_count() - 1))


## The groove with the saw sign above it.
func saw_bar() -> int:
	return KnotRules.MARKED


func _draw() -> void:
	var b := BODY
	var c := CORNER
	var body := PackedVector2Array([
		b.position + Vector2(c, 0), Vector2(b.end.x - c, b.position.y), Vector2(b.end.x, b.position.y + c),
		Vector2(b.end.x, b.end.y - c), b.end - Vector2(c, 0), Vector2(b.position.x + c, b.end.y),
		Vector2(b.position.x, b.end.y - c), b.position + Vector2(0, c)])
	draw_colored_polygon(body, STONE)
	body.append(body[0])
	draw_polyline(body, STONE_EDGE, EDGE_WIDTH, true)
	for i: int in bar_count():
		var top := bar_top(i)
		draw_line(Vector2(top.x, BASELINE), top, Color(GROOVE, bar_alpha(i)), BAR_WIDTH)
	for i: int in MOSSY_BARS:
		var foot := Vector2(bar_top(i).x, BASELINE)
		for j: int in MOSS_OFFSETS.size():
			draw_circle(foot + MOSS_OFFSETS[j], MOSS_RADII[j], MOSS)
	_draw_saw(bar_top(saw_bar()) - Vector2(0, SAW_GAP))


## A small saw blade whose tooth tips end at `tips_mid`.
func _draw_saw(tips_mid: Vector2) -> void:
	var half := SAW_TEETH * SAW_TOOTH.x
	var root_y := tips_mid.y - SAW_TOOTH.y
	var blade := PackedVector2Array([
		Vector2(tips_mid.x - half, root_y - SAW_BACK), Vector2(tips_mid.x + half, root_y - SAW_BACK)])
	for k: int in range(2 * SAW_TEETH, -1, -1):
		var y := tips_mid.y if k % 2 == 1 else root_y
		blade.append(Vector2(tips_mid.x - half + k * SAW_TOOTH.x, y))
	draw_colored_polygon(blade, INK)
