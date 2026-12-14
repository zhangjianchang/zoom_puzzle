extends GutTest

const GRAPH_PATH := "res://data/world_graph.tres"
const IDS: Array[StringName] = [&"sluice", &"view", &"gears", &"bench", &"knot"]
## Stone slots that balance the lever; a preset sluice solve without them makes SluiceLever warn.
const SLUICE_STONES: Dictionary[StringName, int] = {
	&"sawmill.sluice.stone1": 3, &"sawmill.sluice.stone2": 0, &"sawmill.sluice.stone3": 1,
}

var _nav: ZoomNavigator
var _svc: HintService
var _puzzles: Array[PuzzleDef] = []


func before_each() -> void:
	GameState.reset()
	_nav = ZoomNavigator.new()
	_nav.graph = load(GRAPH_PATH) as WorldGraph
	add_child_autofree(_nav)
	_puzzles = []
	for id: StringName in IDS:
		_puzzles.append(load("res://data/puzzles/%s.tres" % id) as PuzzleDef)
	_svc = HintService.new()
	_svc.graph = _nav.graph
	_svc.nav = _nav
	_svc.puzzles = _puzzles
	add_child_autofree(_svc)


func after_each() -> void:
	await wait_process_frames(1)


func _walk_to(portals: Array[StringName]) -> void:
	for portal: StringName in portals:
		assert_true(_nav.zoom_in(portal, true))


func test_current_follows_flags() -> void:
	var want: Array[StringName] = [&"sluice", &"view", &"gears", &"bench", &"knot"]
	for i: int in want.size():
		var p := _svc.current()
		assert_not_null(p)
		assert_eq(p.id, want[i])
		GameState.set_flag(p.solved_flag)
	assert_null(_svc.current())
	assert_true(_svc.active().is_empty())


func _make(id: StringName, frame: StringName, optional: bool) -> PuzzleDef:
	var p := PuzzleDef.new()
	p.id = id
	p.frame = frame
	p.solved_flag = StringName("test.%s.solved" % id)
	p.optional = optional
	return p


func test_current_prefers_puzzle_here() -> void:
	var a := _make(&"a", &"f_mill", false)
	var b := _make(&"b", &"f_sluice", true)
	_svc.puzzles = [a, b]
	_nav.start(&"f_a")
	_walk_to([&"a_to_b", &"town_to_mill", &"mill_to_sluice"])
	assert_eq(_svc.current(), b)
	assert_true(_nav.zoom_out(true))
	assert_true(_nav.zoom_out(true))
	assert_eq(_nav.current_id(), &"f_town")
	assert_eq(_svc.current(), a)
	GameState.set_flag(a.solved_flag)
	assert_eq(_svc.current(), b)


func test_step_toward_after_the_small_loop() -> void:
	for key: StringName in SLUICE_STONES:
		GameState.set_flag(key, SLUICE_STONES[key])
	for p: PuzzleDef in _puzzles.slice(0, 4):
		GameState.set_flag(p.solved_flag)
	var knot := _puzzles[4]
	_nav.start(&"f_a")
	_walk_to([&"a_to_b", &"town_to_mill", &"mill_to_bench", &"bench_to_logend", &"logend_to_mill"])
	assert_eq(_nav.current_id(), &"f_mill")
	assert_eq(_nav.outer_id(), &"f_town")
	assert_eq(_svc.step_toward(knot), &"mill_to_bench")
	assert_true(_nav.zoom_out(true))
	assert_eq(_nav.current_id(), &"f_town")
	assert_eq(_svc.step_toward(knot), &"town_to_mill")


func test_step_toward_uses_nav_outer() -> void:
	GameState.set_flag(GameFlags.ENDING_REACHED)
	GameState.set_flag(GameFlags.TOWN_PASTURE_OPEN)  # f_b is reached through the town's pasture door
	var target := _make(&"t", &"f_b", false)
	_svc.puzzles = [target]
	_nav.start(&"f_a")
	_walk_to([&"a_secret"])
	assert_eq(_nav.current_id(), &"f_c")
	assert_eq(_nav.outer_id(), &"f_a")
	assert_eq(_svc.step_toward(target), &"c_to_a")
