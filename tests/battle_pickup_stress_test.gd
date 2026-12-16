extends Node3D

const ROUNDS := 12
const DROPS_PER_ROUND := 300

class Collector extends CharacterBody3D:
	var xp := 0

	func gain_xp(amount: int) -> void:
		xp += amount

var _failures := 0


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	if "--stage-soak" in OS.get_cmdline_user_args():
		await _run_stage_soak()
		return
	var field := XpPickupField.new()
	field.pickup_limit = XpPickupField.ANDROID_PICKUP_LIMIT
	add_child(field)
	for round_index in ROUNDS:
		for index in DROPS_PER_ROUND:
			field.drop_xp(Vector3(index % 30, 0.5, floori(index / 30.0)), 8)
		var gems := get_tree().get_nodes_in_group("xp_gems")
		_check(gems.size() == field.pickup_limit, "XP cap exceeded in round %d" % round_index)
		var total := 0
		for gem: PickupGem in gems:
			total += gem.xp_value
			_check(gem.lifetime_seconds == 0.0, "Managed gem started a per-pickup lifetime")
		_check(total == DROPS_PER_ROUND * 8, "XP was lost during overflow merges")
		field._process(XpPickupField.PICKUP_LIFETIME + 1.0)
		await get_tree().process_frame
		_check(field.get_child_count() == 0, "Expired pickups still owned by the field")
		_check(not field.is_processing(), "Empty field is still processing")

	field.pickup_limit = 2
	field.drop_xp(Vector3(-10.0, 0.5, 0.0), 8)
	field.drop_xp(Vector3(10.0, 0.5, 0.0), 12)
	var left := field.get_child(0) as PickupGem
	var right := field.get_child(1) as PickupGem
	var left_mesh := left.visual_root.get_child(0) as MeshInstance3D if left.visual_root.get_child_count() > 0 else null
	var right_mesh := right.visual_root.get_child(0) as MeshInstance3D if right.visual_root.get_child_count() > 0 else null
	_check(left_mesh != null and right_mesh != null and left_mesh.mesh == right_mesh.mesh and left_mesh.material_override == right_mesh.material_override, "XP mesh and material are not shared")
	field._process(XpPickupField.PICKUP_LIFETIME - 1.0)
	field.drop_xp(Vector3(9.0, 0.5, 0.0), 16)
	_check(left.xp_value == 8 and right.xp_value == 28, "Overflow did not merge into the nearest gem")
	field._process(2.0)
	await get_tree().process_frame
	_check(not is_instance_valid(left) and is_instance_valid(right), "Overflow did not renew only the merged gem's lifetime")

	var collector := Collector.new()
	collector.position = Vector3(10.0, 0.5, 0.0)
	collector.collision_layer = 1
	collector.collision_mask = 0
	var collision := CollisionShape3D.new()
	collision.shape = SphereShape3D.new()
	collector.add_child(collision)
	collector.add_to_group("player")
	add_child(collector)
	for tick in 6:
		await get_tree().physics_frame
	_check(collector.xp == 28, "Player contact did not award merged XP exactly once")
	_check(not field.is_processing(), "Collecting the last drop did not release it from the tracker")
	field.queue_free()
	await get_tree().process_frame
	_check(get_tree().get_nodes_in_group("xp_gems").is_empty(), "XP group retained pickups after field exit")

	var original_damage_bonus := GameData.get_survival_bonus("damage")
	GameData.activate_shrine_buff("attack")
	_check(is_equal_approx(GameData.get_survival_bonus("damage"), original_damage_bonus + 0.20), "Shrine bonus was not applied")
	GameData.tick_shrine_buffs(31.0)
	_check(is_equal_approx(GameData.get_survival_bonus("damage"), original_damage_bonus), "Expired shrine bonus remained cached")
	var original_xp_magnet_range := GameData.get_survival_bonus("xp_magnet_range")
	GameData.activate_shrine_buff("xp_magnet")
	_check(is_equal_approx(GameData.get_survival_bonus("xp_magnet_range"), original_xp_magnet_range + 18.0), "XP magnet shrine range was not applied")
	GameData.tick_shrine_buffs(26.0)
	_check(is_equal_approx(GameData.get_survival_bonus("xp_magnet_range"), original_xp_magnet_range), "Expired XP magnet shrine remained cached")
	var original_speed_bonus := GameData.get_survival_bonus("kill_attack_speed")
	GameData.survival_bonuses["kill_attack_speed"] = original_speed_bonus + 0.05
	_check(is_equal_approx(GameData.get_survival_bonus("kill_attack_speed"), original_speed_bonus + 0.05), "Kill attack speed changed without refreshing its effective value")
	GameData.survival_bonuses.erase("kill_attack_speed")

	if _failures == 0:
		print("BATTLE_PICKUP_STRESS_OK: %d drops, %d active XP cap" % [ROUNDS * DROPS_PER_ROUND, XpPickupField.ANDROID_PICKUP_LIMIT])
	await get_tree().create_timer(1.0).timeout
	get_tree().quit(0 if _failures == 0 else 1)


