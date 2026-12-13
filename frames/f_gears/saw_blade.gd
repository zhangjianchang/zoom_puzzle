class_name SawBlade
extends Node2D
## The saw the gearbox drives, so the crank reads as a saw: an iron blade with teeth between two
## fixed wooden guides below the pegboard, and a connecting rod from the crank pin (GearTrain draws
## the crank on the saw axle) down to the blade's top. The blade rises and falls with the crank
## pin. It sits under Art, so the board's gears are drawn over the rod; it only draws and takes no
## input. Each frame it reads the crank's angle from the train. At the frame origin.

## The blade's top at its highest (crank pin at the top of its circle).
const BLADE_TOP := 800.0
const BLADE_SIZE := Vector2(28, 110)
## Teeth down the blade's left edge: pitch and depth (inside the blade's width), raked downwards.
const TOOTH_PITCH := 14.0
const TOOTH_DEPTH := 7.0
## A guide each side of the blade: width, gap to the blade, and how far past the blade's travel it
## runs at each end.
const GUIDE_WIDTH := 12.0
const GUIDE_GAP := 3.0
const GUIDE_OVERRUN := 8.0
const OUTLINE_WIDTH := 3.0
## The rod: wood this wide inside an ink edge; the joint at the blade's top.
const ROD_WIDTH := 7.0
const ROD_EDGE := 2.5
const JOINT_RADIUS := 6.0

@export var train: NodePath

var _train: GearTrain
## The crank angle last read from the train, and the blade's top it puts the blade at.
var _angle: float = 0.0
var _top: float = BLADE_TOP + blade_offset(0.0)


## How far below BLADE_TOP the blade's top is with the crank at `crank_angle`: it follows the crank
## pin's height, 0 with the pin at the top, 2 * CRANK_LEN at the bottom.
static func blade_offset(crank_angle: float) -> float:
	return GearTrain.CRANK_LEN * (1.0 + sin(crank_angle))


## The rectangle the blade sweeps over its whole travel, centred under the saw axle.
static func blade_travel() -> Rect2:
	return Rect2(GearRules.SAW_POS.x - BLADE_SIZE.x * 0.5, BLADE_TOP,
		BLADE_SIZE.x, BLADE_SIZE.y + 2.0 * GearTrain.CRANK_LEN)


## The blade's outline with its top centre at `top`: straight on the right, toothed on the left.
static func blade_outline(top: Vector2) -> PackedVector2Array:
	var left := top.x - BLADE_SIZE.x * 0.5
	var right := top.x + BLADE_SIZE.x * 0.5
	var bottom := top.y + BLADE_SIZE.y
	var root := left + TOOTH_DEPTH
	var out := PackedVector2Array([Vector2(root, top.y), Vector2(right, top.y), Vector2(right, bottom), Vector2(root, bottom)])
	var y := bottom
	while y - TOOTH_PITCH >= top.y:
		out.append(Vector2(left, y - TOOTH_PITCH * 0.3))
		out.append(Vector2(root, y - TOOTH_PITCH))
		y -= TOOTH_PITCH
	return out


func _ready() -> void:
	_train = get_node_or_null(train) as GearTrain
	# Read the crank after the train has turned it this frame.
	process_priority = 1
	_read()


func _process(_delta: float) -> void:
	_read()


## The blade's top (y) as last read and drawn.
func blade_top() -> float:
	return _top


func _read() -> void:
	var angle := _train.saw_angle() if _train != null else 0.0
	if angle == _angle:
		return
	_angle = angle
	_top = BLADE_TOP + blade_offset(angle)
	queue_redraw()


func _draw() -> void:
	var travel := blade_travel()
	for side: float in [-1.0, 1.0]:
		var x := GearRules.SAW_POS.x + side * (BLADE_SIZE.x * 0.5 + GUIDE_GAP + GUIDE_WIDTH * 0.5)
		var guide := Rect2(x - GUIDE_WIDTH * 0.5, travel.position.y - GUIDE_OVERRUN,
			GUIDE_WIDTH, travel.size.y + 2.0 * GUIDE_OVERRUN)
		draw_rect(guide, GearTrain.WOOD)
		draw_rect(guide, GearTrain.INK, false, OUTLINE_WIDTH)
	var top := Vector2(GearRules.SAW_POS.x, _top)
	var blade := blade_outline(top)
	draw_colored_polygon(blade, GearTrain.IRON)
	blade.append(blade[0])
	draw_polyline(blade, GearTrain.INK, OUTLINE_WIDTH, true)
	var pin := GearTrain.crank_pin(_angle)
	draw_line(pin, top, GearTrain.INK, ROD_WIDTH + 2.0 * ROD_EDGE)
	draw_line(pin, top, GearTrain.WOOD, ROD_WIDTH)
	draw_circle(top, JOINT_RADIUS, GearTrain.INK)
