class_name LivePlan
extends RefCounted
## Result of LivePlanner.plan: which portals render live, as snapshots, or hidden.

## Current frame's portal id -> frame id, rendered live.
var live_inner: Dictionary[StringName, StringName] = {}
## Current frame's portals that use a snapshot because of a live-set conflict.
var snapshot_inner: Dictionary[StringName, StringName] = {}
## Current frame's portals that are hidden (show their cover).
var hidden: Array[StringName] = []
## Outer frame's portals (except the one holding current) that use snapshots.
var outer_snapshots: Dictionary[StringName, StringName] = {}
## All frame ids needing a snapshot, deduplicated.
var snapshot_frames: Array[StringName] = []
