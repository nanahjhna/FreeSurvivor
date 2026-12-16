extends Node

var failures: Array[String] = []

func _ready() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error("STAGE_DIRECTOR_TEST: " + message)

func _run() -> void:
	var stage1 := GameData.get_stage_director_profile("stage_1", 0.0)
	var first_spawn := GameData.get_stage_director_profile("stage_1", 6.0)
	var spawner := preload("res://scenes/monsters/monster_spawner.gd").new()
	GameData.current_selected_stage_id = "stage_1"
	GameManager.next_boss_time = 180.0
	var shrine_manager := preload("res://scenes/stages/buff_shrine_manager.gd").new()
	add_child(shrine_manager)
	shrine_manager.build_for_stage("stage_1")
	var magnet_shrine := GameData.get_shrine_buff_definition("xp_magnet")
	_check(str(magnet_shrine.get("name", "")) == "자석 성소" and is_equal_approx(float(magnet_shrine.get("value", 0.0)), 18.0),
		"자석 성소 정의 또는 자석 범위 누락")
	_check((shrine_manager.get("_buff_pool") as Array).has("xp_magnet"), "성소 생성 풀에 자석 성소 누락")
	_check(bool(stage1.get("spawn_enabled", false)), "Stage 1 즉시 스폰 누락")
	_check(is_equal_approx(float(first_spawn.get("interval", 0.0)), 1.08), "Stage 1 6초 스폰 간격 불일치")
	_check(is_equal_approx(float(first_spawn.get("arc_width_degrees", 0.0)), 180.0), "Stage 1 초반 스폰 호 불일치")
	_check(is_equal_approx(float(first_spawn.get("min_distance", 0.0)), 12.0) and float(first_spawn.get("max_distance", 0.0)) <= 20.0, "Stage 1 초반 안전 거리 불일치")
	_check(is_equal_approx(float(shrine_manager.get("_next_spawn_at")), 35.0), "Stage 1 첫 성소 35초 보장 누락")
	var empty_positions: Array[Vector3] = []
	for _index in range(24):
		var shrine_position: Vector3 = shrine_manager.call("_find_position", empty_positions)
		_check(absf(shrine_position.x) <= 25.0 and absf(shrine_position.z) <= 25.0,
			"성소가 중앙 50m × 50m 배치 영역 밖에 생성됨")
	var mid := GameData.get_stage_director_profile("stage_1", 90.0)
	var after_boss := GameData.get_stage_director_profile("stage_1", 180.0)
	_check(int(mid.get("burst_size", 0)) == 3, "Stage 1 90초 웨이브 수 불일치")
	_check(spawner.is_spawn_frozen_at(172.0), "Stage 1 172초 스폰 정지 누락")
	_check(bool(after_boss.get("spawn_enabled", false)) and int(after_boss.get("burst_size", 0)) == 4, "보스 이후 체인 압박 프로파일 누락")
	var endless_2_start := GameData.get_stage_director_profile("stage_2", 0.0)
	var endless_2_mid := GameData.get_stage_director_profile("stage_2", 45.0)
	_check(bool(endless_2_start.get("spawn_enabled", false)), "무한 2라운드 즉시 스폰 누락")
	_check(float(endless_2_mid.get("ranged_chance", 0.0)) > 0.0, "무한 2라운드 45초 원거리 시작 누락")
	var endless_10_profile := GameData.get_stage_director_profile("stage_10", 6.0)
	var endless_20_profile := GameData.get_stage_director_profile("stage_20", 6.0)
	_check(float(endless_10_profile.get("interval", 1.0)) < float(first_spawn.get("interval", 1.0)), "무한 라운드 스폰 간격이 단축되지 않음")
	_check(float(endless_20_profile.get("interval", 1.0)) < float(endless_10_profile.get("interval", 1.0)), "고라운드 스폰 간격이 더 단축되지 않음")
	_check(int(endless_20_profile.get("max_active", 0)) > int(endless_10_profile.get("max_active", 0)), "고라운드 동시 적 상한이 증가하지 않음")
	_check(float(GameData.get_stage_pressure_multipliers("stage_1", 30.0).get("hp", 0.0)) < float(GameData.get_stage_pressure_multipliers("stage_1", 240.0).get("hp", 0.0)), "압박 곡선이 후반에 증가하지 않음")
	shrine_manager.queue_free()
	spawner.free()

	if failures.is_empty():
		print("STAGE_DIRECTOR_TEST_OK")
		get_tree().quit(0)
	else:
		print("STAGE_DIRECTOR_TEST_FAILED: ", failures)
		get_tree().quit(1)
