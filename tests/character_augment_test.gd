extends Node

const STAGE := preload("res://scenes/stages/stage_grassland.tscn")
const RUN_SCRIPT := preload("res://scripts/augment_run.gd")
const CARD_PACK := preload("res://scripts/resources/augment_card_pack.gd")
const SKILLS := preload("res://scenes/skills/skill_manager.gd")
var _errors: Array[String] = []
var _ids: Dictionary = {}

class HitProbe extends BaseMonster:
	var skill_hits: Dictionary = {}
	var kick_position := Vector3.INF
	var kick_clock := -1.0

	func take_damage(amount: float, is_crit: bool = false, source: String = "other"):
		skill_hits[source] = int(skill_hits.get(source, 0)) + 1
		if source == "char02_fireball" or source == "char02_flying_kick":
			var actor := get_tree().get_first_node_in_group("player") as PlayerCharacter
			if actor != null:
				kick_position = actor.global_position
				kick_clock = actor.model_animation_player.current_animation_position
		super.take_damage(amount, is_crit, source)


func _ready() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_errors.append(message)
		push_error(message)


func _run() -> void:
	for id in ["char01", "char02"]:
		var hero := CharacterRegistry.get_by_id(id)
		if hero == null:
			_check(false, "%s 누락" % id)
			continue
		for branch in CARD_PACK.BRANCHES:
			for path in range(2):
				_check_branch_pack(hero, branch, path)
	_check(_ids.size() == 120, "마리아 60장·레이나 60장 ID 검증 실패")
	await _check_stage()
	await get_tree().process_frame
	if _errors.is_empty():
		print("CHARACTER_AUGMENT_TEST_OK")
	get_tree().quit(0 if _errors.is_empty() else 1)


func _check_branch_pack(hero: CharacterData, branch: String, path: int) -> void:
	var run := RUN_SCRIPT.new()
	var loadout := CharacterSkillDatabase.get_starting_loadout(hero.id)
	var meta := CharacterSkillDatabase.get_skill_set(hero.id)
	run.start(hero, loadout)
	_check(run.battle_level_cap() == 25, "%s 카드팩과 최대 레벨" % hero.id)
	for level in range(1, 27, 2):
		run.queue_level(level)
	for index in range(12):
		var cards := run.offers(loadout, GameData.COMBAT_SKILL_UNLOCK_LEVELS, meta)
		var selected := {}
		for card in cards:
			if card["branch"] == branch and int(card["path"]) == (0 if index < 4 else path):
				selected = card
				break
		if selected.is_empty():
			_check(false, "마리아 분기 후보 누락")
			return
		if index == 4:
			_check(cards.size() == 8, "Lv.9 QWER의 A/B 선택지 보존")
		_check(selected["level"] == index * 2 + 1, "마리아 홀수 레벨 순서")
		_check(run.choose(selected["id"], loadout), "마리아 카드 선택")
		_check(not run.choose(selected["id"], loadout), "마리아 카드 중복 방지")
		_ids[selected["id"]] = true
	_check(run.all_evolved() and run.pending_levels.is_empty(), "Lv.23 진화 완료, Lv.25 카드 없음")
	run.awakened = true
	var q := str(loadout["q"])
	_check(is_equal_approx(float(run.definition(q, {})["range"]), float(run.pack.get("skills")["q"]["range"])), "각성이 Q 기본 범위를 변경함")
	if hero.id == "char01" and branch == "utility":
		var effects := run.combat_effects(q)
		_check(is_equal_approx(float(effects["move_per_hit"]), 0.12 if path == 0 else 0.096), "각성 이동속도 +20%")
		_check(int(effects["move_cap"]) == (6 if path == 0 else 5), "각성이 정수 중첩 수를 변경함")
		_check(is_equal_approx(float(run.combat_effects(q)["move_per_hit"]), float(effects["move_per_hit"])), "각성 중복 적용")
	if hero.id == "char02" and branch == "area":
		_check(int(run.combat_effects(q)["leaps"]) == (3 if path == 0 else 1), "각성이 레이나 도약 횟수를 변경함")


