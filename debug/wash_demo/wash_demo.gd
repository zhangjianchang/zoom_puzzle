extends Node
## Visual check of the wash shader in a real window (not --headless).
## Keys: 1 / 2 toggle region flags, R resets both.
## Capture: Godot --path . res://debug/wash_demo/wash_demo.tscn -- --capture
## writes docs/art/captures/wash_demo_{0,mid,end}.png and quits.

const OUT_DIR := "res://docs/art/captures"
const PAPER := Color("efe6d2")
const FLAG_1 := &"demo.wash.r1"
const FLAG_2 := &"demo.wash.r2"

var _wash: WashController


func _ready() -> void:
	var frame := Frame.new()
	frame.name = "Frame"
	add_child(frame)
	var art := Node2D.new()
	art.name = "Art"
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	frame.add_child(art)

	var paper := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	paper.fill(PAPER)
	var back := Sprite2D.new()
	back.name = "Back"
	back.texture = ImageTexture.create_from_image(paper)
	back.centered = false
	back.scale = ZoomConst.FRAME_SIZE / 8.0
	art.add_child(back)

	var back_wash := Sprite2D.new()
	back_wash.name = "BackWash"
	back_wash.texture = load("res://frames/f_b/art/f_b_back.png")
	back_wash.centered = false
	back_wash.scale = ZoomConst.FRAME_SIZE / back_wash.texture.get_size()
	art.add_child(back_wash)

	_wash = WashController.new()
	_wash.name = "Wash"
	_wash.mask = _make_mask()
	_wash.regions = [_region(1, FLAG_1, Vector2(500, 700)), _region(2, FLAG_2, Vector2(1340, 450))]
	_wash.layers = [NodePath("../Art/BackWash")]
	_wash.spread_sec = 1.5
	frame.add_child(_wash)

	var cam := Camera2D.new()
	cam.position = Vector2(960, 600)
	add_child(cam)

	if "--capture" in OS.get_cmdline_user_args():
		_capture.call_deferred()


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	match k.keycode:
		KEY_1:
			GameState.set_flag(FLAG_1, not GameState.get_flag(FLAG_1))
		KEY_2:
			GameState.set_flag(FLAG_2, not GameState.get_flag(FLAG_2))
		KEY_R:
			GameState.set_flag(FLAG_1, false)
			GameState.set_flag(FLAG_2, false)


func _region(index: int, flag: StringName, origin: Vector2) -> WashRegion:
	var r := WashRegion.new()
	r.index = index
	r.flag = flag
	r.origin = origin
	return r


func _make_mask() -> ImageTexture:
	var img := Image.create(480, 300, false, Image.FORMAT_RGBA8)
	for y: int in range(300):
		for x: int in range(480):
			var v := 32 if x < 240 else 64
			if x >= 360 and y >= 240:
				v = 0
			img.set_pixel(x, y, Color8(v, 0, 0, 255))
	return ImageTexture.create_from_image(img)


func _capture() -> void:
	GameState.reset()
	await _grab("wash_demo_0.png")
	GameState.set_flag(FLAG_1, true)
	await get_tree().create_timer(0.75).timeout
	await _grab("wash_demo_mid.png")
	await get_tree().create_timer(1.25).timeout
	await _grab("wash_demo_end.png")
	get_tree().quit(0)


func _grab(file: String) -> void:
	for i: int in range(3):
		await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	img.save_png(OUT_DIR + "/" + file)
	print("wash_demo: wrote %s/%s %s" % [OUT_DIR, file, img.get_size()])
