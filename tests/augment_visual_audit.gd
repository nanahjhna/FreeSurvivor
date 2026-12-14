extends "res://tests/skill_impact_capture.gd"
## --fixed-fps 30 --resolution 432x768 -- cards
## Optional slot and hero filters let a single sequence be re-recorded.
const OUT := DIR + "cards/"
const TILE := Vector2i(416, 352)
var results := {}
var args := OS.get_cmdline_user_args()
var selected := {}


class MaximumRun extends "res://scripts/augment_run.gd":
	func _roll_quality() -> float:
		return 1.0


func _run() -> void:
	capture = "cards" in args
	if capture:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for hero in ["char01", "char02"]:
		if ("char01" in args or "char02" in args) and hero not in args:
			continue
		for slot in RUN.COMBAT_SLOTS:
			if args.has("slot") and slot not in args:
				continue
			await _slot(hero, slot)
	if not args.has("slot") and not ("char01" in args or "char02" in args) and selected.size() != 120:
		_fail("Expected 120 different card IDs")
	print("AUGMENT_VISUAL_AUDIT cards=", selected.size(), " failures=", failures)
	get_tree().quit(0 if failures == 0 else 1)


func _slot(hero: String, slot: String) -> void:
	GameData.party_slots.assign([hero])
	GameData._set_character_skill_set(hero)
	GameManager._prepare_battle("stage_1")
	var stage := STAGE.instantiate() as Node3D
	get_tree().root.add_child(stage)
	get_tree().current_scene = stage
	var panel := stage.find_child("BattleAugmentCards", true, false)
	panel._choose_pack_card(panel.current_upgrades[0])
	stage.get_node("MonsterSpawner").process_mode = Node.PROCESS_MODE_DISABLED
	var player := stage.get_node("Player") as PlayerCharacter
	var manager := player.get_node("SkillManager") as MANAGER
	manager.set_auto_battle(false)
	GameData.player_level = 13
	for layer in stage.find_children("*", "CanvasLayer", true, false):
		layer.hide()
	await get_tree().create_timer(1.2).timeout
	var origin := player.global_position
	var key := hero + "_" + slot
	results[key] = []
	await _record(stage, player, manager, origin, hero, slot, "", 0, 0)
	for branch in RUN.BRANCHES:
		for i in range(5):
			await _record(stage, player, manager, origin, hero, slot, branch, [1,2,3,2,3][i], int(i >= 3))
	print("AUDIT ", key, " rows=", results[key].size(), " failures=", failures)
	if capture and results[key].size() == 16:
		var file := FileAccess.open(OUT + key + ".js", FileAccess.WRITE)
		file.store_string("window.battleCards['" + key + "']=" + JSON.stringify(results[key], "\t") + ";\n")
	get_tree().current_scene = self
	stage.queue_free()
	await get_tree().process_frame