func _check_stage() -> void:
	GameData.party_slots.assign(["char02"])
	GameData._set_character_skill_set("char02")
	GameManager._prepare_battle("stage_1")
	var stage := STAGE.instantiate()
	get_tree().root.add_child(stage)
	get_tree().current_scene = stage
	var panel := stage.find_child("BattleAugmentCards", true, false) as CanvasLayer
	if panel == null or not panel.visible:
		_check(false, "실제 스테이지의 Lv.1 카드 미표시")
		return
	_check(get_tree().paused and GameManager.battle_time == 0.0, "첫 카드 선택 전에 전투 시작")
	_check(str(panel.current_upgrades[0]["name"]) == "연쇄 도약", "레이나 카드 이름 또는 순서 오류")
	var player := stage.get_node("Player") as PlayerCharacter
	var manager := player.get_node("SkillManager")
	var spawner := stage.get_node("MonsterSpawner")
	spawner.set_process(false)
	manager.set_auto_battle(false)
	manager.cooldowns["q"] = 2.0
	panel._choose_pack_card(panel.current_upgrades[0])
	_check(is_equal_approx(manager.get_cooldown("q"), 2.5), "쿨타임 진행률 유지 실패")
	await get_tree().process_frame
	_check(not get_tree().paused, "Lv.1 선택 후 전투 복귀 실패")
	var amount := 0
	for level in range(1, 9):
		amount += GameData.get_survival_xp_to_next_level(level)
	player.gain_xp(amount)
	for level in [3, 5, 7, 9]:
		if panel.current_upgrades.is_empty():
			_check(false, "Lv.%d 단계 카드 누락" % level)
			return
		_check(panel.current_upgrades[0]["level"] == level, "실제 팝업의 대기열 순서 오류")
		var selected: Dictionary = panel.current_upgrades[0]
		if level == 3:
			for offer in panel.current_upgrades:
				if offer["name"] == "회전 가속":
					selected = offer
		panel._choose_pack_card(selected)
	await get_tree().process_frame
	var enemy := HitProbe.new()
	var model := Node3D.new()
	model.name = "VisualRoot"
	enemy.add_child(model)
	stage.add_child(enemy)
	enemy.set_physics_process(false)
	enemy.position = player.position + Vector3.FORWARD * 2.0
	enemy.current_hp = 5000
	enemy.max_hp = 5000
	manager._refresh_enemy_snapshot(1.0)
	manager.cooldowns["e"] = 0.0
	var casts: Array[StringName] = []
	var record_vfx := func(node: Node):
		if str(node.name).begins_with("ReinaWindBlade"):
			casts.append(node.name)
	stage.child_entered_tree.connect(record_vfx)
	_check(manager.try_cast("e", enemy), "진공 참격 실제 시전 실패")
	var launch_state := {}
	var e_samples := 0
	var e_error := 0.0
	var blade_deadline := get_tree().create_timer(2.75, false)
	while blade_deadline.time_left > 0.0:
		await get_tree().process_frame
		var flash := stage.get_node_or_null("ReinaFootFlash") as Node3D
		if flash != null:
			e_samples += 1
			e_error = maxf(e_error, flash.global_position.distance_to(_posed_tip(player, "ball_r")))
		var active_blades: Array[Dictionary] = manager._augment_combat.reina.blades
		if launch_state.is_empty() and not active_blades.is_empty():
			var blade := active_blades[0]
			launch_state = {"origin": blade["origin"], "heading": blade["heading"], "enemy": enemy.global_position,
				"player": player.global_position, "width": blade["width"], "targets": manager.get_augment_enemy_snapshot().size()}
	stage.child_entered_tree.disconnect(record_vfx)
	_check(casts.size() == 1, "진공 참격의 실제 초승달 투사체 개수")
	_check(e_samples >= 2 and e_error < 0.12, "E 발끝 접촉광이 발의 움직임에서 분리됨: %.3f" % e_error)
	_check(enemy.current_hp < 5000.0, "적에게 진공 참격 피해 미적용 %s" % [launch_state])
	_check(enemy.skill_hits.get(GameData.get_equipped_skill("e"), 0) == 1, "관통 칼날이 같은 적을 중복 타격")
	_check(GameData.battle_damage_by_source.has(GameData.get_equipped_skill("e")), "캐릭터별 스킬 피해 기록 미반영")
	var e_finish_deadline := get_tree().create_timer(4.0, false)
	while player.is_skill_animation_busy() and e_finish_deadline.time_left > 0.0:
		await get_tree().process_frame
	manager.cooldowns["w"] = 0.0
	_check(manager.try_cast("w", enemy), "회전 가속 시전 실패")
	await get_tree().create_timer(3.5).timeout
	_check(enemy.skill_hits.get(GameData.get_equipped_skill("w"), 0) == 6, "회전 가속 실제 6타 불일치")
	var chain_enemy := HitProbe.new()
	var chain_model := Node3D.new()
	chain_model.name = "VisualRoot"
	chain_enemy.add_child(chain_model)
	stage.add_child(chain_enemy)
	chain_enemy.set_physics_process(false)
	chain_enemy.global_position = enemy.global_position + Vector3.RIGHT * 2.7
	chain_enemy.max_hp = 5000
	chain_enemy.current_hp = 5000
	manager._refresh_enemy_snapshot(1.0)
	manager.cooldowns["q"] = 0.0
	_check(manager.try_cast("q", enemy), "연쇄 도약 시전 실패")
	await get_tree().create_timer(2.0).timeout
	var q_id := GameData.get_equipped_skill("q")
	_check(enemy.skill_hits.get(q_id, 0) == 1 and chain_enemy.skill_hits.get(q_id, 0) == 1, "연쇄 도약의 서로 다른 두 대상 타격")
	chain_enemy.free()
	await _check_crowded_leaps(stage, player, manager, enemy)
	await _check_reina_return_and_immunity(player, manager, enemy)
	enemy.free()
	GameManager.battle_time = 180.0
	spawner.player = player
	spawner._process(0.0)
	var boss := stage.get("_boss_arena_boss") as BaseMonster
	if boss == null:
		_check(false, "180초에 보스·자기장 생성 실패")
	else:
		boss.set_physics_process(false)
		var player_origin := player.global_position
		var toward_center: Vector3 = stage.get("_boss_arena_center") - player_origin
		boss.global_position = player_origin + toward_center.slide(Vector3.UP).normalized() * 2.0
		manager._refresh_enemy_snapshot(1.0)
		for slot in ["q", "w", "e"]:
			manager.set_skill_auto_enabled(slot, false)
		var previous_attack_speed := GameData.attack_speed_mult
		GameData.attack_speed_mult *= 0.65
		var auto_r := {"casts": 0, "charge": -1.0}
		var on_auto_cast := func(slot: String):
			if slot == "r":
				auto_r.casts += 1
				auto_r.charge = manager.get_ultimate_charge()
		manager.skill_auto_cast.connect(on_auto_cast)
		manager.ultimate_charge = 100.0
		manager.set_auto_battle(true)
		var auto_deadline := get_tree().create_timer(1.0, false)
		while auto_r.casts == 0 and auto_deadline.time_left > 0.0:
			await get_tree().process_frame
		manager.set_auto_battle(false)
		manager.skill_auto_cast.disconnect(on_auto_cast)
		GameData.attack_speed_mult = previous_attack_speed
		_check(auto_r.casts == 1, "보스 한 마리에게 광역 R 자동 시전 실패")
		_check(is_zero_approx(auto_r.charge), "R 실제 자동 시전 시 게이지가 0이 아님")
		var r_samples := 0
		var r_error := 0.0
		var last_charge_pose := 0.0
		var charge_after_impact := false
		var finish_deadline := _skill_finish_deadline(player)
		while player.is_skill_animation_busy() and finish_deadline.time_left > 0.0:
			await get_tree().process_frame
			var charge := stage.get_node_or_null("ReinaFinisherCharge") as Node3D
			if charge != null and charge.visible:
				r_samples += 1
				var pose := player.model_animation_player.current_animation_position
				last_charge_pose = maxf(last_charge_pose, pose)
				charge_after_impact = charge_after_impact or pose > 1.49
				r_error = maxf(r_error, charge.global_position.distance_to(_posed_tip(player, "hand_l", "middle_01_l")))
		_check(r_samples >= 2 and r_error < 0.12, "R 응축광이 마무리 주먹에서 분리됨: %.3f" % r_error)
		_check(last_charge_pose > 1.37 and not charge_after_impact, "느린 R의 응축광이 실제 마무리 타격과 맞지 않음")
		_check(GameData.battle_damage_by_source.has(GameData.get_equipped_skill("r")), "레이나 R의 실제 타격 기록 누락")
		var xp := 0
		for level in range(9, 11):
			xp += GameData.get_survival_xp_to_next_level(level)
		player.gain_xp(xp)
		_check(get_tree().paused and panel.current_upgrades[0].get("level", 0) == 11, "보스전 중 증강 선택 미표시")
		panel._choose_pack_card(panel.current_upgrades[0])
		await get_tree().process_frame
		var sound := GameAudio.ASSIGNED_FEEDBACK_SOUND
		manager._spawn_skill_sound(sound)
		var playing_audio := manager.get_child(-1) as AudioStreamPlayer
		var cast_id: int = manager._augment_cast_id
		_check(playing_audio != null and playing_audio.playing, "전투 중 스킬 음원 재생 누락")
		boss.take_damage(boss.max_hp * 2.0, false, "test")
		var samples: Array[AudioStream] = [sound]
		manager._spawn_skill_sounds(samples, cast_id)
		_check(manager.get_child(-1) == playing_audio, "결과 화면에서 예약된 시전 음원이 재생됨")
		_check(GameManager.current_state == GameManager.GameState.BOSS_DECISION and GameData.augment_run.pack != null, "보스 처치 후 연장 선택 또는 증강 런 보존 실패")
		_check(is_equal_approx(GameManager.boss_reward_multiplier, 2.0), "연장 보스 보상 2배 미적용")
		GameManager.continue_boss_chain()
		_check(GameManager.current_state == GameManager.GameState.PLAYING and not get_tree().paused, "보스 처치 후 전투 연장 실패")
		_check(GameData.augment_run.pack != null, "연장 후 증강 런 초기화됨")
	get_tree().current_scene = self
	stage.queue_free()


