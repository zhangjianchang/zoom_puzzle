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
