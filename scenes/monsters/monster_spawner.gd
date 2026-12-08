extends Node3D

## Keep the default mobile-safe. Stages can still opt into their own limit.
const DEFAULT_MAX_ACTIVE_MONSTERS := 56

@export var max_active_monsters: int = DEFAULT_MAX_ACTIVE_MONSTERS
@export var min_spawn_dist: float = 18.0
@export var max_spawn_dist: float = 26.0
@export var monster_pool: Array[String] = ["infected"]
@export var boss_monster_id: String = "infected_boss"

var spawn_timer: float = 0.0
var spawn_interval: float = 2.0
var player: Node3D = null
var boss_spawned: bool = false
var next_elite_time: float = 45.0
var elite_spawn_count: int = 0
var _spawn_scenes: Dictionary = {}
const RANGED_MONSTER_IDS := ["spear_thrower"]


func prepare_spawn_resources() -> void:
	var stage := _stage_config()
	var configured_pool: Array = stage.get("monster_pool", monster_pool)
	var ids: Array = (configured_pool if not configured_pool.is_empty() else monster_pool).duplicate()
	for phase in stage.get("monster_pool_phases", []):
		if phase is Dictionary:
			ids.append_array(phase.get("pool", []))
	ids.append(stage.get("boss_id", boss_monster_id))
	ids = _unique_string_array(ids)
	for monster_id in ids:
		var definition := MonsterManager.get_definition(str(monster_id))
		if not (not not (definition.get("asset_backed", false))):
			continue
		var path := str(definition.get("scene", ""))
		if path.is_empty() or _spawn_scenes.has(path):
			continue
		var packed := load(path) as PackedScene
		if packed == null:
			continue
		# Keep the scene and its dependencies resident only for this battle.
		_spawn_scenes[path] = packed
		if monster_id in ["spear_thrower", "boss01"]:
			# Build shared retargeted clips before the first combat spawn.
			var instance := packed.instantiate()
			var warmup := instance as BaseMonster
			if warmup == null:
				instance.free()
				continue
			warmup.hide()
			warmup.process_mode = Node.PROCESS_MODE_DISABLED
			add_child(warmup)
			warmup.free()

func _process(delta: float):
	if GameManager.current_state != GameManager.GameState.PLAYING:
		return
	
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
		return
	
	spawn_timer += delta
	var current_time = GameManager.battle_time
	if current_time >= GameManager.next_boss_time and not boss_spawned:
		boss_spawned = true
		_spawn_boss()
	if current_time >= next_elite_time:
		_spawn_elite()
		next_elite_time += 45.0
		elite_spawn_count += 1
	
	# Each selectable sub-stage owns its own pressure curve. Later phases can
	# also change monster roles without changing the shared scene.
	var stage := _stage_config()
	var interval_start := maxf(0.20, float(stage.get("spawn_interval_start", 0.65)))
	var interval_min := clampf(float(stage.get("spawn_interval_min", 0.35)), 0.20, interval_start)
	var ramp_seconds := maxf(1.0, float(stage.get("spawn_ramp_seconds", 180.0)))
	spawn_interval = clampf(interval_start - (current_time / ramp_seconds) * (interval_start - interval_min), interval_min, interval_start)
	
	if spawn_timer >= spawn_interval:
		spawn_timer = 0.0
		_spawn_wave(current_time)

func _spawn_wave(current_time: float):
	var active_count := get_tree().get_nodes_in_group("enemies").size()
	var stage := _stage_config()
	var active_limit := maxi(1, int(stage.get("max_active_monsters", max_active_monsters)))
	if active_count >= active_limit:
		return
	
	# Number of monsters in this burst. Stage data controls when the pressure
	# rises from one target to two and three targets.
	var burst_size := maxi(1, int(stage.get("burst_size", 2)))
	if (not not (stage.get("burst_growth_enabled", true))):
		if current_time > 45.0:
			burst_size += 1
		if current_time > 100.0:
			burst_size += 1
		if current_time > 150.0:
			burst_size += 1
	
	for i in range(burst_size):
		if active_count >= active_limit:
			break
		_spawn_single_monster(current_time)
		active_count += 1