func _posed_tip(player: PlayerCharacter, bone_name: String, tip_name := "") -> Vector3:
	var rigs := player.character_model.find_children("*", "Skeleton3D", true, false)
	if rigs.is_empty():
		return Vector3.INF
	var rig := rigs[0] as Skeleton3D
	var bone := rig.find_bone(bone_name)
	if bone < 0:
		return Vector3.INF
	var point := rig.get_bone_global_pose(bone).origin
	var tip := rig.find_bone(tip_name) if not tip_name.is_empty() else -1
	if tip >= 0:
		point = point.lerp(rig.get_bone_global_pose(tip).origin, 0.72)
	return rig.to_global(point)


func _check_crowded_leaps(stage: Node3D, player: PlayerCharacter, manager: SKILLS, primary: HitProbe) -> void:
	var q_id := GameData.get_equipped_skill("q")
	var state: Dictionary = GameData.augment_run.get_state(q_id)
	var saved := state.duplicate(true)
	var cards: Array = GameData.augment_run.pack.get("skills")["q"]["area"]
	var origin := player.global_position
	var positions := [Vector3(0, 0, -1.7), Vector3(0.38, 0, -2.8), Vector3(0.70, 0, -3.9), Vector3(-0.2, 0, -4.9)]
	var targets: Array[HitProbe] = [primary]
	for index in range(1, positions.size()):
		var probe := HitProbe.new()
		var model := Node3D.new()
		model.name = "VisualRoot"
		probe.add_child(model)
		var collider := CollisionShape3D.new()
		collider.shape = CapsuleShape3D.new()
		collider.position.y = 0.6
		probe.add_child(collider)
		stage.add_child(probe)
		probe.set_physics_process(false)
		probe.collision_layer = 2
		targets.append(probe)
	for tier in [2, 3]:
		var fx: Dictionary = cards[0]["effects"].duplicate()
		fx.merge(cards[1]["effects"], true)
		if tier == 3:
			fx.merge(cards[2]["effects"], true)
		state.merge({"tier": tier, "branch": "area", "path": 0, "effects": fx}, true)
		player.global_position = origin
		player.velocity = Vector3.ZERO
		for index in targets.size():
			var probe := targets[index]
			probe.global_position = origin + positions[index]
			probe.max_hp = 100000
			probe.current_hp = 100000
			probe.skill_hits.clear()
			probe.kick_clock = -1.0
		manager._refresh_enemy_snapshot(1.0)
		manager.cooldowns["q"] = 0.0
		_check(manager.try_cast("q", primary), "Q %d단계 연쇄 시전" % tier)
		await get_tree().create_timer(1.9).timeout
		for index in targets.size():
			var probe := targets[index]
			var expected := 1 if index <= tier else 0
			_check(int(probe.skill_hits.get(q_id, 0)) == expected, "Q %d단계 대상 %d의 실제 타격 수" % [tier, index])
			if expected > 0:
				_check(probe.kick_clock >= 0.45 and probe.kick_clock < 0.54, "Q 후속 타격 때 발차기 클립이 재생되지 않음")
				if index > 0:
					var movement := probe.kick_position - targets[index - 1].kick_position
					_check(movement.slide(Vector3.UP).length() > 0.4, "Q %d단계 %d차 도약의 수평 이동 누락" % [tier, index])
		_check(player.get_collision_mask_value(2), "연쇄 도약 종료 후 적 충돌 복구")
	for index in range(1, targets.size()):
		targets[index].free()
	var repeats: Array = GameData.augment_run.pack.get("skills")["q"]["focus"]
	var repeat_fx: Dictionary = repeats[0]["effects"].duplicate()
	repeat_fx.merge(repeats[1]["effects"], true)
	repeat_fx.merge(repeats[2]["effects"], true)
	state.merge({"tier": 3, "branch": "focus", "path": 0, "effects": repeat_fx}, true)
	player.global_position = origin
	primary.global_position = origin + positions[0]
	primary.skill_hits.clear()
	manager._refresh_enemy_snapshot(1.0)
	manager.cooldowns["q"] = 0.0
	_check(manager.try_cast("q", primary), "천공 연격 시전")
	await get_tree().create_timer(1.75).timeout
	_check(int(primary.skill_hits.get(q_id, 0)) == 3 and primary.kick_clock >= 0.45 and primary.kick_clock < 0.54,
		"천공 연격의 같은 대상 3타와 마무리 발차기 클립")
	state.merge(saved, true)


