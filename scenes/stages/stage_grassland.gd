extends Node3D

const BATTLE_CAMERA_FOV: float = 60.0
const VIKING_SCENERY := preload("res://scenes/stages/viking_stage_scenery.gd")
const BUFF_SHRINE_MANAGER := preload("res://scenes/stages/buff_shrine_manager.gd")
# GroundMesh and Ground collision are 128×128, centered at the world origin.
const PLAYABLE_HALF_SIZE := 64.0

@export var preview_only: bool = false
var _scenery: Node3D
var _buff_shrines: Node3D
var _stage_one_intro_magnet_active := false

func _ready():
	if preview_only:
		set_physics_process(false)
		_generate_environment()
		return
	if is_instance_valid(GameData):
		GameData.call_deferred("apply_screen_orientation_for_stage")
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
		var hints := preload("res://scenes/stages/battle_hints.gd").new()
		hints.name = "BattleHints"
		hints.player = player
		add_child(hints)
		player.is_combat_enabled = true
		if player.has_method("set_head_hp_bar_visible"):
			player.call("set_head_hp_bar_visible", true)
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
	if position.is_equal_approx(clamped):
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

func constrain_spawn_position(world_position: Vector3) -> Vector3:
	world_position.x = clampf(world_position.x, -PLAYABLE_HALF_SIZE, PLAYABLE_HALF_SIZE)
	world_position.z = clampf(world_position.z, -PLAYABLE_HALF_SIZE, PLAYABLE_HALF_SIZE)
	return world_position

func _generate_environment(report_progress: Callable = Callable()) -> void:
	if is_instance_valid(_scenery):
		return
	var scenery := VIKING_SCENERY.new()
	scenery.name = "VikingScenery"
	scenery.preview_only = preview_only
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
