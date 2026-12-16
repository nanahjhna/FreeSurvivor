extends Node

var failures: Array[String] = []

func _ready() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error("DIFFICULTY TEST: " + message)

func _run() -> void:
	var stage_1: Dictionary = GameData.ensure_endless_stage(1)
	_check(float(stage_1.get("first_boss_time", 0.0)) == 180.0, "무한 1라운드 보스 시간이 180초가 아님")
	_check(float(stage_1.get("enemy_hp_multiplier", 0.0)) > 1.0, "무한 1라운드 적 HP 상향이 적용되지 않음")
	_check(not not (stage_1.get("director", {}).get("acts", [])[0].get("spawn_enabled", false)), "무한 1라운드 즉시 스폰 비트가 없음")
	_check(int(stage_1.get("director", {}).get("acts", [])[4].get("max_active", 0)) == 34, "무한 1라운드 후반 동시 적 상한 불일치")
	_check(GameData.normalize_stage_id("stage_3") == "stage_3", "stage_3 선택값이 stage_1로 정규화됨")
	_check(int(GameData.CHAR01_WARRIOR_BASE.get("STR", 0)) == 9, "char01 STR 상향값이 적용되지 않음")
	_check(int(GameData.CHAR01_WARRIOR_BASE.get("AGI", 0)) == 6, "char01 AGI 상향값이 적용되지 않음")
	_check(int(GameData.CHAR01_WARRIOR_BASE.get("VIT", 0)) == 9, "char01 VIT 상향값이 적용되지 않음")
	_check(float(GameData.CHAR01_WARRIOR_COMBAT.get("base_hp", 0.0)) == 210.0, "char01 HP 상향값이 적용되지 않음")
	_check(float(GameData.CHAR01_WARRIOR_COMBAT.get("base_atk", 0.0)) == 37.0, "char01 ATK 상향값이 적용되지 않음")
	_check(float(GameData.CHAR01_WARRIOR_COMBAT.get("base_def", 0.0)) == 20.0, "char01 DEF 상향값이 적용되지 않음")
	var char02 := CharacterRegistry.get_by_id("char02")
	_check(char02 != null, "char02 리소스가 누락됨")
	if char02 != null:
		_check(is_equal_approx(char02.base_hp, 190.0), "char02 HP 상향값이 적용되지 않음")
		_check(is_equal_approx(char02.base_atk, 35.0), "char02 ATK 상향값이 적용되지 않음")
		_check(is_equal_approx(char02.base_def, 17.0), "char02 DEF 상향값이 적용되지 않음")
	var sample_rounds := [1, 2, 5, 10, 20, 50]
	var previous_hp := 0.0
	for round_number in sample_rounds:
		var stage_id := GameData.get_endless_stage_id(round_number)
		var stage: Dictionary = GameData.ensure_endless_stage(round_number)
		_check(float(stage.get("first_boss_time", 0.0)) >= 180.0, "%s 보스 시간이 180초 미만" % stage_id)
		var hp_multiplier := float(stage.get("enemy_hp_multiplier", 0.0))
		_check(hp_multiplier > previous_hp, "%s 적 HP 배율이 이전 라운드보다 낮음" % stage_id)
		previous_hp = hp_multiplier

	var spawner_script = preload("res://scenes/monsters/monster_spawner.gd")
	var spawner = spawner_script.new()
	var early_pool: Array = spawner._pool_for_time(stage_1, 30.0)
	var mid_pool: Array = spawner._pool_for_time(stage_1, 90.0)
	var late_pool: Array = spawner._pool_for_time(stage_1, 180.0)
	_check(early_pool == ["infected"], "초반 몬스터 풀이 감염자 단독이 아님")
	_check(mid_pool == ["infected", "spear_thrower"], "중반 몬스터 풀이 실제 에셋 조합이 아님")
	_check(late_pool == ["infected", "spear_thrower"], "후반 몬스터 풀이 실제 에셋 조합이 아님")
	for round_number in sample_rounds:
		var stage_id := GameData.get_endless_stage_id(round_number)
		var stage: Dictionary = GameData.ensure_endless_stage(round_number)
		var pools: Array = [stage.get("monster_pool", [])]
		for phase in stage.get("monster_pool_phases", []):
			if phase is Dictionary:
				pools.append(phase.get("pool", []))
		for pool in pools:
			for monster_id in pool:
				_check((not not (MonsterManager.get_definition(str(monster_id)).get("asset_backed", false))), "%s에 에셋 없는 몬스터 %s가 포함됨" % [stage_id, monster_id])
		_check((not not (MonsterManager.get_definition(str(stage.get("boss_id", ""))).get("asset_backed", false))), "%s 보스가 에셋 기반이 아님" % stage_id)
	spawner.free()

	if failures.is_empty():
		print("DIFFICULTY_CURVE_TEST_OK")
		get_tree().quit(0)
	else:
		print("DIFFICULTY_CURVE_TEST_FAILED: ", failures)
		get_tree().quit(1)
