extends GutTest

const IDS: Array[StringName] = [&"sluice", &"view", &"gears", &"bench", &"knot"]
const FRAMES: Array[StringName] = [&"f_sluice", &"f_mill", &"f_gears", &"f_bench", &"f_knot"]
const SOLVED: Array[StringName] = [
	GameFlags.SAWMILL_SLUICE_SOLVED, GameFlags.SAWMILL_VIEW_SOLVED, GameFlags.SAWMILL_GEARS_SOLVED,
	GameFlags.SAWMILL_BENCH_SOLVED, GameFlags.SAWMILL_KNOT_SOLVED,
]


func before_each() -> void:
	GameState.reset()


func _load(id: StringName) -> PuzzleDef:
	return load("res://data/puzzles/%s.tres" % id) as PuzzleDef


func test_five_puzzles_match_table() -> void:
	var graph := load("res://data/world_graph.tres") as WorldGraph
	for i: int in IDS.size():
		var p := _load(IDS[i])
		assert_not_null(p, "puzzle %s loads" % IDS[i])
		if p == null:
			continue
		assert_eq(p.id, IDS[i])
		assert_eq(p.frame, FRAMES[i])
		assert_not_null(graph.get_frame(p.frame), "frame %s in graph" % p.frame)
		assert_eq(p.solved_flag, SOLVED[i])
		var want_requires: Array[StringName] = []
		if i > 0:
			want_requires.append(SOLVED[i - 1])
		assert_eq(p.requires, want_requires, "requires of %s" % IDS[i])
		assert_eq(p.optional, IDS[i] == &"knot")
		assert_eq(p.where_key, "hint.%s.where" % IDS[i])
		assert_eq(p.hint_keys, PackedStringArray(["hint.%s.1" % IDS[i], "hint.%s.2" % IDS[i], "hint.%s.3" % IDS[i]]))


func test_hint_keys_in_text_table() -> void:
	var table := TextTable.read()
	for id: StringName in IDS:
		var p := _load(id)
		var keys: Array[String] = [p.where_key]
		for k: String in p.hint_keys:
			keys.append(k)
		for locale: String in TextTable.LOCALES:
			var texts: Dictionary = table[locale]
			for key: String in keys:
				assert_true(texts.has(key) and not String(texts[key]).is_empty(), "%s has %s" % [locale, key])


func test_reveal_counts_up_to_three() -> void:
	var p := _load(&"sluice")
	assert_eq(p.revealed(), 0)
	var got: Array[int] = []
	for i: int in 5:
		got.append(p.reveal_next())
	assert_eq(got, [1, 2, 3, 3, 3] as Array[int])
	assert_eq(p.revealed(), 3)
	assert_false(String(p.level_flag()).ends_with(".solved"))
	assert_false(GameState.get_flag(p.solved_flag))


func test_revealed_clamps_and_ignores_non_int() -> void:
	var p := _load(&"view")
	GameState.set_flag(p.level_flag(), 9)
	assert_eq(p.revealed(), 3)
	GameState.set_flag(p.level_flag(), -2)
	assert_eq(p.revealed(), 0)
	GameState.set_flag(p.level_flag(), "x")
	assert_eq(p.revealed(), 0)
