class_name MillViewpoint
extends Node2D

## Viewpoint puzzle of the mill exterior. The boat slides along the river; each scenery
## layer is shifted by (boat x - ALIGNED_X) * its factor. With the boat at the aligned
## point the layers sit at zero offset and form the symbol; the reflection only exists
## once the water has arrived (sluice solved), so both conditions solve it.

const ALIGNED_X := 860.0
const ALIGNED_INDEX := 28

@export var boat: NodePath
@export var layers: Array[NodePath] = []
@export var factors: PackedFloat32Array = PackedFloat32Array()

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


func apply_offsets() -> void:
	if _boat == null:
		return
	for i: int in mini(_layers.size(), factors.size()):
		_layers[i].position.x = layer_offset(_boat.position.x, factors[i])


func is_solved_now() -> bool:
	return _boat.index() == ALIGNED_INDEX and GameState.get_flag(GameFlags.SAWMILL_SLUICE_SOLVED)


func _on_boat_snapped() -> void:
	apply_offsets()
	_evaluate()


func _on_flag_changed(key: StringName, _value: Variant) -> void:
	if key == GameFlags.SAWMILL_SLUICE_SOLVED:
		_evaluate()


func _evaluate() -> void:
	if is_solved_now():
		GameState.set_flag(GameFlags.SAWMILL_VIEW_SOLVED, true)
	if GameState.get_flag(GameFlags.SAWMILL_VIEW_SOLVED):
		_boat.locked = true
		for layer: Node2D in _layers:
			var symbol := layer as ViewSymbolPart
			if symbol != null:
				symbol.highlight = true
