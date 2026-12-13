extends GutTest

var _hud: PerfHUD


func before_each() -> void:
	GameState.reset()
	_hud = (load("res://debug/perf_hud.tscn") as PackedScene).instantiate() as PerfHUD
	_hud.nav = ZoomNavigator.new()
	_hud.snapshots = SnapshotCache.new()
	add_child_autofree(_hud)
	autofree(_hud.nav)
	autofree(_hud.snapshots)


func after_each() -> void:
	GameState.reset()


func test_all_off_by_default() -> void:
	assert_string_contains(_hud._build_text(), "sketch: belt off · dry_hint off · wide off")


func test_each_flag_shows_its_own_state() -> void:
	GameState.set_flag(GameFlags.SKETCH_BELT, true)
	assert_string_contains(_hud._build_text(), "belt on · dry_hint off · wide off")
	GameState.set_flag(GameFlags.SKETCH_BELT, false)
	GameState.set_flag(GameFlags.SKETCH_DRY_HINT, true)
	assert_string_contains(_hud._build_text(), "belt off · dry_hint on · wide off")
	GameState.set_flag(GameFlags.SKETCH_DRY_HINT, false)
	GameState.set_flag(GameFlags.SKETCH_WIDE, true)
	assert_string_contains(_hud._build_text(), "belt off · dry_hint off · wide on")
