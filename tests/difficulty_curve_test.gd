extends Node

var failures: Array[String] = []

func _ready() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error("DIFFICULTY TEST: " + message)

func _run() -> void:
	var stage_1: Dictionary = GameData.stages["stage_1"]
	_check(float(stage_1.get("first_boss_time", 0.0)) == 180.0, "stage_1 보스 시간이 180초가 아님")
	_check(float(stage_1.get("enemy_hp_multiplier", 0.0)) > 1.0, "stage_1 적 HP 상향이 적용되지 않음")
	_check((not not (stage_1.get("director", {}).get("acts", [])[0].get("spawn_enabled", true))) == false, "stage_1 0초 무스폰 비트가 없음")
	_check(int(stage_1.get("director", {}).get("acts", [])[4].get("max_active", 0)) == 18, "stage_1 180초 전 동시 적 상한 불일치")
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
	for stage_id in GameData.stages:
		_check(float(GameData.stages[stage_id].get("first_boss_time", 0.0)) >= 180.0, "%s 보스 시간이 180초 미만" % stage_id)

	var spawner_script = preload("res://scenes/monsters/monster_spawner.gd")
	var spawner = spawner_script.new()
	var early_pool: Array = spawner._pool_for_time(stage_1, 30.0)
	var mid_pool: Array = spawner._pool_for_time(stage_1, 90.0)
	var late_pool: Array = spawner._pool_for_time(stage_1, 180.0)
	_check(early_pool == ["infected"], "초반 몬스터 풀이 감염자 단독이 아님")
	_check(mid_pool == ["infected", "spear_thrower"], "중반 몬스터 풀이 실제 에셋 조합이 아님")
	_check(late_pool == ["infected", "spear_thrower"], "후반 몬스터 풀이 실제 에셋 조합이 아님")
	for stage_id in GameData.stages:
		var stage: Dictionary = GameData.stages[stage_id]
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
