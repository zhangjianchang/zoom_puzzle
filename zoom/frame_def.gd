class_name FrameDef
extends Resource
## A frame (scene unit). Empty `outer` means this frame is a root and cannot zoom out.
## `outer_when` lists flags that must all be set for `outer` to apply; until then the frame
## behaves as a root. Empty means the outer is unconditional.

@export var id: StringName
@export var scene: PackedScene
@export var outer: StringName
@export var outer_when: Array[StringName] = []
@export var portals: Array[PortalDef] = []
@export var name_key: String = ""
