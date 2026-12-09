class_name WashController
extends Node

## Drives the ink-to-watercolour reveal of a frame's wash layers from GameState
## flags. Lives at `Frame/Wash`. The mask's R channel is `region index * 32`;
## R = 0 pixels belong to no region and are always shown.

const MAX_REGIONS := 8
const MASK_STEP := 32

@export var mask: Texture2D
@export var regions: Array[WashRegion] = []
## Wash Sprite2D layers under `Art`, relative to this node.
@export var layers: Array[NodePath] = []
@export var spread_sec: float = 1.5

var _progress := PackedFloat32Array()
var _materials: Array[ShaderMaterial] = []
var _tweens: Dictionary[int, Tween] = {}


func _init() -> void:
	_progress.resize(MAX_REGIONS)


func _enter_tree() -> void:
	if not GameState.flag_changed.is_connected(_on_flag_changed):
		GameState.flag_changed.connect(_on_flag_changed)
	if not _materials.is_empty():
		_snap_to_flags()


func _exit_tree() -> void:
	if GameState.flag_changed.is_connected(_on_flag_changed):
		GameState.flag_changed.disconnect(_on_flag_changed)
	for tween: Tween in _tweens.values():
		tween.kill()
	_tweens.clear()
	if not _materials.is_empty():
		_snap_to_flags()


func _ready() -> void:
	for err: String in validate():
		push_error(err)
	var origins := PackedVector2Array()
	origins.resize(MAX_REGIONS)
	for r: WashRegion in regions:
		if r != null and r.index > 0 and r.index < MAX_REGIONS:
			origins[r.index] = r.origin / ZoomConst.FRAME_SIZE
	var shader := preload("res://zoom/wash/wash.gdshader")
	for path: NodePath in layers:
		var sprite := get_node_or_null(path) as Sprite2D
		if sprite == null:
			continue
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter(&"region_mask", mask)
		mat.set_shader_parameter(&"origins", origins)
		sprite.material = mat
		_materials.append(mat)
	_snap_to_flags()


func progress_of(index: int) -> float:
	if index < 0 or index >= MAX_REGIONS:
		return 0.0
	return _progress[index]


func layer_material(i: int) -> ShaderMaterial:
	return _materials[i]


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if mask == null:
		errors.append("Wash: mask is null")
	var seen: Dictionary[int, bool] = {}
	for r: WashRegion in regions:
		if r == null:
			errors.append("Wash: null region")
			continue
		if r.index < 1 or r.index >= MAX_REGIONS:
			errors.append("Wash: region index %d out of range 1-%d" % [r.index, MAX_REGIONS - 1])
		elif seen.has(r.index):
			errors.append("Wash: duplicate region index %d" % r.index)
		seen[r.index] = true
		if r.flag == &"":
			errors.append("Wash: region %d has an empty flag" % r.index)
	for path: NodePath in layers:
		if get_node_or_null(path) as Sprite2D == null:
			errors.append("Wash: layer %s is not a Sprite2D" % path)
	return errors


func _valid(r: WashRegion) -> bool:
	return r != null and r.index > 0 and r.index < MAX_REGIONS


func _snap_to_flags() -> void:
	for r: WashRegion in regions:
		if _valid(r):
			_set_progress(1.0 if GameState.get_flag(r.flag) else 0.0, r.index, false)
	_push()


func _on_flag_changed(key: StringName, value: Variant) -> void:
	for r: WashRegion in regions:
		if not _valid(r) or r.flag != key:
			continue
		_stop_tween(r.index)
		if value:
			_spread(r.index)
		else:
			_set_progress(0.0, r.index)


func _spread(index: int) -> void:
	var from := _progress[index]
	if from >= 1.0:
		return
	var tween := create_tween()
	_tweens[index] = tween
	tween.tween_method(_set_progress.bind(index), from, 1.0, spread_sec * (1.0 - from)) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _stop_tween(index: int) -> void:
	if _tweens.has(index):
		_tweens[index].kill()
		_tweens.erase(index)


func _set_progress(value: float, index: int, push := true) -> void:
	_progress[index] = value
	if push:
		_push()


func _push() -> void:
	for mat: ShaderMaterial in _materials:
		mat.set_shader_parameter(&"progress", _progress)
