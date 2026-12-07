class_name SteamPlatform
extends RefCounted

## Steam backend. Every call goes through the engine singleton held in
## `_api`, so this script compiles even when the GodotSteam addon is absent.

# Split so the source never contains the literal class-name-plus-dot sequence.
const NOT_STEAM_MESSAGE: String = "Please launch the game through Steam" + ".\n请通过 Steam 启动游戏。"

var _api: Object = null


## Returns true when this backend is active (or the process is quitting).
## Returns false when the caller should fall back to NullPlatform.
func initialize(host: Node) -> bool:
	_api = Engine.get_singleton("Steam")
	if _api == null:
		push_warning("SteamPlatform: singleton not found")
		return false
	var app_id: int = int(ProjectSettings.get_setting("application/steam/app_id", 480))
	if bool(_api.call("restartAppIfNecessary", app_id)):
		host.get_tree().quit()
		return true
	var result: Dictionary = _api.call("steamInitEx") as Dictionary
	if int(result.get("status", 1)) != 0:
		_api = null
		if OS.is_debug_build():
			push_warning("SteamPlatform: init failed (%s), using NullPlatform" % str(result))
		else:
			OS.alert(NOT_STEAM_MESSAGE)
			host.get_tree().quit(1)
		return false
	return true


func unlock_achievement(id: StringName) -> void:
	if _api == null:
		return
	_api.call("setAchievement", String(id))
	_api.call("storeStats")


func run_callbacks() -> void:
	if _api != null:
		_api.call("run_callbacks")
