extends Node

var failures: Array[String] = []

func _ready() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error("MAIN_SKILL_IDENTITY_TEST: " + message)

func _run() -> void:
	GameData.party_slots = ["char02"]
	GameData.leader_index = 0
	GameData._set_character_skill_set("char02")
	GameData.skill_loadout = CharacterSkillDatabase.get_starting_loadout("char02")
	GameData.begin_survival_run()
	_check(GameData.get_main_skill_id().is_empty(), "새 런의 주력 스킬이 초기화되지 않음")
	_check(GameData.set_main_skill("q"), "Q 슬롯으로 주력 스킬 지정 실패")
	_check(GameData.get_main_skill_id() == "char02_flying_kick", "주력 스킬이 canonical SkillData.id가 아님")
	_check(GameData.is_main_skill("char02_fireball"), "legacy 스킬 ID 호환 판정 실패")
	_check(GameData.is_main_skill("char02_flying_kick"), "canonical 스킬 ID 판정 실패")
	_check(not GameData.is_main_skill("q"), "슬롯명이 주력 스킬 ID로 저장된 것으로 판정됨")
	GameData.begin_survival_run()
	_check(GameData.get_main_skill_id().is_empty(), "새 런 시작 시 이전 주력 스킬이 남음")
	GameManager._prepare_battle("stage_1")
	_check(GameData.get_main_skill_id().is_empty(), "출격에 주력 선택이 필요하면 안 됨")
	var seen_slots := {}
	for draw in 80:
		for card in SurvivalCardDatabase.draw_offers(3, {}):
			if card.get("type") == "skill_branch_evolution":
				seen_slots[card.slot] = true
	_check(seen_slots.size() == 1 and seen_slots.has("q"), "전투 Lv.1에는 Q 트리만 투자 가능해야 함")
	var w := GameData.get_equipped_skill("w")
	var r := GameData.get_equipped_skill("r")
	_check(GameData.is_survival_skill_unlocked(GameData.get_equipped_skill("q")), "Q는 전투 Lv.1에 자동 해금되어야 함")
	_check(not GameData.is_survival_skill_unlocked(w) and not GameData.is_survival_skill_unlocked(r), "상위 스킬은 해금 레벨 전까지 잠겨야 함")
	_check(SurvivalCardDatabase.get_reina_missing_requirements(w).size() == 1, "잠긴 스킬의 해금 레벨을 표시해야 함")
	var panel := preload("res://scenes/ui/skill_tree_panel.gd").new()
	add_child(panel)
	panel.open_level_reward(GameData.grant_run_skill_points(2))
	_check(panel.visible and panel._nodes.size() == 4, "스킬 트리에 기본 노드와 3개 스타일을 표시해야 함")
	panel._select_slot("w")
	_check(panel._confirm.disabled and panel._detail.text.contains("전투 Lv.3"), "잠긴 W 해금 조건 표시 실패")
	panel._select_slot("q")
	_check(GameData.run_skill_points == 2, "선택 단계에서 포인트 차감")
	panel._confirm.pressed.emit()
	_check(GameData.run_skill_points == 1 and not panel.visible and GameData.get_skill_evolution_level(GameData.get_equipped_skill("q")) == 1, "기본 스킬 강화 실패")
	GameData.player_level = 3
	_check(GameData.is_survival_skill_unlocked(w), "W가 전투 Lv.3에 자동 해금되어야 함")
	GameManager.pause_game()
	panel.open()
	panel._select_slot("w")
	_check(not panel._confirm.disabled and GameData.is_survival_skill_unlocked(w), "해금 레벨을 충족한 W는 투자 가능해야 함")
	panel._confirm.pressed.emit()
	_check(GameData.get_skill_evolution_level(w) == 1 and get_tree().paused and not panel.visible, "W 기본 강화 또는 일시정지 복귀 실패")
	GameManager.resume_game()
	GameData.player_level = 7
	_check(GameData.is_survival_skill_unlocked(GameData.get_equipped_skill("e")) and GameData.is_survival_skill_unlocked(r), "E/R 고정 해금 레벨 적용 실패")
	var q_nodes: Dictionary = SurvivalCardDatabase.get_skill_tree_nodes("q", "chase")
	_check(q_nodes.size() == 6 and q_nodes.has("1-1-1") and q_nodes.has("1-1-2"), "선택한 스타일 아래 2개 특화 노드 표시 실패")
	panel.free()
	if failures.is_empty():
		print("MAIN_SKILL_IDENTITY_TEST_OK")
		get_tree().quit(0)
	else:
		print("MAIN_SKILL_IDENTITY_TEST_FAILED: ", failures)
		get_tree().quit(1)
