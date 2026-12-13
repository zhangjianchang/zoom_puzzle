extends GutTest

var _graph: WorldGraph


func before_each() -> void:
	GameState.reset()
	_graph = load("res://data/world_graph.tres") as WorldGraph


func _step(from: StringName, to: StringName, from_outer: StringName) -> StringName:
	return HintRoute.first_step(_graph, from, to, from_outer)


func test_climbs_in_to_sluice() -> void:
	assert_eq(_step(&"f_a", &"f_sluice", &""), &"a_to_b")
	assert_eq(_step(&"f_town", &"f_sluice", &"f_a"), &"town_to_mill")
	assert_eq(_step(&"f_mill", &"f_sluice", &"f_town"), &"mill_to_sluice")


func test_out_and_same_frame() -> void:
	assert_eq(_step(&"f_sluice", &"f_mill", &"f_mill"), HintRoute.OUT)
	assert_eq(_step(&"f_mill", &"f_mill", &"f_town"), &"")


func test_hidden_portal_is_not_used() -> void:
	assert_eq(_step(&"f_mill", &"f_gears", &"f_town"), &"")
	GameState.set_flag(GameFlags.SAWMILL_VIEW_SOLVED)
	assert_eq(_step(&"f_mill", &"f_gears", &"f_town"), &"mill_to_gears")


func test_out_edge_follows_the_real_stack() -> void:
	GameState.set_flag(GameFlags.SAWMILL_GEARS_SOLVED)
	GameState.set_flag(GameFlags.SAWMILL_BENCH_SOLVED)
	GameState.set_flag(GameFlags.SAWMILL_VIEW_SOLVED)
	assert_eq(_step(&"f_mill", &"f_knot", &"f_logend"), HintRoute.OUT)
	assert_eq(_step(&"f_mill", &"f_knot", &"f_town"), &"mill_to_bench")


func test_closed_loop_portal_beats_zooming_all_the_way_out() -> void:
	GameState.set_flag(GameFlags.SAWMILL_BENCH_SOLVED)
	assert_eq(_step(&"f_logend", &"f_sluice", &"f_bench"), &"logend_to_mill")
