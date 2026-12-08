class_name ScreenGrain
extends CanvasLayer
## Static grain + vignette over the final screen. Lives on the main viewport only,
## so SnapshotCache snapshots never capture it.

@export var enabled: bool = true:
	set(value):
		enabled = value
		visible = value
