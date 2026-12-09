extends GutTest

const TMP_DIR := "user://art_check_test"


func after_each() -> void:
	var dir := DirAccess.open(TMP_DIR)
	if dir != null:
		for f: String in dir.get_files():
			dir.remove(f)


func _blank(size: Vector2i = ArtPaths.SIZE) -> Image:
	return Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)


func _opaque_back() -> Image:
	var img := _blank()
	img.fill(Color.WHITE)
	return img


func _front_outside_rect() -> Image:
	var img := _blank()
	img.fill_rect(Rect2i(0, 0, 200, 200), Color(1, 0, 0, 1))
	return img


func test_paths() -> void:
	assert_eq(ArtPaths.back_path(&"f_a"), "res://frames/f_a/art/f_a_back.png")
	assert_eq(ArtPaths.front_path(&"f_a"), "res://frames/f_a/art/f_a_front.png")
	assert_eq(ArtPaths.cover_path(&"f_a", &"a_secret"), "res://frames/f_a/art/f_a_cover_a_secret.png")


func test_wash_paths() -> void:
	assert_eq(ArtPaths.back_wash_path(&"v_x"), "res://frames/v_x/art/v_x_back_wash.png")
	assert_eq(ArtPaths.front_wash_path(&"v_x"), "res://frames/v_x/art/v_x_front_wash.png")
	assert_eq(ArtPaths.wash_mask_path(&"v_x"), "res://frames/v_x/art/v_x_wash_mask.png")


func _mask(size: Vector2i = Vector2i(480, 300)) -> Image:
	var img := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	img.fill(Color8(0, 0, 0, 255))
	return img


func test_wash_mask_ok() -> void:
	var img := _mask()
	img.set_pixel(1, 1, Color8(32, 0, 0, 255))
	img.set_pixel(2, 2, Color8(224, 0, 0, 255))
	assert_eq(ArtCheck.check_wash_mask(img).size(), 0)


func test_wash_mask_bad_value() -> void:
	var img := _mask()
	img.set_pixel(5, 5, Color8(40, 0, 0, 255))
	assert_eq(ArtCheck.check_wash_mask(img).size(), 1)


func test_wash_mask_bad_aspect() -> void:
	assert_gt(ArtCheck.check_wash_mask(_mask(Vector2i(480, 480))).size(), 0)


func test_mask_import() -> void:
	assert_eq(ArtCheck.check_mask_import(_write_import("m_ok", false, 0)).size(), 0)
	assert_gt(ArtCheck.check_mask_import(_write_import("m_lossy", false, 4)).size(), 0)
	assert_gt(ArtCheck.check_mask_import(_write_import("m_mip", true, 0)).size(), 0)


func test_layers_ok() -> void:
	var rects: Array[Rect2] = [Rect2(640, 400, 640, 400)]
	assert_eq(ArtCheck.check_layers(_opaque_back(), _front_outside_rect(), rects).size(), 0)


func test_front_pixel_inside_rect_fails() -> void:
	var front := _front_outside_rect()
	front.set_pixel(1300, 820, Color(0, 0, 0, 1.0 / 255.0))
	var rects: Array[Rect2] = [Rect2(640, 400, 640, 400)]
	assert_eq(ArtCheck.check_layers(_opaque_back(), front, rects).size(), 1)


func test_wrong_size_fails() -> void:
	var rects: Array[Rect2] = [Rect2(640, 400, 640, 400)]
	var violations := ArtCheck.check_layers(_opaque_back(), _blank(Vector2i(1920, 1200)), rects)
	assert_gt(violations.size(), 0)


func test_cover_size() -> void:
	var rect := Rect2(120, 120, 480, 300)
	assert_eq(ArtCheck.check_cover(_blank(Vector2i(960, 600)), rect).size(), 0)
	assert_eq(ArtCheck.check_cover(_blank(Vector2i(961, 600)), rect).size(), 1)


func _write_import(name: String, mipmaps: bool, mode: int) -> String:
	DirAccess.make_dir_recursive_absolute(TMP_DIR)
	var png := "%s/%s.png" % [TMP_DIR, name]
	var cfg := ConfigFile.new()
	cfg.set_value("params", "mipmaps/generate", mipmaps)
	cfg.set_value("params", "compress/mode", mode)
	cfg.save(png + ".import")
	return png


func test_check_import() -> void:
	assert_eq(ArtCheck.check_import(_write_import("ok", true, 4)).size(), 0)
	assert_eq(ArtCheck.check_import(_write_import("lossy", true, 1)).size(), 0)
	assert_gt(ArtCheck.check_import(_write_import("lossless", true, 0)).size(), 0)
	assert_gt(ArtCheck.check_import(_write_import("nomip", false, 4)).size(), 0)


func test_check_import_missing_file() -> void:
	assert_eq(ArtCheck.check_import(TMP_DIR + "/does_not_exist.png").size(), 1)


func test_file_size_limit() -> void:
	DirAccess.make_dir_recursive_absolute(TMP_DIR)
	var big := TMP_DIR + "/big.png"
	var f := FileAccess.open(big, FileAccess.WRITE)
	f.seek(ArtPaths.MAX_BYTES)
	f.store_8(1)
	f.close()
	assert_eq(ArtCheck.check_file_size(big).size(), 1)
	var small := TMP_DIR + "/small.png"
	f = FileAccess.open(small, FileAccess.WRITE)
	f.store_8(1)
	f.close()
	assert_eq(ArtCheck.check_file_size(small).size(), 0)


func test_red_bbox() -> void:
	var img := _blank()
	assert_eq(ArtCheck.red_bbox(img), Rect2i())
	img.fill_rect(Rect2i(2000, 1000, 40, 40), ArtPaths.CLUE_RED)
	var box := ArtCheck.red_bbox(img)
	assert_true(box.grow(8).encloses(Rect2i(2000, 1000, 40, 40)), "bbox covers block: %s" % box)
	assert_true(Rect2i(2000, 1000, 40, 40).grow(8).encloses(box), "bbox is tight: %s" % box)


func test_red_bbox_thin_line() -> void:
	var img := _blank()
	var line := Rect2i(1000, 500, 3, 200)
	img.fill_rect(line, ArtPaths.CLUE_RED)
	var box := ArtCheck.red_bbox(img)
	assert_true(box.grow(ArtCheck.RED_STRIDE).encloses(line), "covers line: %s" % box)
	assert_true(line.grow(ArtCheck.RED_STRIDE).encloses(box), "tight: %s" % box)


func test_red_bbox_excludes_near_red_and_transparent() -> void:
	var img := _blank()
	img.fill_rect(Rect2i(100, 100, 40, 40), Color("#c8452f").lerp(Color.WHITE, 0.4))
	img.fill_rect(Rect2i(300, 300, 40, 40), Color(ArtPaths.CLUE_RED, 0.4))
	assert_eq(ArtCheck.red_bbox(img), Rect2i())
