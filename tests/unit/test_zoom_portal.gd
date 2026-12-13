extends GutTest

const RECT := Rect2(640, 400, 640, 400)

var _portal: ZoomPortal


func before_each() -> void:
	_portal = _make_portal(&"p", RECT)


func _make_portal(id: StringName, rect: Rect2) -> ZoomPortal:
	var p := ZoomPortal.new()
	p.portal_id = id
	p.rect = rect
	add_child_autofree(p)
	return p


func _make_frame() -> Frame:
	var f := Frame.new()
	autofree(f)
	return f


func _assert_transform_eq(got: Transform2D, want: Transform2D) -> void:
	assert_almost_eq(got.x, want.x, Vector2(1e-5, 1e-5))
	assert_almost_eq(got.y, want.y, Vector2(1e-5, 1e-5))
	assert_almost_eq(got.origin, want.origin, Vector2(1e-3, 1e-3))


func test_content_kind_values() -> void:
	assert_eq(_portal.content_kind(), &"empty")
	_portal.attach_live(_make_frame())
	assert_eq(_portal.content_kind(), &"live")
	_portal.attach_snapshot(null)
	assert_eq(_portal.content_kind(), &"snapshot")
	_portal.show_cover(null)
	assert_eq(_portal.content_kind(), &"cover")
	await wait_process_frames(1)  # let replaced content's queue_free run (no orphans)


func test_detach_returns_node_unfreed() -> void:
	var f := _make_frame()
	_portal.attach_live(f)
	var got := _portal.detach_content()
	assert_same(got, f)
	assert_null(f.get_parent())
	assert_false(f.is_queued_for_deletion())
	assert_eq(_portal.content_kind(), &"empty")


func test_detach_when_empty_returns_null() -> void:
	assert_null(_portal.detach_content())


func test_replacing_content_frees_old() -> void:
	var f := Frame.new()
	_portal.attach_live(f)
	_portal.attach_snapshot(null)
	assert_true(f.is_queued_for_deletion())
	assert_eq(_portal.get_child_count(), 1)
	await wait_process_frames(1)
	assert_false(is_instance_valid(f))


func test_attach_live_sets_child_local_transform() -> void:
	var f := _make_frame()
	_portal.attach_live(f)
	assert_same(f.get_parent(), _portal)
	_assert_transform_eq(f.transform, ZoomMath.child_local_transform(RECT))


func test_reattach_same_frame_keeps_it() -> void:
	var f := _make_frame()
	_portal.attach_live(f)
	f.transform = Transform2D.IDENTITY
	_portal.attach_live(f)
	assert_false(f.is_queued_for_deletion())
	assert_same(f.get_parent(), _portal)
	assert_eq(_portal.content_kind(), &"live")
	_assert_transform_eq(f.transform, ZoomMath.child_local_transform(RECT))


func test_attach_live_of_frame_parented_elsewhere() -> void:
	var holder := Node2D.new()
	add_child_autofree(holder)
	var f := _make_frame()
	holder.add_child(f)
	_portal.attach_live(f)
	assert_same(f.get_parent(), _portal)
	assert_eq(holder.get_child_count(), 0)
	assert_eq(_portal.content_kind(), &"live")


func test_attach_live_moves_frame_between_portals() -> void:
	var other := _make_portal(&"q", Rect2(0, 0, 480, 300))
	var f := _make_frame()
	other.attach_live(f)
	_portal.attach_live(f)
	assert_same(f.get_parent(), _portal)
	assert_eq(other.content_kind(), &"empty")
	# The previous portal no longer owns the frame, so replacing its content must not free it.
	other.attach_snapshot(null)
	assert_false(f.is_queued_for_deletion())


func test_cover_and_snapshot_fill_sample_mipmaps() -> void:
	var img := Image.create(64, 40, false, Image.FORMAT_RGB8)
	var tex := ImageTexture.create_from_image(img)
	_portal.show_cover(tex)
	var cover := _portal.get_child(0) as Sprite2D
	assert_not_null(cover, "cover fill is a Sprite2D")
	if cover != null:
		assert_eq(cover.texture_filter, CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)
	_portal.attach_snapshot(tex)
	await wait_process_frames(1)  # let the replaced cover's queue_free run
	var snap := _portal.get_child(0) as Sprite2D
	assert_not_null(snap, "snapshot fill is a Sprite2D")
	if snap != null:
		assert_eq(snap.texture_filter, CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)


func test_hint_glow_toggles() -> void:
	assert_false(_portal.has_hint_glow())
	assert_false(_portal.is_processing(), "a dark portal does not process")
	_portal.set_hint_glow(true)
	assert_true(_portal.has_hint_glow())
	assert_true(_portal.is_processing())
	_portal.set_hint_glow(false)
	assert_false(_portal.has_hint_glow())
	assert_false(_portal.is_processing())
