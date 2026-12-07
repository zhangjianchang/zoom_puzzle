class_name FrameSampler
extends RefCounted
## Collects per-frame times (ms) for one transition: from begin() through finish(), plus exactly
## one trailing frame. Tween `finished` fires after that frame's _process, so the transition's
## commit work (re-root, apply, snapshot requests) lands in the NEXT frame's delta.
## The owner calls tick(delta) from _process.

signal completed(samples: PackedFloat32Array)

enum State { IDLE, SAMPLING, TRAILING }

var _state := State.IDLE
var _samples := PackedFloat32Array()


func begin() -> void:
	_samples = PackedFloat32Array()
	_state = State.SAMPLING


## Marks transition_finished: the next tick is the last sample.
func finish() -> void:
	if _state == State.SAMPLING:
		_state = State.TRAILING


func is_active() -> bool:
	return _state != State.IDLE


func tick(delta: float) -> void:
	if _state == State.IDLE:
		return
	_samples.append(delta * 1000.0)
	if _state == State.TRAILING:
		_state = State.IDLE
		completed.emit(_samples)
