extends SceneTree
# Usage: godot --headless -s tests/art/probe_pixels.gd -- <png> <x,y> [<x,y> ...]
# Prints one alpha value (0-255) per requested pixel.
func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var img: Image = Image.load_from_file(args[0])
	if img == null:
		push_error("cannot load " + args[0])
		quit(1)
		return
	for i in range(1, args.size()):
		var xy: PackedStringArray = args[i].split(",")
		print("ALPHA ", args[i], " ", int(round(img.get_pixel(int(xy[0]), int(xy[1])).a * 255.0)))
	quit()
