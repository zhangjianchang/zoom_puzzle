class_name GearRules
extends RefCounted
## Pure rules of the sawmill gearbox: which gears mesh, whether the train jams,
## how fast and in which direction the saw axle turns.
##
## Snap point indices: 0-4 tray, 5-8 pegboard holes H1-H4, 9 saw axle.

const MODULE := 4.0
const MESH_TOL := 3.0
const WHEEL_TEETH := 24
const WHEEL_POS := Vector2(480, 560)
const SAW_POS := Vector2(700, 660)
const HOLES: PackedVector2Array = [Vector2(640, 565), Vector2(699, 463), Vector2(629, 624), Vector2(598, 680)]
const TRAY: PackedVector2Array = [Vector2(1300, 250), Vector2(1640, 250), Vector2(1300, 560), Vector2(1640, 560), Vector2(1300, 870)]
const GEAR_TEETH: PackedInt32Array = [8, 12, 16, 18, 36]
const TARGET_RATIO := 2.0
const FIRST_HOLE := 5
const SAW_INDEX := 9

const _WHEEL_NODE := -1


static func snap_points() -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.append_array(TRAY)
	pts.append_array(HOLES)
	pts.append(SAW_POS)
	return pts


static func radius(teeth: int) -> float:
	return MODULE * teeth


static func evaluate(placed: Dictionary[int, int]) -> Dictionary:
	var pts := snap_points()
	var teeth: Dictionary[int, int] = {_WHEEL_NODE: WHEEL_TEETH}
	for point: int in placed:
		if point >= FIRST_HOLE:
			teeth[point] = placed[point]
	var nodes: Array[int] = []
	nodes.assign(teeth.keys())

	var adjacent: Dictionary[int, Array] = {}
	for n: int in nodes:
		adjacent[n] = []
	for i in nodes.size():
		for j in range(i + 1, nodes.size()):
			var a := nodes[i]
			var b := nodes[j]
			var d := _pos(a, pts).distance_to(_pos(b, pts))
			var r := radius(teeth[a]) + radius(teeth[b])
			if absf(d - r) <= MESH_TOL:
				adjacent[a].append(b)
				adjacent[b].append(a)
			elif d < r - MESH_TOL:
				return _jammed()

	var spin: Dictionary[int, float] = {_WHEEL_NODE: 1.0}
	var queue: Array[int] = [_WHEEL_NODE]
	while not queue.is_empty():
		var n: int = queue.pop_back()
		for m: int in adjacent[n]:
			var s := -signf(spin[n]) * float(WHEEL_TEETH) / float(teeth[m])
			if not spin.has(m):
				spin[m] = s
				queue.append(m)
			elif signf(spin[m]) == signf(spin[n]):
				return _jammed()

	spin.erase(_WHEEL_NODE)
	var saw_connected := spin.has(SAW_INDEX)
	return {
		"jammed": false,
		"spin": spin,
		"saw_ratio": absf(spin[SAW_INDEX]) if saw_connected else 0.0,
		"saw_same_direction": saw_connected and spin[SAW_INDEX] > 0.0,
	}


static func is_solution(placed: Dictionary[int, int]) -> bool:
	var r := evaluate(placed)
	return not r["jammed"] and is_equal_approx(r["saw_ratio"], TARGET_RATIO) and r["saw_same_direction"]


static func _jammed() -> Dictionary:
	var spin: Dictionary[int, float] = {}
	return {"jammed": true, "spin": spin, "saw_ratio": 0.0, "saw_same_direction": false}


static func _pos(node: int, pts: PackedVector2Array) -> Vector2:
	return WHEEL_POS if node == _WHEEL_NODE else pts[node]
