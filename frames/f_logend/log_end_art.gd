class_name LogEndArt
extends Node2D
## The sawn log's end grain, seen from inside the bench's log-end portal: the bench portal
## rect (560, 350, 800, 500) scaled by SCALE, so this disc overlays the assembled log there.
## The rings are the bench boards' rings; when the log was assembled turned 180 degrees the
## whole pattern (pith included) is mirrored through the centre. Graybox drawing.

const SCALE := 2.4
const CENTER := Vector2(960, 600)
const RADIUS := BenchRules.LOG_RADIUS * SCALE

const WOOD := Color(0.9, 0.79, 0.6)
const RING := Color(0.58, 0.42, 0.26)
const INK := Color(0.15, 0.13, 0.12)
const RING_WIDTH := 4.0
const BARK_WIDTH := 12.0


func _ready() -> void:
	GameState.flag_changed.connect(_on_flag_changed)


func is_flipped() -> bool:
	return GameState.get_flag(GameFlags.SAWMILL_BENCH_FLIPPED)


func pith() -> Vector2:
	return CENTER + _sign() * BenchRules.PITH_OFFSET * SCALE


func _sign() -> float:
	return -1.0 if is_flipped() else 1.0


func _on_flag_changed(key: StringName, _value: Variant) -> void:
	if key == GameFlags.SAWMILL_BENCH_FLIPPED:
		queue_redraw()


func _draw() -> void:
	var s := _sign()
	draw_circle(CENTER, RADIUS, WOOD)
	for k: int in BenchRules.ring_count():
		draw_arc(CENTER + s * BenchRules.ring_center(k) * SCALE, BenchRules.ring_radius(k) * SCALE, 0.0, TAU, 128, RING, RING_WIDTH, true)
	draw_arc(CENTER, RADIUS, 0.0, TAU, 128, INK, BARK_WIDTH, true)