func _spawn_boss():
	if player == null or not is_instance_valid(player):
		return
	var stage := _stage_config()
	var dist := max_spawn_dist + 3.0
	var boss_id := str(stage.get("boss_id", boss_monster_id))
	var boss_definition := MonsterManager.get_definition(boss_id)
	if not (not not (boss_definition.get("asset_backed", false))):
		boss_id = "infected_boss"
		boss_definition = MonsterManager.get_definition(boss_id)
	var boss_name := str(boss_definition.get("name", "보스"))
	UiFeedback.show_info("보스 등장! %s를 처치하세요!" % boss_name)
	# Scale from the selected boss definition. The old generic baseline made
	# boss01 ignore its own stronger HP and attack settings.
	var boss_hp: float = float(boss_definition.get("hp", 900.0)) * float(stage.get("boss_hp_multiplier", 1.0)) * (1.0 + float(GameManager.boss_defeated_count) * 0.35)
	var boss_attack: float = float(boss_definition.get("damage", 24.0)) * float(stage.get("boss_attack_multiplier", 1.0)) * (1.0 + float(GameManager.boss_defeated_count) * 0.2)
	var boss_speed: float = 1.7 * float(stage.get("enemy_speed_multiplier", 1.0)) + float(GameManager.boss_defeated_count) * 0.05
	var spawn_pos := _get_safe_spawn_position(dist)
	var boss := MonsterManager.spawn_monster(
		boss_id,
		get_tree().current_scene,
		spawn_pos,
		{
			"max_hp": boss_hp,
			"move_speed": boss_speed,
			"attack_damage": boss_attack,
			"attack_range": 3.0,
			"xp_value": 60,
			"visual_scale": Vector3(2.2, 2.2, 2.2),
			"collision_scale": Vector3(2.2, 2.2, 2.2)
		}
	)
	if boss == null:
		return
	var boss_sfx := get_tree().root.get_node_or_null("SfxManager")
	if boss_sfx and boss_sfx.has_method("play_3d"):
		boss_sfx.play_3d("boss_spawn", spawn_pos, -2.0, 10.0)
	boss.set_meta("boss_reward_multiplier", GameManager.boss_reward_multiplier)
	boss.died.connect(_on_boss_died)


func _spawn_elite() -> void:
	if player == null or not is_instance_valid(player):
		return
	var stage := _stage_config()
	var pool := _pool_for_time(stage, GameManager.battle_time)
	if pool.is_empty():
		return
	var monster_id := _pick_monster_id(pool)
	var spawn_pos := _get_safe_spawn_position(max_spawn_dist + 2.0)
	var elite := MonsterManager.spawn_monster(monster_id, get_tree().current_scene, spawn_pos)
	if elite == null:
		return
	var cycle_scale := 1.0 + float(elite_spawn_count) * 0.12
	elite.max_hp *= 2.4 * cycle_scale
	elite.current_hp = elite.max_hp
	elite.attack_damage *= 1.35 * cycle_scale
	elite.move_speed *= 1.12
	elite.set_meta("elite_variant", "berserk")
	elite.set_meta("elite_display_name", "Elite Berserk")
	elite.set_meta("elite_reward_multiplier", 2.5)
	var visual := elite.get_node_or_null("VisualRoot") as Node3D
	if visual:
		visual.scale *= 1.22
	UiFeedback.show_info("Elite Berserk spawned! Rewards increased.")
func _on_boss_died(_boss: BaseMonster):
	boss_spawned = false

