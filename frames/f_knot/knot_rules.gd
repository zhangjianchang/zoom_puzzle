class_name KnotRules
extends RefCounted
## Pure rules of the knot lock: the water-level stone is a run of the log's
## growth rings; the marked year, counted inward from the bark, is the dial answer.

## Ring index k of the stone's leftmost (earliest) mark.
const STONE_FIRST := 13
const STONE_LENGTH := 9
## Which mark on the stone (0 = leftmost) carries the saw sign.
const MARKED := 2
const DIAL_STEPS := 16


static func stone_marks() -> PackedInt32Array:
	return BenchRules.RING_WIDTHS.slice(STONE_FIRST, STONE_FIRST + STONE_LENGTH)


## The ring touching the bark (k = ring_count() - 1) is year 1.
static func ring_from_bark(k: int) -> int:
	return BenchRules.ring_count() - k


static func answer() -> int:
	return ring_from_bark(STONE_FIRST + MARKED)


## Start k of every run of the ring widths equal to seq element by element.
static func runs_matching(seq: PackedInt32Array) -> PackedInt32Array:
	var hits := PackedInt32Array()
	for start: int in range(0, BenchRules.ring_count() - seq.size() + 1):
		var ok := true
		for i: int in seq.size():
			if BenchRules.RING_WIDTHS[start + i] != seq[i]:
				ok = false
				break
		if ok:
			hits.append(start)
	return hits
