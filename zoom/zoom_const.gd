class_name ZoomConst
extends RefCounted
## Shared zoom-prototype constants. Constants only.

const FRAME_SIZE := Vector2(1920, 1200)
const MAX_RATIO := 4.0
const MAX_PORTALS := 3
const ASPECT_TOL := 0.01
const NAV_STACK_MAX := 32
const SNAPSHOT_SIZE := Vector2i(480, 300)
## Root-frame zoom-out bounce: a gentle push inward (never outward: nothing exists past the canvas).
const BOUNCE_ZOOM := 1.015
const BOUNCE_SEC := 0.25
