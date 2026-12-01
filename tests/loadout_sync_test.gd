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

	var w_skill := SkillRegistry.get_by_id("Two_Hand_Sword_Combo")
	var f_skill := SkillRegistry.get_by_id("Sword_And_Shield_Casting")
	var char01 := CharacterRegistry.get_by_id("char01")
	_check(w_skill != null and w_skill.animation_key == w_skill.id, "W animation key matches skill id")
	_check(f_skill != null and f_skill.animation_key == f_skill.id, "F animation key matches skill id")
	if char01 != null and w_skill != null and f_skill != null:
		_check(CharacterSkillDatabase.get_source_clip(char01, w_skill.animation_key) == "Sword_Regular_Combo", "W source clip mapping")
		_check(CharacterSkillDatabase.get_source_clip(char01, f_skill.animation_key) == "Sword_And_Shield_Power_Up", "F source clip mapping")
		_check(char01.animation_aliases.get("Sword_And_Shield_Casting", []) == ["Sword_And_Shield_Casting"], "F animation alias matches skill id")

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
		"e": "Sword_Dash_RM",
		"r": "Sword_Attack_Air_Vertical",
		"d": "Sword_And_Shield_Attack",
		"f": "Sword_And_Shield_Casting",
	}
	var expected_second := {
		"q": "Great_Sword_Kick_Attack",
		"w": "Two_Hand_Sword_Combo",
		"e": "Sword_Dash_RM",
		"r": "Sword_Attack_Air_Vertical",
		"d": "",
		"f": "",
	}
	var defaults := CharacterSkillDatabase.get_default_loadout("char01")
	_check(str(defaults.get("e", "")) == "Sword_Dash_RM" and str(defaults.get("r", "")) == "Sword_Attack_Air_Vertical",
		"char01 default E dash / R ultimate")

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

	var result_screen = load("res://scenes/ui/game_over_screen.gd").new()
	var result_captions := {"basic": "기본 공격", "card_effect": "카드 효과", "item": "전투 아이템", "other": "기타"}
	var q_label: String = result_screen._damage_source_label("Great_Sword_Kick_Attack", result_captions)
	var w_label: String = result_screen._damage_source_label("Two_Hand_Sword_Combo", result_captions)
	var basic_label: String = result_screen._damage_source_label("basic", result_captions)
	_check(q_label.begins_with("q  ") and q_label.contains("대검 킥"), "detail battle Q slot prefix: " + q_label)
	_check(w_label.begins_with("w  ") and w_label.contains("양손 검 콤보"), "detail battle W slot prefix: " + w_label)
	_check(basic_label == "기본 공격", "detail battle non-skill caption")
	result_screen.free()

	var preview_script = load("res://scripts/augment_preview.gd")
	var damage_card := SurvivalCardDatabase.get_card("001")
	var preview_text: String = preview_script.describe(damage_card)
	_check(preview_text.split("\n").size() == 4, "start card preview keeps all six slots: " + preview_text)
	_check(preview_text.contains("D ") and preview_text.contains("F "), "start card preview includes D/F")
	_check(int(SurvivalCardDatabase.get_recommendation(SurvivalCardDatabase.get_card("002"), "char01").get("score", 0)) >= 4, "char01 physical card is recommended")

	var panel_scene := load("res://scenes/ui/level_up_panel.tscn") as PackedScene
	_check(panel_scene != null, "level up panel scene loaded")
	if panel_scene != null:
		var panel := panel_scene.instantiate()
		add_child(panel)
		var sample_cards: Array[Dictionary] = [
			SurvivalCardDatabase.get_card("001"),
			SurvivalCardDatabase.get_card("002"),
			SurvivalCardDatabase.get_card("031"),
		]
		panel.current_upgrades = sample_cards
		panel._render_cards()
		await _next_frame()
		var recommendation_badges := 0
		for card_node in panel.cards_container.get_children():
			for label in card_node.find_children("*", "Label", true, false):
				if (label as Label).text == "추천":
					recommendation_badges += 1
		_check(recommendation_badges == 1, "level up panel marks one recommended card")
		panel.queue_free()

	GameData.save_to_disk()
	var saved_first: Dictionary = GameData.get_character_profile(first_id).get("state", {})
	var saved_loadout: Dictionary = saved_first.get("skill_loadout", {})
	_check(str(saved_loadout.get("w", "")) == "Two_Hand_Sword_Combo", "normalized W written to save")
	_check(str(saved_loadout.get("e", "")) == "Sword_Dash_RM" and str(saved_loadout.get("r", "")) == "Sword_Attack_Air_Vertical",
		"E/R swap written to save")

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
		_check(non_active_labels[2].contains("검 대시"), "non-active detail E basic dash")
		_check(non_active_labels[3].contains("대검 도약 참격"), "non-active detail R ultimate")
		_check(non_active_labels[4].contains("비어 있음"), "non-active detail D empty")
		_check(non_active_labels[5].contains("비어 있음"), "non-active detail F empty")

	print("LOADOUT_SYNC_CHECK_OK: ", failures.is_empty(), " ", failures)
	get_tree().quit(0 if failures.is_empty() else 1)
