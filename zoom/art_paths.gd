class_name ArtPaths
extends RefCounted
## Conventions for painted frame art: 2x delivery of the 1920x1200 logical canvas, file
## naming, and the shared limits ArtCheck enforces.

const SCALE := 2
const SIZE := Vector2i(3840, 2400)
const MAX_BYTES := 12 * 1024 * 1024
## Safe vertical band on the 2x image (logical y 60-1140); the window crops the rest.
const SAFE_Y := Vector2i(120, 2280)
const CLUE_RED := Color("#c8452f")


static func back_path(frame_id: StringName) -> String:
	return "res://frames/%s/art/%s_back.png" % [frame_id, frame_id]


static func front_path(frame_id: StringName) -> String:
	return "res://frames/%s/art/%s_front.png" % [frame_id, frame_id]


static func cover_path(frame_id: StringName, portal_id: StringName) -> String:
	return "res://frames/%s/art/%s_cover_%s.png" % [frame_id, frame_id, portal_id]


static func back_wash_path(frame_id: StringName) -> String:
	return "res://frames/%s/art/%s_back_wash.png" % [frame_id, frame_id]


static func front_wash_path(frame_id: StringName) -> String:
	return "res://frames/%s/art/%s_front_wash.png" % [frame_id, frame_id]


static func wash_mask_path(frame_id: StringName) -> String:
	return "res://frames/%s/art/%s_wash_mask.png" % [frame_id, frame_id]
