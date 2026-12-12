extends Node3D

const BATTLE_CAMERA_FOV: float = 60.0
const VIKING_SCENERY := preload("res://scenes/stages/viking_stage_scenery.gd")
const BUFF_SHRINE_MANAGER := preload("res://scenes/stages/buff_shrine_manager.gd")
const BOSS_ARENA_SCENE := preload("res://scenes/stages/boss_arena.gd")
## The original 128m × 128m arena is presented at 70% scale (89.6m × 89.6m).
## Keep the mesh, collision, scenery and movement limit tied to this value.
const BASE_MAP_SIZE: float = 128.0
const MAP_SCALE: float = 0.70
const MAP_SIZE: float = BASE_MAP_SIZE * MAP_SCALE
const PLAYABLE_HALF_SIZE: float = MAP_SIZE * 0.5
const PLAYER_START_POSITION := Vector3.ZERO
## The arena radius is 30% of the playable half-size (13.44m on this map).
const BOSS_ARENA_MAP_RATIO := 0.30

@export var preview_only: bool = false
var _scenery: Node3D
var _buff_shrines: Node3D
var _stage_one_intro_magnet_active := false
var _boss_arena_active := false
var _boss_arena_center := Vector3.ZERO
var _boss_arena_radius := 0.0
var _boss_arena_visual: Node3D
var _boss_arena_boss: Node3D

func _ready():
	if preview_only:
		set_physics_process(false)
		_generate_environment()
		return
	_stage_one_intro_magnet_active = GameData.normalize_stage_id(GameData.current_selected_stage_id) == "stage_1"
	if _stage_one_intro_magnet_active:
		GameData.set_intro_xp_magnet_range(2.5)
	if OS.has_feature("android"):
		$DirectionalLight3D.shadow_enabled = false
	process_physics_priority = 100
	GameManager.current_location = GameManager.Location.BATTLE
	GameAudio.play_game_start_feedback()
	GameManager.current_state = GameManager.GameState.PLAYING
	var player = find_child("Player", true, false)
	if player:
		# Every battle starts from the center of the stage. Preserve the actor's
		# configured height so the model remains grounded on the collision plane.
		var start_position: Vector3 = player.global_position
		player.global_position = Vector3(PLAYER_START_POSITION.x, start_position.y, PLAYER_START_POSITION.z)
		var hints := preload("res://scenes/stages/battle_hints.gd").new()
		hints.name = "BattleHints"
		hints.player = player
		add_child(hints)
		player.is_combat_enabled = true
		var player_visual := player.get_node_or_null("VisualRoot") as Node3D
		if player_visual:
			player_visual.rotation.y = PI
		var camera := player.get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D
		if camera:
			var shoulder_view := GameData.camera_view_mode == "shoulder"
			camera.set("quarter_view_enabled", not shoulder_view)
			camera.set("quarter_distance", GameData.camera_distance)
			camera.set("quarter_elevation_degrees", GameData.camera_elevation_degrees)
			camera.set("quarter_azimuth_degrees", GameData.camera_azimuth_degrees)
			camera.set("back_view_enabled", shoulder_view)
			camera.set("back_distance", GameData.camera_shoulder_distance)
			camera.set("back_elevation_degrees", GameData.camera_shoulder_elevation_degrees)
			camera.set("back_yaw_offset_degrees", GameData.camera_shoulder_azimuth_degrees)
			camera.set("min_back_distance", 4.0)
			camera.set("max_back_distance", 12.0)
			camera.fov = BATTLE_CAMERA_FOV
			camera.call("snap_to_target")
	if not SceneTransition.is_transitioning:
		_generate_environment()
		$MonsterSpawner.prepare_spawn_resources()
	if not GameData.augment_run.pending_levels.is_empty():
		GameManager.enter_level_up()

func _process(_delta: float) -> void:
	if preview_only or not _stage_one_intro_magnet_active:
		return
	if GameManager.battle_time >= 90.0:
		_stage_one_intro_magnet_active = false
		GameData.set_intro_xp_magnet_range(0.0)

func prepare_transition(report_progress: Callable) -> void:
	await report_progress.call(77.0, "던전 지형 준비 중…")
	await _generate_environment(report_progress)
	await report_progress.call(98.0, "몬스터 준비 중…")
	$MonsterSpawner.prepare_spawn_resources()

