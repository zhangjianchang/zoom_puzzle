class_name NullPlatform
extends RefCounted

## Backend used when Steam is unavailable (editor, headless, web, CI).
## Records unlocks so tests and the M0 demo can see them.

var unlocked: Array[StringName] = []


func unlock_achievement(id: StringName) -> void:
	if unlocked.has(id):
		return
	unlocked.append(id)
	print("[NullPlatform] achievement unlocked: %s" % id)


func reset() -> void:
	unlocked.clear()
