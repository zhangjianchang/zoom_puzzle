class_name SketchStroke
extends RefCounted
## One pen stroke of a code-drawn ink sketch: a polyline with its width and colour. The sketch
## backgrounds give their lines as data (`static func strokes()`), so the tests can compare the mill
## exterior's edge lines with the town panorama's continuation without screenshots.

var points: PackedVector2Array
var width: float
var color: Color


func _init(p_points: PackedVector2Array, p_width: float, p_color: Color) -> void:
	points = p_points
	width = p_width
	color = p_color


static func draw_all(canvas: CanvasItem, strokes: Array[SketchStroke]) -> void:
	for s: SketchStroke in strokes:
		canvas.draw_polyline(s.points, s.color, s.width, true)


## A cubic bezier sampled at `steps + 1` points, both ends included.
static func bezier(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, steps: int = 16) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i: int in steps + 1:
		pts.append(p0.bezier_interpolate(p1, p2, p3, float(i) / float(steps)))
	return pts
