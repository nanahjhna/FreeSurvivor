extends Node

var failures: Array[String] = []

func _ready():
	call_deferred("_run")

func _check(condition: bool, message: String):
	if not condition:
		failures.append(message)
		push_error("SMOKE TEST: " + message)

func _run():
	_check(GameData.characters.has(GameData.FIGHTER_ID), "기본 직업 등록 누락")
	_check(GameData.character_profiles.size() == 1 and GameData.get_character_profile(GameData.active_character_id).get("class_id") == GameData.FIGHTER_ID, "새 저장의 첫 캐릭터 누락")
	_check(GameData.get_character_slot_count() == CharacterSlotManager.DEFAULT_SLOTS, "기본 슬롯 수 변경")
	GameData.character_profiles.clear()
	GameData.character_slot_manager.initialize()
	GameData.active_character_id = ""
	GameData.last_selected_character_id = ""

	var first_id := GameData.create_character_profile(0, GameData.FIGHTER_ID, "첫무도가")
	_check(not first_id.is_empty(), "첫 캐릭터 생성 실패")
	var class_id := GameData.FIGHTER_ID
	GameData.player_gold = 10000
	var purchase_count := ceili(float(GameData.get_character_xp_to_next(class_id)) / GameData.get_character_xp_per_purchase())
	for purchase in purchase_count:
		_check(GameData.purchase_character_experience(class_id), "영구 캐릭터 경험치 구매 실패")
	var first_level := GameData.get_character_total_level(class_id)
	_check(first_level > 1, "경험치 구매 후 영구 레벨업 누락")

	var second_id := GameData.create_character_profile(1, GameData.FIGHTER_ID, "둘째무도가")
	_check(not second_id.is_empty(), "두 번째 캐릭터 생성 실패")
	_check(first_id != second_id, "캐릭터 고유 ID 중복")
	_check(GameData.get_character_total_level(class_id) == 1, "새 캐릭터에 다른 캐릭터의 영구 성장 적용")
	_check(GameData.activate_character_profile(first_id), "첫 캐릭터 재활성화 실패")
	_check(GameData.get_character_total_level(class_id) == first_level, "캐릭터별 영구 레벨이 분리되지 않음")
	_check(GameData.player_level == 1 and GameData.player_current_xp == 0, "서바이벌 진행도가 영구 저장에서 복원됨")

	await _check_survival_run(first_id, second_id)

	_check(GameData.delete_character_profile(second_id), "개별 캐릭터 삭제 실패")
	_check(GameData.character_profiles.has(first_id), "다른 캐릭터 삭제 시 첫 캐릭터 데이터 손상")
	_check_legacy_slots()
	_check_six_skill_slots()

	if failures.is_empty():
		print("SMOKE_TEST_OK: profiles, migration, growth, augment picks and survival rewards")
		get_tree().quit(0)
	else:
		print("SMOKE_TEST_FAILED: ", failures)
		get_tree().quit(1)

func _check_legacy_slots():
	var legacy := {
		"schema_version": 2,
		"character_slots": ["warrior", null, "mage"],
		"last_selected_character_id": "mage",
		"character_profiles": {
			"warrior": {"id": "warrior", "class_id": "warrior", "state": {"deck": {"cards": ["strike"]}}},
			"mage": {"id": "mage", "class_id": "mage", "state": {"deck": {"cards": ["burn"]}}}
		}
	}
	var file := FileAccess.open(GameData.SAVE_FILE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(legacy))
	file.close()
	_check(not GameData.load_from_disk(), "이전 슬롯 저장은 새 스키마에서 무시되어야 함")
	_check(GameData.save_to_disk(), "새 스키마 저장 실패")
	_check(GameData.load_from_disk() and GameData.get_character_slot_count() == CharacterSlotManager.DEFAULT_SLOTS, "새 스키마 복원 실패")