func _physics_process(_delta: float) -> void:
	if preview_only:
		return
	var player := get_node_or_null("Player") as Node3D
	if player == null or not is_instance_valid(player):
		return
	var position := player.global_position
	var clamped := constrain_spawn_position(position)
	if _boss_arena_active:
		clamped = constrain_boss_arena_position(clamped)
	if position.is_equal_approx(clamped):
		if _boss_arena_active:
			_constrain_boss_arena_enemies()
		return
	player.global_position = clamped
	var velocity_value = player.get("velocity")
	if velocity_value is Vector3:
		var velocity: Vector3 = velocity_value
		if not is_equal_approx(position.x, clamped.x):
			velocity.x = 0.0
		if not is_equal_approx(position.z, clamped.z):
			velocity.z = 0.0
		player.set("velocity", velocity)
	if _boss_arena_active:
		_constrain_boss_arena_enemies()

func constrain_spawn_position(world_position: Vector3) -> Vector3:
	world_position.x = clampf(world_position.x, -PLAYABLE_HALF_SIZE, PLAYABLE_HALF_SIZE)
	world_position.z = clampf(world_position.z, -PLAYABLE_HALF_SIZE, PLAYABLE_HALF_SIZE)
	return world_position


func constrain_boss_arena_position(world_position: Vector3) -> Vector3:
	if not _boss_arena_active or _boss_arena_radius <= 0.0:
		return world_position
	var result := world_position
	var offset := result - _boss_arena_center
	offset.y = 0.0
	if offset.length_squared() > _boss_arena_radius * _boss_arena_radius:
		offset = offset.normalized() * _boss_arena_radius
		result.x = _boss_arena_center.x + offset.x
		result.z = _boss_arena_center.z + offset.z
	return result


func _constrain_boss_arena_enemies() -> void:
	if not is_instance_valid(_boss_arena_boss):
		return
	var position := _boss_arena_boss.global_position
	var clamped := constrain_boss_arena_position(position)
	if position.is_equal_approx(clamped):
		return
	_boss_arena_boss.global_position = clamped
	var velocity_value = _boss_arena_boss.get("velocity")
	if velocity_value is Vector3:
		var velocity: Vector3 = velocity_value
		velocity.x = 0.0
		velocity.z = 0.0
		_boss_arena_boss.set("velocity", velocity)


func _start_boss_arena(boss: Node3D) -> void:
	var player_node := get_node_or_null("Player") as Node3D
	if boss == null or player_node == null or not is_instance_valid(boss) or not is_instance_valid(player_node):
		return
	_boss_arena_radius = PLAYABLE_HALF_SIZE * BOSS_ARENA_MAP_RATIO
	var midpoint: Vector3 = (player_node.global_position + boss.global_position) * 0.5
	midpoint.y = 0.0
	var center_limit := PLAYABLE_HALF_SIZE - _boss_arena_radius
	_boss_arena_center = midpoint
	_boss_arena_center.x = clampf(_boss_arena_center.x, -center_limit, center_limit)
	_boss_arena_center.z = clampf(_boss_arena_center.z, -center_limit, center_limit)
	_boss_arena_active = true
	boss.set_meta("boss_arena_locked", true)
	_boss_arena_boss = boss
	player_node.global_position = constrain_boss_arena_position(player_node.global_position)
	boss.global_position = constrain_boss_arena_position(boss.global_position)
	if is_instance_valid(_boss_arena_visual):
		_boss_arena_visual.queue_free()
	var arena := BOSS_ARENA_SCENE.new()
	arena.name = "BossArena"
	_boss_arena_visual = arena
	add_child(arena)
	arena.global_position = _boss_arena_center
	arena.configure(_boss_arena_radius)
	UiFeedback.show_info("보스 영역이 닫혔습니다. 자기장 밖으로 나갈 수 없습니다.")


func _stop_boss_arena() -> void:
	_boss_arena_active = false
	_boss_arena_radius = 0.0
	_boss_arena_boss = null
	if is_instance_valid(_boss_arena_visual):
		_boss_arena_visual.queue_free()
	_boss_arena_visual = null

func _generate_environment(report_progress: Callable = Callable()) -> void:
	if is_instance_valid(_scenery):
		return
	var scenery := VIKING_SCENERY.new()
	scenery.name = "VikingScenery"
	scenery.preview_only = preview_only
	# Scale landmarks and their optional collision together with the ground.
	scenery.scale = Vector3.ONE * MAP_SCALE
	_scenery = scenery
	add_child(scenery)

	if report_progress.is_valid():
		await report_progress.call(84.0, "바이킹 보급길 배치 중…")
	scenery.build_landmarks()
	if report_progress.is_valid():
		await report_progress.call(94.0, "길가 장식 배치 중…")
	scenery.build_conservative_settlement()
	scenery.build_road_details()
	if report_progress.is_valid():
		await report_progress.call(96.0, "버프 성소 배치 중…")
	var shrine_manager := BUFF_SHRINE_MANAGER.new()
	shrine_manager.name = "BuffShrines"
	_buff_shrines = shrine_manager
	add_child(shrine_manager)
	shrine_manager.build_for_stage(GameData.current_selected_stage_id)
