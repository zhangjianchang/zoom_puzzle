class_name NewMark
extends Node2D
## Pulsing warm outline just outside `rect`, shown while every flag in `appears_when` is
## set and `seen_flag` is not. Place it under a frame's `Interactables`: only the current
## frame processes, so the "seen" timer only runs while the player is actually looking at
## it; as a snapshot or live inner frame it still draws, which is the hint to zoom back out.

const SEEN_SEC := 2.5
const STROKE := 12.0
const COLOR := Color(1.0, 0.93, 0.6)

@export var rect: Rect2 = Rect2()
@export var appears_when: Array[StringName] = []
@export var seen_flag: StringName = &""
## Leave the top edge undrawn (when something else already runs along it).
@export var skip_top: bool = false

var _shown_sec := 0.0


func _enter_tree() -> void:
	if not GameState.flag_changed.is_connected(_on_flag_changed):
		GameState.flag_changed.connect(_on_flag_changed)
	_refresh()


func _exit_tree() -> void:
	if GameState.flag_changed.is_connected(_on_flag_changed):
		GameState.flag_changed.disconnect(_on_flag_changed)


## The outline colour right now: COLOR with an alpha that pulses over time. Shared with the
## hint glow around portals (ZoomPortal) so both read as the same "look here".
static func pulse_color() -> Color:
	var pulse := 0.55 + 0.35 * sin(Time.get_ticks_msec() / 1000.0 * TAU / 1.2)
	return Color(COLOR.r, COLOR.g, COLOR.b, pulse)


func is_showing() -> bool:
	return GameState.has_all(appears_when) and not GameState.get_flag(seen_flag)


func _process(delta: float) -> void:
	if not is_showing():
		return
	_shown_sec += delta
	queue_redraw()
	if _shown_sec >= SEEN_SEC and seen_flag != &"":
		GameState.set_flag(seen_flag, true)


func _on_flag_changed(_key: StringName, _value: Variant) -> void:
	_refresh()


func _refresh() -> void:
	visible = is_showing()
	queue_redraw()


func _draw() -> void:
	if not is_showing():
		return
	var c := pulse_color()
	var o := rect.grow(STROKE)
	if not skip_top:
		draw_rect(Rect2(o.position, Vector2(o.size.x, STROKE)), c)
	draw_rect(Rect2(Vector2(o.position.x, rect.end.y), Vector2(o.size.x, STROKE)), c)
	draw_rect(Rect2(Vector2(o.position.x, rect.position.y), Vector2(STROKE, rect.size.y)), c)
	draw_rect(Rect2(Vector2(rect.end.x, rect.position.y), Vector2(STROKE, rect.size.y)), c)
