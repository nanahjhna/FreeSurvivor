extends Node

const STAGE := preload("res://scenes/stages/stage_grassland.tscn")
const MONSTER := preload("res://scenes/monsters/monster01/monster01.tscn")
const RUN := preload("res://scripts/augment_run.gd")
const SKILLS := preload("res://scenes/skills/skill_manager.gd")
const EFFECT_BASE := preload("res://scenes/skills/skill_effect_base.gd")
const HEADING := Vector3(0.6, 0.0, -0.8)
const SLOTS := ["q", "w", "e", "r"]

class EnemyProbe extends BaseMonster:
	var hits: Array[Dictionary] = []

	func take_damage(amount: float, critical: bool = false, source: String = "other") -> void:
		if not is_dead:
			var caster := get_tree().get_first_node_in_group("player") as Node3D
			var distance := (global_position - caster.global_position).slide(Vector3.UP).length()
			hits.append({"amount": amount / (1.5 if critical else 1.0), "critical": critical,
				"source": source, "distance": distance})
		super.take_damage(amount, critical, source)

	func die() -> void:
		is_dead = true
		collision_layer = 0
		hide()

var _errors: Array[String] = []
var _stage: Node3D
var _player: PlayerCharacter
var _manager: SKILLS
var _origin := Vector3.ZERO
var _case := ""
var _cast_count := 0
var _capture_dir := ""


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_capture_dir = OS.get_environment("FS_MARIA_CARD_CAPTURE")
	GameData.party_slots.assign(["char01"])
	GameData._set_character_skill_set("char01")
	GameManager._prepare_battle("stage_1")
	_stage = STAGE.instantiate() as Node3D
	get_tree().root.add_child(_stage)
	get_tree().current_scene = _stage
	var panel := _stage.find_child("BattleAugmentCards", true, false)
	if panel == null or panel.current_upgrades.is_empty():
		_check(false, "Lv.1 card picker missing")
		get_tree().quit(1)
		return
	panel._choose_pack_card(panel.current_upgrades[0])
	_stage.get_node("MonsterSpawner").set_process(false)
	_stage.get_node("MonsterSpawner").set_physics_process(false)
	_player = _stage.get_node("Player") as PlayerCharacter
	_manager = _player.get_node("SkillManager") as SKILLS
	_manager.set_auto_battle(false)
	await get_tree().process_frame
	await _check_awakening(panel)
	GameData.player_level = 13
	await get_tree().create_timer(1.5).timeout
	_origin = _player.global_position
	for branch in ["area", "focus", "utility"]:
		for slot in SLOTS:
			for path in range(2):
				await _test_card(slot, branch, path)
	_check(_cast_count == 24, "expected all 24 final paths to cast")
	if _errors.is_empty():
		print("MARIA_AUGMENT_COMBAT_TEST_OK (%d card casts)" % _cast_count)
	get_tree().current_scene = self
	_stage.queue_free()
	await get_tree().process_frame
	get_tree().quit(0 if _errors.is_empty() else 1)


func _check_awakening(panel: CanvasLayer) -> void:
	_case = "Lv.25"
	var xp := 0
	for level in range(1, 27):
		xp += GameData.get_survival_xp_to_next_level(level)
	_player.gain_xp(xp)
	_check(_player.level == 25 and not GameData.augment_run.awakened, "cap and pending choices")
	for index in range(11):
		var offers: Array = panel.get("current_upgrades")
		if offers.is_empty():
			_check(false, "missing queued choice")
			break
		panel._choose_pack_card(offers[0])
	_check(GameData.augment_run.all_evolved() and GameData.augment_run.awakened, "awakening after last card")
	_check(GameData.augment_run.history.size() == 12, "exactly 12 selected cards")
	_player.gain_xp(xp)
	_check(_player.level == 25 and GameData.augment_run.history.size() == 12, "no new levels or cards after cap")
	await get_tree().process_frame


func _check(condition: bool, message: String) -> void:
	if not condition:
		var error := "%s: %s" % [_case, message]
		_errors.append(error)
		push_error(error)


func _close(actual: float, expected: float, message: String, margin := 0.02) -> void:
	_check(absf(actual - expected) <= margin, "%s (%.3f vs %.3f)" % [message, actual, expected])


class MinimumRun extends "res://scripts/augment_run.gd":
	func _roll_quality() -> float:
		return 0.0


