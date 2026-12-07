class_name ZoomPortal
extends Node2D
## A rect in frame-local coordinates through which another frame is shown.

const PLACEHOLDER_COLOR := Color(0.25, 0.25, 0.3)

@export var portal_id: StringName
@export var rect: Rect2

var _content: Node = null
var _kind: StringName = &"empty"


func contains_point(frame_local: Vector2) -> bool:
	return rect.has_point(frame_local)


func attach_live(frame: Frame) -> void:
	_clear()
	frame.transform = ZoomMath.child_local_transform(rect)
	add_child(frame)
	_content = frame
	_kind = &"live"


func attach_snapshot(tex: Texture2D) -> void:
	_clear()
	_content = _make_fill(tex)
	add_child(_content)
	_kind = &"snapshot"


func show_cover(tex: Texture2D) -> void:
	_clear()
	_content = _make_fill(tex)
	add_child(_content)
	_kind = &"cover"


## Removes the current content from the tree without freeing it.
func detach_content() -> Node:
	var c := _content
	if c != null and c.get_parent() == self:
		remove_child(c)
	_content = null
	_kind = &"empty"
	return c


func content_kind() -> StringName:
	return _kind


func _clear() -> void:
	var c := detach_content()
	if c != null:
		c.queue_free()


func _make_fill(tex: Texture2D) -> Node2D:
	if tex == null:
		var poly := Polygon2D.new()
		poly.color = PLACEHOLDER_COLOR
		poly.polygon = PackedVector2Array([
			rect.position,
			Vector2(rect.end.x, rect.position.y),
			rect.end,
			Vector2(rect.position.x, rect.end.y),
		])
		return poly
	var sprite := Sprite2D.new()
	sprite.texture = tex
	sprite.centered = false
	sprite.position = rect.position
	sprite.scale = rect.size / tex.get_size()
	return sprite
