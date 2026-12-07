extends GutTest

const STEAM_SCRIPT: String = "res://core/platform/steam_platform.gd"


func before_each() -> void:
	GameState.reset()
	PlatformService.reset()


func test_null_backend_in_editor() -> void:
	assert_eq(PlatformService.backend_name(), "null")
	assert_false(PlatformService.is_steam())


func test_null_records_unlock() -> void:
	PlatformService.unlock_achievement(&"ACH_M0_LOOP")
	var backend: NullPlatform = PlatformService.get_backend() as NullPlatform
	assert_not_null(backend)
	assert_true(backend.unlocked.has(&"ACH_M0_LOOP"))


func test_null_unlock_is_not_duplicated() -> void:
	PlatformService.unlock_achievement(&"ACH_M0_LOOP")
	PlatformService.unlock_achievement(&"ACH_M0_LOOP")
	var backend: NullPlatform = PlatformService.get_backend() as NullPlatform
	assert_eq(backend.unlocked.size(), 1)


func test_steam_script_has_no_direct_class_ref() -> void:
	var text: String = FileAccess.get_file_as_string(STEAM_SCRIPT)
	assert_ne(text, "", "steam_platform.gd should be readable")
	assert_false(text.contains("Steam."), "must reach the API via Engine.get_singleton")


func test_select_backend_both_true_is_steam() -> void:
	assert_eq(PlatformService.select_backend(true, true), "steam")


func test_select_backend_feature_only_is_null() -> void:
	assert_eq(PlatformService.select_backend(true, false), "null")


func test_select_backend_class_only_is_null() -> void:
	assert_eq(PlatformService.select_backend(false, true), "null")


func test_select_backend_neither_is_null() -> void:
	assert_eq(PlatformService.select_backend(false, false), "null")
