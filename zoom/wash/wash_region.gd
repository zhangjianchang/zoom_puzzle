class_name WashRegion
extends Resource

## One watercolour region: mask value `index * 32`, revealed when `flag` is set.

@export_range(1, 7) var index: int = 1
@export var flag: StringName
## Where the wash starts spreading from, in frame logical coordinates.
@export var origin: Vector2 = Vector2.ZERO
