extends Node

## Autoloaded as `PlatformService`. Game code unlocks achievements here and
## never touches Steam directly.

var _backend: RefCounted = null
var _steam: SteamPlatform = null


## Pure backend choice: "steam" only when both conditions hold.
static func select_backend(has_steam_feature: bool, steam_class_exists: bool) -> String:
	if has_steam_feature and steam_class_exists:
		return "steam"
	return "null"


func _ready() -> void:
	_backend = NullPlatform.new()
	if select_backend(OS.has_feature("steam"), ClassDB.class_exists("Steam")) == "steam":
		var candidate: SteamPlatform = SteamPlatform.new()
		if candidate.initialize(self):
			_steam = candidate
			_backend = candidate
	set_process(_steam != null)


func _process(_delta: float) -> void:
	if _steam != null:
		_steam.run_callbacks()


func unlock_achievement(id: StringName) -> void:
	_backend.call("unlock_achievement", id)


func is_steam() -> bool:
	return _steam != null


func backend_name() -> String:
	return "steam" if is_steam() else "null"


func get_backend() -> RefCounted:
	return _backend


## Clears recorded unlocks on the Null backend (test isolation).
func reset() -> void:
	if _backend is NullPlatform:
		(_backend as NullPlatform).reset()
