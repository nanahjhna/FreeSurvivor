extends Node

class TestEnemy extends Node3D:
	var max_hp: float = 100.0
	var current_hp: float = 100.0
	var attack_damage: float = 6.0
	var attack_interval: float = 1.0
	var attack_range: float = 1.4
	var move_speed: float = 3.0
	var is_dead: bool = false
	var is_boss: bool = false
	var monster_id: String = "infected"

var failures: Array[String] = []
var player: CharacterBody3D
var manager: Node
var enemies: Array[Node3D] = []


func _ready() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error("AUTO_SKILL_DECISION_TEST: " + message)


func _wait_frames(count: int = 2) -> void:
	for _index in range(count):
		await get_tree().physics_frame


func _spawn_player() -> void:
	var packed := load("res://scenes/player/player.tscn") as PackedScene
	player = packed.instantiate() as CharacterBody3D
	add_child(player)
	await _wait_frames(3)
	manager = Node.new()
	manager.set_script(load("res://scenes/skills/skill_manager.gd"))
	player.add_child(manager)
	await _wait_frames(2)
	GameManager.current_location = GameManager.Location.BATTLE
	GameManager.current_state = GameManager.GameState.PLAYING
	GameData.player_level = 10
	GameData.party_slots = [GameData.FIGHTER_ID]
	GameData.leader_index = 0
	GameData._set_character_skill_set(GameData.FIGHTER_ID)
	GameData.skill_loadout = CharacterSkillDatabase.get_starting_loadout(GameData.FIGHTER_ID)
	var character_state: Dictionary = GameData.characters.get(GameData.FIGHTER_ID, {})
	character_state["skill_slot_unlocks"] = {}
	GameData.characters[GameData.FIGHTER_ID] = character_state
	for key in manager.cooldowns:
		manager.cooldowns[key] = 0.0
	manager.auto_battle_enabled = true
	manager.ultimate_charge = 0.0
	manager._enemy_snapshot.clear()


func _set_situation(count: int, hp_ratio: float, distance: float, boss: bool = false, elite: bool = false) -> void:
	await _clear_enemies()
	for index in range(count):
		var enemy := TestEnemy.new()
		enemy.current_hp = enemy.max_hp * hp_ratio
		enemy.is_boss = boss
		if boss:
			enemy.monster_id = "boss01"
			enemy.add_to_group("boss")
		if elite:
			enemy.set_meta("elite_variant", "berserk")
		add_child(enemy)
		enemy.global_position = Vector3(float(index % 3) * 0.8, 0.0, -distance - float(index / 3) * 0.8)
		enemies.append(enemy)
	manager._enemy_snapshot.clear()
	for enemy in enemies:
		manager._enemy_snapshot.append(enemy)


func _clear_enemies() -> void:
	for enemy in enemies:
		if is_instance_valid(enemy):
			enemy.queue_free()
	enemies.clear()
	manager._enemy_snapshot.clear()
	await _wait_frames(1)


func _set_ready_state(hp_ratio: float, charge: float = 0.0) -> void:
	player.current_hp = player.max_hp * hp_ratio
	manager.ultimate_charge = charge
	for key in manager.cooldowns:
		manager.cooldowns[key] = 0.0


func _candidate_key() -> String:
	var candidate: Dictionary = manager.call("_select_best_auto_candidate")
	return str(candidate.get("key", ""))


func _run() -> void:
	await _spawn_player()

	_set_ready_state(1.0)
	await _set_situation(1, 1.0, 5.0)
	_check(_candidate_key() == "q", "단일 적은 짧은 쿨타임 기본 스킬을 선택해야 함")
	var q_result: int = manager.cast_skill("q", enemies[0], true)
	_check(int(q_result) in [0, 1], "Q 자동 시전이 실제 cast_skill 단계에서 실패함: %s" % q_result)
	GameData.start_augment_run()
	var q_id := GameData.get_equipped_skill("q")
	var q_state: Dictionary = GameData.augment_run.get_state(q_id)
	q_state["tier"] = 1
	q_state["branch"] = "utility"
	q_state["effects"] = {}
	var q_meta: Dictionary = GameData.skill_meta.get(q_id, {})
	var q_situation: Dictionary = manager.call("_build_combat_situation")
	var utility_target: Node3D = manager.call("_pick_augment_target", q_id, q_meta, q_situation) as Node3D
	_check(utility_target != null, "Q 유틸형 증강이 적을 자동 타깃으로 선택하지 못함")
	GameData.reset_augment_run()

	_set_ready_state(1.0)
	await _set_situation(4, 1.0, 2.0)
	_check(_candidate_key() == "w", "4마리 밀집 상황은 광역 스킬을 선택해야 함")

	_set_ready_state(1.0, 100.0)
	await _set_situation(6, 1.0, 2.0)
	_check(_candidate_key() == "r", "6마리 밀집 상황은 R을 선택해야 함")

	_set_ready_state(1.0, 100.0)
	await _set_situation(6, 0.20, 2.0)
	_check(_candidate_key() != "r", "약한 적만 남은 상황은 R을 낭비하지 않아야 함")

	var original_e := str(GameData.skill_loadout.get("e", ""))
	GameData.skill_meta["test_auto_heal"] = {
		"cast_type": "heal", "base_cd": 25.0, "heal_ratio": 0.20,
		"range": 0.0, "unlock_level": 1, "auto_role": "heal"
	}
	GameData._starting_combat_skills["test_auto_heal"] = true
	GameData.skill_loadout["e"] = "test_auto_heal"
	_set_ready_state(0.30)
	await _set_situation(1, 1.0, 5.0)
	_check(_candidate_key() == "e", "HP 30%면 회복 스킬을 최우선 선택해야 함")
	GameData.skill_meta.erase("test_auto_heal")
	GameData._starting_combat_skills.erase("test_auto_heal")
	GameData.skill_loadout["e"] = original_e

	_set_ready_state(0.20)
	await _set_situation(3, 1.0, 2.0)
	var critical_candidate := _candidate_key()
	_check(critical_candidate not in ["q", "w", "r"], "HP 20% 긴급 상태에서 공격 스킬을 자동 시전하면 안 됨")

	_set_ready_state(0.50)
	await _set_situation(3, 1.0, 2.0)
	_check(_candidate_key() in ["q", "w", "e", "r"], "HP 50%·근접 적 3마리에서도 Q/W/E/R만 선택해야 함")

	_set_ready_state(1.0, 100.0)
	await _set_situation(1, 1.0, 4.0, true)
	_check(_candidate_key() == "r", "보스가 범위에 들어오면 R을 사용해야 함")

	if failures.is_empty():
		print("AUTO_SKILL_DECISION_TEST_OK")
		get_tree().quit(0)
	else:
		print("AUTO_SKILL_DECISION_TEST_FAILED: ", failures)
		get_tree().quit(1)
