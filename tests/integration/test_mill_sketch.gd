extends GutTest
## The mill exterior's sketch toggles: F5 swaps the view symbol for the belt variant on every scenery
## layer, F6 lets the dry channel hint at the missing reflection, F7 spreads the layers' offset
## factors wider. None of them touches a puzzle flag.

const FRAME := "res://frames/f_mill/frame.tscn"
const MAIN := "res://main.tscn"
const LAYERS: Array[NodePath] = [
	^"Art/ViewFar", ^"Art/ViewMid", ^"Art/ViewNear", ^"Art/Reflection/ReflectFar", ^"Art/Reflection/ReflectMid",
]
## The boat's snap points: x = 300 + 20 * slot (frames/f_mill/frame.tscn).
const SLOT_X0 := 300.0
const SLOT_STEP := 20.0
## Stone slots that balance the lever; a preset sluice solve without them makes SluiceLever warn.
const SLUICE_STONES: Dictionary[StringName, int] = {
	&"sawmill.sluice.stone1": 3, &"sawmill.sluice.stone2": 0, &"sawmill.sluice.stone3": 1,
}
## GUT's own output panel, on a CanvasLayer over the screen: hidden while this file runs, out of the
## way of pushed keys.
const RUNNER_GUI := ^"GutRunner/GutLayer/GutScene"
const SKETCH_KEYS: Array[StringName] = [GameFlags.SKETCH_BELT, GameFlags.SKETCH_DRY_HINT, GameFlags.SKETCH_WIDE]

var _frame: Node2D
var _runner_gui: CanvasItem = null
var _runner_gui_visible := false


func before_all() -> void:
	_runner_gui = get_tree().root.get_node_or_null(RUNNER_GUI) as CanvasItem
	if _runner_gui != null:
		_runner_gui_visible = _runner_gui.visible
		_runner_gui.visible = false


func after_all() -> void:
	if _runner_gui != null:
		_runner_gui.visible = _runner_gui_visible


func before_each() -> void:
	GameState.reset()


func after_each() -> void:
	await wait_process_frames(1)  # let a freed main scene's frames finish queue_free (no orphans)


func _build() -> void:
	_frame = (load(FRAME) as PackedScene).instantiate() as Node2D
	add_child_autofree(_frame)


func _boat() -> Draggable:
	return _frame.get_node(^"Interactables/Boat") as Draggable


func _viewpoint() -> MillViewpoint:
	return _frame.get_node(^"Interactables/Viewpoint") as MillViewpoint


func _dry_hint() -> DryHint:
	return _frame.get_node(^"Art/DryHint") as DryHint


func _layers() -> Array[ViewSymbolPart]:
	var out: Array[ViewSymbolPart] = []
	for path: NodePath in LAYERS:
		out.append(_frame.get_node(path) as ViewSymbolPart)
	return out


func _solve_sluice() -> void:
	for key: StringName in SLUICE_STONES:
		GameState.set_flag(key, SLUICE_STONES[key])
	GameState.set_flag(GameFlags.SAWMILL_SLUICE_SOLVED, true)


## Boat at the aligned slot, water in and the view solved, before the frame is built.
func _preset_solved() -> void:
	GameState.set_flag(&"sawmill.view.boat", MillViewpoint.ALIGNED_INDEX)
	_solve_sluice()
	GameState.set_flag(GameFlags.SAWMILL_VIEW_SOLVED, true)


func _flip(key: StringName) -> void:
	GameState.set_flag(key, not bool(GameState.get_flag(key)))


func _drag_boat_to(x: float) -> void:
	var boat := _boat()
	assert_true(boat.begin_drag(boat.position))
	boat.drag_to(Vector2(x, boat.position.y))
	boat.end_drag()


## Every layer sits at layer_offset(boat x, its factor) for `factors`.
func _assert_offsets(factors: PackedFloat32Array, what: String) -> void:
	var layers := _layers()
	assert_eq(factors.size(), layers.size(), what)
	for i: int in layers.size():
		var want := MillViewpoint.layer_offset(_boat().position.x, factors[i])
		assert_almost_eq(layers[i].position.x, want, 0.001, "%s: %s" % [what, LAYERS[i]])


