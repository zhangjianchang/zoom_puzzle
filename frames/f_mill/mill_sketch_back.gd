class_name MillSketchBack
extends Node2D
## The mill exterior's still layer, an ink sketch on paper: the distant horizon (the water-level stone
## stands on it), the ground and the channel's banks, the river's banks, the mill house on the right
## and a lean-to on the left whose eave holds the spoons. The moving scenery layers (ViewSymbolPart)
## are drawn over it. Nothing here enters the portal rectangles. Paper and ink are the sketch palette
## of docs/art/art-direction.md; this is a playable sketch in code, not the art pipeline.

const PAPER := Color("#efe6d2")
const INK := Color("#2e2b27")
## The channel's water (Art/ChannelWater) and the river (Art/River).
const CHANNEL := Rect2(300, 760, 1000, 140)
const RIVER := Rect2(200, 990, 1100, 120)
## The mill house's left wall, and the ridge of its roof.
const HOUSE_X := 1300.0
const RIDGE_Y := 70.0
const WIDTH := 4.0
const THIN := 2.0
## Ink opacity of the distant horizon and of the house's planks.
const FAINT := 0.45


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, ZoomConst.FRAME_SIZE), PAPER)
	var faint := Color(INK, FAINT)
	# The distant horizon, rising to a flat top under the water-level stone (Art/WaterStone).
	_curve(Vector2(330, 526), Vector2(480, 514), Vector2(560, 494), Vector2(640, 470), faint, 3.0)
	_curve(Vector2(640, 470), Vector2(690, 455), Vector2(710, 414), Vector2(760, 413), faint, 3.0)
	draw_line(Vector2(760, 413), Vector2(1160, 413), faint, 3.0, true)
	_curve(Vector2(1160, 413), Vector2(1210, 414), Vector2(1240, 440), Vector2(HOUSE_X, 452), faint, 3.0)
	# The ground and far bank, the channel's bed and near bank, the river's banks.
	draw_line(Vector2(20, CHANNEL.position.y), Vector2(HOUSE_X, CHANNEL.position.y), INK, WIDTH, true)
	draw_line(Vector2(CHANNEL.position.x, CHANNEL.end.y), Vector2(CHANNEL.end.x, CHANNEL.end.y), INK, WIDTH, true)
	draw_line(CHANNEL.position, Vector2(CHANNEL.position.x, CHANNEL.end.y), INK, WIDTH, true)
	draw_line(Vector2(RIVER.position.x, RIVER.position.y - 2.0), Vector2(RIVER.end.x, RIVER.position.y - 2.0), INK, WIDTH, true)
	draw_line(Vector2(RIVER.position.x, RIVER.end.y + 2.0), Vector2(RIVER.end.x, RIVER.end.y + 2.0), INK, WIDTH, true)
	_draw_house(faint)
	# A lean-to on the left; the spoons (Art/Spoons) hang from a rod under its eave.
	draw_line(Vector2(22, 508), Vector2(318, 484), INK, WIDTH, true)
	draw_line(Vector2(40, 507), Vector2(40, CHANNEL.position.y), INK, WIDTH, true)
	draw_line(Vector2(280, 489), Vector2(280, CHANNEL.position.y), INK, WIDTH, true)


## The mill house: its left wall runs down to the channel's bed (the channel flows in under it); the
## gears and bench portals are its windows, the water wheel (Art/Machinery) hangs on its wall.
func _draw_house(faint: Color) -> void:
	draw_line(Vector2(HOUSE_X, 176), Vector2(HOUSE_X, CHANNEL.end.y), INK, WIDTH, true)
	draw_line(Vector2(1236, 182), Vector2(1346, RIDGE_Y), INK, WIDTH, true)
	draw_line(Vector2(1346, RIDGE_Y), Vector2(1905, RIDGE_Y), INK, WIDTH, true)
	draw_line(Vector2(1236, 182), Vector2(HOUSE_X, 182), INK, WIDTH, true)
	# Wall boards between the two lower windows.
	for y: float in [520.0, 580.0, 640.0, 700.0]:
		draw_line(Vector2(HOUSE_X, y), Vector2(1905, y), faint, THIN, true)


func _curve(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, color: Color, width: float) -> void:
	var pts := PackedVector2Array()
	for i: int in 17:
		pts.append(p0.bezier_interpolate(p1, p2, p3, float(i) / 16.0))
	draw_polyline(pts, color, width, true)
