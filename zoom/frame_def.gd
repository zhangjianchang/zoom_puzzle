class_name FrameDef
extends Resource
## A frame (scene unit). Empty `outer` means this frame is a root and cannot zoom out.

@export var id: StringName
@export var scene: PackedScene
@export var outer: StringName
@export var portals: Array[PortalDef] = []
@export var name_key: String = ""
