extends Node

var failures: Array[String] = []


func _ready() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	print("CHECK ", label, ": ", condition)
	if not condition:
		failures.append(label)


func _wait_physics_frames(frames: int) -> void:
	for _i in range(frames):
		await get_tree().physics_frame


func _frames_for(seconds: float) -> int:
	return maxi(1, ceili(seconds * float(Engine.physics_ticks_per_second)))


func _wait_until_dash_stops(player: CharacterBody3D, extra_frames: int = 8) -> void:
	var max_frames := _frames_for(0.3) + extra_frames
	for _i in range(max_frames):
		if not player.is_skill_dashing():
			return
		await get_tree().physics_frame


func _spawn_player() -> CharacterBody3D:
	var packed := load("res://scenes/player/player.tscn") as PackedScene
	if packed == null:
		return null
	var player := packed.instantiate() as CharacterBody3D
	add_child(player)
	await _wait_physics_frames(2)
	return player


func _run() -> void:
	var meta: Dictionary = GameData.skill_meta.get("Sword_Dash_RM", {})
	_check(absf(float(meta.get("dash_distance", 0.0)) - 4.0) < 0.001, "dash data distance")
	_check(absf(float(meta.get("dash_duration", 0.0)) - 0.3) < 0.001, "dash data duration")

	var player := await _spawn_player()
	if player == null:
		_fail_and_quit("player scene unavailable")
		return
	_check(player.model_animation_player != null and player.model_animation_player.has_animation("Two_Hand_Sword_Combo"), "W runtime animation key")
	_check(player.model_animation_player != null and player.model_animation_player.has_animation("Sword_And_Shield_Casting"), "F runtime animation key")
	_check(str(player.model_clips.get("Sword_And_Shield_Casting", "")) == "Sword_And_Shield_Casting", "F runtime clip alias")

	# Direct controller check: fixed direction, input ignored, fixed stop.
	player.global_position = Vector3.ZERO
	player.velocity = Vector3.ZERO
	player.set_touch_move(Vector2.RIGHT)
	var start := player.global_position
	_check(player.start_skill_dash(Vector3.FORWARD, 4.0, 0.3), "direct dash started")
	_check(player.is_skill_dashing(), "direct dash active")
	await _wait_until_dash_stops(player)
	var delta := player.global_position - start
	_check(absf(delta.z + 4.0) < 0.35, "direct dash moved 4m forward: z=%.3f" % delta.z)
	_check(absf(delta.x) < 0.2, "direct dash ignored sideways input: x=%.3f" % delta.x)
	_check(not player.is_skill_dashing(), "direct dash stopped")
	_check(absf(player.velocity.x) < 0.01 and absf(player.velocity.z) < 0.01, "direct dash velocity cleared")
	player.set_touch_move(Vector2.ZERO)

	# Collision check: the dash must be resolved by move_and_slide().
	player.global_position = Vector3.ZERO
	player.velocity = Vector3.ZERO
	var wall := StaticBody3D.new()
	wall.collision_layer = 32
	wall.collision_mask = 1
	var wall_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.0, 4.0, 0.2)
	wall_shape.shape = box
	wall.add_child(wall_shape)
	add_child(wall)
	wall.global_position = Vector3(0.0, 0.0, -2.0)
	_check(player.start_skill_dash(Vector3.FORWARD, 4.0, 0.3), "collision dash started")
	await _wait_physics_frames(_frames_for(0.3))
	_check(player.global_position.z > -1.8 and player.global_position.z < -1.0, "dash stopped at wall: z=%.3f" % player.global_position.z)
	wall.queue_free()
	await _wait_physics_frames(2)

	# Full cast path: SkillManager must start the dash from SkillData values.
	player.global_position = Vector3.ZERO
	player.velocity = Vector3.ZERO
	GameManager.current_location = GameManager.Location.BATTLE
	GameManager.current_state = GameManager.GameState.PLAYING
	GameData.skill_loadout["r"] = "Sword_Dash_RM"
	var target := Node3D.new()
	add_child(target)
	target.global_position = Vector3(0.0, 0.0, -6.0)
	var manager_script := load("res://scenes/skills/skill_manager.gd") as Script
	var manager := Node.new()
	manager.set_script(manager_script)
	player.add_child(manager)
	await _wait_physics_frames(2)

	_check(manager.is_skill_auto_enabled("r"), "R is enabled for conditional auto battle")
	_check(not manager.try_cast("r", target, true), "R blocked before charge")
	_check(not manager.try_cast("r", target), "R manual cast is blocked")

	# Queue replacement follows explicit priority groups, not a magic R score.
	manager.call("_clear_skill_queue")
	_check(int(manager.call("_register_skill_queue", "q", true, 10)) == 1, "queue registers normal attack")
	_check(int(manager.call("_register_skill_queue", "r", true, 30)) == 1, "queue replaces normal attack with R")
	_check(int(manager.call("_register_skill_queue", "q", true, 10)) == -1, "queue denies normal attack replacing R")
	_check(int(manager.call("_register_skill_queue", "r", true, 30)) == 0, "queue ignores duplicate R registration")
	_check(int(manager.call("_register_skill_queue", "w", true, 40)) == 1, "queue lets emergency heal replace R")
	_check(int(manager.call("_register_skill_queue", "r", true, 30)) == -1, "queue denies R replacing emergency heal")
	manager.call("_clear_skill_queue")
	_check(int(manager.call("_register_skill_queue", "w", true, 40)) == 1, "queue registers emergency heal")
	_check(int(manager.call("_register_skill_queue", "e", false, 50)) == 1, "queue lets valid manual input replace emergency heal")
	_check(int(manager.call("_register_skill_queue", "q", true, 10)) == -1, "queue denies automatic input replacing manual input")
	manager.call("_clear_skill_queue")
	_check(int(manager.call("_register_skill_queue", "r", true, 30)) == 1, "queue registers automatic R")
	_check(int(manager.call("_register_skill_queue", "q", false, 50)) == 1, "queue lets valid manual input replace automatic R")
	manager.call("_clear_skill_queue")
	manager.ultimate_charge = 0.0
	manager._on_kill_count_changed(1)
	_check(float(manager.call("get_ultimate_charge")) >= 9.9, "kill charges ultimate")
	manager._on_kill_count_changed(0)
	_check(is_zero_approx(float(manager.call("get_ultimate_charge"))), "battle reset clears ultimate")
	var area_skill := load("res://data/skills/animation_great_sword_jump_attack.tres") as SkillData
	var area_meta: Dictionary = area_skill.to_game_dictionary() if area_skill != null else {}
	var previous_area_bonus := float(GameData.survival_bonuses.get("area_damage", 0.0))
	var previous_range_bonus := float(GameData.survival_bonuses.get("attack_range", 0.0))
	GameData.survival_bonuses["area_damage"] = 0.5
	GameData.survival_bonuses["attack_range"] = 0.2
	var range_multiplier := float(manager.call("_get_skill_range_multiplier", area_meta))
	_check(absf(range_multiplier - 1.2) < 0.001, "area_damage does not expand actual range")
	GameData.survival_bonuses["area_damage"] = previous_area_bonus
	GameData.survival_bonuses["attack_range"] = previous_range_bonus

	manager.ultimate_charge = float(manager.call("get_ultimate_charge_max"))
	manager.cooldowns["r"] = 0.0
	var test_enemies: Array[Node3D] = []
	# A full gauge makes R ready for manual use, but automatic use waits for a
	# high-value condition such as a boss or a dense pack.
	_check((not not (manager.call("is_ultimate_ready"))), "R ready on full gauge without nearby enemies")
	var ultimate_status: Dictionary = manager.call("get_ultimate_status")
	_check((not not (ultimate_status.get("ready", false))), "R HUD ready on full gauge without nearby enemies")
	_check(not (not not (ultimate_status.get("auto_cast_ready", true))), "R auto gate holds without a useful condition")
	_check(not manager.try_cast("r", target, true), "R auto cast waits for a useful condition")
	target.add_to_group("boss")
	target.global_position = Vector3(0.0, 0.0, -4.0)
	manager._enemy_snapshot.clear()
	manager._enemy_snapshot.append(target)
	manager.ultimate_charge = float(manager.call("get_ultimate_charge_max"))
	manager.cooldowns["r"] = 0.0

	var effect_times: Array[int] = []
	var spawned_effects: Array[Node] = []
	var scene_root := get_tree().current_scene
	var on_child_entered := func(node: Node) -> void:
		if node is SkillEffectBase:
			effect_times.append(Time.get_ticks_msec())
			spawned_effects.append(node)
	scene_root.child_entered_tree.connect(on_child_entered)
	var cast_ms := Time.get_ticks_msec()
	var playback_rate: float = player.get_skill_playback_rate()
	_check(manager.try_cast("r", target, true), "SkillManager automatic cast R")
	_check(is_zero_approx(float(manager.call("get_ultimate_charge"))), "R charge consumed after cast")
	_check(player.is_skill_dashing(), "SkillManager started dash")
	var effect_wait_frames := _frames_for(0.3) + 12
	for _i in range(effect_wait_frames):
		if effect_times.size() >= 1:
			break
		await get_tree().physics_frame
	await _wait_physics_frames(1)
	var cast_delta := player.global_position
	_check(absf(cast_delta.z + 4.0) < 0.35, "SkillManager dash moved forward: z=%.3f" % cast_delta.z)
	_check(effect_times.size() >= 1, "dash end effect spawned")
	if effect_times.size() >= 1:
		var elapsed_ms := float(effect_times[0] - cast_ms)
		var expected_ms := 1000.0 * 0.3 / maxf(0.01, playback_rate)
		_check(absf(elapsed_ms - expected_ms) < 120.0, "effect spawned at dash end: %.0fms vs %.0fms" % [elapsed_ms, expected_ms])
	scene_root.child_entered_tree.disconnect(on_child_entered)
	for effect in spawned_effects:
		if is_instance_valid(effect):
			effect.queue_free()
	for enemy in test_enemies:
		enemy.queue_free()
	target.queue_free()
	manager.queue_free()
	await _wait_physics_frames(2)

	print("SKILL_DASH_CHECK_OK: ", failures.is_empty(), " ", failures)
	get_tree().quit(0 if failures.is_empty() else 1)


func _fail_and_quit(reason: String) -> void:
	failures.append(reason)
	print("SKILL_DASH_CHECK_OK: false ", failures)
	get_tree().quit(1)
