extends Node
## Visual check of the wash shader in a real window (not --headless).
## Keys: 1 / 2 toggle region flags, R resets both.
## Capture: Godot --path . res://debug/wash_demo/wash_demo.tscn -- --capture
## writes docs/art/captures/wash_demo_{0,mid,end}.png and quits.
## Check: Godot --path . res://debug/wash_demo/wash_demo.tscn -- --check
## draws a flat wash over flat paper and exits 1 unless what shows is paper × wash
## (catches the wash being multiplied in twice). Needs a window, so the headless
## test suite can't run it: run it after touching wash.gdshader.

const OUT_DIR := "res://docs/art/captures"
const PAPER := Color("efe6d2")
const CHECK_WASH := Color8(200, 150, 100)
const CHECK_TOLERANCE := 2.0 / 255.0
const FLAG_1 := &"demo.wash.r1"
const FLAG_2 := &"demo.wash.r2"

var _wash: WashController


func _ready() -> void:
	var checking := "--check" in OS.get_cmdline_user_args()
	if checking:
		GameState.reset()
		GameState.set_flag(FLAG_1, true)
	var frame := Frame.new()
	frame.name = "Frame"
	add_child(frame)
	var art := Node2D.new()
	art.name = "Art"
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	frame.add_child(art)

	var back := Sprite2D.new()
	back.name = "Back"
	back.texture = _flat(PAPER)
	back.centered = false
	back.scale = ZoomConst.FRAME_SIZE / 8.0
	art.add_child(back)

	var back_wash := Sprite2D.new()
	back_wash.name = "BackWash"
	back_wash.texture = _flat(CHECK_WASH) if checking else load("res://frames/f_b/art/f_b_back.png")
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

	if checking:
		_check.call_deferred()
	elif "--capture" in OS.get_cmdline_user_args():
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


func _flat(c: Color) -> ImageTexture:
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(c)
	return ImageTexture.create_from_image(img)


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


## Region 1 (left half of the mask) is on and region 2 (right, upper part) is off.
func _check() -> void:
	for i: int in range(3):
		await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var size := img.get_size()
	var on := img.get_pixel(int(size.x * 0.25), int(size.y * 0.5))
	var off := img.get_pixel(int(size.x * 0.625), int(size.y * 0.25))
	var bad := PackedStringArray()
	if not _near(on, PAPER * CHECK_WASH):
		bad.append("region on: got %s, want paper × wash %s" % [_rgb8(on), _rgb8(PAPER * CHECK_WASH)])
	if not _near(off, PAPER):
		bad.append("region off: got %s, want paper %s" % [_rgb8(off), _rgb8(PAPER)])
	if bad.is_empty():
		print("wash_demo check: OK (on %s, off %s)" % [_rgb8(on), _rgb8(off)])
	else:
		printerr("wash_demo check: FAIL\n  " + "\n  ".join(bad))
	get_tree().quit(0 if bad.is_empty() else 1)


func _near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) <= CHECK_TOLERANCE and absf(a.g - b.g) <= CHECK_TOLERANCE \
			and absf(a.b - b.b) <= CHECK_TOLERANCE


func _rgb8(c: Color) -> String:
	return "(%d, %d, %d)" % [c.r8, c.g8, c.b8]


func _grab(file: String) -> void:
	for i: int in range(3):
		await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	img.save_png(OUT_DIR + "/" + file)
	print("wash_demo: wrote %s/%s %s" % [OUT_DIR, file, img.get_size()])
