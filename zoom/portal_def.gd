class_name PortalDef
extends Resource
## A zoom portal: a rect inside a frame that can be zoomed into, leading to `target`.

@export var id: StringName
@export var rect: Rect2
@export var target: StringName
@export var visible_when: Array[StringName] = []
@export var enabled_when: Array[StringName] = []
@export var cover: Texture2D
## While hidden, show nothing at all (no cover, no placeholder): the frame's own art and
## interactables underneath stay visible.
@export var bare_when_hidden: bool = false
