extends SceneTree
## Regenerates frames/*/frame.tscn, data/frames/*.tres and data/world_graph.tres.
## Only covers the three original graybox frames f_a/f_b/f_c; newer frames (f_town, f_mill, ...)
## are hand-written scenes.
## Run: Godot --headless --path . -s tools/gen_graybox.gd

const FRAMES := {
	&"f_a": {
		"outer": &"f_c", "color": "#d9c7a3",
		"portals": [
			[&"a_to_b", Rect2(640, 400, 640, 400), &"f_b", []],
			[&"a_secret", Rect2(120, 120, 480, 300), &"f_c", [&"game.ending.reached"]],
		],
	},
	&"f_b": {
		"outer": &"f_a", "color": "#9fb8c9",
		"portals": [[&"b_to_c", Rect2(1100, 300, 480, 300), &"f_c", []]],
	},
	&"f_c": {
		"outer": &"f_b", "color": "#b9a3c9",
		"portals": [[&"c_to_a", Rect2(200, 700, 800, 500), &"f_a", []]],
	},
}
const ORDER: Array[StringName] = [&"f_a", &"f_b", &"f_c"]


func _own(node: Node, root: Node) -> void:
	for c: Node in node.get_children():
		c.owner = root
		_own(c, root)


func _add(parent: Node, child: Node, node_name: String) -> Node:
	child.name = node_name
	parent.add_child(child)
	return child


func _build_scene(id: StringName) -> PackedScene:
	var spec: Dictionary = FRAMES[id]
	var root := Frame.new()
	root.name = "Frame"
	root.frame_id = id
	var art := _add(root, Node2D.new(), "Art")
	var back := GrayboxArt.new()
	back.base_color = Color(spec["color"])
	back.label = String(id).to_upper()
	_add(art, back, "Back")
	var front := GrayboxFrameRing.new()
	front.z_index = 1
	var rects: Array[Rect2] = []
	for p: Array in spec["portals"]:
		rects.append(p[1])
	front.rects = rects
	_add(art, front, "Front")
	var inter := _add(root, Node2D.new(), "Interactables")
	if id == &"f_b":
		var light := PointLight2D.new()
		light.position = Vector2(500, 800)
		light.color = Color(1.0, 0.8, 0.5)
		var grad := Gradient.new()
		grad.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
		var tex := GradientTexture2D.new()
		tex.gradient = grad
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 256
		tex.height = 256
		light.texture = tex
		light.texture_scale = 600.0 / 256.0  # radius ~300 px
		light.shadow_enabled = true
		_add(inter, light, "WarmLight")
		var occ := LightOccluder2D.new()
		occ.position = Vector2(700, 800)
		var poly := OccluderPolygon2D.new()
		poly.polygon = PackedVector2Array([Vector2(-40, -40), Vector2(40, -40), Vector2(40, 40), Vector2(-40, 40)])
		occ.occluder = poly
		_add(inter, occ, "Occluder")
	var holder := _add(root, Node2D.new(), "Portals")
	for p: Array in spec["portals"]:
		var zp := ZoomPortal.new()
		zp.portal_id = p[0]
		zp.rect = p[1]
		_add(holder, zp, String(p[0]))
	_own(root, root)
	var ps := PackedScene.new()
	ps.pack(root)
	root.free()
	return ps


func _initialize() -> void:
	# Painted frames replace the graybox nodes and wire covers into the .tres; regenerating
	# would silently throw that away.
	for id: StringName in ORDER:
		if DirAccess.dir_exists_absolute("res://frames/%s/art" % id):
			push_error("gen_graybox: frames/%s/art exists; refusing to overwrite art scenes" % id)
			quit(1)
			return
	var graph := WorldGraph.new()
	graph.start = &"f_a"
	for id: StringName in ORDER:
		var spec: Dictionary = FRAMES[id]
		var scene_path := "res://frames/%s/frame.tscn" % id
		var ps := _build_scene(id)
		ps.take_over_path(scene_path)
		assert(ResourceSaver.save(ps, scene_path) == OK)
		var fd := FrameDef.new()
		fd.id = id
		fd.outer = spec["outer"]
		fd.name_key = "frame.%s" % id
		for p: Array in spec["portals"]:
			var pd := PortalDef.new()
			pd.id = p[0]
			pd.rect = p[1]
			pd.target = p[2]
			var vw: Array[StringName] = []
			vw.assign(p[3])
			pd.visible_when = vw
			fd.portals.append(pd)
		fd.scene = load(scene_path)
		assert(ResourceSaver.save(fd, "res://data/frames/%s.tres" % id) == OK)
		graph.frames.append(load("res://data/frames/%s.tres" % id))
	assert(ResourceSaver.save(graph, "res://data/world_graph.tres") == OK)
	quit()
