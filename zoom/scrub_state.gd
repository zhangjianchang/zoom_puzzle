class_name ScrubState
extends RefCounted
## State of a hand-driven (wheel) zoom: direction, progress t in [0, 1] and the portal it runs
## through. t is 0 at the outer pose and 1 at the inner pose, so positive deltas always zoom in.

const COMMIT_AT := 0.5

var active := false
## &"in" or &"out".
var kind: StringName = &""
var t := 0.0
## Portal being scrubbed through (outer-frame portal for a scrub-out).
var def: PortalDef = null


func begin(p_kind: StringName, p_def: PortalDef, p_t: float) -> void:
	active = true
	kind = p_kind
	def = p_def
	t = p_t


func nudge(delta: float) -> void:
	t = clampf(t + delta, 0.0, 1.0)


## True when releasing now completes the transition (in: t >= 0.5; out: t <= 0.5).
func commits() -> bool:
	return t >= COMMIT_AT if kind == &"in" else t <= COMMIT_AT


## Progress value the end animation runs to.
func target() -> float:
	if kind == &"in":
		return 1.0 if commits() else 0.0
	return 0.0 if commits() else 1.0
