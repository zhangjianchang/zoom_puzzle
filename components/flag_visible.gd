class_name FlagVisible
extends Node2D

## Shows this node once every flag in `visible_when` is set in GameState, and
## hides it otherwise. An empty list means always visible.

@export var visible_when: Array[StringName] = []


func _enter_tree() -> void:
	if not GameState.flag_changed.is_connected(_on_flag_changed):
		GameState.flag_changed.connect(_on_flag_changed)
	_refresh()


func _exit_tree() -> void:
	if GameState.flag_changed.is_connected(_on_flag_changed):
		GameState.flag_changed.disconnect(_on_flag_changed)


func _on_flag_changed(_key: StringName, _value: Variant) -> void:
	_refresh()


func _refresh() -> void:
	visible = GameState.has_all(visible_when)