func _push_function_key(keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = keycode
		ev.pressed = pressed
		get_viewport().push_input(ev, true)


func test_belt_toggle_redraws_every_layer() -> void:
	_preset_solved()
	_build()
	await wait_process_frames(1)
	var layers := _layers()
	for layer: ViewSymbolPart in layers:
		assert_false(layer.is_belt())
		watch_signals(layer)
	GameState.set_flag(GameFlags.SKETCH_BELT, true)
	for layer: ViewSymbolPart in layers:
		assert_true(layer.is_belt(), str(layer.get_path()))
	await wait_process_frames(1)
	for layer: ViewSymbolPart in layers:
		assert_signal_emitted(layer, "draw", "%s redrew" % layer.get_path())
		assert_true(layer.highlight, "%s stays lit" % layer.get_path())
	assert_true((_frame.get_node(^"Art/ViewMid") as ViewSymbolPart).highlight)
	assert_true(GameState.get_flag(GameFlags.SAWMILL_VIEW_SOLVED))
	# The belt variant's near layer carries no symbol: what lights up is the far and mid layers and
	# their reflections.
	assert_eq(ViewSymbol.strokes(ViewSymbolPart.Part.NEAR, true).size(), 0)
	for layer: ViewSymbolPart in layers:
		if layer.part != ViewSymbolPart.Part.NEAR:
			assert_gt(ViewSymbol.strokes(layer.part, true).size(), 1, "%s has strokes to light" % layer.get_path())


func test_toggle_does_not_touch_solved_flags() -> void:
	_preset_solved()
	_build()
	await wait_process_frames(1)
	watch_signals(GameState)
	for key: StringName in SKETCH_KEYS:
		_flip(key)
		_flip(key)
	await wait_process_frames(2)
	assert_eq(get_signal_emit_count(GameState, "flag_changed"), 2 * SKETCH_KEYS.size())
	var bad := PackedStringArray()
	for i: int in get_signal_emit_count(GameState, "flag_changed"):
		var key: StringName = get_signal_parameters(GameState, "flag_changed", i)[0]
		if key not in SKETCH_KEYS:
			bad.append(key)
	assert_eq(bad, PackedStringArray(), "only the debug.sketch.* keys change")
	assert_true(GameState.get_flag(GameFlags.SAWMILL_VIEW_SOLVED))
	assert_true(_boat().locked)


func test_dry_hint_needs_all_three() -> void:
	GameState.set_flag(GameFlags.SKETCH_DRY_HINT, true)
	GameState.set_flag(&"sawmill.view.boat", MillViewpoint.ALIGNED_INDEX)
	_build()
	var hint := _dry_hint()
	assert_true(hint.is_showing(), "toggle on, no water, boat aligned")
	_boat().snap_to(10)
	assert_false(hint.is_showing(), "boat off the aligned point")
	_boat().snap_to(MillViewpoint.ALIGNED_INDEX)
	assert_true(hint.is_showing())
	GameState.set_flag(GameFlags.SKETCH_DRY_HINT, false)
	assert_false(hint.is_showing(), "toggle off")
	GameState.set_flag(GameFlags.SKETCH_DRY_HINT, true)
	assert_true(hint.is_showing())
	_boat().snap_to(10)
	_solve_sluice()
	_drag_boat_to(MillViewpoint.ALIGNED_X)
	assert_eq(_boat().index(), MillViewpoint.ALIGNED_INDEX)
	assert_false(hint.is_showing(), "water has come")


func test_dry_hint_never_solves() -> void:
	GameState.set_flag(GameFlags.SKETCH_DRY_HINT, true)
	GameState.set_flag(&"sawmill.view.boat", MillViewpoint.ALIGNED_INDEX)
	_build()
	assert_true(_dry_hint().is_showing())
	await wait_process_frames(3)
	assert_false(GameState.get_flag(GameFlags.SAWMILL_VIEW_SOLVED))
	assert_false(_boat().locked)
	for layer: ViewSymbolPart in _layers():
		assert_false(layer.highlight)


func test_dry_hint_draws_the_missing_reflection() -> void:
	# Slot 27 is within the tolerance but off zero: the hint's halves follow their own layers.
	GameState.set_flag(GameFlags.SKETCH_DRY_HINT, true)
	GameState.set_flag(&"sawmill.view.boat", MillViewpoint.ALIGNED_INDEX - 1)
	_build()
	var hint := _dry_hint()
	assert_true(hint.is_showing())
	for wide: bool in [false, true]:
		GameState.set_flag(GameFlags.SKETCH_WIDE, wide)
		for belt: bool in [false, true]:
			GameState.set_flag(GameFlags.SKETCH_BELT, belt)
			# Each half stands where its reflection layer is now (MillViewpoint has shifted them).
			var reflections: Array[Node2D] = [
				_frame.get_node(^"Art/Reflection/ReflectFar") as Node2D, _frame.get_node(^"Art/Reflection/ReflectMid") as Node2D]
			assert_ne(reflections[0].position.x, reflections[1].position.x, "slot 27: far and mid apart")
			var want: Array[PackedVector2Array] = []
			for part: int in [ViewSymbolPart.Part.FAR, ViewSymbolPart.Part.MID]:
				var dx := reflections[part].position.x
				for s: PackedVector2Array in ViewSymbol.strokes(part, belt):
					var shifted := PackedVector2Array()
					for p: Vector2 in ViewSymbol.mirror(s):
						shifted.append(p + Vector2(dx, 0.0))
					want.append(shifted)
			var got := hint.current_strokes()
			var what := "wide=%s belt=%s" % [wide, belt]
			assert_eq(got.size(), 5 if belt else 4, what)
			assert_eq(got.size(), want.size(), what)
			for k: int in mini(got.size(), want.size()):
				assert_eq(got[k].size(), want[k].size(), what)
				for j: int in mini(got[k].size(), want[k].size()):
					assert_almost_eq(got[k][j], want[k][j], Vector2(0.001, 0.001), what)
	_boat().snap_to(10)
	assert_eq(hint.current_strokes().size(), 0, "nothing while hidden")


func test_dry_hint_dashes_lie_on_the_line() -> void:
	var line := ViewSymbol.mirror(ViewSymbol.arc(ViewSymbol.BIG_CENTER, ViewSymbol.BIG_RADIUS, 180.0, 270.0))
	var dashes := DryHint.dashes(line, DryHint.DASH, DryHint.GAP)
	assert_gt(dashes.size(), 3)
	var length := 0.0
	for i: int in line.size() - 1:
		length += line[i].distance_to(line[i + 1])
	var inked := 0.0
	var bad := PackedStringArray()
	for d: PackedVector2Array in dashes:
		var dash_len := 0.0
		for i: int in d.size() - 1:
			dash_len += d[i].distance_to(d[i + 1])
		inked += dash_len
		if dash_len > DryHint.DASH + 0.01:
			bad.append("dash %.2f long" % dash_len)
		for p: Vector2 in d:
			if absf(p.distance_to(ViewSymbol.BIG_CENTER) - ViewSymbol.BIG_RADIUS) > 0.5:
				bad.append("%s off the arc" % p)
	assert_eq(bad, PackedStringArray())
	var period := DryHint.DASH + DryHint.GAP
	assert_almost_eq(inked / length, DryHint.DASH / period, 0.1, "inked share")


func test_dry_hint_redraws_only_on_change() -> void:
	GameState.set_flag(&"sawmill.view.boat", MillViewpoint.ALIGNED_INDEX)
	_build()
	var hint := _dry_hint()
	await wait_process_frames(2)
	watch_signals(hint)
	await wait_process_frames(3)
	assert_signal_not_emitted(hint, "draw", "nothing changed")
	GameState.set_flag(GameFlags.SKETCH_DRY_HINT, true)
	await wait_process_frames(2)
	assert_signal_emit_count(hint, "draw", 1, "shown")
	GameState.set_flag(GameFlags.SKETCH_BELT, true)
	await wait_process_frames(2)
	assert_signal_emit_count(hint, "draw", 2, "variant swapped")
	_boat().snap_to(10)
	await wait_process_frames(2)
	assert_signal_emit_count(hint, "draw", 3, "hidden")
	GameState.set_flag(GameFlags.SKETCH_WIDE, true)
	await wait_process_frames(2)
	assert_signal_emit_count(hint, "draw", 3, "hidden: the spread does not matter")


func test_wide_toggle_switches_factors() -> void:
	GameState.set_flag(&"sawmill.view.boat", 10)
	_build()
	var vp := _viewpoint()
	assert_eq(vp.factors, PackedFloat32Array([0.04, 0.12, 0.25, 0.04, 0.12]), "default factors unchanged")
	assert_eq(vp.wide_factors, PackedFloat32Array([0.02, 0.20, 0.32, 0.02, 0.20]))
	assert_eq(_boat().position.x, SLOT_X0 + 10.0 * SLOT_STEP)
	assert_eq(vp.active_factors(), vp.factors)
	_assert_offsets(vp.factors, "default at slot 10")
	GameState.set_flag(GameFlags.SKETCH_WIDE, true)
	assert_eq(vp.active_factors(), vp.wide_factors)
	_assert_offsets(vp.wide_factors, "wide at slot 10, at once")
	await wait_process_frames(2)
	_assert_offsets(vp.wide_factors, "wide at slot 10, frames later")
	GameState.set_flag(GameFlags.SKETCH_WIDE, false)
	_assert_offsets(vp.factors, "back to default at slot 10")
	_boat().snap_to(MillViewpoint.ALIGNED_INDEX)
	for wide: bool in [false, true, false]:
		GameState.set_flag(GameFlags.SKETCH_WIDE, wide)
		await wait_process_frames(1)
		for layer: ViewSymbolPart in _layers():
			assert_eq(layer.position.x, 0.0, "slot 28, wide=%s: %s" % [wide, layer.get_path()])


func test_wide_toggle_applies_while_disabled() -> void:
	# A frame that is not the current one has Interactables disabled, so the viewpoint's _process
	# does not run: the toggle itself must move the layers.
	GameState.set_flag(&"sawmill.view.boat", 10)
	_build()
	await wait_process_frames(1)
	(_frame.get_node(^"Interactables") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	await wait_process_frames(1)
	GameState.set_flag(GameFlags.SKETCH_WIDE, true)
	await wait_process_frames(2)
	_assert_offsets(_viewpoint().wide_factors, "wide while disabled")
	GameState.set_flag(GameFlags.SKETCH_WIDE, false)
	await wait_process_frames(2)
	_assert_offsets(_viewpoint().factors, "default while disabled")


func test_wide_toggle_keeps_solved() -> void:
	_preset_solved()
	_build()
	await wait_process_frames(1)
	for wide: bool in [true, false, true]:
		GameState.set_flag(GameFlags.SKETCH_WIDE, wide)
		await wait_process_frames(1)
		assert_true(GameState.get_flag(GameFlags.SAWMILL_VIEW_SOLVED), "wide=%s" % wide)
		assert_true(_boat().locked)
		assert_eq(_boat().index(), MillViewpoint.ALIGNED_INDEX)
		for layer: ViewSymbolPart in _layers():
			assert_true(layer.highlight, "wide=%s: %s lit" % [wide, layer.get_path()])
			assert_eq(layer.position.x, 0.0)


func test_function_keys_toggle_sketch_flags() -> void:
	var main := (load(MAIN) as PackedScene).instantiate()
	add_child_autofree(main)
	await wait_process_frames(2)
	var keycodes: Array[Key] = [KEY_F5, KEY_F6, KEY_F7]
	for i: int in keycodes.size():
		var keycode := keycodes[i]
		var flag := SKETCH_KEYS[i]
		assert_false(GameState.get_flag(flag), "%s starts off" % flag)
		_push_function_key(keycode)
		assert_true(GameState.get_flag(flag), "%s on after one press" % flag)
		_push_function_key(keycode)
		assert_false(GameState.get_flag(flag), "%s off after two presses" % flag)