func _check_six_skill_slots():
	var slots: Array = CharacterSkillDatabase.COMBAT_SLOTS
	_check(slots == ["q", "w", "e", "r", "d", "f"], "전투 스킬 슬롯 구성이 6개가 아님")
	var defaults: Dictionary = CharacterSkillDatabase.get_default_loadout(GameData.FIGHTER_ID)
	for key in slots:
		_check(defaults.has(str(key)), "기본 장착에 슬롯 누락: %s" % str(key))
	_check(str(defaults.get("q", "x")) == "Great_Sword_Kick_Attack" and str(defaults.get("e", "x")) == "Sword_Dash_RM"
		and str(defaults.get("r", "x")) == "Sword_Attack_Air_Vertical", "char01 기본 Q/E/R 스킬이 아님")
	_check(str(defaults.get("d", "x")) == "Sword_And_Shield_Attack" and str(defaults.get("f", "x")) == "Sword_And_Shield_Casting", "char01 기본 D/F 스킬이 아님")
	var saved := {
		"q": "One_Hand_Club_Combo", "w": "Great_Sword_Kick",
		"e": "Sword_Attack_Air_Vertical", "r": "Sword_Regular_A_Rec",
		"a": "legacy_a_slot", "s": "legacy_s_slot"
	}
	GameData._migrate_skill_loadout(saved)
	_check(GameData.skill_loadout.has("d") and GameData.skill_loadout.has("f"), "이전 저장 마이그레이션에서 5·6번 슬롯 누락")
	_check(str(GameData.skill_loadout.get("d", "x")) == "" and str(GameData.skill_loadout.get("f", "x")) == "", "이전 저장의 5·6번 슬롯이 비어 있지 않음")
	_check(not GameData.skill_loadout.has("a") and not GameData.skill_loadout.has("s"), "예전 A/S 슬롯이 부활함")
	var movable_id := str(GameData.skill_loadout.get("q", ""))
	if not movable_id.is_empty():
		_check(GameData.equip_skill("d", movable_id), "D 슬롯 장착 실패")
		_check(GameData.get_equipped_skill("d") == movable_id and GameData.get_equipped_skill("q") == "", "D 슬롯 장착 시 기존 슬롯 교체 실패")
		_check(GameData.equip_skill("f", movable_id), "F 슬롯 장착 실패")
		_check(GameData.get_equipped_skill("f") == movable_id and GameData.get_equipped_skill("d") == "", "F 슬롯 장착 시 기존 슬롯 교체 실패")
	GameData._migrate_skill_loadout(defaults)
	var profile_id := GameData.active_character_id
	if not GameData.get_character_profile(profile_id).is_empty():
		var profile_loadout := GameData.get_profile_skill_loadout(profile_id)
		_check(profile_loadout.size() == slots.size(), "프로필 장착 조회 슬롯 수가 6개가 아님")
		for key in slots:
			_check(profile_loadout.has(str(key)), "프로필 장착 조회에 슬롯 누락: %s" % str(key))
		_check(not profile_loadout.has("a") and not profile_loadout.has("s"), "프로필 장착 조회에 예전 A/S 슬롯 포함")

func _check_survival_run(first_id: String, second_id: String):
	GameManager._prepare_battle("stage_1")
	GameManager.starting_draft_picks = 0
	var stage = preload("res://scenes/stages/stage_grassland.tscn").instantiate()
	add_child(stage)
	var player = stage.get_node("Player")
	var panel = stage.get_node("LevelUpPanel")
	player.gain_xp(player.xp_to_next_level)
	_check(not panel.visible and player.level == 2, "전투 Lv.2에서 증강 선택이 발생함")
	while player.level < 5:
		player.gain_xp(player.xp_to_next_level)
	_check(panel.visible and panel.current_upgrades.size() == 3, "전투 Lv.5에서 증강 3장 제시 실패")
	var seen := {}
	for choice in panel.current_upgrades:
		_check(not SurvivalCardDatabase.get_card(choice.id).is_empty() and not seen.has(choice.id), "미등록 또는 중복 증강 제시")
		seen[choice.id] = true
	var chosen_id: String = panel.current_upgrades[0].id
	panel._apply_upgrade_at(0)
	_check(not panel.visible, "증강 선택 후 선택 화면이 닫히지 않음")
	_check(GameData.survival_card_counts.get(chosen_id, 0) == 1, "선택한 증강 적용 누락")
	GameManager.add_dungeon_gold(25)
	var gold_before := GameData.player_gold
	GameManager.game_over()
	GameManager.game_over()
	_check(GameData.player_gold == gold_before + 12 and GameData.last_battle_result.gold_earned == 12, "사망 보상 정산 또는 중복 방지 실패")
	stage.queue_free()
	await get_tree().process_frame
	get_tree().paused = false
	GameManager.current_location = GameManager.Location.DEPLOY
	GameData.end_survival_run()
	_check(GameData.activate_character_profile(second_id), "테스트 캐릭터 전환 실패")
	_check(GameData.get_character_profile(second_id).get("best_survival_level", 1) == 1, "다른 캐릭터에게 전투 기록이 전달됨")
	_check(GameData.activate_character_profile(first_id), "보상 캐릭터 복귀 실패")
	_check(GameData.get_character_profile(first_id).get("best_survival_level", 1) > 1, "전투 기록이 복원되지 않음")
	_check(GameData.player_gold == gold_before + 12, "재접속 후 전투 보상 누락")