func _choose(slot: String, branch: String, path: int) -> bool:
	var id := GameData.get_equipped_skill(slot)
	var run: RUN = MinimumRun.new()
	run.start(CharacterRegistry.get_by_id("char01"), {slot: id})
	var unlock := GameData.get_skill_unlock_level_for_slot(slot)
	var loadout := CharacterSkillDatabase.get_starting_loadout("char01")
	loadout[slot] = id
	for step in range(3):
		run.queue_level(unlock if step == 0 else 7 + 2 * step)
		var picked := false
		for card in run.offers(loadout, GameData.COMBAT_SKILL_UNLOCK_LEVELS, GameData.skill_meta):
			if card["branch"] == branch and int(card["path"]) == (0 if step == 0 else path):
				picked = run.choose(card["id"], loadout)
				break
		if not picked:
			return false
	GameData.augment_run = run
	return true


func _make_enemy(at: Vector3) -> EnemyProbe:
	var enemy := EnemyProbe.new()
	var art := MONSTER.instantiate()
	var model := art.get_node("VisualRoot")
	var collision := art.get_node("CollisionShape3D")
	model.owner = null
	collision.owner = null
	art.remove_child(model)
	art.remove_child(collision)
	enemy.add_child(model)
	enemy.add_child(collision)
	art.free()
	enemy.max_hp = 10000.0
	enemy.move_speed = 0.0
	enemy.attack_range = 0.01
	_stage.add_child(enemy)
	enemy.collision_mask = 32
	enemy.global_position = at
	return enemy


func _reset_player(high_crit: bool) -> void:
	_player.global_position = _origin
	_player.velocity = Vector3.ZERO
	_player.current_hp = _player.max_hp * 0.70
	_player.set("_hp_regen_timer", -10.0)
	_player.skill_shield = 0.0
	_player.skill_shield_timer = 0.0
	_player.survival_shield = 0.0
	_player.augment_timed_buffs.clear()
	_player.stat_manager.set_stat("LUK", 100 if high_crit else 1)


