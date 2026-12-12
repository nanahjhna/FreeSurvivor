extends Node

var failures: Array[String] = []

func _ready() -> void:
	_run.call_deferred()

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error("AUGMENT_CARD_POOL_TEST: " + message)

func _run() -> void:
	GameData.party_slots.assign(["char02"])
	GameData.leader_index = 0
	GameData._set_character_skill_set("char02")
	GameData.skill_loadout = CharacterSkillDatabase.get_starting_loadout("char02")
	GameData.begin_survival_run()
	GameData.player_level = 7
	var pool := SurvivalCardDatabase.get_skill_augment_pool()
	_check(pool.size() == 24, "Q/W/E/R 스킬 전용 24장 풀이 구성되지 않음")
	var branch_count := 0
	var focused_count := 0
	var global_count := 0
	for card in pool:
		if str(card.get("effect_kind", "")) == "branch":
			branch_count += 1
		elif str(card.get("type", "")) == "skill_augment":
			focused_count += 1
		elif str(card.get("id", "")).begins_with("augment_global_"):
			global_count += 1
	_check(branch_count == 12 and focused_count == 12 and global_count == 0, "카드 유형별 12/12/0 구성이 아님")
	var branch_card: Dictionary = pool.filter(func(card: Dictionary) -> bool: return str(card.get("effect_kind", "")) == "branch")[0]
	GameData.apply_upgrade(branch_card)
	var skill_id := str(branch_card.get("skill_id", ""))
	_check(GameData.get_skill_evolution_branch(skill_id) == str(branch_card.get("branch", "")), "스킬 분기 카드가 실제 분기를 적용하지 않음")
	_check(GameData.get_skill_evolution_level(skill_id) == 3, "분기 카드가 완성 단계로 적용되지 않음")
	var manager := preload("res://scenes/skills/skill_manager.gd").new()
	var meta: Dictionary = GameData.skill_meta[skill_id]
	var evolved: Dictionary = manager._apply_skill_evolution(meta, skill_id)
	_check(evolved.has("reina_branch"), "분기 카드가 실제 타격 경로에 연결되지 않음")
	manager.free()
	_check(GameData.get_random_upgrades(3).size() == 3, "카드 선택지 3장이 생성되지 않음")
	GameData.party_slots.assign(["char01"])
	GameData.leader_index = 0
	GameData._set_character_skill_set("char01")
	GameData.skill_loadout = CharacterSkillDatabase.get_starting_loadout("char01")
	GameData.begin_survival_run()
	GameData.player_level = 7
	_check(SurvivalCardDatabase.get_skill_augment_pool().size() == 24, "마리아 Q/W/E/R 카드 풀도 24종이어야 함")
	if failures.is_empty():
		print("AUGMENT_CARD_POOL_TEST_OK")
		get_tree().quit(0)
	else:
		print("AUGMENT_CARD_POOL_TEST_FAILED: ", failures)
		get_tree().quit(1)
