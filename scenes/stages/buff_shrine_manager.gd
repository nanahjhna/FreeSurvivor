extends Node3D

const SHRINE_SCENE: PackedScene = preload("res://scenes/stages/buff_shrine.tscn")
const PLAYABLE_HALF_SIZE := 64.0
const PLACEMENT_MARGIN := 10.0
const MIN_START_DISTANCE := 11.0
const MIN_SHRINE_SPACING := 8.0
const MAX_POSITION_ATTEMPTS := 90
const FIRST_SPAWN_DELAY_MIN := 12.0
const FIRST_SPAWN_DELAY_MAX := 30.0
const NEXT_SPAWN_DELAY_MIN := 16.0
const NEXT_SPAWN_DELAY_MAX := 36.0

var _rng := RandomNumberGenerator.new()
var _elapsed := 0.0
var _next_spawn_at := INF
var _spawn_target_count := 0
var _spawned_count := 0
var _placed_positions: Array[Vector3] = []
var _buff_pool: Array[String] = []
var _configured := false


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
	var stage: Dictionary = GameData.stages.get(GameData.normalize_stage_id(stage_id), {})
	_spawn_target_count = maxi(0, int(stage.get("buff_shrine_count", 2)))
	_spawned_count = 0
	_elapsed = 0.0
	_placed_positions.clear()
	_buff_pool = ["attack", "speed", "defense", "heal"]
	_shuffle(_buff_pool)
	_next_spawn_at = _rng.randf_range(FIRST_SPAWN_DELAY_MIN, FIRST_SPAWN_DELAY_MAX)
	_configured = _spawn_target_count > 0
	set_process(_configured)


func _spawn_next_shrine() -> void:
	var spawn_index := _spawned_count
	_spawned_count += 1
	var position := _find_position(_placed_positions)
	_placed_positions.append(position)
	var buff_id := _buff_pool[spawn_index] if spawn_index < _buff_pool.size() else _buff_pool[_rng.randi_range(0, _buff_pool.size() - 1)]
	var shrine := SHRINE_SCENE.instantiate() as Node3D
	if shrine == null:
		return
	shrine.name = "BuffShrine_%02d_%s" % [spawn_index + 1, buff_id]
	shrine.set("buff_id", buff_id)
	shrine.position = position
	shrine.rotation.y = _rng.randf_range(0.0, TAU)
	add_child(shrine)


func _find_position(placed: Array[Vector3]) -> Vector3:
	for _attempt in range(MAX_POSITION_ATTEMPTS):
		var candidate := Vector3(
			_rng.randf_range(-PLAYABLE_HALF_SIZE + PLACEMENT_MARGIN, PLAYABLE_HALF_SIZE - PLACEMENT_MARGIN),
			0.0,
			_rng.randf_range(-PLAYABLE_HALF_SIZE + PLACEMENT_MARGIN, PLAYABLE_HALF_SIZE - PLACEMENT_MARGIN)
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
		_rng.randf_range(-PLAYABLE_HALF_SIZE + PLACEMENT_MARGIN, PLAYABLE_HALF_SIZE - PLACEMENT_MARGIN),
		0.0,
		_rng.randf_range(-PLAYABLE_HALF_SIZE + PLACEMENT_MARGIN, PLAYABLE_HALF_SIZE - PLACEMENT_MARGIN)
	)


func _shuffle(values: Array[String]) -> void:
	for index in range(values.size() - 1, 0, -1):
		var other := _rng.randi_range(0, index)
		var temp := values[index]
		values[index] = values[other]
		values[other] = temp
