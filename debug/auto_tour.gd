class_name AutoTour
extends Node
## F4 automated zoom tour. Drives the navigator API by portal id: per cycle one zoom_in per portal in
## `loop_portals` around the graybox loop, then one zoom_out per entry. Records per-transition
## frame-time stats and writes them to CSV.

signal finished(csv_path: String)

const HEADER := "cycle,kind,from,to,frames,max_ms,p99_ms,avg_ms"

@export var nav: ZoomNavigator
@export var cycles: int = 20
@export var write_csv: bool = true
## Flags set right after the tour's own GameState.reset(): the shipped loop runs through the town's
## pasture door, which the demo keeps shut.
@export var open_flags: Array[StringName] = [GameFlags.TOWN_PASTURE_OPEN]
## Zoom-in portal ids for one cycle (followed by one zoom_out per entry).
var loop_portals: Array[StringName] = [&"a_to_b", &"town_to_pasture", &"b_to_c", &"c_to_a"]

## One Dictionary per transition: cycle, kind, from, to, frames, max, p99, avg.
var rows: Array[Dictionary] = []
var _running := false
var _pending := false
var _sampler := FrameSampler.new()
var _samples := PackedFloat32Array()
var _kind: StringName = &""


func _ready() -> void:
	if nav != null:
		nav.transition_started.connect(_on_started)
		nav.transition_finished.connect(_on_finished)
	_sampler.completed.connect(_on_sampled)


func is_running() -> bool:
	return _running


func _process(delta: float) -> void:
	_sampler.tick(delta)


## Runs the whole tour (a coroutine: await it, or listen for `finished`). Returns false when
## it cannot start (already running, or the navigator is not at the start frame).
func start() -> bool:
	if _running:
		return false
	if nav.current_id() != nav.graph.start:
		push_warning("AutoTour: navigator is at '%s', not '%s'; tour not started" % [nav.current_id(), nav.graph.start])
		return false
	GameState.reset()
	for key: StringName in open_flags:
		GameState.set_flag(key, true)
	_running = true
	rows.clear()
	var ok := true
	for cycle in range(1, cycles + 1):
		for portal_id in loop_portals:
			ok = await _step(cycle, func() -> bool: return nav.zoom_in(portal_id))
			if not ok:
				break
		if not ok:
			break
		for i in loop_portals.size():
			ok = await _step(cycle, func() -> bool: return nav.zoom_out())
			if not ok:
				break
		if not ok:
			break
	_running = false
	var path := ""
	if ok:
		path = _write_csv() if write_csv else ""
	finished.emit(path)
	return ok


func _step(cycle: int, action: Callable) -> bool:
	var from := nav.current_id()
	_pending = true
	if not action.call():
		_pending = false
		push_error("AutoTour: transition refused at cycle %d from '%s'" % [cycle, from])
		return false
	while _pending:
		await get_tree().process_frame
	var s := PerfHUD.stats(_samples)
	rows.append({
		"cycle": cycle, "kind": _kind, "from": from, "to": nav.current_id(),
		"frames": _samples.size(), "max": s["max"], "p99": s["p99"], "avg": s["avg"],
	})
	return true


func _on_started(kind: StringName) -> void:
	if not _pending:
		return
	_kind = kind
	_sampler.begin()


## The step only completes once the sampler has taken its trailing (commit-frame) sample.
func _on_finished(_current: StringName) -> void:
	if _pending:
		_sampler.finish()


func _on_sampled(samples: PackedFloat32Array) -> void:
	_samples = samples
	_pending = false


func _write_csv() -> String:
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var path := "user://m0_perf_%s_%s.csv" % [OS.get_name().to_lower(), stamp]
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("AutoTour: cannot write %s (error %d)" % [path, FileAccess.get_open_error()])
		return ""
	file.store_line(HEADER)
	for r in rows:
		file.store_line("%d,%s,%s,%s,%d,%.3f,%.3f,%.3f" % [
			r["cycle"], r["kind"], r["from"], r["to"], r["frames"], r["max"], r["p99"], r["avg"]])
	file.close()
	var abs_path := ProjectSettings.globalize_path(path)
	print("AutoTour: wrote ", abs_path)
	return abs_path
