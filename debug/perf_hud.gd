class_name PerfHUD
extends CanvasLayer
## F1-toggled performance overlay (hidden by default). Samples the frame time of every frame
## between transition_started and transition_finished and shows the last transition's max/p99.

@export var nav: ZoomNavigator
@export var snapshots: SnapshotCache

var _samples := PackedFloat32Array()
var _sampling := false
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
	if nav != null:
		nav.transition_started.connect(_on_started)
		nav.transition_finished.connect(_on_finished)


func _process(delta: float) -> void:
	if _sampling:
		_samples.append(delta * 1000.0)
	if visible:
		_label.text = _build_text()


func toggle() -> void:
	visible = not visible


func last_stats() -> Dictionary:
	return _last


func _on_started(_kind: StringName) -> void:
	_samples = PackedFloat32Array()
	_sampling = true


func _on_finished(_current: StringName) -> void:
	_sampling = false
	_last = stats(_samples)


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
	])
