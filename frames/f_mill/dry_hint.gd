class_name DryHint
extends Node2D
## Sketch option (F6, GameFlags.SKETCH_DRY_HINT): while the channel is still dry and the boat stands
## at the aligned point, faint dashed ink in the empty channel marks where the reflection would be.
## It is the far and mid layers' share of the symbol mirrored in the water line (the belt variant's
## tangent too), each shifted the way its reflection layer would be. It only draws: nothing
## here solves the view. Sits at the frame origin.

## Ink opacity and stroke width of the dashes; dash and gap lengths along the line.
const ALPHA := 0.35
const WIDTH := 4.0
const DASH := 14.0
const GAP := 10.0
## Slots of the far and mid reflections in MillViewpoint's factors (its layers: far, mid, near, the
## far reflection, the mid reflection).
const REFLECT_FAR_SLOT := 3
const REFLECT_MID_SLOT := 4

@export var boat: NodePath
@export var viewpoint: NodePath

var _boat: Draggable
var _viewpoint: MillViewpoint
## What is drawn now (see _state()); redraw only when it changes.
var _drawn: Array = []


func _ready() -> void:
	_boat = get_node(boat) as Draggable
	_viewpoint = get_node(viewpoint) as MillViewpoint


func _process(_delta: float) -> void:
	var state := _state()
	if state != _drawn:
		_drawn = state
		queue_redraw()


## Toggle on, no water yet and the boat within the alignment tolerance.
func is_showing() -> bool:
	return (bool(GameState.get_flag(GameFlags.SKETCH_DRY_HINT))
		and not GameState.get_flag(GameFlags.SAWMILL_SLUICE_SOLVED)
		and absf(_boat.position.x - MillViewpoint.ALIGNED_X) <= MillViewpoint.ALIGN_TOLERANCE)


## The strokes drawn now (dashed), in frame coordinates; empty when not showing.
func current_strokes() -> Array[PackedVector2Array]:
	if not is_showing():
		return []
	var offsets := _offsets()
	return strokes(bool(GameState.get_flag(GameFlags.SKETCH_BELT)), offsets.x, offsets.y)


## The far layer's symbol strokes mirrored and shifted by `far_dx`, then the mid layer's by `mid_dx`.
static func strokes(belt: bool, far_dx: float, mid_dx: float) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for part: int in [ViewSymbolPart.Part.FAR, ViewSymbolPart.Part.MID]:
		var shift := Vector2(far_dx if part == ViewSymbolPart.Part.FAR else mid_dx, 0.0)
		for s: PackedVector2Array in ViewSymbol.strokes(part, belt):
			var line := PackedVector2Array()
			for p: Vector2 in ViewSymbol.mirror(s):
				line.append(p + shift)
			out.append(line)
	return out


## `line` cut into dashes `dash` long with `gap` between them, measured along the line from its start.
static func dashes(line: PackedVector2Array, dash: float, gap: float) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	var period := dash + gap
	var along := 0.0  # length of the line before segment i
	var current := PackedVector2Array()
	for i: int in line.size() - 1:
		var a := line[i]
		var b := line[i + 1]
		var seg := a.distance_to(b)
		var t := 0.0
		while t < seg:
			var phase := fmod(along + t, period)
			if phase < dash:
				if current.is_empty():
					current.append(a.lerp(b, t / seg))
				var run := maxf(minf(dash - phase, seg - t), 1e-4)
				t = minf(t + run, seg)
				current.append(a.lerp(b, t / seg))
				if phase + run >= dash - 1e-4:
					out.append(current)
					current = PackedVector2Array()
			else:
				t += maxf(period - phase, 1e-4)
		along += seg
	if current.size() >= 2:
		out.append(current)
	return out


func _draw() -> void:
	var ink := Color(MillSketchBack.INK, ALPHA)
	for line: PackedVector2Array in current_strokes():
		for d: PackedVector2Array in dashes(line, DASH, GAP):
			draw_polyline(d, ink, WIDTH, true)


## The far and mid reflections' offsets (x, y), from the viewpoint's factors in use: the hint
## stands where those layers would be.
func _offsets() -> Vector2:
	var f := _viewpoint.active_factors()
	var x := _boat.position.x
	return Vector2(MillViewpoint.layer_offset(x, f[REFLECT_FAR_SLOT]),
		MillViewpoint.layer_offset(x, f[REFLECT_MID_SLOT]))


## What a draw would show: nothing, or the variant and the two offsets.
func _state() -> Array:
	if not is_showing():
		return [false]
	return [true, bool(GameState.get_flag(GameFlags.SKETCH_BELT)), _offsets()]
