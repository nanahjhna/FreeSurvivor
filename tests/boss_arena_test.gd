extends Node

var failures: Array[String] = []


func _ready() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error("BOSS_ARENA_TEST: " + message)


func _run() -> void:
	var stage := preload("res://scenes/stages/stage_grassland.gd").new()
	stage.name = "StageUnderTest"
	stage.preview_only = true
	add_child(stage)
	var player := Node3D.new()
	player.name = "Player"
	player.position = Vector3(-20.0, 0.0, 0.0)
	stage.add_child(player)
	var boss := Node3D.new()
	boss.name = "Boss"
	boss.position = Vector3(20.0, 0.0, 0.0)
	stage.add_child(boss)

	stage.call("_start_boss_arena", boss)
	var center: Vector3 = stage.get("_boss_arena_center")
	var radius := float(stage.get("_boss_arena_radius"))
	_check(is_equal_approx(float(stage.get("PLAYABLE_HALF_SIZE")), 44.8), "70% 맵 이동 제한 크기 불일치")
	_check(is_equal_approx(radius, 13.44), "70% 맵 기준 30% 자기장 크기 불일치")
	_check(player.global_position.distance_to(center) <= radius + 0.01, "플레이어가 자기장 안으로 제한되지 않음")
	_check(boss.global_position.distance_to(center) <= radius + 0.01, "보스가 자기장 안으로 제한되지 않음")
	_check(stage.get_node_or_null("BossArena") != null, "자기장 시각 노드 누락")

	stage.call("_stop_boss_arena")
	await get_tree().process_frame
	_check(stage.get_node_or_null("BossArena") == null, "보스 처치 후 자기장 해제 실패")

	var packed_stage := preload("res://scenes/stages/stage_grassland.tscn").instantiate()
	var ground_mesh := packed_stage.get_node("Ground/GroundMesh").mesh as PlaneMesh
	var ground_shape := packed_stage.get_node("Ground/CollisionShape3D").shape as BoxShape3D
	var environment := packed_stage.get_node("WorldEnvironment").environment as Environment
	var border := packed_stage.get_node_or_null("StageBorderLines")
	var distant_field := packed_stage.get_node_or_null("DistantField")
	_check(ground_mesh != null and is_equal_approx(ground_mesh.size.x, 89.6) and is_equal_approx(ground_mesh.size.y, 89.6), "바닥 메시가 70% 크기로 축소되지 않음")
	_check(ground_shape != null and is_equal_approx(ground_shape.size.x, 89.6) and is_equal_approx(ground_shape.size.z, 89.6), "바닥 충돌이 70% 크기로 축소되지 않음")
	_check(environment != null and environment.fog_enabled, "맵 경계 안개가 활성화되지 않음")
	_check(border != null and border.visible, "맵 경계 빨간선이 표시되지 않음")
	var distant_mesh := distant_field.mesh as PlaneMesh if distant_field != null else null
	_check(distant_mesh != null and is_equal_approx(distant_mesh.size.x, 260.0) and is_equal_approx(distant_mesh.size.y, 260.0), "외곽 필드가 동일한 초원 영역으로 확장되지 않음")
	var stage_player := packed_stage.get_node("Player") as Node3D
	_check(stage_player != null and stage_player.position.is_equal_approx(Vector3.ZERO), "플레이어 시작 위치가 맵 중앙이 아님")
	packed_stage.free()

	if failures.is_empty():
		print("BOSS_ARENA_TEST_OK")
		get_tree().quit(0)
	else:
		print("BOSS_ARENA_TEST_FAILED: ", failures)
		get_tree().quit(1)
