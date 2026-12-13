class_name GearsBoard
extends Node2D
## The gearbox's pegboard (holes H1-H4 and the saw axle) and the tray the loose gears lie on. Under
## Art, before SawBlade: the saw's connecting rod runs over the board's face from the crank pin
## down to the blade, and the gears (GearTrain, in Interactables) are drawn over both. Graybox
## drawing at the frame origin.

const BOARD := Rect2(400, 380, 420, 400)
const TRAY := Rect2(1120, 80, 680, 960)


func _draw() -> void:
	var board := PackedVector2Array([BOARD.position, Vector2(BOARD.end.x, BOARD.position.y), BOARD.end,
		Vector2(BOARD.position.x, BOARD.end.y)])
	draw_colored_polygon(board, GearTrain.WOOD_LIGHT)
	draw_polyline(PackedVector2Array([board[0], board[1], board[2], board[3], board[0]]), GearTrain.INK, 6.0)
	# Tray: a plank under the loose gears.
	draw_rect(TRAY, GearTrain.WOOD.lightened(0.3))
	draw_rect(TRAY, GearTrain.INK, false, 6.0)
	for hole: Vector2 in GearRules.HOLES:
		draw_circle(hole, 9.0, GearTrain.INK)
	# Saw axle.
	draw_circle(GearRules.SAW_POS, 14.0, GearTrain.INK)
