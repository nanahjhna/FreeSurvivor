extends Node

var failures: Array[String] = []

func _ready() -> void:
	call_deferred("_run")

func _next_frame() -> void:
	await get_tree().process_frame

func _check(condition: bool, label: String) -> void:
	print("CHECK ", label, ": ", condition)
	if not condition:
		failures.append(label)

func _check_loadout(actual: Dictionary, expected: Dictionary, label: String) -> void:
	var normalized: Dictionary = {}
	for slot in CharacterSkillDatabase.COMBAT_SLOTS:
		normalized[str(slot)] = str(actual.get(slot, ""))
	_check(normalized == expected, "%s -> %s" % [label, str(normalized)])

func _set_profile_loadout(profile_id: String, loadout: Dictionary) -> void:
	var profile: Dictionary = GameData.get_character_profile(profile_id)
	var state: Dictionary = profile.get("state", {})
	state["skill_loadout"] = loadout.duplicate(true)
	profile["state"] = state
	GameData.character_profiles[profile_id] = profile

func _detail_labels(screen: Node, profile_id: String) -> Array[String]:
	screen.selected_character_id = profile_id
	screen._show_intro()
	await _next_frame()
	await _next_frame()
	var labels: Array[String] = []
	var row: HFlowContainer = screen.detail_skill_row
	if row == null:
		return labels
	for child in row.get_children():
		var button := child as Button
		labels.append(button.text if button != null else "<not button>")
	return labels

func _run() -> void:
	GameData.character_slot_manager.initialize()
	GameData.active_character_id = ""
	GameData.last_selected_character_id = ""

	var first_id := GameData.create_character_profile(0, GameData.FIGHTER_ID, "첫무도가")
	var second_id := GameData.create_character_profile(1, GameData.FIGHTER_ID, "둘째무도가")
	_check(not first_id.is_empty() and not second_id.is_empty(), "profiles created")
	# Prevent the active profile from being committed over the legacy states below.
	GameData.active_character_id = ""

	# Same shape as the real save: W still uses the old Great_Sword_Kick ID.
	_set_profile_loadout(first_id, {
		"q": "Great_Sword_Kick_Attack",
		"w": "Great_Sword_Kick",
		"e": "Sword_Attack_Air_Vertical",
		"r": "Sword_Dash_RM",
		"d": "Sword_And_Shield_Attack",
		"f": "Sword_And_Shield_Casting",
	})
	# Older shape: Q/W/R legacy IDs and no D/F entries.
	_set_profile_loadout(second_id, {
		"q": "One_Hand_Club_Combo",
		"w": "Great_Sword_Kick",
		"e": "Great_Sword_Jump_Attack",
		"r": "Sword_Regular_B_Rec",
	})

	var expected_first := {
		"q": "Great_Sword_Kick_Attack",
		"w": "Two_Hand_Sword_Combo",
		"e": "Sword_Attack_Air_Vertical",
		"r": "Sword_Dash_RM",
		"d": "Sword_And_Shield_Attack",
		"f": "Sword_And_Shield_Casting",
	}
	var expected_second := {
		"q": "Great_Sword_Kick_Attack",
		"w": "Two_Hand_Sword_Combo",
		"e": "Sword_Attack_Air_Vertical",
		"r": "Sword_Dash_RM",
		"d": "",
		"f": "",
	}

	_check(GameData.activate_character_profile(first_id), "activate first")
	_check_loadout(GameData.skill_loadout, expected_first, "runtime first")
	_check(GameData.get_equipped_skill("w") == "Two_Hand_Sword_Combo", "battle W normalized")
	_check_loadout(GameData.get_profile_skill_loadout(first_id), expected_first, "detail first")

	_check(GameData.activate_character_profile(second_id), "activate second")
	_check_loadout(GameData.skill_loadout, expected_second, "runtime second")
	_check(GameData.get_equipped_skill("w") == "Two_Hand_Sword_Combo", "second battle W")
	_check(GameData.get_equipped_skill("d").is_empty(), "second battle D empty")
	_check(GameData.get_equipped_skill("f").is_empty(), "second battle F empty")
	_check_loadout(GameData.get_profile_skill_loadout(second_id), expected_second, "detail second")

	_check(GameData.activate_character_profile(first_id), "reactivate first")
	_check_loadout(GameData.skill_loadout, expected_first, "saved loadout retained")

	GameData.save_to_disk()
	var saved_first: Dictionary = GameData.get_character_profile(first_id).get("state", {})
	var saved_loadout: Dictionary = saved_first.get("skill_loadout", {})
	_check(str(saved_loadout.get("w", "")) == "Two_Hand_Sword_Combo", "normalized W written to save")

	var packed := load("res://scenes/ui/character_select.tscn") as PackedScene
	_check(packed != null, "character_select scene loaded")
	if packed == null:
		print("LOADOUT_SYNC_CHECK_OK: ", failures.is_empty(), " ", failures)
		get_tree().quit(0 if failures.is_empty() else 1)
		return
	var screen := packed.instantiate()
	add_child(screen)
	var non_active_labels := await _detail_labels(screen, second_id)
	print("NON_ACTIVE DETAIL: ", non_active_labels)
	_check(non_active_labels.size() == 6, "non-active detail slot count")
	if non_active_labels.size() == 6:
		_check(non_active_labels[1].contains("양손 검 콤보"), "non-active detail W")
		_check(non_active_labels[3].contains("검 대시"), "non-active detail R")
		_check(non_active_labels[4].contains("비어 있음"), "non-active detail D empty")
		_check(non_active_labels[5].contains("비어 있음"), "non-active detail F empty")

	print("LOADOUT_SYNC_CHECK_OK: ", failures.is_empty(), " ", failures)
	get_tree().quit(0 if failures.is_empty() else 1)
