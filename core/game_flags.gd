class_name GameFlags
extends RefCounted
## Well-known game flag keys.

const ENDING_REACHED := &"game.ending.reached"
const SAWMILL_SLUICE_SOLVED := &"sawmill.sluice.solved"
const SAWMILL_VIEW_SOLVED := &"sawmill.view.solved"
const SAWMILL_GEARS_SOLVED := &"sawmill.gears.solved"
const SAWMILL_BENCH_SOLVED := &"sawmill.bench.solved"
## Set with SAWMILL_BENCH_SOLVED: true when the boards went back as the whole log turned 180 degrees.
const SAWMILL_BENCH_FLIPPED := &"sawmill.bench.flipped"
const SAWMILL_KNOT_SOLVED := &"sawmill.knot.solved"
## Sawmill 5a sketch toggles (F5 / F6 / F7 in main.gd), all off by default. On: the view symbol is a
## big and a small wheel with a belt instead of turn arrows.
const SKETCH_BELT := &"debug.sketch.belt"
## On: with no water yet and the boat aligned, the dry channel hints at the missing reflection.
const SKETCH_DRY_HINT := &"debug.sketch.dry_hint"
## On: the view's layers move with MillViewpoint.wide_factors, spread wider apart than the default
## factors; the aligned point and its tolerance stay the same.
const SKETCH_WIDE := &"debug.sketch.wide"
