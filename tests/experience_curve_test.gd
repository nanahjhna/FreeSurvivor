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

	var boss_gem_by_round := {1: 36, 2: 40, 5: 52, 10: 72, 20: 112}
	for round_number in boss_gem_by_round:
		var stage_id := GameData.get_endless_stage_id(round_number)
		GameData.ensure_endless_stage(round_number)
		_check(GameData.get_stage_boss_xp_gem_value(stage_id) == boss_gem_by_round[round_number], "%s 보스 보석 EXP 불일치" % stage_id)

	var clear_xp_by_round := {1: 120, 7: 1440, 10: 2100, 11: 2320}
	for round_number in clear_xp_by_round:
		var stage_id := GameData.get_endless_stage_id(round_number)
		GameData.ensure_endless_stage(round_number)
		_check(GameData.get_stage_clear_experience(stage_id) == clear_xp_by_round[round_number], "%s 첫 클리어 EXP 불일치" % stage_id)
	_check(GameData.get_stage_repeat_clear_experience("stage_1") == 60, "반복 클리어 EXP 50% 불일치")

	var clear_run := GameData.calculate_battle_experience(100, 180.0, "stage_1", true, true)
	_check(is_equal_approx(float(clear_run.get("cap_ratio", 0.0)), 1.20), "1라운드 캡 비율 1.20배 불일치")
	_check(int(clear_run.get("clear_bonus", 0)) == 120, "첫 클리어 보너스 누락")
	var failed_run := GameData.calculate_battle_experience(20, 60.0, "stage_1", false, false)
	_check(int(failed_run.get("contribution", 0)) > 0, "사망 기여도가 0임")
	var late_run := GameData.calculate_battle_experience(100, 180.0, "stage_10", true, true)
	_check(is_equal_approx(float(late_run.get("cap_ratio", 0.0)), 1.80), "10라운드 캡 비율 1.80배 불일치")
	_check(int(late_run.get("clear_bonus", 0)) == 2100, "10라운드 첫 클리어 보너스 불일치")
	var endless_run := GameData.calculate_battle_experience(100, 180.0, "stage_25", true, true)
	_check(is_equal_approx(float(endless_run.get("cap_ratio", 0.0)), 1.80), "무한 라운드 캡 비율이 포화값이 아님")
	_check(int(endless_run.get("clear_bonus", 0)) > int(late_run.get("clear_bonus", 0)), "무한 라운드 첫 클리어 보너스가 증가하지 않음")

	GameData._apply_runtime_state({"stages": {"stage_1": {"cleared": true}}})
	_check((not not (GameData.stages["stage_1"].get("first_clear_rewarded", false))), "기존 cleared 저장 마이그레이션 누락")

	if failures.is_empty():
		print("EXPERIENCE_CURVE_TEST_OK")
		get_tree().quit(0)
	else:
		print("EXPERIENCE_CURVE_TEST_FAILED: ", failures)
		get_tree().quit(1)
