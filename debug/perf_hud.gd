class_name PerfHUD
extends CanvasLayer
## F1-toggled performance overlay (hidden by default). Samples the frame time of every frame
## between transition_started and transition_finished and shows the last transition's max/p99.

@export var nav: ZoomNavigator
@export var snapshots: SnapshotCache

var _sampler := FrameSampler.new()
var _last := {"max": 0.0, "p99": 0.0, "avg": 0.0}

@onready var _label: Label = $Label


## Frame-time statistics in ms. p99 uses the nearest-rank definition. Empty input gives zeros.
static func stats(samples: PackedFloat32Array) -> Dictionary:
	var n := samples.size()
	if n == 0:
		return {"max": 0.0, "p99": 0.0, "avg": 0.0}
	var sorted := samples.duplicate()
	sorted.sort()
	var total := 0.0
	for v: float in sorted:
		total += v
	return {
		"max": sorted[n - 1],
		"p99": sorted[ceili(0.99 * n) - 1],
		"avg": total / n,
	}


func _ready() -> void:
	visible = false
	_sampler.completed.connect(func(samples: PackedFloat32Array) -> void: _last = stats(samples))
	if nav != null:
		nav.transition_started.connect(_on_started)
		nav.transition_finished.connect(_on_finished)


func _process(delta: float) -> void:
	_sampler.tick(delta)
	if visible:
		_label.text = _build_text()


func toggle() -> void:
	visible = not visible


func _on_started(_kind: StringName) -> void:
	_sampler.begin()


func _on_finished(_current: StringName) -> void:
	_sampler.finish()


func _build_text() -> String:
	var mode := "SCRUB" if nav.input_mode == ZoomNavigator.InputMode.SCRUB else "CLICK"
	var size := get_viewport().get_visible_rect().size
	return "\n".join([
		"FPS: %d" % Engine.get_frames_per_second(),
		"Last transition max / p99: %.2f / %.2f ms" % [_last["max"], _last["p99"]],
		"Live frames: %d" % nav.live_frame_count(),
		"Snapshots: %d  pending: %d" % [snapshots.entry_count(), snapshots.pending_jobs()],
		"Current: %s  outer: %s" % [nav.current_id(), nav.outer_id()],
		"Input: %s (F2)" % mode,
		"Viewport: %dx%d" % [size.x, size.y],
		_sketch_line(),
	])


## The three 5a sketch toggles (F5 / F6 / F7), so the author can see which are on.
static func _sketch_line() -> String:
	return "sketch: belt %s · dry_hint %s · wide %s" % [
		_on_off(GameFlags.SKETCH_BELT), _on_off(GameFlags.SKETCH_DRY_HINT), _on_off(GameFlags.SKETCH_WIDE)]


static func _on_off(flag: StringName) -> String:
	return "on" if bool(GameState.get_flag(flag)) else "off"
