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
var next_elite_time: float = INF
var elite_spawn_count: int = 0
var _director_initialized := false
var _intro_spawn_done := false
var _boss_warning_shown := false
var _relief_until := -1.0
var _spawn_scenes: Dictionary = {}
const RANGED_MONSTER_IDS := ["spear_thrower"]


func prepare_spawn_resources() -> void:
	_intro_spawn_done = false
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
	var stage := _stage_config()
	var current_time := GameManager.battle_time
	if not _director_initialized:
		var director: Dictionary = stage.get("director", {})
		next_elite_time = float(director.get("first_elite_time", 45.0))
		_director_initialized = true
	var director: Dictionary = stage.get("director", {})
	var boss_time := GameManager.next_boss_time
	var intro_spawn_time := float(director.get("intro_spawn_time", -1.0))
	if not _intro_spawn_done and intro_spawn_time >= 0.0 and current_time >= intro_spawn_time and current_time < boss_time:
		_intro_spawn_done = true
		_spawn_intro_monster(director)
		spawn_timer = 0.0
		return
	var warning_lead := float(director.get("boss_warning_lead_seconds", 15.0))
	if not _boss_warning_shown and current_time >= boss_time - warning_lead and current_time < boss_time:
		_boss_warning_shown = true
		GameManager.show_tutorial_hint("first_boss", "boss", Color(1.0, 0.55, 0.20))
		UiFeedback.show_info("거대한 기척… 보스가 %d초 후 나타납니다." % maxi(1, roundi(boss_time - current_time)))
	if current_time >= boss_time and not boss_spawned:
		boss_spawned = true
		_spawn_boss()
		return
	if is_spawn_frozen_at(current_time):
		spawn_timer = 0.0
		return
	if current_time >= next_elite_time:
		var min_level := int(director.get("elite_min_player_level", 1))
		if GameData.player_level >= min_level:
			_spawn_elite()
			next_elite_time += maxf(15.0, float(director.get("elite_interval", 45.0)))
		else:
			next_elite_time += 15.0
	var profile := _director_profile(current_time)
	if not (not not (profile.get("spawn_enabled", true))):
		spawn_timer = 0.0
		return
	spawn_interval = maxf(0.20, float(profile.get("interval", stage.get("spawn_interval_min", 0.35))))
	spawn_timer += delta
	if spawn_timer >= spawn_interval:
		spawn_timer = 0.0
		_spawn_wave(current_time, profile)

func _spawn_wave(current_time: float, profile: Dictionary):
	var active_count := get_tree().get_nodes_in_group("enemies").size()
	var active_limit := maxi(1, int(profile.get("max_active", max_active_monsters)))
	if active_count >= active_limit:
		return
	var burst_size := maxi(1, int(profile.get("burst_size", 1)))
	for i in range(burst_size):
		if active_count >= active_limit:
			break
		_spawn_single_monster(current_time, profile)
		active_count += 1

func _spawn_intro_monster(director: Dictionary) -> void:
	if player == null or not is_instance_valid(player):
		return
	var distance := float(director.get("intro_spawn_distance", 14.0))
	var profile := {
		"arc_center_degrees": -90.0,
		"arc_width_degrees": float(director.get("intro_spawn_arc_width_degrees", 0.0)),
		"min_distance": distance
	}
	var spawn_pos := _get_safe_spawn_position(distance, profile)
	var monster := MonsterManager.spawn_monster("infected", get_tree().current_scene, spawn_pos)
	if monster == null:
		return
	var pressure := GameData.get_stage_pressure_multipliers(GameData.current_selected_stage_id, GameManager.battle_time)
	monster.max_hp *= float(pressure.get("hp", 1.0))
	monster.current_hp = monster.max_hp
	monster.attack_damage *= float(pressure.get("attack", 1.0))
	monster.move_speed *= float(pressure.get("speed", 1.0))
	monster.global_position = spawn_pos
	if player.has_method("show_combat_subtitle"):
		player.call("show_combat_subtitle", "감염자 접근", Color(1.0, 0.82, 0.22))