func _test_card(slot: String, branch: String, path: int) -> void:
	_case = "%s/%s/%d" % [slot, branch, path]
	while _player.is_skill_animation_busy():
		await get_tree().process_frame
	if not _choose(slot, branch, path):
		_check(false, "card could not be selected")
		return
	_reset_player(false)
	_player.collision_mask = 32
	var id := GameData.get_equipped_skill(slot)
	var definition := _manager._prepare_skill_definition(id, GameData.skill_meta[id])
	var distance := 1.3
	if slot == "e" and branch != "area":
		distance = float(definition["dash_distance"]) + 1.1
	elif slot == "r" and branch == "focus":
		distance = float(definition["effect_range"]) * 0.43 * float(definition["run_augment"]["quake_distance"])
	var target := _make_enemy(_origin + HEADING * distance)
	target.set_physics_process(slot == "q" and branch == "area")
	target.collision_layer = 0
	var probes: Array[EnemyProbe] = []
	if slot == "q" and branch == "area":
		var candidate := _make_enemy(_origin + HEADING * 3.6)
		candidate.set_physics_process(false)
		candidate.collision_layer = 0
		probes.append(candidate)
	elif slot == "w" and branch == "area" and path == 0:
		var reach := float(definition["effect_range"]) * EFFECT_BASE.HITBOX_VISUAL_SCALE
		var finisher_reach := reach * float(definition["run_augment"]["last_size"])
		for probe_reach in [lerpf(reach, finisher_reach, 0.5), finisher_reach + 0.2]:
			var candidate := _make_enemy(_origin + HEADING * probe_reach)
			candidate.set_physics_process(false)
			candidate.collision_layer = 0
			probes.append(candidate)
	elif slot == "e" and branch == "area":
		var half_width := float(definition["run_augment"].get("trail_width", 1.1)) * EFFECT_BASE.HITBOX_WIDTH_SCALE
		half_width *= EFFECT_BASE.slot_width_scale({"skill_slot": slot})
		for side_offset in [half_width - 0.18, half_width + 0.18]:
			var candidate := _make_enemy(_origin + HEADING * 1.8 + HEADING.cross(Vector3.UP) * side_offset)
			candidate.set_physics_process(false)
			candidate.collision_layer = 0
			probes.append(candidate)
	elif slot == "r" and branch == "focus":
		var radius := float(definition["effect_range"]) * 0.86
		var fx: Dictionary = definition["run_augment"]
		for multiplier in [1.45, 2.65, -1.0]:
			var point := _origin + HEADING * float(multiplier) * radius * float(fx["quake_distance"])
			var candidate := _make_enemy(point)
			candidate.set_physics_process(false)
			candidate.collision_layer = 0
			probes.append(candidate)
	_manager._refresh_enemy_snapshot(1.0)
	_manager.cooldowns[slot] = 0.0
	_manager.ultimate_charge = _manager.get_ultimate_charge_max()
	var before_hp := _player.current_hp
	var result := _manager.cast_skill(slot, target, false)
	_check(result == SKILLS.CastResult.SUCCESS, "cast rejected")
	if result == SKILLS.CastResult.SUCCESS:
		_cast_count += 1
		if branch == "utility" and slot in ["e", "r"]:
			var before_cd := _manager.get_cooldown(slot)
			_player.take_damage(30.0)
			_close(_player.current_hp, before_hp, "active immunity")
			if slot == "e" and path == 1:
				_close(_manager.get_cooldown(slot), before_cd * 0.60, "dash evade refund")
				_player.take_damage(30.0)
				_close(_manager.get_cooldown(slot), before_cd * 0.60, "refund once")
		if not _capture_dir.is_empty() and path == 0:
			var capture_delay := (0.70 if branch == "area" else 0.49) if slot == "q" else 0.32
			if slot == "e":
				capture_delay = 0.49
			if slot == "r":
				capture_delay = 0.35 if branch == "utility" else (1.48 if branch == "focus" else 1.05)
			await get_tree().create_timer(capture_delay).timeout
			await RenderingServer.frame_post_draw
			var screenshot := get_viewport().get_texture().get_image()
			_check(screenshot.save_png(_capture_dir.path_join("%s_%s.png" % [slot, branch])) == OK, "screenshot save failed")
			await get_tree().create_timer(2.15 - capture_delay).timeout
		else:
			await get_tree().create_timer(2.15).timeout
		_check(not target.hits.is_empty(), "no real damage: player %s target %s" % [_player.global_position, target.global_position])
		match slot + branch:
			"qarea":
				_check(not probes[0].hits.is_empty(), "kick collision did not hit second enemy")
			"qfocus":
				if path == 1:
					_close(target.get_augment_debuff("armor"), 0.4, "guard break")
			"qutility":
				_close(_player.get_augment_buff("move"), 0.10 if path == 0 else 0.08, "haste per target")
				var haste := _player.get_node_or_null("ReinaHaste")
				var ring := haste.get_child(0) as MeshInstance3D if haste != null else null
				_check(ring != null and is_equal_approx(ring.scale.x, ring.scale.y), "haste has a circular ground effect")
				if ring != null:
					var material := ring.material_override as ShaderMaterial
					_check(material.get_shader_parameter("tint") == Color("#8deaff"), "haste ring tint is sky blue")
			"wutility":
				var missing := maxf(0.0, target.max_hp - target.current_hp)
				_close(_player.current_hp - before_hp, minf(missing * (0.10 if path == 0 else 0.05),
					_player.max_hp * (0.05 if path == 0 else 0.08)), "lifesteal and cap")
			"warea":
				if path == 0:
					_check(probes[0].hits.size() == 1, "only the last strike should reach the extended edge")
					_check(probes[1].hits.is_empty(), "sweep went beyond the displayed range")
			"earea":
				_check(target.hits.size() == 1, "dash route must hit once")
				_check(probes[0].hits.size() == 1 and probes[1].hits.is_empty(), "dash route must respect the displayed half-width")
				var route: PackedVector3Array = _manager._maria_dash_context["dash_route"]
				_check(route.size() == 2 and route[0].distance_to(_origin) < 0.1, "straight dash should join into one route")
				_close((route[-1] - _origin).slide(Vector3.UP).length(), 4.0, "route ends at actual dash distance", 0.2)
			"rarea":
				_check(target.hits.size() == (1 if path == 0 else 2), "landing and delayed ring")
			"rfocus":
				_check(not probes[0].hits.is_empty() and not probes[1].hits.is_empty(), "separate forward quake hits")
				_check(probes[2].hits.is_empty(), "forward quake leaked behind caster")
			"rutility":
				if path == 1:
					_close(_player.skill_shield / _player.max_hp, 0.18, "landing shield")
	target.queue_free()
	for probe in probes:
		probe.queue_free()
	await get_tree().process_frame
