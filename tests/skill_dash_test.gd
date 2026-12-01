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

	_check(not manager.is_skill_auto_enabled("r"), "R excluded from auto battle")
	_check(not manager.try_cast("r", target, true), "R blocked before charge")
	manager.ultimate_charge = 0.0
	manager._on_kill_count_changed(1)
	_check(float(manager.call("get_ultimate_charge")) >= 9.9, "kill charges ultimate")
	manager._on_kill_count_changed(0)
	_check(is_zero_approx(float(manager.call("get_ultimate_charge"))), "battle reset clears ultimate")
	manager.ultimate_charge = float(manager.call("get_ultimate_charge_max"))

	var effect_times: Array[int] = []
	var scene_root := get_tree().current_scene
	var on_child_entered := func(node: Node) -> void:
		if node is SkillEffectBase:
			effect_times.append(Time.get_ticks_msec())
	scene_root.child_entered_tree.connect(on_child_entered)
	var cast_ms := Time.get_ticks_msec()
	var playback_rate: float = player.get_skill_playback_rate()
	_check(manager.try_cast("r", target), "SkillManager cast R")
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

	print("SKILL_DASH_CHECK_OK: ", failures.is_empty(), " ", failures)
	get_tree().quit(0 if failures.is_empty() else 1)


func _fail_and_quit(reason: String) -> void:
	failures.append(reason)
	print("SKILL_DASH_CHECK_OK: false ", failures)
	get_tree().quit(1)
