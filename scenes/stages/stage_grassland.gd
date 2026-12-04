extends Node3D

const BATTLE_CAMERA_FOV: float = 60.0
const KIT_GLTF_ROOT := "res://assets/map/Stylized Nature MegaKit[Standard]/glTF/"
const PLAYABLE_HALF_SIZE := 88.0

@export var preview_only: bool = false
var _kit_scene_cache: Dictionary = {}

func _ready():
	if preview_only:
		set_physics_process(false)
		_generate_environment()
		return
	if OS.has_feature("android"):
		$DirectionalLight3D.directional_shadow_max_distance = 55.0
	process_physics_priority = 100
	GameManager.current_location = GameManager.Location.BATTLE
	# LevelUpPanel opens the ten-pick starting draft from its _ready().
	# Do not overwrite its LEVEL_UP state while that draft is active.
	if GameManager.starting_draft_picks <= 0:
		GameManager.current_state = GameManager.GameState.PLAYING
	var player = find_child("Player", true, false)
	if player:
		player.is_combat_enabled = true
		if player.has_method("set_head_hp_bar_visible"):
			player.call("set_head_hp_bar_visible", true)
		var player_visual := player.get_node_or_null("VisualRoot") as Node3D
		if player_visual:
			player_visual.rotation.y = PI
		if player.has_method("set_first_person_mode"):
			player.call("set_first_person_mode", false)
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
			camera.set("first_person_enabled", false)
			camera.fov = BATTLE_CAMERA_FOV
			camera.call("snap_to_target")
	if not SceneTransition.is_transitioning:
		_generate_environment()

func prepare_transition(report_progress: Callable) -> void:
	await report_progress.call(77.0, "던전 지형 준비 중…")
	await _generate_environment(report_progress)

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

