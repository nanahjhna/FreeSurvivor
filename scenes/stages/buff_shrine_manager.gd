extends Node3D

const SHRINE_SCENE: PackedScene = preload("res://scenes/stages/buff_shrine.tscn")
## Shrines use a central 50m × 50m square. It remains inside the 89.6m map
## after the global 70% map scale adjustment.
const SHRINE_ZONE_HALF_SIZE := 25.0
const MIN_START_DISTANCE := 11.0
const MIN_SHRINE_SPACING := 8.0
const MAX_POSITION_ATTEMPTS := 90
const FIRST_SPAWN_DELAY_MIN := 8.0
const FIRST_SPAWN_DELAY_MAX := 20.0
const NEXT_SPAWN_DELAY_MIN := 10.0
const NEXT_SPAWN_DELAY_MAX := 24.0
const STAGE_ONE_FIRST_SHRINE_TIME := 35.0
const STAGE_ONE_FIRST_SHRINE_MAX_DISTANCE := 22.0

var _rng := RandomNumberGenerator.new()
var _elapsed := 0.0
var _next_spawn_at := INF
var _spawn_target_count := 0
var _spawned_count := 0
var _placed_positions: Array[Vector3] = []
var _buff_pool: Array[String] = []
var _configured := false
var _stage_one_first_shrine := false


func _process(delta: float) -> void:
	if not _configured or _spawned_count >= _spawn_target_count:
		return
	if GameManager.current_location != GameManager.Location.BATTLE or GameManager.current_state != GameManager.GameState.PLAYING:
		return
	_elapsed += delta
	if _elapsed < _next_spawn_at:
		return
	_spawn_next_shrine()
	if _spawned_count < _spawn_target_count:
		_next_spawn_at = _elapsed + _rng.randf_range(NEXT_SPAWN_DELAY_MIN, NEXT_SPAWN_DELAY_MAX)
	else:
		_configured = false
		set_process(false)


func build_for_stage(stage_id: String) -> void:
	_rng.randomize()
	var normalized_stage_id := GameData.normalize_stage_id(stage_id)
	var stage: Dictionary = GameData.stages.get(normalized_stage_id, {})
	_spawn_target_count = maxi(0, int(stage.get("buff_shrine_count", 2)))
	_spawned_count = 0
	_elapsed = 0.0
	_placed_positions.clear()
	_buff_pool = ["attack", "speed", "xp_magnet", "defense", "heal"]
	_shuffle(_buff_pool)
	_stage_one_first_shrine = normalized_stage_id == "stage_1"
	_next_spawn_at = STAGE_ONE_FIRST_SHRINE_TIME if _stage_one_first_shrine else _rng.randf_range(FIRST_SPAWN_DELAY_MIN, FIRST_SPAWN_DELAY_MAX)
	_configured = _spawn_target_count > 0
	set_process(_configured)


func _spawn_next_shrine() -> void:
	var spawn_index := _spawned_count
	_spawned_count += 1
	var position := _find_first_position() if _stage_one_first_shrine and spawn_index == 0 else _find_position(_placed_positions)
	_placed_positions.append(position)
	var buff_id := _buff_pool[spawn_index] if spawn_index < _buff_pool.size() else _buff_pool[_rng.randi_range(0, _buff_pool.size() - 1)]
	if _stage_one_first_shrine and spawn_index == 0:
		# The first landmark teaches either the offensive or recovery use case.
		buff_id = ["attack", "heal"][_rng.randi_range(0, 1)]
	var shrine := SHRINE_SCENE.instantiate() as Node3D
	if shrine == null:
		return
	shrine.name = "BuffShrine_%02d_%s" % [spawn_index + 1, buff_id]
	shrine.set("buff_id", buff_id)
	shrine.position = position
	shrine.rotation.y = _rng.randf_range(0.0, TAU)
	add_child(shrine)
	if _stage_one_first_shrine and spawn_index == 0:
		UiFeedback.show_info("첫 성소가 나타났습니다. 근처의 빛나는 구조물을 찾아보세요.")


func _find_position(placed: Array[Vector3]) -> Vector3:
	for _attempt in range(MAX_POSITION_ATTEMPTS):
		var candidate := Vector3(
			_rng.randf_range(-SHRINE_ZONE_HALF_SIZE, SHRINE_ZONE_HALF_SIZE),
			0.0,
			_rng.randf_range(-SHRINE_ZONE_HALF_SIZE, SHRINE_ZONE_HALF_SIZE)
		)
		if candidate.length() < MIN_START_DISTANCE:
			continue
		var valid := true
		for existing in placed:
			if candidate.distance_to(existing) < MIN_SHRINE_SPACING:
				valid = false
				break
		if valid:
			return candidate
	return Vector3(
		_rng.randf_range(-SHRINE_ZONE_HALF_SIZE, SHRINE_ZONE_HALF_SIZE),
		0.0,
		_rng.randf_range(-SHRINE_ZONE_HALF_SIZE, SHRINE_ZONE_HALF_SIZE)
	)

func _find_first_position() -> Vector3:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var origin := player.global_position if player != null else Vector3.ZERO
	for _attempt in range(MAX_POSITION_ATTEMPTS):
		var radius := _rng.randf_range(10.0, STAGE_ONE_FIRST_SHRINE_MAX_DISTANCE)
		var angle := _rng.randf_range(0.0, TAU)
		var candidate := origin + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		candidate.x = clampf(candidate.x, -SHRINE_ZONE_HALF_SIZE, SHRINE_ZONE_HALF_SIZE)
		candidate.z = clampf(candidate.z, -SHRINE_ZONE_HALF_SIZE, SHRINE_ZONE_HALF_SIZE)
		var stage := get_tree().current_scene
		if stage != null and stage.has_method("constrain_spawn_position"):
			candidate = stage.call("constrain_spawn_position", candidate)
		if candidate.distance_to(origin) <= STAGE_ONE_FIRST_SHRINE_MAX_DISTANCE:
			return candidate
	return Vector3(
		clampf(origin.x, -SHRINE_ZONE_HALF_SIZE, SHRINE_ZONE_HALF_SIZE),
		0.0,
		clampf(origin.z + 16.0, -SHRINE_ZONE_HALF_SIZE, SHRINE_ZONE_HALF_SIZE)
	)


func _shuffle(values: Array[String]) -> void:
	for index in range(values.size() - 1, 0, -1):
		var other := _rng.randi_range(0, index)
		var temp := values[index]
		values[index] = values[other]
		values[other] = temp
