extends Node

var failures: Array[String] = []

func _ready() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error("EXPERIENCE_CURVE_TEST: " + message)

func _run() -> void:
	var thresholds := [8, 11, 15, 20, 26, 34, 44, 57, 73, 92]
	for index in range(thresholds.size()):
		_check(GameData.get_survival_xp_to_next_level(index + 1) == thresholds[index], "런 Lv.%d 요구 EXP 불일치" % (index + 1))
	_check(GameData.get_survival_xp_to_next_level(11) == 115, "런 Lv.11 이후 ×1.24 곡선 불일치")

	var boss_gem_values := [36, 42, 48, 54, 60, 68, 74, 82, 88, 96]
	for index in range(10):
		var stage_id := "stage_%d" % (index + 1)
		_check(GameData.get_stage_boss_xp_gem_value(stage_id) == boss_gem_values[index], "%s 보스 보석 EXP 불일치" % stage_id)
	_check(GameData.get_stage_clear_experience("stage_7") == 1300, "stage_7 첫 클리어 EXP 폴백 불일치")
	_check(GameData.get_stage_repeat_clear_experience("stage_1") == 30, "반복 클리어 EXP 25%% 불일치")

	var hero_id := GameData.get_leader_id()
	if GameData.characters.has(hero_id):
		GameData.characters[hero_id]["character_xp_to_next"] = 300
	var clear_run := GameData.calculate_battle_experience(100, 180.0, "stage_1", true, true)
	_check(int(clear_run.get("contribution", 0)) == 360, "클리어 기여도 캡이 1.20배가 아님")
	_check(int(clear_run.get("clear_bonus", 0)) == 120, "첫 클리어 보너스 누락")
	var failed_run := GameData.calculate_battle_experience(20, 60.0, "stage_1", false, false)
	_check(int(failed_run.get("contribution", 0)) == 166, "사망 기여도 50%% 차등 불일치")
	var late_run := GameData.calculate_battle_experience(100, 180.0, "stage_10", true, true)
	_check(int(late_run.get("cap", 0)) == 150, "stage_10 캡 0.50배 불일치")
	_check(int(late_run.get("clear_bonus", 0)) == 2200, "stage_10 첫 클리어 보너스 불일치")

	GameData._apply_runtime_state({"stages": {"stage_1": {"cleared": true}}})
	_check((not not (GameData.stages["stage_1"].get("first_clear_rewarded", false))), "기존 cleared 저장 마이그레이션 누락")

	if failures.is_empty():
		print("EXPERIENCE_CURVE_TEST_OK")
		get_tree().quit(0)
	else:
		print("EXPERIENCE_CURVE_TEST_FAILED: ", failures)
		get_tree().quit(1)