func _spawn_boss():
	if player == null or not is_instance_valid(player):
		return
	var stage := _stage_config()
	var profile := _director_profile(GameManager.battle_time)
	var dist := maxf(26.0, float(profile.get("max_distance", max_spawn_dist)) + 3.0)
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
	var pressure := GameData.get_stage_pressure_multipliers(GameData.current_selected_stage_id, GameManager.battle_time)
	var boss_speed: float = 1.7 * float(pressure.get("speed", 1.0)) + float(GameManager.boss_defeated_count) * 0.05
	var spawn_pos := _get_safe_spawn_position(dist, {"arc_width_degrees": 360.0})
	var boss := MonsterManager.spawn_monster(
		boss_id,
		get_tree().current_scene,
		spawn_pos,
		{
			"max_hp": boss_hp,
			"move_speed": boss_speed,
			"attack_damage": boss_attack,
			"attack_range": 3.0,
			"xp_value": int(stage.get("boss_xp_value", 18)),
			"visual_scale": Vector3(2.2, 2.2, 2.2),
			"collision_scale": Vector3(2.2, 2.2, 2.2)
		}
	)
	if boss == null:
		return
	GameAudio.play_stage_boss_up_feedback()
	var stage_root := get_tree().current_scene
	if stage_root != null and stage_root.has_method("_start_boss_arena"):
		stage_root.call("_start_boss_arena", boss)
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
	var profile := _director_profile(GameManager.battle_time)
	var monster_id := _pick_monster_id(pool, float(profile.get("ranged_chance", 0.0)))
	var spawn_pos := _get_safe_spawn_position(float(profile.get("max_distance", max_spawn_dist)) + 2.0, profile)
	var elite := MonsterManager.spawn_monster(monster_id, get_tree().current_scene, spawn_pos)
	if elite == null:
		return
	var cycle_scale := 1.0 + float(elite_spawn_count) * 0.12
	elite.max_hp *= 1.8 * cycle_scale
	elite.current_hp = elite.max_hp
	elite.attack_damage *= 1.35 * cycle_scale
	elite.move_speed *= 1.12
	elite.set_meta("elite_variant", "berserk")
	elite.set_meta("elite_display_name", "Elite Berserk")
	elite.set_meta("elite_reward_multiplier", 1.8)
	var visual := elite.get_node_or_null("VisualRoot") as Node3D
	if visual:
		visual.scale *= 1.22
	GameManager.show_tutorial_hint("first_elite", "elite", Color(1.0, 0.62, 0.22))
	UiFeedback.show_info("광폭형 정예가 나타났습니다. 보상이 큰 대신 강력합니다.")
	elite_spawn_count += 1
func _on_boss_died(_boss: BaseMonster):
	boss_spawned = false
	var stage_root := get_tree().current_scene
	if stage_root != null and stage_root.has_method("_stop_boss_arena"):
		stage_root.call("_stop_boss_arena")
	var stage := _stage_config()
	var director: Dictionary = stage.get("director", {})
	_relief_until = GameManager.battle_time + float(director.get("post_boss_relief_seconds", 20.0))
	_boss_warning_shown = false

func _spawn_single_monster(current_time: float, profile: Dictionary):
	var min_distance := float(profile.get("min_distance", min_spawn_dist))
	var max_distance := maxf(min_distance, float(profile.get("max_distance", max_spawn_dist)))
	var dist := randf_range(min_distance, max_distance)
	var spawn_pos := _get_safe_spawn_position(dist, profile)
	var stage := _stage_config()
	var pool := _pool_for_time(stage, current_time)
	var monster_id := _pick_monster_id(pool, float(profile.get("ranged_chance", 0.0)))
	var monster := MonsterManager.spawn_monster(monster_id, get_tree().current_scene, spawn_pos)
	if monster == null:
		return
	var pressure := GameData.get_stage_pressure_multipliers(GameData.current_selected_stage_id, current_time)
	monster.max_hp *= float(pressure.get("hp", 1.0))
	monster.current_hp = monster.max_hp
	monster.attack_damage *= float(pressure.get("attack", 1.0))
	monster.move_speed *= float(pressure.get("speed", 1.0))
	monster.global_position = spawn_pos

func _stage_config() -> Dictionary:
	if is_instance_valid(GameData):
		var stage_id := GameData.normalize_stage_id(GameData.current_selected_stage_id)
		var stage: Variant = GameData.stages.get(stage_id, {})
		if stage is Dictionary:
			return stage
	return {}

func _director_profile(current_time: float) -> Dictionary:
	var profile := GameData.get_stage_director_profile(GameData.current_selected_stage_id, current_time)
	if _relief_until >= 0.0 and current_time < _relief_until:
		profile["spawn_enabled"] = true
		profile["interval"] = 1.6
		profile["burst_size"] = 1
		profile["ranged_chance"] = 0.0
		profile["max_active"] = mini(int(profile.get("max_active", 18)), 18)
	return profile

func is_spawn_frozen_at(time_sec: float) -> bool:
	var stage := _stage_config()
	var director: Dictionary = stage.get("director", {})
	var boss_time := GameManager.next_boss_time
	var freeze_lead := float(director.get("boss_freeze_lead_seconds", 8.0))
	return time_sec >= boss_time - freeze_lead and time_sec < boss_time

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

func _pick_monster_id(pool: Array, ranged_chance: float = -1.0) -> String:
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

	if ranged_chance < 0.0:
		ranged_chance = float(_director_profile(GameManager.battle_time).get("ranged_chance", 0.0))
	ranged_chance = clampf(ranged_chance, 0.0, 1.0)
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

func _get_safe_spawn_position(distance: float, profile: Dictionary = {}) -> Vector3:
	var origin := player.global_position
	var width := float(profile.get("arc_width_degrees", 360.0))
	var center := deg_to_rad(float(profile.get("arc_center_degrees", -90.0)))
	var minimum_distance := float(profile.get("min_distance", min_spawn_dist))
	for _attempt in range(12):
		var angle := randf() * TAU if width >= 359.5 else center + deg_to_rad(randf_range(-width * 0.5, width * 0.5))
		var candidate := _constrain_spawn_position(origin + Vector3(cos(angle) * distance, 0.0, sin(angle) * distance))
		if candidate.distance_to(origin) >= minimum_distance * 0.75:
			return candidate
	# The fallback still stays inside the stage and avoids placing a monster on top
	# of the player when the player is standing in a corner.
	return _constrain_spawn_position(origin + Vector3(0.0, 0.0, -distance))
