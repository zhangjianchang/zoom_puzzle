class_name WorldGraph
extends Resource
## The set of frames and portals, plus structural validation.

@export var start: StringName
@export var frames: Array[FrameDef] = []


func get_frame(id: StringName) -> FrameDef:
	for f: FrameDef in frames:
		if f.id == id:
			return f
	return null


func get_portal(frame_id: StringName, portal_id: StringName) -> PortalDef:
	var f := get_frame(frame_id)
	if f == null:
		return null
	for p: PortalDef in f.portals:
		if p.id == portal_id:
			return p
	return null


## Returns a list of error strings; empty means the graph is valid.
func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if get_frame(start) == null:
		errors.append("start: frame '%s' does not exist" % start)
	for f: FrameDef in frames:
		if f.outer != &"" and get_frame(f.outer) == null:
			errors.append("frame '%s': outer '%s' does not exist" % [f.id, f.outer])
		if f.portals.size() > ZoomConst.MAX_PORTALS:
			errors.append("frame '%s': %d portals exceeds max %d" % [f.id, f.portals.size(), ZoomConst.MAX_PORTALS])
		for p: PortalDef in f.portals:
			errors.append_array(_validate_portal(f, p))
	errors.append_array(_validate_reachability())
	return errors


func _validate_portal(f: FrameDef, p: PortalDef) -> PackedStringArray:
	var errors := PackedStringArray()
	var label := "frame '%s' portal '%s'" % [f.id, p.id]
	if get_frame(p.target) == null:
		errors.append("%s: target '%s' does not exist" % [label, p.target])
	if p.rect.size.x <= 0.0 or p.rect.size.y <= 0.0:
		errors.append("%s: rect %s has non-positive size (aspect/ratio undefined)" % [label, p.rect])
		return errors
	var aspect := p.rect.size.x / p.rect.size.y
	var want := ZoomConst.FRAME_SIZE.x / ZoomConst.FRAME_SIZE.y
	if absf(aspect - want) / want > ZoomConst.ASPECT_TOL:
		errors.append("%s: aspect %.4f differs from frame aspect %.4f" % [label, aspect, want])
	var ratio := ZoomConst.FRAME_SIZE.x / p.rect.size.x
	if ratio > ZoomConst.MAX_RATIO:
		errors.append("%s: ratio %.2f exceeds max %.2f" % [label, ratio, ZoomConst.MAX_RATIO])
	return errors


func _validate_reachability() -> PackedStringArray:
	var errors := PackedStringArray()
	if get_frame(start) == null:
		return errors
	var seen: Dictionary = {start: true}
	var queue: Array[StringName] = [start]
	while not queue.is_empty():
		var f := get_frame(queue.pop_front())
		if f == null:
			continue
		var next: Array[StringName] = [f.outer]
		for p: PortalDef in f.portals:
			next.append(p.target)
		for n: StringName in next:
			if n != &"" and not seen.has(n):
				seen[n] = true
				queue.append(n)
	for f: FrameDef in frames:
		if not seen.has(f.id):
			errors.append("frame '%s': unreachable from start '%s'" % [f.id, start])
	return errors
