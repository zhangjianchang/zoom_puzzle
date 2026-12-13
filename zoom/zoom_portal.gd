class_name ZoomPortal
extends Node2D
## A rect in frame-local coordinates through which another frame is shown.

const PLACEHOLDER_COLOR := Color(0.25, 0.25, 0.3)
## The hint glow runs just outside this margin around `rect` (clear of the 40 px window frame).
const HINT_GLOW_GROW := 46.0

@export var portal_id: StringName
@export var rect: Rect2

var _content: Node = null
var _kind: StringName = &"empty"
var _hint_glow := false


func _ready() -> void:
	set_process(_hint_glow)


## Lights or darkens the hint outline (the "go in here" step of HintPanel's guidance). It is
## the NewMark look: a warm stroke whose alpha pulses, so it only processes while lit.
func set_hint_glow(on: bool) -> void:
	_hint_glow = on
	set_process(on)
	queue_redraw()


func has_hint_glow() -> bool:
	return _hint_glow


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if not _hint_glow:
		return
	var w := NewMark.STROKE
	var c := NewMark.pulse_color()
	var i := rect.grow(HINT_GLOW_GROW)
	var o := i.grow(w)
	draw_rect(Rect2(o.position, Vector2(o.size.x, w)), c)
	draw_rect(Rect2(Vector2(o.position.x, i.end.y), Vector2(o.size.x, w)), c)
	draw_rect(Rect2(Vector2(o.position.x, i.position.y), Vector2(w, i.size.y)), c)
	draw_rect(Rect2(Vector2(i.end.x, i.position.y), Vector2(w, i.size.y)), c)


## Shows `frame` live in this portal. Re-attaching the current content only re-applies
## the transform; a frame parented elsewhere (e.g. another portal) is moved here.
func attach_live(frame: Frame) -> void:
	frame.transform = ZoomMath.child_local_transform(rect)
	if _content == frame and frame.get_parent() == self:
		_kind = &"live"
		return
	_clear()
	var parent := frame.get_parent()
	if parent is ZoomPortal:
		(parent as ZoomPortal)._forget(frame)
	if parent != null:
		parent.remove_child(frame)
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


## What a hidden portal `p` shows: its cover, or nothing when it is bare while hidden.
func show_hidden(p: PortalDef) -> void:
	if p.bare_when_hidden:
		clear()
	else:
		show_cover(p.cover)


## Drops the current content (freeing it unless it was moved elsewhere); kind becomes empty.
func clear() -> void:
	_clear()


## Removes the current content from the tree without freeing it.
func detach_content() -> Node:
	var c := _content
	_content = null
	_kind = &"empty"
	if c == null or not is_instance_valid(c):
		return null
	if c.get_parent() == self:
		remove_child(c)
	return c


func content_kind() -> StringName:
	return _kind


func _clear() -> void:
	var c := detach_content()
	# Content that was moved under another parent is no longer ours to free.
	if c != null and c.get_parent() == null:
		c.queue_free()


## Called by another portal taking `node` away from this one.
func _forget(node: Node) -> void:
	if _content == node:
		_content = null
		_kind = &"empty"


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
	# Covers are drawn far below 1:1 while zooming; sample their mipmaps (snapshot
	# textures have none, so they fall back to plain linear).
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.centered = false
	sprite.position = rect.position
	sprite.scale = rect.size / tex.get_size()
	return sprite
