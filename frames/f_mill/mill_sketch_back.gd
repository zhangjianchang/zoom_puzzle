class_name MillSketchBack
extends Node2D
## The mill exterior's still layer, an ink sketch on paper: the distant horizon (the water-level stone
## stands on it), the ground and the channel's banks, the river's banks, the mill house on the right
## and a lean-to on the left whose eave holds the spoons. The moving scenery layers (ViewSymbolPart)
## are drawn over it. Nothing here enters the portal rectangles. Paper and ink are the sketch palette
## of docs/art/art-direction.md; this is a playable sketch in code, not the art pipeline.

const PAPER := Color("#efe6d2")
const INK := Color("#2e2b27")
## The channel's water (Art/ChannelWater) and the river band (Art/RiverWash), edge to edge.
const CHANNEL := Rect2(300, 760, 1000, 140)
const RIVER := Rect2(0, 990, 1920, 120)
## The river's banks pass behind the bench portal's frame (graybox ring, 40 px around (1360, 800, 480,
## 300)): drawn up to its left side and again from its right side, so they still reach the right edge.
const RIVER_GAP := Vector2(1320, 1880)
## The mill house's left wall, and the ridge of its roof.
const HOUSE_X := 1300.0
const RIDGE_Y := 70.0
const WIDTH := 4.0
const THIN := 2.0
## Ink opacity of the distant horizon and of the house's planks.
const FAINT := 0.45
## Where the horizon meets the left edge, behind the lean-to.
const HORIZON_LEFT_Y := 530.0


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, ZoomConst.FRAME_SIZE), PAPER)
	SketchStroke.draw_all(self, strokes())


## Every line of the still layer. Lines that reach the canvas edge stop exactly on it: the town
## panorama continues them outside its mill portal (docs/superpowers/specs/2026-12-14-town-panorama-design.md §5.2).
static func strokes() -> Array[SketchStroke]:
	var faint := Color(INK, FAINT)
	var out: Array[SketchStroke] = []
	var w := ZoomConst.FRAME_SIZE.x
	# The distant horizon, from the left edge behind the lean-to, rising to a flat top under the
	# water-level stone (Art/WaterStone), down to the mill house's wall.
	var horizon := SketchStroke.bezier(Vector2(0, HORIZON_LEFT_Y), Vector2(110, 532), Vector2(220, 531), Vector2(330, 526))
	horizon = _joined(horizon, SketchStroke.bezier(Vector2(330, 526), Vector2(480, 514), Vector2(560, 494), Vector2(640, 470)))
	horizon = _joined(horizon, SketchStroke.bezier(Vector2(640, 470), Vector2(690, 455), Vector2(710, 414), Vector2(760, 413)))
	horizon = _joined(horizon, PackedVector2Array([Vector2(760, 413), Vector2(1160, 413)]))
	horizon = _joined(horizon, SketchStroke.bezier(Vector2(1160, 413), Vector2(1210, 414), Vector2(1240, 440), Vector2(HOUSE_X, 452)))
	out.append(SketchStroke.new(horizon, 3.0, faint))
	# The ground and far bank, the channel's bed and near bank, the river's banks.
	var ground_y := CHANNEL.position.y
	out.append(_line(Vector2(0, ground_y), Vector2(HOUSE_X, ground_y), WIDTH, INK))
	out.append(_line(Vector2(CHANNEL.position.x, CHANNEL.end.y), CHANNEL.end, WIDTH, INK))
	out.append(_line(CHANNEL.position, Vector2(CHANNEL.position.x, CHANNEL.end.y), WIDTH, INK))
	for y: float in [RIVER.position.y - 2.0, RIVER.end.y + 2.0]:
		out.append(_line(Vector2(0, y), Vector2(RIVER_GAP.x, y), WIDTH, INK))
		out.append(_line(Vector2(RIVER_GAP.y, y), Vector2(w, y), WIDTH, INK))
	out.append_array(_house(faint))
	# A lean-to on the left; the spoons (Art/Spoons) hang from a rod under its eave. The eave runs on
	# to the left edge along its own slope.
	var eave_a := Vector2(22, 508)
	var eave_b := Vector2(318, 484)
	var eave_left := Vector2(0, eave_a.y - eave_a.x * (eave_b.y - eave_a.y) / (eave_b.x - eave_a.x))
	out.append(_line(eave_left, eave_b, WIDTH, INK))
	out.append(_line(Vector2(40, 507), Vector2(40, ground_y), WIDTH, INK))
	out.append(_line(Vector2(280, 489), Vector2(280, ground_y), WIDTH, INK))
	return out


## The mill house: its left wall runs down to the channel's bed (the channel flows in under it); the
## gears and bench portals are its windows, the water wheel (Art/Machinery) hangs on its wall. The
## ridge and the wall boards run on to the right edge; the panorama draws the rest of the house.
static func _house(faint: Color) -> Array[SketchStroke]:
	var w := ZoomConst.FRAME_SIZE.x
	var out: Array[SketchStroke] = [
		_line(Vector2(HOUSE_X, 176), Vector2(HOUSE_X, CHANNEL.end.y), WIDTH, INK),
		_line(Vector2(1236, 182), Vector2(1346, RIDGE_Y), WIDTH, INK),
		_line(Vector2(1346, RIDGE_Y), Vector2(w, RIDGE_Y), WIDTH, INK),
		_line(Vector2(1236, 182), Vector2(HOUSE_X, 182), WIDTH, INK),
	]
	# Wall boards between the two lower windows.
	for y: float in [520.0, 580.0, 640.0, 700.0]:
		out.append(_line(Vector2(HOUSE_X, y), Vector2(w, y), THIN, faint))
	return out


static func _line(a: Vector2, b: Vector2, width: float, color: Color) -> SketchStroke:
	return SketchStroke.new(PackedVector2Array([a, b]), width, color)


## `line` followed by `more`, whose first point (the shared joint) is dropped.
static func _joined(line: PackedVector2Array, more: PackedVector2Array) -> PackedVector2Array:
	var out := line.duplicate()
	out.append_array(more.slice(1))
	return out
