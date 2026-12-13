class_name HintService
extends Node
## Picks which puzzle to hint at and where the player should head next.

@export var graph: WorldGraph
@export var nav: ZoomNavigator
@export var puzzles: Array[PuzzleDef] = []


## Puzzles that can be worked on now, in list order.
func active() -> Array[PuzzleDef]:
	var out: Array[PuzzleDef] = []
	for p: PuzzleDef in puzzles:
		if p.is_active():
			out.append(p)
	return out


## The puzzle to hint at: one in the current frame, else the first non-optional, else the first.
func current() -> PuzzleDef:
	var list := active()
	if list.is_empty():
		return null
	var here := nav.current_id()
	for p: PuzzleDef in list:
		if p.frame == here:
			return p
	for p: PuzzleDef in list:
		if not p.optional:
			return p
	return list[0]


func step_toward(p: PuzzleDef) -> StringName:
	return HintRoute.first_step(graph, nav.current_id(), p.frame, nav.outer_id())