func _generate_environment(report_progress: Callable = Callable()):
	var decor_root := Node3D.new()
	decor_root.name = "Decorations"
	add_child(decor_root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	_build_kit_ground_path(decor_root)
	_build_stage_landmarks(decor_root)

	if report_progress.is_valid():
		await report_progress.call(84.0, "Placing rocks...")
	var rock_pool := ["Rock_Medium_1", "Rock_Medium_2", "Rock_Medium_3"]
	for i in range(42):
		var rock_pos := _get_random_pos(22.0, 82.0, rng)
		_spawn_kit(decor_root, rock_pool[i % rock_pool.size()], rock_pos, rng.randf_range(0.82, 1.18), rng.randf() * TAU, "rock")

	if report_progress.is_valid():
		await report_progress.call(90.0, "Placing path pebbles...")
	var pebble_pool := ["Pebble_Round_1", "Pebble_Round_2", "Pebble_Round_3", "Pebble_Round_4", "Pebble_Round_5", "Pebble_Square_1", "Pebble_Square_2", "Pebble_Square_3", "Pebble_Square_4", "Pebble_Square_5", "Pebble_Square_6"]
	for i in range(64):
		var pebble_pos := _get_random_pos(12.0, 82.0, rng)
		_spawn_kit(decor_root, pebble_pool[i % pebble_pool.size()], pebble_pos, rng.randf_range(0.45, 0.72), rng.randf() * TAU)

	if report_progress.is_valid():
		await report_progress.call(96.0, "Arranging path stones...")
	var path_pool := ["RockPath_Round_Small_1", "RockPath_Round_Small_2", "RockPath_Round_Small_3", "RockPath_Round_Thin", "RockPath_Round_Wide", "RockPath_Square_Small_1", "RockPath_Square_Small_2", "RockPath_Square_Small_3", "RockPath_Square_Thin", "RockPath_Square_Wide"]
	for i in range(24):
		var path_pos := Vector3(sin(float(i) * 0.45) * 3.5, 0.02, -8.0 - float(i) * 5.5)
		_spawn_kit(decor_root, path_pool[i % path_pool.size()], path_pos, rng.randf_range(0.9, 1.15), rng.randf_range(-0.18, 0.18))
		_spawn_kit(decor_root, pebble_pool[(i + 3) % pebble_pool.size()], path_pos + Vector3(6.5, 0.01, 0.6), 0.52, rng.randf() * TAU)
		_spawn_kit(decor_root, pebble_pool[(i + 7) % pebble_pool.size()], path_pos + Vector3(-6.5, 0.01, -0.6), 0.52, rng.randf() * TAU)

func _build_stage_landmarks(parent: Node3D):
	var wall_material := StandardMaterial3D.new()
	wall_material.albedo_color = Color(0.12, 0.68, 0.95, 1.0)
	wall_material.emission_enabled = true
	wall_material.emission = Color(0.03, 0.24, 0.48, 1.0)
	wall_material.emission_energy_multiplier = 1.8
	wall_material.roughness = 0.28

	# Sky-blue outer walls. The north and south openings preserve the main route.
	for side in [-1.0, 1.0]:
		for x in [-72.0, -54.0, -36.0, 36.0, 54.0, 72.0]:
			_spawn_boundary_piece(parent, wall_material, Vector3(x, 0.9, side * 85.0), Vector3(15.0, 1.8, 0.55), 0.0)
		for z in [-72.0, -54.0, -36.0, -18.0, 0.0, 18.0, 36.0, 54.0, 72.0]:
			_spawn_boundary_piece(parent, wall_material, Vector3(side * 85.0, 0.9, z), Vector3(0.55, 1.8, 15.0), 0.0)

	# Brighter corner markers and two entrance markers frame the open north/south axis.
	for x in [-85.0, 85.0]:
		for z in [-85.0, 85.0]:
			_spawn_boundary_piece(parent, wall_material, Vector3(x, 2.2, z), Vector3(2.6, 4.4, 2.6), 0.0)
	for z in [-85.0, 85.0]:
		_spawn_boundary_piece(parent, wall_material, Vector3(-14.0, 2.2, z), Vector3(2.0, 4.4, 2.0), 0.0)
		_spawn_boundary_piece(parent, wall_material, Vector3(14.0, 2.2, z), Vector3(2.0, 4.4, 2.0), 0.0)

	# Decorative side clusters stay outside the central combat corridor.
	var cluster_pool := ["Rock_Medium_1", "Rock_Medium_2", "Rock_Medium_3", "RockPath_Round_Wide", "RockPath_Square_Wide"]
	for side in [-1.0, 1.0]:
		for z in [-66.0, -42.0, -18.0, 18.0, 42.0, 66.0]:
			for j in range(4):
				var cluster_pos := Vector3(side * (64.0 + float(j) * 3.0), 0.0, z + float(j - 1) * 1.8)
				_spawn_kit(parent, cluster_pool[(int(abs(z)) + j) % cluster_pool.size()], cluster_pos, 0.82 + float(j) * 0.08, side * 0.35)

	var corner_rocks := ["Rock_Medium_1", "Rock_Medium_2", "Rock_Medium_3"]
	var corner_pebbles := ["Pebble_Round_1", "Pebble_Round_2", "Pebble_Square_1", "Pebble_Square_2"]
	for corner_x in [-1.0, 1.0]:
		for corner_z in [-1.0, 1.0]:
			for j in range(3):
				var rock_pos := Vector3(corner_x * (77.0 + float(j) * 2.8), 0.0, corner_z * (77.0 + float(j) * 2.8))
				_spawn_kit(parent, corner_rocks[j], rock_pos, 0.9 + float(j) * 0.12, float(j) * 0.4)
			for j in range(4):
				var pebble_pos := Vector3(corner_x * (70.0 + float(j) * 2.0), 0.01, corner_z * (70.0 + float(j) * 1.5))
				_spawn_kit(parent, corner_pebbles[j], pebble_pos, 0.48 + float(j) * 0.05, float(j) * 0.7)

func _spawn_boundary_piece(parent: Node3D, material: StandardMaterial3D, pos: Vector3, size: Vector3, yaw: float):
	var piece := MeshInstance3D.new()
	piece.name = "SkyBlueBoundary_%d" % parent.get_child_count()
	var mesh := BoxMesh.new()
	mesh.size = size
	piece.mesh = mesh
	piece.material_override = material
	piece.position = pos
	piece.rotation.y = yaw
	parent.add_child(piece)

func _build_kit_ground_path(parent: Node3D):
	var path_material := StandardMaterial3D.new()
	path_material.albedo_color = Color(0.68, 0.58, 0.28, 1.0)
	path_material.roughness = 1.0
	for i in range(9):
		var strip := MeshInstance3D.new()
		strip.name = "KitPath_%02d" % i
		var mesh := PlaneMesh.new()
		mesh.size = Vector2(7.5, 12.0)
		strip.mesh = mesh
		strip.material_override = path_material
		strip.position = Vector3(sin(float(i) * 0.45) * 3.5, 0.008, -8.0 - float(i) * 5.5)
		strip.rotation.y = sin(float(i) * 0.45) * 0.08
		parent.add_child(strip)

func _kit_scene(asset_name: String) -> PackedScene:
	if not _kit_scene_cache.has(asset_name):
		var scene := load(KIT_GLTF_ROOT + asset_name + ".gltf") as PackedScene
		if scene:
			_kit_scene_cache[asset_name] = scene
	return _kit_scene_cache.get(asset_name) as PackedScene

func _spawn_kit(parent: Node3D, asset_name: String, pos: Vector3, scale_factor: float, yaw: float, collision_kind: String = ""):
	var packed := _kit_scene(asset_name)
	if packed == null:
		push_warning("Missing Stylized Nature kit asset: " + asset_name)
		return
	var instance := packed.instantiate() as Node3D
	instance.name = "Kit_%s_%d" % [asset_name, parent.get_child_count()]
	instance.position = pos
	instance.rotation.y = yaw
	instance.scale = Vector3.ONE * scale_factor
	parent.add_child(instance)

	if not preview_only and collision_kind != "":
		var body := StaticBody3D.new()
		body.name = instance.name + "_Collision"
		body.collision_layer = 32
		body.collision_mask = 3
		var shape_node := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(2.4, 1.3, 2.4) * scale_factor
		shape_node.shape = shape
		shape_node.position = pos + Vector3(0.0, 0.65 * scale_factor, 0.0)
		body.add_child(shape_node)
		parent.add_child(body)

func _get_random_pos(min_r: float, max_r: float, rng: RandomNumberGenerator = null) -> Vector3:
	var angle := (rng.randf() if rng != null else randf()) * TAU
	var dist := rng.randf_range(min_r, max_r) if rng != null else randf_range(min_r, max_r)
	return Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)

