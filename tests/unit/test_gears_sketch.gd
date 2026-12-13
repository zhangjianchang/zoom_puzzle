extends GutTest
## The gearbox sketch: the saw blade the crank drives (SawBlade) and the open lid carved with the
## mill view's symbol (GearsLid). Both only draw: the gear rules are untouched.

const FRAME := "res://frames/f_gears/frame.tscn"
## The pegboard and the tray of loose gears, as GearsBoard draws them.
const BOARD := Rect2(400, 380, 420, 400)
const TRAY := Rect2(1120, 80, 680, 960)
## The band of the frame the window shows.
const VISIBLE_TOP := 60.0
const VISIBLE_BOTTOM := 1140.0

var _frame: Node2D


func before_each() -> void:
	GameState.reset()


func _build() -> void:
	_frame = (load(FRAME) as PackedScene).instantiate() as Node2D
	add_child_autofree(_frame)


func _train() -> GearTrain:
	return _frame.get_node(^"Interactables/Train") as GearTrain


func _blade() -> SawBlade:
	return _frame.get_node(^"Art/SawBlade") as SawBlade


func _lid() -> GearsLid:
	return _frame.get_node(^"Art/Lid") as GearsLid


func test_blade_offset_range() -> void:
	assert_almost_eq(SawBlade.blade_offset(-PI / 2.0), 0.0, 1e-4, "crank pin at the top: blade at its highest")
	assert_almost_eq(SawBlade.blade_offset(PI / 2.0), 2.0 * GearTrain.CRANK_LEN, 1e-4, "pin at the bottom")
	assert_almost_eq(SawBlade.blade_offset(0.0), GearTrain.CRANK_LEN, 1e-4, "pin level with the axle")


func test_blade_travel_stays_below_the_board() -> void:
	var travel := SawBlade.blade_travel()
	assert_gt(travel.position.y, BOARD.end.y, "the blade's highest top is below the pegboard's lower edge")
	assert_lte(travel.end.y, VISIBLE_BOTTOM, "the blade's lowest end stays on screen")
	assert_false(travel.intersects(TRAY), "the blade never reaches the tray")
	assert_almost_eq(travel.get_center().x, GearRules.SAW_POS.x, 1e-4, "centred under the saw axle")
	assert_almost_eq(travel.position.y, SawBlade.BLADE_TOP, 1e-4)
	assert_almost_eq(travel.size.y, SawBlade.BLADE_SIZE.y + 2.0 * GearTrain.CRANK_LEN, 1e-4, "a blade plus the full stroke")


func test_blade_is_drawn_under_the_gears() -> void:
	_build()
	var blade := _blade()
	assert_not_null(blade)
	var art := _frame.get_node(^"Art")
	var interactables := _frame.get_node(^"Interactables")
	assert_eq(blade.get_parent(), art, "SawBlade is drawn with the art")
	assert_lt(art.get_index(), interactables.get_index(), "Art is drawn before Interactables")
	assert_lte(blade.z_index, _train().z_index, "and not raised above the gears")
	var board := _frame.get_node(^"Art/Board")
	assert_lt(board.get_index(), blade.get_index(), "the rod runs over the pegboard's face")
	assert_false(blade.is_processing_input(), "it takes no clicks")
	assert_false(blade.is_processing_unhandled_input(), "it takes no clicks")


func test_blade_follows_the_saw_gear() -> void:
	GameState.set_flag(GameFlags.SAWMILL_VIEW_SOLVED, true)
	GameState.set_flag(&"sawmill.gears.g16", 5)
	GameState.set_flag(&"sawmill.gears.g12", 9)
	_build()
	await wait_process_frames(3)
	var first := _train().saw_angle()
	await wait_process_frames(5)
	var angle := _train().saw_angle()
	assert_ne(angle, first, "the saw gear turns")
	assert_almost_eq(_blade().blade_top(), SawBlade.BLADE_TOP + SawBlade.blade_offset(angle), 1e-3)


func test_lid_symbol_follows_variant() -> void:
	_build()
	var lid := _lid()
	assert_not_null(lid)
	await wait_process_frames(1)
	watch_signals(lid)
	for belt: bool in [false, true, false]:
		GameState.set_flag(GameFlags.SKETCH_BELT, belt)
		var what := "belt" if belt else "arrows"
		var strokes := lid.symbol_strokes()
		assert_eq(strokes.size(), 10 if belt else 11, what)
		var outside := PackedStringArray()
		for s: PackedVector2Array in strokes:
			for p: Vector2 in s:
				if not lid.rect.has_point(p):
					outside.append(str(p))
		assert_eq(outside, PackedStringArray(), "%s: every point inside the lid" % what)
		# Sort the lid's strokes by the circle their source stroke lies on.
		var source := ViewSymbol.full(belt)
		assert_eq(source.size(), strokes.size(), what)
		var big := Vector2.ZERO  # sum of x, count
		var small := Vector2.ZERO
		for k: int in mini(source.size(), strokes.size()):
			if _on_circle(source[k], ViewSymbol.BIG_CENTER, ViewSymbol.BIG_RADIUS):
				big += _sum_x(strokes[k])
			elif _on_circle(source[k], ViewSymbol.SMALL_CENTER, ViewSymbol.SMALL_RADIUS):
				small += _sum_x(strokes[k])
		assert_gt(big.y, 0.0, "%s: the big circle is there" % what)
		assert_gt(small.y, 0.0, "%s: the small circle is there" % what)
		if big.y > 0.0 and small.y > 0.0:
			assert_lt(big.x / big.y, small.x / small.y, "%s: the big circle on the left" % what)
	await wait_process_frames(1)
	assert_signal_emitted(lid, "draw", "the lid redraws when the variant changes")


func test_lid_inside_free_area() -> void:
	_build()
	var rect := _lid().rect
	assert_gt(rect.get_area(), 0.0)
	assert_false(rect.intersects(BOARD), "clear of the pegboard")
	assert_false(rect.intersects(TRAY), "clear of the tray")
	assert_gte(rect.position.y, VISIBLE_TOP)
	assert_lte(rect.end.y, VISIBLE_BOTTOM)


func _on_circle(s: PackedVector2Array, center: Vector2, radius: float) -> bool:
	for p: Vector2 in s:
		if absf(p.distance_to(center) - radius) > 0.01:
			return false
	return true


## (sum of the points' x, number of points)
func _sum_x(s: PackedVector2Array) -> Vector2:
	var out := Vector2.ZERO
	for p: Vector2 in s:
		out += Vector2(p.x, 1.0)
	return out
