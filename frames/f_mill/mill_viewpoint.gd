class_name MillViewpoint
extends Node2D

## Viewpoint puzzle of the mill exterior. The boat slides along the river; each scenery
## layer is shifted by (boat x - ALIGNED_X) * its factor. With the boat at the aligned
## point the layers sit at zero offset and form the symbol; the reflection only exists
## once the water has arrived (sluice solved), so both conditions solve it.
## The sketch's F7 toggle (GameFlags.SKETCH_WIDE) swaps `factors` for `wide_factors`; the
## aligned point, its tolerance and the solve are the same with either.

const ALIGNED_X := 860.0
const ALIGNED_INDEX := 28
## The boat counts as aligned within this many pixels of ALIGNED_X (slots 26-30, about 2 %
## of the canvas): the seam moves too little per slot for the player to tell them apart.
const ALIGN_TOLERANCE := 40.0

@export var boat: NodePath
@export var layers: Array[NodePath] = []
@export var factors: PackedFloat32Array = PackedFloat32Array()
## Debug alternative to `factors`, same order (far, mid, near, then the far and mid
## reflections): the layers spread wider apart, so off the aligned point the symbol breaks
## up more.
@export var wide_factors: PackedFloat32Array = PackedFloat32Array()

var _boat: Draggable
var _layers: Array[Node2D] = []


static func layer_offset(boat_x: float, factor: float) -> float:
	return (boat_x - ALIGNED_X) * factor


func _ready() -> void:
	_boat = get_node(boat) as Draggable
	_layers.clear()
	for path: NodePath in layers:
		_layers.append(get_node(path) as Node2D)
	apply_offsets()
	_boat.snapped.connect(_on_boat_snapped.unbind(1))
	GameState.flag_changed.connect(_on_flag_changed)
	_evaluate()


func _process(_delta: float) -> void:
	apply_offsets()


func _notification(what: int) -> void:
	if what == NOTIFICATION_DISABLED:
		# The boat has just been put back on its snap point; _process no longer runs, so
		# bring the layers along.
		apply_offsets.call_deferred()


## The factors in use: `wide_factors` while GameFlags.SKETCH_WIDE is set, else `factors`.
func active_factors() -> PackedFloat32Array:
	return wide_factors if GameState.get_flag(GameFlags.SKETCH_WIDE) else factors


func apply_offsets() -> void:
	if _boat == null:
		return
	var f := active_factors()
	for i: int in mini(_layers.size(), f.size()):
		_layers[i].position.x = layer_offset(_boat.position.x, f[i])


func is_solved_now() -> bool:
	return absf(_boat.position.x - ALIGNED_X) <= ALIGN_TOLERANCE and GameState.get_flag(GameFlags.SAWMILL_SLUICE_SOLVED)


func _on_boat_snapped() -> void:
	apply_offsets()
	_evaluate()


func _on_flag_changed(key: StringName, _value: Variant) -> void:
	if key == GameFlags.SAWMILL_SLUICE_SOLVED:
		_evaluate()
	elif key == GameFlags.SKETCH_WIDE:
		apply_offsets()  # _process does not run while the frame is disabled


func _evaluate() -> void:
	if is_solved_now():
		GameState.set_flag(GameFlags.SAWMILL_VIEW_SOLVED, true)
	if GameState.get_flag(GameFlags.SAWMILL_VIEW_SOLVED):
		if _boat.index() != ALIGNED_INDEX:
			_boat.snap_to(ALIGNED_INDEX)  # a solved view always shows the aligned symbol
		_boat.locked = true
		apply_offsets()
		for layer: Node2D in _layers:
			var symbol := layer as ViewSymbolPart
			if symbol != null:
				symbol.highlight = true
