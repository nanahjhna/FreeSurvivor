extends Node
## Run with --fixed-fps 60. Pass -- capture to save paired battle frames.
const STAGE := preload("res://scenes/stages/stage_grassland.tscn")
const MONSTER := preload("res://scenes/monsters/monster01/monster01.tscn")
const RUN := preload("res://scripts/augment_run.gd")
const MANAGER := preload("res://scenes/skills/skill_manager.gd")
const DIR := "res://docs/skill_screenshots/battle/"
const AIM := Vector3(0.32, 0.0, -0.94742)
# Branch, path, number of distinct damage frames to wait for.
const CASES := {
	"char01": {"q": ["area", 0, 2], "w": ["area", 1, 3], "e": ["area", 0, 2], "r": ["focus", 1, 2]},
	"char02": {"q": ["area", 0, 2], "w": ["utility", 0, 4], "e": ["focus", 0, 1], "r": ["area", 1, 3]},
}
var failures := 0
var capture := false


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	capture = "capture" in OS.get_cmdline_user_args()
	if capture:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	for hero in CASES:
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
		await get_tree().create_timer(1.25).timeout
		var origin := player.global_position
		for slot in CASES[hero]:
			for upgraded in [false, true]:
				await _case(stage, player, manager, origin, hero, slot, upgraded)
		get_tree().current_scene = self
		stage.queue_free()
		await get_tree().process_frame
	print("SKILL_IMPACT_CAPTURE failures=", failures)
	get_tree().quit(0 if failures == 0 else 1)


func _case(stage: Node3D, player: PlayerCharacter, manager: MANAGER, origin: Vector3,
		hero: String, slot: String, upgraded: bool) -> void:
	var spec: Array = CASES[hero][slot]
	var key: String = hero + "_" + slot + ("_" + spec[0] if upgraded else "_base")
	var id := GameData.get_equipped_skill(slot)
	var run := RUN.new()
	var loadout := {slot: id}
	run.start(CharacterRegistry.get_by_id(hero), loadout)
	if upgraded:
		for step in 3:
			run.queue_level(GameData.get_skill_unlock_level_for_slot(slot) if step == 0 else 7 + 2 * step)
			for card in run.offers(loadout, GameData.COMBAT_SKILL_UNLOCK_LEVELS, GameData.skill_meta):
				if card["branch"] == spec[0] and card["path"] == (0 if step == 0 else spec[1]):
					run.choose(card["id"], loadout)
					break
		if run.history.size() != 3:
			_fail(key + " card selection")
			return
	GameData.augment_run = run
	player.global_position = origin
	player.velocity = Vector3.ZERO
	player.current_hp = player.max_hp * 0.6
	player.collision_mask = 32
	player.augment_timed_buffs.clear()
	var probes: Array[BaseMonster] = []
	var spots := [Vector2(2.0, 0), Vector2(4.0, 0.4), Vector2(4.8, -1.8), Vector2(2.8, 2.3), Vector2(-2.1, -1.8)]
	if slot == "e" and hero == "char01":
		spots = [Vector2(5.6, 0), Vector2(2, -0.6), Vector2(6.9, 0.8)]
	if slot == "r" and hero == "char01" and upgraded:
		spots = [Vector2(2.7, 0), Vector2(8, 0.6), Vector2(13, -1)]
	for pos in spots:
		var enemy := MONSTER.instantiate() as BaseMonster
		stage.add_child(enemy)
		enemy.global_position = origin + AIM * pos.x + AIM.cross(Vector3.UP) * pos.y
		enemy.collision_layer = 0
		enemy.collision_mask = 32
		enemy.current_hp = 50000.0
		enemy.max_hp = enemy.current_hp
		enemy.move_speed = 0.0
		enemy.attack_range = 0.01
		probes.append(enemy)
	await get_tree().create_timer(0.45).timeout
	manager._refresh_enemy_snapshot(1.0)
	manager.cooldowns[slot] = 0.0
	manager.ultimate_charge = manager.get_ultimate_charge_max()
	if manager.cast_skill(slot, probes[0], false) != MANAGER.CastResult.SUCCESS:
		_fail(key + " cast rejected")
	var target_frames := int(spec[2]) if upgraded else (3 if slot in ["w", "r"] and not (hero == "char01" and slot == "r") else 1)
	# Sample 36 frames at 15 Hz without stalling the damage-frame counter.
	var sheet: Image
	if capture:
		sheet = Image.create_empty(512 * 6, 448 * 6, false, Image.FORMAT_RGB8)
	var still_at := -1
	var previous := 0.0
	var hits := 0
	for frame in 210:
		await get_tree().process_frame
		var damage := 0.0
		for enemy in probes:
			damage += enemy.max_hp - enemy.current_hp
		if damage > previous:
			hits += 1
			previous = damage
			if hits == target_frames:
				still_at = frame + (1 if key == "char02_e_focus" else 4)
		var sample := frame % 4 == 0 and frame < 144
		if capture and (sample or frame == still_at):
			await RenderingServer.frame_post_draw
			var shot := get_viewport().get_texture().get_image()
			if frame == still_at and shot.save_png(DIR + key + ".png") != OK:
				_fail(key + " save failed")
			if sample:
				shot.convert(Image.FORMAT_RGB8)
				var tile := frame / 4
				var center := shot.get_size() / 2 - Vector2i(0, 32)
				sheet.blit_rect(shot, Rect2i(center - Vector2i(256, 224), Vector2i(512, 448)),
					Vector2i(tile % 6 * 512, tile / 6 * 448))
		if frame >= 143 and not player.is_skill_animation_busy() and not manager._augment_combat.reina.q_followup_pending:
			break
	if capture and sheet.save_jpg(DIR + key + ".jpg", 0.88) != OK:
		_fail(key + " motion sheet save failed")
	if hits < target_frames:
		_fail(key + " damage frames %d < %d" % [hits, target_frames])
	print(key, " damage frames=", hits)
	for enemy in probes:
		enemy.queue_free()
	await get_tree().process_frame


func _fail(message: String) -> void:
	failures += 1
	push_error(message)
