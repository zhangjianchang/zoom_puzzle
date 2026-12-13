class_name SolveCue
extends CanvasLayer
## Light "solved" feedback: a white screen flash on any `*.solved` flag, plus a pulsing
## "zoom out" edge glow when the next step of the puzzle is in the outer frame. Never
## blocks the mouse. Graybox look; art pass may reskin but keeps the logic.

const FLASH_PEAK := 0.22
const FLASH_SEC := 0.7
const EDGE_WIDTH := 80.0
const PULSE_SEC := 1.6
const PULSE_MIN := 0.05
const PULSE_MAX := 0.2
const GLOW := Color(1.0, 0.93, 0.6)

@export var nav: ZoomNavigator
## Solve flags whose next step lies in the outer frame (these start the edge cue).
@export var out_cue_flags: Array[StringName] = []

var _flash: ColorRect
var _edges: Control
var _flash_tween: Tween = null
var _cueing_out := false
var _cue_frame: StringName = &""
var _pulse_t := 0.0


static func is_solve_flag(key: StringName, value: Variant) -> bool:
	return String(key).ends_with(".solved") and value is bool and value == true


func _ready() -> void:
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_flash)
	_edges = Control.new()
	_edges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_edges.set_anchors_preset(Control.PRESET_FULL_RECT)
	_edges.visible = false
	_edges.draw.connect(_draw_edges)
	_edges.resized.connect(_edges.queue_redraw)
	add_child(_edges)
	set_process(false)
	GameState.flag_changed.connect(_on_flag_changed)
	if nav != null:
		nav.transition_finished.connect(_on_transition_finished)


func is_flashing() -> bool:
	return _flash_tween != null and _flash_tween.is_valid() and _flash_tween.is_running()


func is_cueing_out() -> bool:
	return _cueing_out


## Lights the "zoom out" edges as a solve in `out_cue_flags` does, without the flash (the hint
## panel uses it to point the way out). Like that cue, it clears once the player has ended up
## in another frame.
func cue_out() -> void:
	_cueing_out = true
	_cue_frame = nav.current_id() if nav != null else &""
	_pulse_t = 0.0
	_edges.visible = true
	_edges.queue_redraw()
	set_process(true)


func clear_out_cue() -> void:
	_cueing_out = false
	_edges.visible = false
	set_process(false)


func _process(delta: float) -> void:
	_pulse_t += delta
	var wave := 0.5 - 0.5 * cos(_pulse_t * TAU / PULSE_SEC)
	_edges.modulate.a = lerpf(PULSE_MIN, PULSE_MAX, wave) / PULSE_MAX


func _on_flag_changed(key: StringName, value: Variant) -> void:
	if not is_solve_flag(key, value):
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash.color.a = 0.0
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash, "color:a", FLASH_PEAK, FLASH_SEC * 0.25)
	_flash_tween.tween_property(_flash, "color:a", 0.0, FLASH_SEC * 0.75)
	if key in out_cue_flags:
		cue_out()


## A scrub-out that springs back still emits transition_started, so wait until the player
## has actually ended up in another frame.
func _on_transition_finished(current: StringName) -> void:
	if _cueing_out and current != _cue_frame:
		clear_out_cue()


## Four bands that fade inward; drawn at full alpha, the pulse rides on modulate.
func _draw_edges() -> void:
	var s := _edges.size
	var w := EDGE_WIDTH
	var on := Color(GLOW.r, GLOW.g, GLOW.b, PULSE_MAX)
	var off := Color(GLOW.r, GLOW.g, GLOW.b, 0.0)
	_band([Vector2(0, 0), Vector2(s.x, 0), Vector2(s.x, w), Vector2(0, w)], on, off)
	_band([Vector2(0, s.y), Vector2(s.x, s.y), Vector2(s.x, s.y - w), Vector2(0, s.y - w)], on, off)
	_band([Vector2(0, 0), Vector2(0, s.y), Vector2(w, s.y), Vector2(w, 0)], on, off)
	_band([Vector2(s.x, 0), Vector2(s.x, s.y), Vector2(s.x - w, s.y), Vector2(s.x - w, 0)], on, off)


## Quad whose first two points sit on the screen edge (`on`) and last two inward (`off`).
func _band(pts: Array[Vector2], on: Color, off: Color) -> void:
	_edges.draw_polygon(PackedVector2Array(pts), PackedColorArray([on, on, off, off]))