func _create_rock() -> StaticBody3D:
	var rock = StaticBody3D.new()
	rock.collision_layer = 32
	rock.collision_mask = 3

	var r_mesh = MeshInstance3D.new()
	var b_mesh = BoxMesh.new()
	var sx = randf_range(1.0, 2.0)
	var sy = randf_range(0.6, 1.4)
	var sz = randf_range(1.0, 2.0)
	b_mesh.size = Vector3(sx, sy, sz)
	r_mesh.mesh = b_mesh
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.5, 0.52, 0.55)
	mat.roughness = 0.9
	r_mesh.material_override = mat
	r_mesh.position.y = sy * 0.5
	r_mesh.rotation = Vector3(randf_range(-0.1, 0.1), randf() * TAU, randf_range(-0.1, 0.1))
	rock.add_child(r_mesh)

	var col = CollisionShape3D.new()
	var shape = BoxShape3D.new()
	shape.size = Vector3(sx, sy, sz)
	col.shape = shape
	col.position.y = sy * 0.5
	rock.add_child(col)

	return rock

func _create_pillar() -> StaticBody3D:
	var pillar = StaticBody3D.new()
	pillar.collision_layer = 32
	pillar.collision_mask = 3

	var p_mesh = MeshInstance3D.new()
	var b_mesh = BoxMesh.new()
	var h = randf_range(2.8, 4.2)
	b_mesh.size = Vector3(0.8, h, 0.8)
	p_mesh.mesh = b_mesh
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.68, 0.67, 0.65)
	mat.roughness = 0.8
	p_mesh.material_override = mat
	p_mesh.position.y = h * 0.5
	p_mesh.rotation.z = randf_range(-0.12, 0.12)
	pillar.add_child(p_mesh)

	var col = CollisionShape3D.new()
	var shape = BoxShape3D.new()
	shape.size = Vector3(0.8, h, 0.8)
	col.shape = shape
	col.position.y = h * 0.5
	pillar.add_child(col)

	return pillar

func _create_fence() -> StaticBody3D:
	var fence = StaticBody3D.new()
	fence.collision_layer = 32
	fence.collision_mask = 3

	var f_mesh = MeshInstance3D.new()
	var b_mesh = BoxMesh.new()
	b_mesh.size = Vector3(2.4, 0.7, 0.15)
	f_mesh.mesh = b_mesh
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.5, 0.35, 0.2)
	f_mesh.material_override = mat
	f_mesh.position.y = 0.4
	fence.add_child(f_mesh)

	var col = CollisionShape3D.new()
	var shape = BoxShape3D.new()
	shape.size = Vector3(2.4, 0.7, 0.15)
	col.shape = shape
	col.position.y = 0.4
	fence.add_child(col)

	return fence
