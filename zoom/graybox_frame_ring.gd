class_name GrayboxFrameRing
extends Node2D
## Draws a dark 40 px window frame entirely outside each rect (never inside).

const WIDTH := 40.0

@export var rects: Array[Rect2] = []:
	set(v):
		rects = v
		queue_redraw()
@export var color: Color = Color(0.12, 0.1, 0.1)


func _draw() -> void:
	for r: Rect2 in rects:
		draw_rect(Rect2(r.position.x - WIDTH, r.position.y - WIDTH, r.size.x + 2 * WIDTH, WIDTH), color)
		draw_rect(Rect2(r.position.x - WIDTH, r.end.y, r.size.x + 2 * WIDTH, WIDTH), color)
		draw_rect(Rect2(r.position.x - WIDTH, r.position.y, WIDTH, r.size.y), color)
		draw_rect(Rect2(r.end.x, r.position.y, WIDTH, r.size.y), color)
