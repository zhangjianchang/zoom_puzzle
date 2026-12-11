class_name ViewSymbolPart
extends Node2D

## One layer of the mill's viewpoint symbol, drawn in graybox strokes in frame coordinates
## (the node itself sits at the frame origin; only position.x shifts it). Far = hills plus the
## big circle's left and the small circle's right quarter arcs, Mid = a roof beam plus the
## other two quarters, Near = turn arrows and fence
## posts. `mirrored` flips the drawing about the water line, giving the reflection.

enum Part { FAR, MID, NEAR }

const WATER_Y := 760.0
const BIG_CENTER := Vector2(700.0, WATER_Y)
const BIG_RADIUS := 120.0
const SMALL_CENTER := Vector2(930.0, WATER_Y)
const SMALL_RADIUS := 60.0

const FAR_COLOR := Color(0.28, 0.34, 0.45)
const MID_COLOR := Color(0.42, 0.3, 0.2)
const NEAR_COLOR := Color(0.2, 0.32, 0.24)
const HIGHLIGHT_COLOR := Color(1.0, 0.86, 0.3)
const WIDTH := 6.0
const HIGHLIGHT_WIDTH := 10.0

@export var part: Part = Part.FAR:
	set(value):
		part = value
		queue_redraw()
@export var mirrored: bool = false:
	set(value):
		mirrored = value
		queue_redraw()
## Set once the puzzle is solved: thicker, brighter strokes.
var highlight: bool = false:
	set(value):
		highlight = value
		queue_redraw()


func _draw() -> void:
	if mirrored:
		draw_set_transform(Vector2(0.0, 2.0 * WATER_Y), 0.0, Vector2(1.0, -1.0))
	match part:
		Part.FAR:
			_draw_far()
		Part.MID:
			_draw_mid()
		Part.NEAR:
			_draw_near()


func _color(base: Color) -> Color:
	return HIGHLIGHT_COLOR if highlight else base


func _width() -> float:
	return HIGHLIGHT_WIDTH if highlight else WIDTH


func _draw_far() -> void:
	var c := _color(FAR_COLOR)
	# Upper-left quarter of the big circle, upper-right quarter of the small one.
	draw_arc(BIG_CENTER, BIG_RADIUS, PI, PI * 1.5, 24, c, _width())
	draw_arc(SMALL_CENTER, SMALL_RADIUS, PI * 1.5, TAU, 16, c, _width())
	# Hills behind the wheel (decoration; does not reach the entrance rectangles).
	draw_polyline(PackedVector2Array([
		Vector2(420, WATER_Y), Vector2(500, 680), Vector2(560, 720), Vector2(640, 640),
		Vector2(760, 700), Vector2(1040, 640), Vector2(1120, 700), Vector2(1200, WATER_Y)]), c, 4.0)


func _draw_mid() -> void:
	var c := _color(MID_COLOR)
	# Upper-right quarter of the big circle, upper-left quarter of the small one.
	draw_arc(BIG_CENTER, BIG_RADIUS, PI * 1.5, TAU, 24, c, _width())
	draw_arc(SMALL_CENTER, SMALL_RADIUS, PI, PI * 1.5, 16, c, _width())
	# A roof beam with a short post (decoration).
	draw_line(Vector2(1010, 670), Vector2(1220, 670), c, 8.0)
	draw_line(Vector2(1180, 670), Vector2(1180, WATER_Y), c, 6.0)


func _draw_near() -> void:
	var c := _color(NEAR_COLOR)
	# One clockwise arrow outside the big circle, two outside the small one.
	_arrow(BIG_CENTER, 170.0, -150.0, -30.0, c)
	_arrow(SMALL_CENTER, 100.0, -150.0, -95.0, c)
	_arrow(SMALL_CENTER, 100.0, -85.0, -30.0, c)
	# Fence posts (decoration).
	for x: float in [1240.0, 1280.0, 1320.0]:
		draw_line(Vector2(x, 700), Vector2(x, WATER_Y), c, 6.0)
	draw_line(Vector2(1230, 725), Vector2(1330, 725), c, 4.0)


## Clockwise (increasing angle on screen) arc with an arrowhead at the end.
func _arrow(center: Vector2, radius: float, from_deg: float, to_deg: float, c: Color) -> void:
	var a0 := deg_to_rad(from_deg)
	var a1 := deg_to_rad(to_deg)
	draw_arc(center, radius, a0, a1, 24, c, _width())
	var tip := center + Vector2.from_angle(a1) * radius
	var forward := Vector2(-sin(a1), cos(a1))
	var side := Vector2(-forward.y, forward.x)
	var base := tip - forward * 24.0
	draw_colored_polygon(PackedVector2Array([
		tip + forward * 10.0, base + side * 14.0, base - side * 14.0]), c)
