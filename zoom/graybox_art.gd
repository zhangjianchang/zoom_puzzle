class_name GrayboxArt
extends Node2D
## Graybox backdrop: checkerboard, big label, border and 16:9 safe-area guides.

const CELL := 120

@export var base_color: Color = Color(0.8, 0.8, 0.8):
	set(v):
		base_color = v
		queue_redraw()
@export var label: String = "":
	set(v):
		label = v
		queue_redraw()


func _draw() -> void:
	var size := ZoomConst.FRAME_SIZE
	var dark := base_color.darkened(0.12)
	for ix: int in range(int(size.x) / CELL):
		for iy: int in range(int(size.y) / CELL):
			var c := base_color if (ix + iy) % 2 == 0 else dark
			draw_rect(Rect2(ix * CELL, iy * CELL, CELL, CELL), c)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(0, size.y * 0.5 + 100), label, HORIZONTAL_ALIGNMENT_CENTER, size.x, 300, base_color.darkened(0.6))
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK, false, 8.0)
	var guide := Color(1, 0, 0, 0.8)
	for y: float in [60.0, 1140.0]:
		var x := 0.0
		while x < size.x:
			draw_line(Vector2(x, y), Vector2(minf(x + 30.0, size.x), y), guide, 3.0)
			x += 60.0
