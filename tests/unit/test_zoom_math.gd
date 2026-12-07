extends GutTest


func test_scale() -> void:
	assert_almost_eq(ZoomMath.portal_scale(Rect2(640, 400, 640, 400)), 1.0 / 3.0, 0.01)


func test_fixed_point_centered() -> void:
	assert_almost_eq(ZoomMath.fixed_point(Rect2(640, 400, 640, 400)), Vector2(960, 600), Vector2(0.01, 0.01))


func test_camera_end_centered() -> void:
	var pose: CameraPose = ZoomMath.camera_at(1.0, Rect2(640, 400, 640, 400))
	assert_almost_eq(pose.zoom, 3.0, 0.01)
	assert_almost_eq(pose.position, Vector2(960, 600), Vector2(0.01, 0.01))


func test_camera_end_offset() -> void:
	var pose: CameraPose = ZoomMath.camera_at(1.0, Rect2(1100, 300, 480, 300))
	assert_almost_eq(pose.zoom, 4.0, 0.01)
	assert_almost_eq(pose.position, Vector2(1340, 450), Vector2(0.01, 0.01))


func test_camera_mid() -> void:
	var pose: CameraPose = ZoomMath.camera_at(0.5, Rect2(1100, 300, 480, 300))
	assert_almost_eq(pose.zoom, 2.0, 0.01)
	assert_almost_eq(pose.position, Vector2(1213.33, 500), Vector2(0.01, 0.01))


func test_camera_start() -> void:
	var rects: Array[Rect2] = [
		Rect2(640, 400, 640, 400),
		Rect2(1100, 300, 480, 300),
	]
	for r: Rect2 in rects:
		var pose: CameraPose = ZoomMath.camera_at(0.0, r)
		assert_almost_eq(pose.zoom, 1.0, 0.01)
		assert_almost_eq(pose.position, Vector2(960, 600), Vector2(0.01, 0.01))


func test_clamp() -> void:
	var r := Rect2(1100, 300, 480, 300)
	var over: CameraPose = ZoomMath.camera_at(1.5, r)
	var at_end: CameraPose = ZoomMath.camera_at(1.0, r)
	assert_almost_eq(over.zoom, at_end.zoom, 0.01)
	assert_almost_eq(over.position, at_end.position, Vector2(0.01, 0.01))


func test_outer_transform() -> void:
	var t: Transform2D = ZoomMath.outer_transform_for(Rect2(1100, 300, 480, 300))
	assert_almost_eq(t.get_scale(), Vector2(4, 4), Vector2(0.01, 0.01))
	assert_almost_eq(t.origin, Vector2(-4400, -1200), Vector2(0.01, 0.01))


func test_roundtrip() -> void:
	var r := Rect2(1100, 300, 480, 300)
	var composed: Transform2D = ZoomMath.outer_transform_for(r) * ZoomMath.child_local_transform(r)
	assert_almost_eq(composed.x, Vector2.RIGHT, Vector2(0.01, 0.01))
	assert_almost_eq(composed.y, Vector2.DOWN, Vector2(0.01, 0.01))
	assert_almost_eq(composed.origin, Vector2.ZERO, Vector2(0.01, 0.01))
