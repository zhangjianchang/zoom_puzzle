class_name BoardFace
extends Node2D
## One sawn board of the bench log, drawn around its slot point: the strip of the log disc
## with the growth-ring arcs that fall inside it. Drawn once; the parent Draggable's rotation
## turns it. Graybox drawing.

const WOOD := Color(0.9, 0.79, 0.6)
const RING := Color(0.58, 0.42, 0.26)
const INK := Color(0.15, 0.13, 0.12)
const RING_WIDTH := 2.0
const INK_WIDTH := 4.0
const _ARC_STEP := deg_to_rad(3.0)

## Which board (0-4, left to right in the upright log).
@export var board: int = 0:
	set(value):
		board = value
		queue_redraw()


func _draw() -> void:
	var outline := BenchRules.board_outline(board)
	draw_colored_polygon(outline, WOOD)
	# Ring circles in board-local coordinates; the board's strip is x in [-w/2, w/2].
	var origin := BenchRules.slot_point(board)
	var half := BenchRules.BOARD_WIDTH * 0.5
	for k: int in BenchRules.ring_count():
		var center := BenchRules.LOG_CENTER + BenchRules.ring_center(k) - origin
		var radius := BenchRules.ring_radius(k)
		for arc: Vector2 in BenchRules.arcs_in_strip(center, radius, -half, half):
			var points := maxi(2, ceili((arc.y - arc.x) / _ARC_STEP)) + 1
			draw_arc(center, radius, arc.x, arc.y, points, RING, RING_WIDTH, true)
	# Ink last so the outermost ring (the log's edge) does not cover it.
	var closed := outline.duplicate()
	closed.append(outline[0])
	draw_polyline(closed, INK, INK_WIDTH, true)
