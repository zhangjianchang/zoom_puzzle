class_name NavStack
extends RefCounted
## Navigation history for zoom. Each entry is [outer_frame, portal_id].
## Entering a frame already on the path truncates the stack (loop) instead of pushing.

var _entries: Array[Array] = []


func push(outer_frame: StringName, portal_id: StringName, entered_frame: StringName) -> void:
	for i: int in range(_entries.size()):
		if _entries[i][0] == entered_frame:
			_entries.resize(i)
			return
	_entries.append([outer_frame, portal_id])
	if _entries.size() > ZoomConst.NAV_STACK_MAX:
		_entries.remove_at(0)


## Returns [outer_frame, portal_id], or [] when the stack is empty.
func pop() -> Array:
	if _entries.is_empty():
		return []
	return _entries.pop_back()


## Returns the top entry [outer_frame, portal_id] without removing it, or [] when empty.
func peek() -> Array:
	if _entries.is_empty():
		return []
	var top: Array = _entries.back()
	return top.duplicate()


func size() -> int:
	return _entries.size()


func clear() -> void:
	_entries.clear()


## Puts back an entry removed by pop() exactly as it was (no loop truncation).
func restore(entry: Array) -> void:
	if not entry.is_empty():
		_entries.append(entry)