func _spawn_single_monster(current_time: float):
	var dist = randf_range(min_spawn_dist, max_spawn_dist)
	var spawn_pos = _get_safe_spawn_position(dist)
	var stage := _stage_config()
	var pool := _pool_for_time(stage, current_time)
	var monster_id := _pick_monster_id(pool)
	var monster := MonsterManager.spawn_monster(monster_id, get_tree().current_scene, spawn_pos)
	if monster == null:
		return
	var time_scale: float = 1.0 + floorf(current_time / 180.0) * 0.25
	var hp_scale := time_scale * float(stage.get("enemy_hp_multiplier", 1.0))
	var attack_scale := time_scale * float(stage.get("enemy_attack_multiplier", 1.0))
	var speed_scale := float(stage.get("enemy_speed_multiplier", 1.0))
	monster.max_hp *= hp_scale
	monster.current_hp = monster.max_hp
	monster.attack_damage *= attack_scale
	monster.move_speed *= speed_scale
	monster.global_position = spawn_pos

func _stage_config() -> Dictionary:
	if is_instance_valid(GameData):
		var stage_id := GameData.normalize_stage_id(GameData.current_selected_stage_id)
		var stage: Variant = GameData.stages.get(stage_id, {})
		if stage is Dictionary:
			return stage
	return {}

func _pool_for_time(stage: Dictionary, current_time: float) -> Array:
	var phases: Variant = stage.get("monster_pool_phases", [])
	if phases is Array:
		for phase in phases:
			if not phase is Dictionary:
				continue
			var until := float(phase.get("until", -1.0))
			var phase_pool: Variant = phase.get("pool", [])
			if phase_pool is Array and not phase_pool.is_empty() and (until < 0.0 or current_time < until):
				return _asset_backed_pool(phase_pool)
	var configured_pool: Array = stage.get("monster_pool", monster_pool)
	return _asset_backed_pool(configured_pool if not configured_pool.is_empty() else monster_pool)

func _asset_backed_pool(values: Array) -> Array:
	var result: Array = []
	for value in values:
		var id := str(value)
		if (not not (MonsterManager.get_definition(id).get("asset_backed", false))) and not result.has(id):
			result.append(id)
	return result

func _pick_monster_id(pool: Array) -> String:
	var available := _asset_backed_pool(pool)
	if available.is_empty():
		return "infected"

	var melee_pool: Array = []
	var ranged_pool: Array = []
	for value in available:
		var id := str(value)
		if RANGED_MONSTER_IDS.has(id):
			ranged_pool.append(id)
		else:
			melee_pool.append(id)

	var stage := _stage_config()
	var ranged_chance := clampf(float(stage.get("ranged_spawn_chance", 0.20)), 0.0, 1.0)
	if not ranged_pool.is_empty() and not melee_pool.is_empty():
		if randf() < ranged_chance:
			return str(ranged_pool[randi_range(0, ranged_pool.size() - 1)])
		return str(melee_pool[randi_range(0, melee_pool.size() - 1)])
	return str(available[randi_range(0, available.size() - 1)])

func _unique_string_array(values: Array) -> Array:
	var result: Array = []
	for value in values:
		var id := str(value)
		if not id.is_empty() and not result.has(id):
			result.append(id)
	return result

func _constrain_spawn_position(world_position: Vector3) -> Vector3:
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("constrain_spawn_position"):
		return scene.call("constrain_spawn_position", world_position)
	return world_position

func _get_safe_spawn_position(distance: float) -> Vector3:
	var origin := player.global_position
	for _attempt in range(12):
		var angle := randf() * TAU
		var candidate := _constrain_spawn_position(origin + Vector3(cos(angle) * distance, 0.0, sin(angle) * distance))
		if candidate.distance_to(origin) >= min_spawn_dist * 0.75:
			return candidate
	# The fallback still stays inside the stage and avoids placing a monster on top
	# of the player when the player is standing in a corner.
	return _constrain_spawn_position(origin + Vector3(0.0, 0.0, -distance))