func _check_reina_return_and_immunity(player: PlayerCharacter, manager: SKILLS, enemy: HitProbe) -> void:
	var pack_skills: Dictionary = GameData.augment_run.pack.get("skills")
	var e_id := GameData.get_equipped_skill("e")
	var e_state: Dictionary = GameData.augment_run.get_state(e_id)
	var saved_e := e_state.duplicate(true)
	var returning: Array = pack_skills["e"]["area"]
	var e_fx: Dictionary = returning[0]["effects"].duplicate()
	e_fx.merge(returning[3]["effects"], true)
	e_fx.merge(returning[4]["effects"], true)
	e_state.merge({"tier": 3, "branch": "area", "path": 1, "effects": e_fx}, true)
	enemy.global_position = player.global_position + Vector3.FORWARD * 2.0
	enemy.skill_hits[e_id] = 0
	manager._refresh_enemy_snapshot(1.0)
	manager.cooldowns["e"] = 0.0
	_check(manager.try_cast("e", enemy), "왕복 크레센트 시전")
	await get_tree().create_timer(3.4).timeout
	_check(enemy.skill_hits.get(e_id, 0) == 2, "왕복 크레센트는 방향마다 한 번만 타격")
	e_state.merge(saved_e, true)

	var r_id := GameData.get_equipped_skill("r")
	var r_state: Dictionary = GameData.augment_run.get_state(r_id)
	var saved_r := r_state.duplicate(true)
	var utility: Array = pack_skills["r"]["utility"]
	var r_fx: Dictionary = utility[0]["effects"].duplicate()
	r_fx.merge(utility[3]["effects"], true)
	r_fx.merge(utility[4]["effects"], true)
	r_state.merge({"tier": 3, "branch": "utility", "path": 1, "effects": r_fx}, true)
	manager.cooldowns["r"] = 0.0
	manager.ultimate_charge = 100.0
	_check(manager.try_cast("r", enemy), "무아지경 시전")
	var hp := player.current_hp
	for index in 5:
		player.take_damage(10.0)
	_check(is_equal_approx(player.current_hp, hp), "무아지경의 실제 피해 면역")
	_check(is_equal_approx(float(manager._augment_combat.reina.protected_cast.get("charge_return", 0.0)), 24.0), "게이지 반환 상한")
	var deadline := _skill_finish_deadline(player)
	while player.is_skill_animation_busy() and deadline.time_left > 0.0:
		_check(bool(player.augment_cast_protection.get("immune", false)), "필살기 동작이 끝나기 전에 면역 해제")
		await get_tree().process_frame
	_check(not player.is_skill_animation_busy(), "레이나 R 동작 종료 시점 초과")
	_check(manager.get_ultimate_charge() >= 24.0 and not player.augment_cast_protection.has("immune"), "면역 해제와 게이지 반환")
	_check(manager._augment_combat.reina.protected_cast.is_empty(), "종료 후 반격 상태가 남아 있음")
	manager.cooldowns["r"] = 0.0
	r_state.merge(saved_r, true)


func _skill_finish_deadline(player: PlayerCharacter) -> SceneTreeTimer:
	var animation := player.model_animation_player
	var playback_rate := maxf(absf(animation.get_playing_speed()), 0.01)
	return get_tree().create_timer(animation.current_animation_length / playback_rate + 0.5, false)
