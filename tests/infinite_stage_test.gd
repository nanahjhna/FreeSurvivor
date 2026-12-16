extends Node

var failures: Array[String] = []

func _ready() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error("INFINITE_STAGE_TEST: " + message)

func _run() -> void:
	_check(GameData.normalize_stage_id("not_a_stage") == "stage_1", "잘못된 스테이지 ID가 1라운드로 폴백하지 않음")
	_check(GameData.normalize_stage_id("stage_25") == "stage_25", "무한 라운드 ID가 stage_1로 정규화됨")

	var first := GameData.ensure_endless_stage(1)
	_check(int(first.get("stage_number", 0)) == 1, "1라운드 번호가 잘못됨")
	_check(str(first.get("requires_clear", "")) == "", "1라운드에 선행 클리어 조건이 있음")
	_check(str(first.get("name", "")) == "초원", "1라운드 표시 이름이 초원이 아님")
	_check(str(first.get("chapter", "")) == "제1장 · 초원", "1라운드 챕터가 제1장 · 초원이 아님")
	var eleventh := GameData.ensure_endless_stage(11)
	_check(str(eleventh.get("id", "")) == "stage_11", "11라운드 ID가 잘못됨")
	_check(str(eleventh.get("requires_clear", "")) == "stage_10", "11라운드 선행 조건이 10라운드가 아님")
	_check(str(eleventh.get("name", "")) == "초원", "고라운드 표시 이름에 라운드 번호가 남음")
	_check(str(eleventh.get("chapter", "")) == "제1장 · 초원", "고라운드 챕터가 제1장 · 초원이 아님")
	_check(str(eleventh.get("difficulty", "")).find("∞") == -1, "난이도 표시에 라운드 번호가 남음")
	_check(GameData.get_next_stage_id("stage_25") == "stage_26", "다음 라운드 ID가 증가하지 않음")

	var previous_hp := 0.0
	var previous_xp := 0
	for round_number in [1, 10, 11, 25, 100]:
		var config := GameData.ensure_endless_stage(round_number)
		_check(float(config.get("first_boss_time", 0.0)) >= 180.0, "%d라운드 첫 보스가 180초 미만" % round_number)
		_check(float(config.get("enemy_hp_multiplier", 0.0)) > previous_hp, "%d라운드 HP 배율이 증가하지 않음" % round_number)
		previous_hp = float(config.get("enemy_hp_multiplier", 0.0))
		var clear_xp := GameData.get_stage_clear_experience(GameData.get_endless_stage_id(round_number))
		_check(clear_xp > previous_xp, "%d라운드 첫 클리어 EXP가 증가하지 않음" % round_number)
		previous_xp = clear_xp
		_check(not not (MonsterManager.get_definition(str(config.get("boss_id", ""))).get("asset_backed", false)), "%d라운드 보스가 에셋 기반이 아님" % round_number)

	for round_number in [1, 2, 11, 25]:
		GameData.ensure_endless_stage(round_number)["cleared"] = false
	_check(not GameData.is_stage_unlocked("stage_2"), "1라운드 미클리어인데 2라운드가 해금됨")
	GameData.ensure_endless_stage(1)["cleared"] = true
	_check(GameData.is_stage_unlocked("stage_2"), "1라운드 클리어 후 2라운드가 해금되지 않음")
	_check(not GameData.is_stage_unlocked("stage_3"), "2라운드 미클리어인데 3라운드가 해금됨")

	var state := GameData._serialize_runtime_state()
	_check(int(state.get("endless_round", 0)) >= 1, "저장 상태에 현재 라운드가 없음")
	_check(state.get("stages") is Dictionary, "저장 상태에 스테이지가 없음")

	GameData._apply_runtime_state({
		"stages": {
			"stage_1": {"cleared": true, "first_clear_rewarded": true},
			"stage_5": {"cleared": true}
		},
		"current_selected_stage_id": "stage_5"
	})
	_check(GameData.endless_highest_cleared == 5, "레거시 저장의 최고 클리어 라운드 마이그레이션 실패")
	_check(GameData.current_selected_stage_id == "stage_6", "레거시 저장 선택이 무한 최전선으로 이동하지 않음")
	_check(bool(GameData.stages["stage_5"].get("first_clear_rewarded", false)), "레거시 cleared의 first_clear 보상 마이그레이션 실패")
	_check((GameData.legacy_stages as Dictionary).has("stage_5"), "레거시 스테이지 원본 데이터가 보존되지 않음")
	_check(GameData.get_stage_round("stage_120") == 120, "고라운드 스테이지 번호를 읽지 못함")

	if failures.is_empty():
		print("INFINITE_STAGE_TEST_OK")
		get_tree().quit(0)
	else:
		print("INFINITE_STAGE_TEST_FAILED: ", failures)
		get_tree().quit(1)
