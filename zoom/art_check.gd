class_name ArtCheck
extends RefCounted
## Rule checks for replaceable frame art. Every check returns a list of violation
## descriptions; an empty list means the art passes.

const RED_TOLERANCE := 0.16
const RED_DOWNSCALE := 8


## back and front must be ArtPaths.SIZE; front must be fully transparent inside every
## portal rect (scaled by ArtPaths.SCALE).
static func check_layers(back: Image, front: Image, rects: Array[Rect2]) -> PackedStringArray:
	var out := PackedStringArray()
	if back.get_size() != ArtPaths.SIZE:
		out.append("back size %s, expected %s" % [back.get_size(), ArtPaths.SIZE])
	if front.get_size() != ArtPaths.SIZE:
		out.append("front size %s, expected %s" % [front.get_size(), ArtPaths.SIZE])
		return out
	for rect: Rect2 in rects:
		var scaled := Rect2i(Vector2i(rect.position) * ArtPaths.SCALE, Vector2i(rect.size) * ArtPaths.SCALE)
		if not front.get_region(scaled).is_invisible():
			out.append("front has non-transparent pixels inside portal rect %s (x%d: %s)" % [rect, ArtPaths.SCALE, scaled])
	return out


static func check_cover(cover: Image, rect: Rect2) -> PackedStringArray:
	var out := PackedStringArray()
	var expected := Vector2i(rect.size) * ArtPaths.SCALE
	if cover.get_size() != expected:
		out.append("cover size %s, expected %s for rect %s" % [cover.get_size(), expected, rect])
	return out


## Requires mipmaps and a Lossy (1) or Basis Universal (4) compress mode in the .import file.
static func check_import(png_path: String) -> PackedStringArray:
	var out := PackedStringArray()
	var import_path := png_path + ".import"
	var cfg := ConfigFile.new()
	if cfg.load(import_path) != OK:
		out.append("%s: cannot read import file" % import_path)
		return out
	if cfg.get_value("params", "mipmaps/generate", false) != true:
		out.append("%s: params/mipmaps/generate must be true" % import_path)
	var mode: Variant = cfg.get_value("params", "compress/mode", 0)
	if mode != 1 and mode != 4:
		out.append("%s: params/compress/mode is %s, expected 1 (Lossy) or 4 (Basis Universal)" % [import_path, mode])
	return out


static func check_file_size(png_path: String) -> PackedStringArray:
	var out := PackedStringArray()
	var file := FileAccess.open(png_path, FileAccess.READ)
	if file == null:
		out.append("%s: cannot open file" % png_path)
		return out
	var length := file.get_length()
	if length > ArtPaths.MAX_BYTES:
		out.append("%s: %d bytes exceeds limit %d" % [png_path, length, ArtPaths.MAX_BYTES])
	return out


## Bounding box (in original pixels) of opaque pixels close to CLUE_RED. Computed on a 1/8
## nearest-neighbour copy, so accuracy is about RED_DOWNSCALE pixels. Rect2i() if none.
static func red_bbox(img: Image) -> Rect2i:
	var small := img.duplicate() as Image
	small.convert(Image.FORMAT_RGBA8)
	small.resize(maxi(1, small.get_width() / RED_DOWNSCALE), maxi(1, small.get_height() / RED_DOWNSCALE), Image.INTERPOLATE_NEAREST)
	var target := Vector3(ArtPaths.CLUE_RED.r, ArtPaths.CLUE_RED.g, ArtPaths.CLUE_RED.b)
	var min_p := Vector2i(small.get_width(), small.get_height())
	var max_p := Vector2i(-1, -1)
	for y in small.get_height():
		for x in small.get_width():
			var c := small.get_pixel(x, y)
			if c.a > 0.5 and Vector3(c.r, c.g, c.b).distance_to(target) < RED_TOLERANCE:
				min_p = Vector2i(mini(min_p.x, x), mini(min_p.y, y))
				max_p = Vector2i(maxi(max_p.x, x), maxi(max_p.y, y))
	if max_p.x < 0:
		return Rect2i()
	return Rect2i(min_p * RED_DOWNSCALE, (max_p - min_p + Vector2i.ONE) * RED_DOWNSCALE)
