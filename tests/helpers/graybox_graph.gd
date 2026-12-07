class_name GrayboxGraph
extends RefCounted
## Shared test helper: builds the M0 graybox graph (f_a start, f_b, f_c loop).


static func _portal(id: StringName, rect: Rect2, target: StringName) -> PortalDef:
	var p := PortalDef.new()
	p.id = id
	p.rect = rect
	p.target = target
	return p


static func _frame(id: StringName, outer: StringName, portals: Array[PortalDef]) -> FrameDef:
	var f := FrameDef.new()
	f.id = id
	f.outer = outer
	f.portals = portals
	return f


static func build() -> WorldGraph:
	var secret := _portal(&"a_secret", Rect2(120, 120, 480, 300), &"f_c")
	secret.visible_when = [&"debug.secret_open"]
	var g := WorldGraph.new()
	g.start = &"f_a"
	g.frames = [
		_frame(&"f_a", &"f_c", [_portal(&"a_to_b", Rect2(640, 400, 640, 400), &"f_b"), secret]),
		_frame(&"f_b", &"f_a", [_portal(&"b_to_c", Rect2(1100, 300, 480, 300), &"f_c")]),
		_frame(&"f_c", &"f_b", [_portal(&"c_to_a", Rect2(200, 700, 800, 500), &"f_a")]),
	]
	return g
