class_name PuzzleDef
extends Resource
## One puzzle the hint system knows about. Hint progress lives in a `hint.<id>.level` flag,
## never in a `.solved` flag.

const MAX_LEVEL := 3

@export var id: StringName
@export var frame: StringName
@export var solved_flag: StringName
@export var requires: Array[StringName] = []
@export var optional: bool = false
@export var where_key: String = ""
@export var hint_keys: PackedStringArray = PackedStringArray()


## True when every prerequisite is set and the puzzle itself is not solved yet.
func is_active() -> bool:
	return GameState.has_all(requires) and not GameState.get_flag(solved_flag)


func level_flag() -> StringName:
	return StringName("hint.%s.level" % id)


## How many hint levels are revealed, clamped to 0..3.
func revealed() -> int:
	var v: Variant = GameState.get_flag(level_flag())
	if typeof(v) != TYPE_INT:
		return 0
	return clampi(v as int, 0, MAX_LEVEL)


## Reveals one more level (at most 3) and returns the new count.
func reveal_next() -> int:
	var n := mini(revealed() + 1, MAX_LEVEL)
	GameState.set_flag(level_flag(), n)
	return n
