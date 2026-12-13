class_name BoatEye
extends Node2D
## An eye painted on the boat's bow, looking up into the picture: where the boat is, is where the view
## is seen from. Child of the boat, so it moves with it; drawn relative to the boat's centre.

const CENTER := Vector2(36, -6)
## Half the eye's width and height.
const HALF := Vector2(21, 11)
const IRIS_RADIUS := 7.5
## The iris sits this far up and towards the bow from the eye's centre: it looks up and ahead.
const GAZE := Vector2(3, -3.5)
const OUTLINE_WIDTH := 3.0
## Segments along each lid.
const LID_STEPS := 12


func _draw() -> void:
	var paper := MillSketchBack.PAPER
	var ink := MillSketchBack.INK
	var outline := _almond()
	draw_colored_polygon(outline, paper)
	draw_circle(CENTER + GAZE, IRIS_RADIUS, ink)
	draw_circle(CENTER + GAZE + Vector2(-2.5, -2.5), 2.0, paper)
	outline.append(outline[0])
	draw_polyline(outline, ink, OUTLINE_WIDTH, true)
	# A heavier upper lid.
	draw_polyline(outline.slice(0, LID_STEPS + 1), ink, OUTLINE_WIDTH + 1.5, true)


## The eye's outline: the upper lid from the back corner to the bow corner, then the lower lid back.
func _almond() -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in LID_STEPS + 1:
		var u := float(i) / LID_STEPS
		out.append(CENTER + Vector2(lerpf(-HALF.x, HALF.x, u), -HALF.y * sin(PI * u)))
	for i: int in range(LID_STEPS - 1, 0, -1):
		var u := float(i) / LID_STEPS
		out.append(CENTER + Vector2(lerpf(-HALF.x, HALF.x, u), HALF.y * 0.8 * sin(PI * u)))
	return out
