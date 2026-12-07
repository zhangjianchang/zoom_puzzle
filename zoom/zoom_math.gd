class_name ZoomMath
extends RefCounted
## Camera path and re-root transform math for the zoom prototype. Static only.


## Ratio of the portal rect width to the full frame width.
static func portal_scale(rect: Rect2) -> float:
	var s: float = rect.size.x / ZoomConst.FRAME_SIZE.x
	return s


## Fixed point of the zoom: the screen position that stays put during the zoom.
static func fixed_point(rect: Rect2) -> Vector2:
	var s: float = portal_scale(rect)
	return rect.position / (1.0 - s)


## Camera pose along the path. t=0 shows the whole frame; t=1 fills the screen with rect.
static func camera_at(t: float, rect: Rect2) -> CameraPose:
	var s: float = portal_scale(rect)
	var log_zoom: float = lerpf(0.0, log(1.0 / s), clampf(t, 0.0, 1.0))
	var z: float = exp(log_zoom)
	var c0: Vector2 = ZoomConst.FRAME_SIZE * 0.5
	var p: Vector2 = fixed_point(rect)
	var pose := CameraPose.new()
	pose.zoom = z
	pose.position = p - (p - c0) / z
	return pose


## Transform mapping child-frame coordinates into the parent frame.
static func child_local_transform(rect: Rect2) -> Transform2D:
	var s: float = portal_scale(rect)
	return Transform2D(0.0, Vector2(s, s), 0.0, rect.position)


## Transform mapping parent-frame coordinates into the child frame (re-root).
static func outer_transform_for(rect: Rect2) -> Transform2D:
	return child_local_transform(rect).affine_inverse()
