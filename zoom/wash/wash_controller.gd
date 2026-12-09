class_name WashController
extends Node

## Drives the ink-to-watercolour reveal of a frame's wash layers from GameState
## flags. Lives at `Frame/Wash`. The mask's R channel is `region index * 32`;
## R = 0 pixels belong to no region and are always shown.

const MAX_REGIONS := 8
const MASK_STEP := 32
## The shader measures distance in UV scaled by this (the frame is 16:10).
const ASPECT := Vector2(1.6, 1.0)
const MIN_RADIUS := 0.001

## mask resource path -> PackedVector4Array of per-index bounds (min x, min y, max x, max y in
## UV; max < min when the index has no pixels). Frames are re-created often; scan once.
## Path-less runtime textures are not cached.
static var _bounds_cache: Dictionary = {}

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
		_reconcile()


## Only disconnects: a visible frame is re-parented (exit + enter) by LiveWindow, and a
## spread in progress must survive that. Tweens are bound to this node and die with it.
func _exit_tree() -> void:
	if GameState.flag_changed.is_connected(_on_flag_changed):
		GameState.flag_changed.disconnect(_on_flag_changed)


func _ready() -> void:
	for err: String in validate():
		push_error(err)
	var origins := PackedVector2Array()
	origins.resize(MAX_REGIONS)
	for r: WashRegion in regions:
		if r != null and r.index > 0 and r.index < MAX_REGIONS:
			origins[r.index] = r.origin / ZoomConst.FRAME_SIZE
	var radii := _radii(origins)
	var shader := preload("res://zoom/wash/wash.gdshader")
	for path: NodePath in layers:
		var sprite := get_node_or_null(path) as Sprite2D
		if sprite == null:
			continue
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter(&"region_mask", mask)
		mat.set_shader_parameter(&"origins", origins)
		mat.set_shader_parameter(&"radii", radii)
		sprite.material = mat
		_materials.append(mat)
	_snap_to_flags()


## Per-index spread radius: the farthest corner of the region's bounding box from its
## origin, in the shader's aspect-scaled UV space. Falls back to the full-frame diagonal.
func _radii(origins: PackedVector2Array) -> PackedFloat32Array:
	var radii := PackedFloat32Array()
	radii.resize(MAX_REGIONS)
	radii.fill(ASPECT.length())
	if mask == null:
		return radii
	var bounds := _mask_bounds(mask)
	for r: WashRegion in regions:
		if not _valid(r):
			continue
		var b := bounds[r.index]
		if b.z < b.x:
			continue
		var o := origins[r.index] * ASPECT
		var far := 0.0
		for cx: float in [b.x, b.z]:
			for cy: float in [b.y, b.w]:
				far = maxf(far, o.distance_to(Vector2(cx, cy) * ASPECT))
		radii[r.index] = maxf(far, MIN_RADIUS)
	return radii


static func _mask_bounds(tex: Texture2D) -> PackedVector4Array:
	var key: String = tex.resource_path
	if not key.is_empty() and _bounds_cache.has(key):
		return _bounds_cache[key]
	var bounds := PackedVector4Array()
	bounds.resize(MAX_REGIONS)
	bounds.fill(Vector4(1.0, 1.0, 0.0, 0.0))
	var img := tex.get_image()
	if img == null or img.is_empty():
		push_warning("Wash: cannot read mask pixels; using full-frame spread radius")
	else:
		if img.is_compressed():
			img.decompress()
		if img.get_format() != Image.FORMAT_RGBA8:
			img.convert(Image.FORMAT_RGBA8)
		var w := img.get_width()
		var h := img.get_height()
		var px := img.get_data()
		var lo := PackedInt32Array()
		var hi := PackedInt32Array()
		for i: int in range(MAX_REGIONS):
			lo.append_array([w, h])
			hi.append_array([-1, -1])
		for y: int in range(h):
			for x: int in range(w):
				var idx := roundi(px[(y * w + x) * 4] * 1.0 / MASK_STEP)
				if idx < 1 or idx >= MAX_REGIONS:
					continue
				lo[idx * 2] = mini(lo[idx * 2], x)
				lo[idx * 2 + 1] = mini(lo[idx * 2 + 1], y)
				hi[idx * 2] = maxi(hi[idx * 2], x + 1)
				hi[idx * 2 + 1] = maxi(hi[idx * 2 + 1], y + 1)
		for i: int in range(1, MAX_REGIONS):
			if hi[i * 2] >= 0:
				bounds[i] = Vector4(float(lo[i * 2]) / w, float(lo[i * 2 + 1]) / h,
						float(hi[i * 2]) / w, float(hi[i * 2 + 1]) / h)
	if not key.is_empty():
		_bounds_cache[key] = bounds
	return bounds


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


## Re-entering the tree: flags may have changed while detached (no tween was made then).
func _reconcile() -> void:
	for r: WashRegion in regions:
		if not _valid(r):
			continue
		if not GameState.get_flag(r.flag):
			_stop_tween(r.index)
			_set_progress(0.0, r.index, false)
		elif not (_tweens.has(r.index) and _tweens[r.index].is_running()):
			_stop_tween(r.index)
			_set_progress(1.0, r.index, false)
	_push()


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


## Tests call this in after_all.
static func clear_cache() -> void:
	_bounds_cache.clear()
