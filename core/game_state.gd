extends Node

## Flag store read by every later system. Autoloaded as `GameState`.

signal flag_changed(key: StringName, value: Variant)

var _flags: Dictionary[StringName, Variant] = {}


func set_flag(key: StringName, value: Variant = true) -> void:
	if is_same(get_flag(key), value):
		return
	_flags[key] = value
	flag_changed.emit(key, value)


func get_flag(key: StringName, default: Variant = false) -> Variant:
	if _flags.has(key):
		return _flags[key]
	return default


func has_all(keys: Array[StringName]) -> bool:
	for key: StringName in keys:
		if not get_flag(key):
			return false
	return true


func reset() -> void:
	_flags.clear()