func _run_stage_soak() -> void:
	const SOAK_SECONDS := 195.0
	var tree := get_tree()
	GameData.current_selected_stage_id = "stage_10"
	GameData.ensure_endless_stage(10)["cleared"] = true
	GameManager.run_settled = true
	var stage := (load("res://scenes/stages/stage_grassland.tscn") as PackedScene).instantiate()
	tree.root.add_child(stage)
	tree.current_scene = stage
	var player := stage.get_node("Player") as PlayerCharacter
	player.get_node("SkillManager").set("_debug_enabled", false)
	var field := stage.get_node("XpPickupField") as XpPickupField
	field.pickup_limit = XpPickupField.ANDROID_PICKUP_LIMIT
	player.max_hp = 100000.0
	player.current_hp = player.max_hp
	var peak_enemies := 0
	var last_sample_second := -1
	var peak_xp := 0
	var saw_boss := false
	# Headless runs can advance faster than 60 FPS after the director reduces
	# per-frame work. Keep enough frame budget for the 195-second target.
	for frame in 60000:
		if GameManager.battle_time >= SOAK_SECONDS or player.is_dead:
			break
		await tree.process_frame
		if GameManager.current_state == GameManager.GameState.LEVEL_UP:
			GameManager.level_card_picks = 0
			GameManager.exit_level_up()
		elif GameManager.current_state == GameManager.GameState.BOSS_DECISION:
			GameManager.continue_boss_chain()
		elif GameManager.current_state != GameManager.GameState.PLAYING:
			break
		var second := int(GameManager.battle_time)
		if second == last_sample_second:
			continue
		last_sample_second = second
		peak_enemies = maxi(peak_enemies, tree.get_node_count_in_group("enemies"))
		peak_xp = maxi(peak_xp, tree.get_node_count_in_group("xp_gems"))
		saw_boss = saw_boss or stage.get_node("MonsterSpawner").get("boss_spawned") == true
	_check(GameManager.battle_time >= SOAK_SECONDS and saw_boss, "Stage did not reach the end of the soak after boss spawn")
	_check(peak_enemies >= 25 and GameManager.kill_count > 0 and peak_xp > 0, "Soak did not exercise combat and drops")
	print("BATTLE_STAGE_SOAK: %.1fs, %d kills, peak enemies %d, peak pickups %d" % [GameManager.battle_time, GameManager.kill_count, peak_enemies, peak_xp])
	tree.current_scene = self
	GameManager.current_location = GameManager.Location.TITLE
	GameManager.location_changed.emit(GameManager.current_location)
	stage.queue_free()
	await tree.process_frame
	_check(tree.get_nodes_in_group("xp_gems").is_empty(), "Stage exit left behind pickup nodes")
	# Audio streams finish on the audio clock even when simulation is accelerated.
	var audio_deadline := Time.get_ticks_msec() + 1500
	while Time.get_ticks_msec() < audio_deadline:
		await tree.process_frame
	if _failures == 0:
		print("BATTLE_STAGE_SOAK_OK")
	tree.quit(0 if _failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("BATTLE_PICKUP_STRESS: " + message)
