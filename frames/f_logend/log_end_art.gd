class_name LogEndArt
extends Node2D
## The sawn log's end grain, drawn from bench coordinates: the bench point `view_origin` lands on
## this node's origin and each bench unit is `view_scale` pixels. The defaults are f_logend: the
## bench portal rect (560, 350, 800, 500) filling the frame, so the disc overlays the assembled log
## there; f_knot shows the same rings magnified. The rings are the bench boards' rings; when the log
## was assembled turned 180 degrees the whole pattern (pith included) is mirrored through the log's
## centre. Graybox drawing.

const WOOD := Color(0.9, 0.79, 0.6)
const RING := Color(0.58, 0.42, 0.26)
const INK := Color(0.15, 0.13, 0.12)
## Pixels per bench unit in f_logend. Stroke widths in bench units (4 and 12 px in f_logend): a magnified view draws them thicker by
## the same factor, so its rings match the log end's where it shows inside a portal.
const BASE_SCALE := 2.4
const RING_WIDTH := 4.0 / BASE_SCALE
const BARK_WIDTH := 12.0 / BASE_SCALE
## Points per full circle: never fewer than ARC_POINTS (all of f_logend), and enough to keep each
## chord within ARC_CHORD px so the magnified rings stay round.
const ARC_POINTS := 128
const ARC_CHORD := 30.0

## The bench point drawn at this node's origin.
@export var view_origin: Vector2 = Vector2(560, 350)
## Pixels per bench unit.
@export var view_scale: float = BASE_SCALE


func _ready() -> void:
	# Keep to the frame canvas (this node sits at the frame origin): a magnified disc reaches far
	# past it, and a portal does not clip the live frame it shows.
	RenderingServer.canvas_item_set_custom_rect(get_canvas_item(), true, Rect2(Vector2.ZERO, ZoomConst.FRAME_SIZE))
	RenderingServer.canvas_item_set_clip(get_canvas_item(), true)
	GameState.flag_changed.connect(_on_flag_changed)


func is_flipped() -> bool:
	return GameState.get_flag(GameFlags.SAWMILL_BENCH_FLIPPED)


## Where `bench_point` is drawn, in this node's space. Scaled per component in double precision:
## Vector2 * float rounds in single precision, which would put the flipped pith at x = 888.00006.
func to_view(bench_point: Vector2) -> Vector2:
	var d := bench_point - view_origin
	return Vector2(d.x * view_scale, d.y * view_scale)


## Centre of ring k (0 = pith) as drawn, mirrored through the log's centre when flipped.
func ring_center_view(k: int) -> Vector2:
	return to_view(BenchRules.LOG_CENTER + _sign() * BenchRules.ring_center(k))


func ring_radius_view(k: int) -> float:
	return BenchRules.ring_radius(k) * view_scale


func pith() -> Vector2:
	return to_view(BenchRules.LOG_CENTER + _sign() * BenchRules.PITH_OFFSET)


func _sign() -> float:
	return -1.0 if is_flipped() else 1.0


func _arc_points(radius: float) -> int:
	return maxi(ARC_POINTS, ceili(TAU * radius / ARC_CHORD))


func _on_flag_changed(key: StringName, _value: Variant) -> void:
	if key == GameFlags.SAWMILL_BENCH_FLIPPED:
		queue_redraw()


func _draw() -> void:
	var center := to_view(BenchRules.LOG_CENTER)
	var radius := BenchRules.LOG_RADIUS * view_scale
	draw_circle(center, radius, WOOD)
	for k: int in BenchRules.ring_count():
		var r := ring_radius_view(k)
		draw_arc(ring_center_view(k), r, 0.0, TAU, _arc_points(r), RING, RING_WIDTH * view_scale, true)
	draw_arc(center, radius, 0.0, TAU, _arc_points(radius), INK, BARK_WIDTH * view_scale, true)
