extends SceneTree

var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error("CHARACTER UNLOCK TEST: " + message)


func _run() -> void:
	var data := root.get_node("GameData")
	_check(data.is_character_unlocked("char01"), "char01 should remain available by default")
	_check(not data.is_character_unlocked("char02"), "char02 should start locked")
	_check(data.get_character_unlock_cost("char02") == 200, "char02 should cost 200 diamonds")
	_check(data.get_character_unlock_cost("char01") == 0, "char01 should not have a purchase price")
	_check(not data.get_character_profile("char02").is_empty(), "locked char02 should still have a selectable profile")
	_check(not data.activate_character_profile("char02"), "locked char02 must not be activated")

	data.player_gems = 199
	var blocked: String = data.buy_character("char02")
	_check(not blocked.is_empty(), "purchase with 199 diamonds should fail")
	_check(data.player_gems == 199, "failed purchase must not spend diamonds")
	_check(not data.is_character_unlocked("char02"), "failed purchase must not unlock char02")

	data.player_gems = 200
	_check(data.buy_character("char02").is_empty(), "purchase with 200 diamonds should succeed")
	_check(data.player_gems == 0, "successful purchase should spend exactly 200 diamonds")
	_check(data.is_character_unlocked("char02"), "successful purchase should unlock char02")
	_check(data.activate_character_profile("char02"), "purchased char02 should be activatable")

	_check(data.save_to_disk(), "purchased unlock should save")
	_check(data.load_from_disk(), "purchased unlock save should reload")
	_check(data.is_character_unlocked("char02"), "reloaded save should keep char02 unlocked")
	_check(data.player_gems == 0, "reloaded save should keep the spent diamond balance")
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(data.SAVE_FILE_PATH))
	_check(saved is Dictionary and saved.get("character_unlocks", {}) is Dictionary, "save should include character_unlocks")
	if saved is Dictionary and saved.get("character_unlocks", {}) is Dictionary:
		var unlocks: Dictionary = saved.get("character_unlocks", {})
		_check(bool(unlocks.get("char02", false)), "saved character_unlocks should contain char02")

	_check(data.reset_save(), "reset should save")
	_check(not data.is_character_unlocked("char02"), "reset should lock char02 again")
	_check(not data.get_character_profile("char02").is_empty(), "reset should recreate the char02 profile")

	var char02_profile: Dictionary = data.get_character_profile("char02")
	var state_value: Variant = char02_profile.get("state", {})
	var state: Dictionary = state_value if state_value is Dictionary else {}
	var state_characters_value: Variant = state.get("characters", {})
	var state_characters: Dictionary = state_characters_value if state_characters_value is Dictionary else {}
	var char02_state_value: Variant = state_characters.get("char02", {})
	if char02_state_value is Dictionary:
		char02_state_value["unlocked"] = true
		state_characters["char02"] = char02_state_value
		state["characters"] = state_characters
		char02_profile["state"] = state
		_check(data.save_to_disk(), "legacy fixture should save")
		var legacy: Variant = JSON.parse_string(FileAccess.get_file_as_string(data.SAVE_FILE_PATH))
		if legacy is Dictionary:
			legacy.erase("character_unlocks")
			var legacy_file := FileAccess.open(data.SAVE_FILE_PATH, FileAccess.WRITE)
			_check(legacy_file != null, "could not write the legacy migration fixture")
			if legacy_file != null:
				legacy_file.store_string(JSON.stringify(legacy))
				legacy_file.close()
			_check(data.load_from_disk(), "legacy save without character_unlocks should load")
			_check(data.is_character_unlocked("char02"), "legacy save using char02 should keep access")
			_check(data.save_to_disk(), "migrated legacy save should persist")
	else:
		_check(false, "char02 profile state is missing")

	if failures.is_empty():
		print("CHARACTER_UNLOCK_TEST_OK")
		quit(0)
	else:
		print("CHARACTER_UNLOCK_TEST_FAILED: ", failures)
		quit(1)
