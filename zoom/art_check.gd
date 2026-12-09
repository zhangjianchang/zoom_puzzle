class_name ArtCheck
extends RefCounted
## Rule checks for replaceable frame art. Every check returns a list of violation
## descriptions; an empty list means the art passes.

const RED_TOLERANCE := 0.16
const RED_STRIDE := 2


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


## Region mask for the wash shader: 16:10 (within ZoomConst.ASPECT_TOL), and every pixel's R is
## a multiple of WashController.MASK_STEP no larger than (MAX_REGIONS - 1) * MASK_STEP.
## Reports the count and first offender rather than one line per pixel.
static func check_wash_mask(img: Image) -> PackedStringArray:
	var out := PackedStringArray()
	var want := 16.0 / 10.0
	var aspect := float(img.get_width()) / float(img.get_height())
	if absf(aspect - want) / want > ZoomConst.ASPECT_TOL:
		out.append("mask size %s is not 16:10 (tolerance %s)" % [img.get_size(), ZoomConst.ASPECT_TOL])
	var max_r := (WashController.MAX_REGIONS - 1) * WashController.MASK_STEP
	var bad := 0
	var first := Vector2i.ZERO
	var first_r := 0
	for y in img.get_height():
		for x in img.get_width():
			var r := roundi(img.get_pixel(x, y).r * 255.0)
			if r % WashController.MASK_STEP != 0 or r > max_r:
				if bad == 0:
					first = Vector2i(x, y)
					first_r = r
				bad += 1
	if bad > 0:
		out.append("mask has %d pixels whose R is not a multiple of %d up to %d; first at %s has R=%d" % [
				bad, WashController.MASK_STEP, max_r, first, first_r])
	return out


## Lossy compression and mipmaps both blend neighbouring region values, so a mask must be
## imported Lossless (compress/mode 0) with no mipmaps.
static func check_mask_import(png_path: String) -> PackedStringArray:
	var out := PackedStringArray()
	var import_path := png_path + ".import"
	var cfg := ConfigFile.new()
	if cfg.load(import_path) != OK:
		out.append("%s: cannot read import file" % import_path)
		return out
	if cfg.get_value("params", "mipmaps/generate", false) != false:
		out.append("%s: params/mipmaps/generate must be false" % import_path)
	var mode: Variant = cfg.get_value("params", "compress/mode", 0)
	if mode != 0:
		out.append("%s: params/compress/mode is %s, expected 0 (Lossless)" % [import_path, mode])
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


## Bounding box (in original pixels) of opaque pixels close to CLUE_RED. Scans full-resolution
## data every RED_STRIDE pixels in x and y, so any red feature at least RED_STRIDE px wide and
## tall is found; the box is accurate to RED_STRIDE pixels. Rect2i() if none.
static func red_bbox(img: Image) -> Rect2i:
	var src := img
	if img.get_format() != Image.FORMAT_RGBA8:
		src = img.duplicate() as Image
		src.convert(Image.FORMAT_RGBA8)
	var data := src.get_data()
	var w := src.get_width()
	var h := src.get_height()
	var tr := ArtPaths.CLUE_RED.r
	var tg := ArtPaths.CLUE_RED.g
	var tb := ArtPaths.CLUE_RED.b
	var max_d2 := RED_TOLERANCE * RED_TOLERANCE
	var min_x := w
	var min_y := h
	var max_x := -1
	var max_y := -1
	for y in range(0, h, RED_STRIDE):
		var row := y * w * 4
		for x in range(0, w, RED_STRIDE):
			var i := row + x * 4
			if data[i + 3] < 128:
				continue
			var dr := data[i] / 255.0 - tr
			var dg := data[i + 1] / 255.0 - tg
			var db := data[i + 2] / 255.0 - tb
			if dr * dr + dg * dg + db * db < max_d2:
				min_x = mini(min_x, x)
				min_y = mini(min_y, y)
				max_x = maxi(max_x, x)
				max_y = maxi(max_y, y)
	if max_x < 0:
		return Rect2i()
	return Rect2i(min_x, min_y, mini(max_x + RED_STRIDE, w) - min_x, mini(max_y + RED_STRIDE, h) - min_y)