func _record(stage: Node3D, player: PlayerCharacter, manager: MANAGER, origin: Vector3,
		hero: String, slot: String, branch: String, tier: int, path: int) -> void:
	var key := hero + "_" + slot
	var id := GameData.get_equipped_skill(slot)
	var run: RUN = MaximumRun.new() if args.has("maximum") else RUN.new()
	var loadout := {slot: id}
	# E marks require the real tier-zero W impact path for their follow-up.
	var registered := loadout.duplicate()
	if slot == "e" and hero == "char02":
		registered["w"] = GameData.get_equipped_skill("w")
	run.start(CharacterRegistry.get_by_id(hero), registered, 20261214)
	var row := {"name": "기본", "description": "", "branch": branch, "tier": tier, "path": path, "id": key + "_base"}
	for step in tier:
		run.queue_level(GameData.get_skill_unlock_level_for_slot(slot) if step == 0 else 7 + 2 * step)
		for card in run.offers(loadout, GameData.COMBAT_SKILL_UNLOCK_LEVELS, GameData.skill_meta):
			if card["branch"] == branch and card["path"] == (0 if step == 0 else path):
				if run.choose(card["id"], loadout):
					for field in ["id", "name", "description"]:
						row[field] = card[field]
				break
	if run.history.size() != tier:
		_fail(key + " card selection")
		return
	if tier > 0:
		selected[row.id] = true
	GameData.augment_run = run
	var fx := run.combat_effects(id)
	var maria := hero == "char01"
	var label := key + " " + str(row.name)
	row.cooldown = run.cooldown(id, 0.0, slot)
	row.fx = fx
	player.global_position = origin
	player.velocity = Vector3.ZERO
	player.current_hp = player.max_hp * (0.19 if fx.has("low_hp_leech") or fx.has("low_hp_heal") else 0.60)
	player.set("_hp_regen_timer", -20.0)
	player.collision_mask = 32
	player.augment_timed_buffs.clear()
	player.skill_shield = 0.0
	player.skill_shield_timer = 0.0
	var probes: Array[BaseMonster] = []
	var spots := [Vector2(2.0,0),Vector2(3.9,0.25),Vector2(4.6,-1.8),Vector2(2.7,2.1),Vector2(-2,-2)]
	if maria and slot == "q":
		spots = [Vector2(1.3,0),Vector2(3.3,0),Vector2(5.4,0),Vector2(7.3,0)]
		if fx.has("move_cap"):
			spots = [Vector2(1.5,0),Vector2(2.6,0.8),Vector2(3.3,-0.8),Vector2(4.8,0.7),Vector2(5.8,-0.8),Vector2(7.0,0.1)]
	elif maria and slot == "e":
		spots = [Vector2(8.4,0),Vector2(2,0.5),Vector2(3.1,-1.45),Vector2(5.6,0.4),Vector2(6.8,-0.6)]
	elif fx.has("quake_distance"):
		var gap := float(fx["quake_distance"])
		spots = [Vector2(3.0,0),Vector2(9.0 * gap,0.6),Vector2(16.2 * gap,-1)]
	elif fx.has("dash_scale"):
		spots = [Vector2(9,0),Vector2(7,0.6),Vector2(6,-0.65)]
	elif fx.has("hunt_range"):
		spots = [Vector2(2,0),Vector2(5.6,2.0),Vector2(3,-1.5),Vector2(4.6,-0.1)]
	elif fx.has("leaps"):
		spots.append(Vector2(5.4,0.15))
	elif fx.has("combo_blast"):
		spots = [Vector2(2,0),Vector2(3,0.4),Vector2(5.0,-1.8),Vector2(2.5,2.7),Vector2(-1.4,-1.9)]
	for pos in spots:
		var enemy := MONSTER.instantiate() as BaseMonster
		stage.add_child(enemy)
		enemy.global_position = origin + AIM * pos.x + AIM.cross(Vector3.UP) * pos.y
		enemy.collision_layer = 0
		enemy.collision_mask = 32
		enemy.max_hp = 50000.0
		enemy.current_hp = enemy.max_hp
		enemy.move_speed = 0.0
		enemy.attack_range = 0.01
		probes.append(enemy)
	if fx.has("boss_bonus") or fx.has("last_boss"):
		probes[0].add_to_group("elite")
	if fx.has("move_extend"):
		probes[0].current_hp = 1.0
	if fx.has("hunt_range"):
		probes[1].current_hp = 1.0 if fx.has("hunt_extend") else 500.0
	await get_tree().create_timer(0.38).timeout
	manager._refresh_enemy_snapshot(1.0)
	manager.cooldowns[slot] = 0.0
	manager.ultimate_charge = manager.get_ultimate_charge_max()
	var before := player.current_hp
	var prev := _hp(probes)
	var markers: Array[int] = []
	var status := {}
	var follow := fx.has("mark_combo")
	var long_clip := follow or fx.has("blade_return") or fx.has("move_time") or fx.has("post_guard") or fx.has("shield") or (maria and branch == "focus" and path == 1)
	var observation_time := 4.8 if long_clip else 2.4
	if not maria and slot == "r":
		observation_time = 3.6
	elif maria and slot in ["w", "r"]:
		observation_time = maxf(3.6, observation_time)
	var stride := ceili(observation_time / (36.0 * maxf(get_process_delta_time(), 0.001)))
	var sheet: Image
	if capture:
		sheet = Image.create_empty(TILE.x * 6, TILE.y * 6, false, Image.FORMAT_RGB8)
	var cast := manager.cast_skill(slot, probes[0], false)
	if cast != MANAGER.CastResult.SUCCESS:
		_fail(label + " cast rejected %s state=%s busy=%s level=%s" % [cast, GameManager.current_state, player.is_skill_animation_busy(), GameData.player_level])
		for enemy in probes:
			enemy.queue_free()
		return
	var peak_move := 0.0
	var shield := 0.0
	var blocked := 0
	for frame in range(stride * 36):
		await get_tree().process_frame
		if fx.has("immune") and frame in [3, 10, 17, 24] or fx.has("dash_immune") and frame == 2:
			var hp := player.current_hp
			var cd := manager.get_cooldown(slot)
			player.take_damage(10.0)
			if hp == player.current_hp:
				blocked += 1
				if fx.has("evade_refund") and cd > 0.0:
					status["refund"] = snappedf(1.0 - manager.get_cooldown(slot) / cd, 0.01)
		if follow and not player.is_skill_animation_busy() and is_instance_valid(probes[0]):
			manager.cooldowns["w"] = 0.0
			if manager.cast_skill("w", probes[0], false) == MANAGER.CastResult.SUCCESS:
				follow = false
		if player.has_node("SwordReady"):
			status["ready"] = true
		var hp_total := _hp(probes)
		if hp_total < prev:
			markers.append(frame)
		prev = hp_total
		peak_move = maxf(peak_move, player.get_augment_buff("move"))
		shield = maxf(shield, player.skill_shield)
		if player.get_augment_buff("guard") > 0:
			status["guard"] = player.get_augment_buff("guard")
		if is_instance_valid(probes[0]):
			for kind in ["armor","slow","stun","reina_mark_hits"]:
				var value := probes[0].get_augment_debuff(kind)
				if value > 0:
					status[kind] = value
		if capture and frame % stride == 0:
			await RenderingServer.frame_post_draw
			var shot := get_viewport().get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			var corner := (shot.get_size() - TILE) / 2 - Vector2i(0,24)
			var tile := frame / stride
			sheet.blit_rect(shot, Rect2i(corner, TILE), Vector2i(tile % 6 * TILE.x, tile / 6 * TILE.y))
	for wait_frame in 120:
		if not player.is_skill_animation_busy() and not manager._augment_combat.reina.q_followup_pending:
			break
		await get_tree().process_frame
	var healed := player.current_hp - before
	if healed > 0.001:
		status["heal"] = snappedf(healed, 0.01)
	if peak_move > 0:
		status["move"] = peak_move
	if shield > 0:
		status["shield"] = shield / player.max_hp
	if blocked > 0:
		status["blocked"] = blocked
	if fx.has("evade_charge"):
		status["charge"] = manager.get_ultimate_charge()
	if maria and slot in ["w", "e"] and branch == "focus" and path == 1 and not status.has("ready"):
		_fail(label + " no cooldown cue")
	if fx.has("mark_combo") and int(status.get("reina_mark_hits", 0)) < 2:
		_fail(label + " second mark hit missing")
	if fx.has("blade_return") and markers.size() < 4:
		_fail(label + " return pass missing")
	if markers.is_empty() or follow:
		_fail(label + " missing impact or followup")
	for kind in ["armor","slow","stun","shield"]:
		if fx.has(kind) and not status.has(kind):
			_fail(label + " no " + kind)
	if fx.has("post_guard") and not status.has("guard") or fx.has("evade_refund") and not status.has("refund"):
		_fail(label + " protection")
	if (fx.has("heal") or fx.has("lifesteal")) and healed <= 0 or (fx.has("move") or fx.has("move_cap")) and peak_move <= 0:
		_fail(label + " recovery")
	if fx.has("spin_hits") and markers.size() != int(fx["spin_hits"]) or fx.has("rapid") and markers.size() != 3 + int(fx["rapid"]):
		_fail(label + " combo " + str(markers))
	if fx.has("leaps") and markers.size() < 1 + int(fx["leaps"]) + int(fx.has("hunt_extend")) or fx.has("repeat") and markers.size() < int(fx["repeat"]):
		_fail(label + " kick " + str(markers))
	if fx.has("aftershock") and markers.size() < 2 or fx.has("quake_distance") and markers.size() < 3:
		_fail(label + " quake " + str(markers))
	row.hits = markers
	row.status = status
	row.stride = stride
	row.file = key + "_" + str(results[key].size()) + ".jpg"
	if capture and sheet.save_jpg(OUT + row.file, 0.79) != OK:
		_fail(label + " sheet")
	results[key].append(row)
	for enemy in probes:
		if is_instance_valid(enemy):
			enemy.queue_free()
	await get_tree().process_frame


func _hp(probes: Array[BaseMonster]) -> float:
	var total := 0.0
	for enemy in probes:
		if is_instance_valid(enemy):
			total += maxf(enemy.current_hp, 0.0)
	return total
