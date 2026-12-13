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
	var starter_profile := GameData.get_character_profile(GameData.FIGHTER_ID)
	_check(starter_profile.get("class_id") == GameData.FIGHTER_ID and GameData.is_character_unlocked(GameData.FIGHTER_ID), "새 저장의 기본 캐릭터 누락 또는 잠금")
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
	_check_four_skill_slots()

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

func _check_four_skill_slots():
	var slots: Array = CharacterSkillDatabase.COMBAT_SLOTS
	_check(slots == ["q", "w", "e", "r"], "전투 스킬 슬롯 구성이 Q/W/E/R 4개가 아님")
	var defaults: Dictionary = CharacterSkillDatabase.get_default_loadout(GameData.FIGHTER_ID)
	for key in slots:
		_check(defaults.has(str(key)), "기본 장착에 슬롯 누락: %s" % str(key))
	_check(str(defaults.get("q", "x")) == "Great_Sword_Kick_Attack" and str(defaults.get("e", "x")) == "Sword_Dash_RM"
		and str(defaults.get("r", "x")) == "Sword_Attack_Air_Vertical", "char01 기본 Q/E/R 스킬이 아님")
	_check(not defaults.has("d") and not defaults.has("f"), "char01 기본 장착에 D/F가 남아 있음")
	var saved := {
		"q": "One_Hand_Club_Combo", "w": "Great_Sword_Kick",
		"e": "Sword_Attack_Air_Vertical", "r": "Sword_Regular_A_Rec",
		"a": "legacy_a_slot", "s": "legacy_s_slot"
	}
	GameData._migrate_skill_loadout(saved)
	_check(not GameData.skill_loadout.has("d") and not GameData.skill_loadout.has("f"), "이전 저장의 D/F 슬롯이 런타임에 남아 있음")
	_check(not GameData.skill_loadout.has("a") and not GameData.skill_loadout.has("s"), "예전 A/S 슬롯이 부활함")
	var movable_id := str(GameData.skill_loadout.get("q", ""))
	if not movable_id.is_empty():
		_check(not GameData.equip_skill("d", movable_id), "삭제된 D 슬롯에 스킬이 장착됨")
		_check(not GameData.equip_skill("f", movable_id), "삭제된 F 슬롯에 스킬이 장착됨")
	GameData._migrate_skill_loadout(defaults)
	var profile_id := GameData.active_character_id
	if not GameData.get_character_profile(profile_id).is_empty():
		var profile_loadout := GameData.get_profile_skill_loadout(profile_id)
		_check(profile_loadout.size() == slots.size(), "프로필 장착 조회 슬롯 수가 4개가 아님")
		for key in slots:
			_check(profile_loadout.has(str(key)), "프로필 장착 조회에 슬롯 누락: %s" % str(key))
		_check(not profile_loadout.has("a") and not profile_loadout.has("s"), "프로필 장착 조회에 예전 A/S 슬롯 포함")

func _check_survival_run(first_id: String, second_id: String):
	GameManager._prepare_battle("stage_1")
	var stage = preload("res://scenes/stages/stage_grassland.tscn").instantiate()
	add_child(stage)
	var player = stage.get_node("Player")
	var tree_panel := stage.get_node("HUD/BattleSkillTree") as CanvasLayer
	var cards_panel := stage.get_node("HUD/BattleAugmentCards") as CanvasLayer
	var pause_menu := stage.get_node("PauseMenu") as CanvasLayer
	_check(cards_panel.visible and not tree_panel.visible and get_tree().paused, "출격 시 증강 카드만 표시되어야 함")
	GameManager.request_back_navigation()
	_check(cards_panel.visible and player.level == 1, "뒤로가기로 첫 증강 선택이 닫힘")
	await _choose_battle_augment(cards_panel)

	GameManager.pause_game()
	pause_menu.get("skill_tree_button").pressed.emit()
	_check(tree_panel.visible and not cards_panel.visible and not pause_menu.visible, "일시정지에서 스킬 트리만 표시되어야 함")
	GameManager.request_back_navigation()
	_check(not tree_panel.visible and not cards_panel.visible and pause_menu.visible, "뒤로가기 후 일시정지 메뉴로 돌아오지 않음")
	GameManager.resume_game()

	for expected_level in range(2, 6):
		player.gain_xp(player.xp_to_next_level)
		_check(player.level == expected_level, "경험치 획득 후 전투 레벨 불일치")
		if expected_level % 2 == 1:
			_check(cards_panel.visible and not tree_panel.visible and get_tree().paused, "홀수 레벨에서 증강 카드만 표시되어야 함")
			await _choose_battle_augment(cards_panel)
		else:
			_check(not cards_panel.visible and not tree_panel.visible and not get_tree().paused, "짝수 레벨에서 선택 화면이 열림")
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

func _choose_battle_augment(cards_panel: CanvasLayer) -> void:
	var offers := GameData.get_augment_offers()
	_check(not offers.is_empty(), "현재 전투 레벨에 유효한 증강 카드가 없음")
	if offers.is_empty():
		GameManager.exit_level_up()
		return
	var selected_count: int = GameData.augment_run.history.size()
	cards_panel.call("_choose_pack_card", offers[0])
	await get_tree().process_frame
	_check(GameData.augment_run.history.size() == selected_count + 1, "카드 선택이 한 번 적용되지 않음")
	_check(not cards_panel.visible and not get_tree().paused, "증강 선택 후 전투 복귀 실패")
