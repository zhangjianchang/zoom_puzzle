class_name GearsLid
extends Node2D
## The gearbox's lid, opened up at the top left of the pegboard and hinged to the board's top edge:
## wood with an ink edge, and on its inside the mill view's whole symbol (ViewSymbol.full) carved in
## darker wood, so the player can check the wheels and arrows (or the belt, F5) without going back
## out. The carving is the symbol scaled into the lid, big wheel on the left; its arrows have the
## broad heads the lit symbol has outside (ViewSymbolPart.lit_arrow), as a carving made to be read.
## It keeps one scale for both variants and redraws when GameFlags.SKETCH_BELT changes. Only draws;
## at the frame origin.

## The lid is the same wood as the board; the carving is darker.
const WOOD := GearTrain.WOOD_LIGHT
const CARVE := Color(0.38, 0.26, 0.15)
const OUTLINE_WIDTH := 5.0
## A thin frame line round the inside of the lid, this far in from its edge.
const BEVEL_INSET := 14.0
const BEVEL_WIDTH := 2.0
## The carving keeps this far inside the lid's edge.
const MARGIN := 34.0
const CARVE_WIDTH := 4.0
## Edge round a filled arrowhead, to smooth it.
const HEAD_EDGE_WIDTH := 1.5
## Hinges on the lid's lower edge, at these fractions of its width: plates this big centred on the
## edge, reaching down to the board below.
const HINGE_AT: PackedFloat32Array = [0.74, 0.92]
const HINGE_SIZE := Vector2(26, 36)

@export var rect: Rect2 = Rect2(40, 76, 540, 286):
	set(value):
		rect = value
		queue_redraw()

## The box round every point the carving can draw (both variants, the broad arrowheads included).
static var _bounds := Rect2()


func _ready() -> void:
	GameState.flag_changed.connect(_on_flag_changed)


func is_belt() -> bool:
	return GameState.get_flag(GameFlags.SKETCH_BELT)


func _on_flag_changed(key: StringName, _value: Variant) -> void:
	if key == GameFlags.SKETCH_BELT:
		queue_redraw()


## The symbol (ViewSymbol.full for the current variant) as carved on the lid, in frame coordinates.
func symbol_strokes() -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for s: PackedVector2Array in ViewSymbol.full(is_belt()):
		out.append(_to_lid(s))
	return out


func _draw() -> void:
	for x: float in HINGE_AT:
		var hinge := Rect2(Vector2(rect.position.x + rect.size.x * x, rect.end.y) - HINGE_SIZE * 0.5, HINGE_SIZE)
		draw_rect(hinge, GearTrain.IRON)
		draw_rect(hinge, GearTrain.INK, false, BEVEL_WIDTH)
	draw_rect(rect, WOOD)
	draw_rect(rect.grow(-BEVEL_INSET), GearTrain.WOOD, false, BEVEL_WIDTH)
	draw_rect(rect, GearTrain.INK, false, OUTLINE_WIDTH)
	for s: PackedVector2Array in symbol_strokes():
		draw_polyline(s, CARVE, CARVE_WIDTH, true)
	if is_belt():
		return
	for i: int in ViewSymbol.ARROW_RADII.size():
		var head := _to_lid(ViewSymbolPart.lit_arrow(i)[1])
		draw_colored_polygon(head, CARVE)
		draw_polyline(ViewSymbol.round_from_base(head), CARVE, HEAD_EDGE_WIDTH, true)


## `points` (in the exterior's coordinates) scaled into the lid, inside its margin, centred.
func _to_lid(points: PackedVector2Array) -> PackedVector2Array:
	var inner := rect.grow(-MARGIN)
	var b := _symbol_bounds()
	var s := minf(inner.size.x / b.size.x, inner.size.y / b.size.y)
	var offset := inner.get_center() - b.get_center() * s
	var out := PackedVector2Array()
	for p: Vector2 in points:
		out.append(p * s + offset)
	return out


static func _symbol_bounds() -> Rect2:
	if _bounds.has_area():
		return _bounds
	var pts := PackedVector2Array()
	for belt: bool in [false, true]:
		for s: PackedVector2Array in ViewSymbol.full(belt):
			pts.append_array(s)
	for i: int in ViewSymbol.ARROW_RADII.size():
		pts.append_array(ViewSymbolPart.lit_arrow(i)[1])
	var box := Rect2(pts[0], Vector2.ZERO)
	for p: Vector2 in pts:
		box = box.expand(p)
	_bounds = box
	return _bounds
