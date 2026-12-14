extends Node

const STAGE := preload("res://scenes/stages/stage_grassland.tscn")
const RUN_SCRIPT := preload("res://scripts/augment_run.gd")
const CARD_PACK := preload("res://scripts/resources/augment_card_pack.gd")
const ROLLS := preload("res://scripts/augment_effect_rolls.gd")
const SKILLS := preload("res://scenes/skills/skill_manager.gd")
const SKILL_RANGE := preload("res://scripts/skill_range.gd")
const PLAYER_CAMERA := preload("res://scenes/player/player_camera.gd")
const AUGMENT_PREVIEW := preload("res://scripts/augment_preview.gd")
var _errors: Array[String] = []
var _ids: Dictionary = {}


class MaximumRun extends "res://scripts/augment_run.gd":
	func _roll_quality() -> float:
		return 1.0

class HitProbe extends BaseMonster:
	var skill_hits: Dictionary = {}
	var kick_position := Vector3.INF
	var kick_clock := -1.0
	var ultimate_clocks: Array[float] = []
	var unlocked_ultimate_hits := 0
	var unzoomed_ultimate_hits := 0

	func take_damage(amount: float, is_crit: bool = false, source: String = "other"):
		skill_hits[source] = int(skill_hits.get(source, 0)) + 1
		if source in [GameData.get_equipped_skill("q"), GameData.get_equipped_skill("r")]:
			var actor := get_tree().get_first_node_in_group("player") as PlayerCharacter
			if actor != null:
				kick_position = actor.global_position
				kick_clock = actor.model_animation_player.current_animation_position
		if source in [GameData.get_equipped_skill("q"), GameData.get_equipped_skill("r")]:
			var actor := get_tree().get_first_node_in_group("player") as PlayerCharacter
			if actor != null:
				ultimate_clocks.append(actor.model_animation_player.current_animation_position)
				if source == GameData.get_equipped_skill("r") and actor.is_skill_animation_busy():
					if not actor.is_skill_movement_locked():
						unlocked_ultimate_hits += 1
					if actor.camera_node == null or not bool(actor.camera_node.get("_ultimate_zoom_active")):
						unzoomed_ultimate_hits += 1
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
		_check_roll_snapshots(hero)
		for branch in CARD_PACK.BRANCHES:
			for path in range(2):
				_check_branch_pack(hero, branch, path)
	_check_skill_range_scaling()
	_check_ultimate_camera_motion()
	_check_reina_slot_data()
	_check(_ids.size() == 120, "마리아 60장·레이나 60장 ID 검증 실패")
	_check_saved_result()
	await _check_stage()
	await get_tree().process_frame
	if _errors.is_empty():
		print("CHARACTER_AUGMENT_TEST_OK")
	get_tree().quit(0 if _errors.is_empty() else 1)


func _check_skill_range_scaling() -> void:
	_check(is_equal_approx(SKILL_RANGE.multiplier(0.0, 0.0), 1.38), "기본 스킬 범위에 20% 증가가 적용되지 않음")
	var manager := SKILLS.new()
	var definition := {
		"range": 5.0,
		"cast_type": "wave",
		"dash_distance": 4.0,
		"run_augment": {"hunt_range": 7.0},
	}
	var effective: Dictionary = manager._apply_skill_evolution(definition, "")
	var run_augment: Dictionary = effective.get("run_augment", {})
	_check(is_equal_approx(float(effective.get("dash_distance", 0.0)), 4.8),
		"스킬 돌진 거리에 20% 증가가 적용되지 않음")
	_check(is_equal_approx(float(run_augment.get("hunt_range", 0.0)), 8.4),
		"증강 탐색 거리에 20% 증가가 적용되지 않음")
	_check(is_equal_approx(float(definition["dash_distance"]), 4.0)
		and is_equal_approx(float(definition["run_augment"]["hunt_range"]), 7.0),
		"스킬 원본 거리 데이터가 변경됨")
	var preview_range := AUGMENT_PREVIEW._preview_skill_range(definition, "", 0.0)
	var runtime_range := float(definition["range"]) * manager._get_skill_range_multiplier(definition)
	_check(is_equal_approx(preview_range, runtime_range), "스킬 범위 미리보기와 전투 계산이 다름")


func _check_ultimate_camera_motion() -> void:
	var camera := PLAYER_CAMERA.new()
	var focus := Node3D.new()
	camera.follow_target = focus
	camera.fov = camera.quarter_view_fov
	camera.quarter_distance = 18.0
	camera.back_distance = 7.5
	camera._target_quarter_distance = camera.quarter_distance
	camera._target_back_distance = camera.back_distance
	var quarter_distance_base := camera.quarter_distance
	var shoulder_distance_base := camera.back_distance
	var quarter_elevation_base := camera.quarter_elevation_degrees
	var shoulder_elevation_base := camera.back_elevation_degrees
	var fov_base := camera.fov
	camera.set_ultimate_zoom(true)
	_check(is_equal_approx(camera._ultimate_camera_distance(
			camera.quarter_distance, camera._ultimate_return_quarter_distance
		), quarter_distance_base)
		and is_equal_approx(camera._ultimate_camera_distance(
			camera.back_distance, camera._ultimate_return_back_distance
		), shoulder_distance_base),
		"R 카메라 연출 시작 시 설정 거리를 보존하지 않음")
	_check(is_equal_approx(camera._target_quarter_distance, quarter_distance_base)
		and is_equal_approx(camera._target_back_distance, shoulder_distance_base),
		"R 카메라 연출이 설정한 복귀 거리나 저장 대상을 변경함")
	camera._ultimate_zoom_elapsed = PLAYER_CAMERA.ULTIMATE_CAMERA_ZOOM_OUT_DURATION
	var quarter_peak := camera._ultimate_camera_distance(
		camera.quarter_distance, camera._ultimate_return_quarter_distance
	)
	var shoulder_peak := camera._ultimate_camera_distance(
		camera.back_distance, camera._ultimate_return_back_distance
	)
	_check(is_equal_approx(quarter_peak, 50.0) and is_equal_approx(shoulder_peak, 50.0),
		"R 카메라가 두 시점에서 50m까지 줌아웃하지 않음")
	camera._ultimate_zoom_elapsed += PLAYER_CAMERA.ULTIMATE_CAMERA_RETURN_DURATION * 0.5
	var quarter_middle := camera._ultimate_camera_distance(
		camera.quarter_distance, camera._ultimate_return_quarter_distance
	)
	var shoulder_middle := camera._ultimate_camera_distance(
		camera.back_distance, camera._ultimate_return_back_distance
	)
	_check(quarter_middle > quarter_distance_base and quarter_middle < quarter_peak
		and shoulder_middle > shoulder_distance_base and shoulder_middle < shoulder_peak,
		"R 카메라가 설정 거리로 점진적으로 복귀하지 않음")
	camera.set_ultimate_zoom(true)
	_check(is_equal_approx(camera._ultimate_camera_distance(
			camera.quarter_distance, camera._ultimate_return_quarter_distance
		), quarter_middle),
		"연쇄 R 시작이 진행 중인 카메라 줌을 초기화함")
	camera.set_ultimate_zoom(false)
	_check(not camera._ultimate_zoom_active and camera._ultimate_camera_weight() > 0.0,
		"R 애니메이션 종료 시 카메라가 부드러운 줌 복귀를 생략함")
	camera._ultimate_zoom_elapsed = (
		PLAYER_CAMERA.ULTIMATE_CAMERA_ZOOM_OUT_DURATION
		+ PLAYER_CAMERA.ULTIMATE_CAMERA_RETURN_DURATION
	)
	_check(is_equal_approx(camera._ultimate_camera_distance(
			camera.quarter_distance, camera._ultimate_return_quarter_distance
		), quarter_distance_base)
		and is_equal_approx(camera._ultimate_camera_distance(
			camera.back_distance, camera._ultimate_return_back_distance
		), shoulder_distance_base),
		"R 카메라 연출 종료 후 두 시점의 설정 거리로 복귀하지 않음")
	_check(is_equal_approx(camera.quarter_elevation_degrees, quarter_elevation_base)
		and is_equal_approx(camera.back_elevation_degrees, shoulder_elevation_base)
		and is_equal_approx(camera.fov, fov_base),
		"R 카메라 줌 연출이 설정한 각도나 FOV를 변경함")
	camera.free()
	focus.free()


func _check_branch_pack(hero: CharacterData, branch: String, path: int) -> void:
	var run := RUN_SCRIPT.new()
	var loadout := CharacterSkillDatabase.get_starting_loadout(hero.id)
	var meta := CharacterSkillDatabase.get_skill_set(hero.id)
	run.start(hero, loadout, 20261214)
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
		for key in selected["effective_min"]:
			var adjusted: Variant = selected["effects"][key]
			var minimum: Variant = selected["effective_min"][key]
			var maximum: Variant = selected["effective_max"][key]
			_check(float(adjusted) >= minf(float(minimum), float(maximum)) - 0.00001 and
				float(adjusted) <= maxf(float(minimum), float(maximum)) + 0.00001, "%s 적용 수치 범위 %s" % [selected["id"], key])
			if key in ROLLS.COUNTS:
				_check(adjusted is int, "%s 정수형 효과 %s" % [selected["id"], key])
		_check(run.choose(selected["id"], loadout, selected["instance_id"]), "확정 카드 선택")
		var used := run.combat_effects(selected["skill_id"])
		for key in selected["effects"]:
			_check(used[key] == selected["effects"][key], "%s 표시·전투 수치 일치 %s" % [selected["id"], key])
		_check(not run.choose(selected["id"], loadout), "마리아 카드 중복 방지")
		_ids[selected["id"]] = true
	_check(run.all_evolved() and run.pending_levels.is_empty(), "Lv.23 진화 완료, Lv.25 카드 없음")
	var q := str(loadout["q"])
	var base_effects := run.combat_effects(q)
	run.awakened = true
	_check(is_equal_approx(float(run.definition(q, {})["range"]), float(run.pack.get("skills")["q"]["range"])), "각성이 Q 기본 범위를 변경함")
	if hero.id == "char01" and branch == "utility":
		var effects := run.combat_effects(q)
		_check(is_equal_approx(float(effects["move_per_hit"]), float(base_effects["move_per_hit"]) * 1.2), "각성 이동속도 +20%")
		_check(int(effects["move_cap"]) == int(base_effects["move_cap"]), "각성이 정수 중첩 수를 변경함")
		_check(is_equal_approx(float(run.combat_effects(q)["move_per_hit"]), float(effects["move_per_hit"])), "각성 중복 적용")
	if hero.id == "char02" and branch == "area":
		_check(run.pack.get("skills")["r"]["area"][0]["effects"]["leaps"] is int,
			"레이나 R 도약 횟수가 정수형이 아님")


func _check_roll_snapshots(hero: CharacterData) -> void:
	var loadout := CharacterSkillDatabase.get_starting_loadout(hero.id)
	var meta := CharacterSkillDatabase.get_skill_set(hero.id)
	var levels := GameData.COMBAT_SKILL_UNLOCK_LEVELS
	var run := RUN_SCRIPT.new()
	run.start(hero, loadout, 20261214)
	run.queue_level(1)
	var offers := run.offers(loadout, levels, meta)
	if offers.is_empty():
		_check(false, "랜덤 수치 검사 후보 누락")
		return
	_check(offers == run.offers(loadout, levels, meta), "후보 재조회가 품질을 바꿈")
	var other := RUN_SCRIPT.new()
	other.start(hero, loadout, 20261215)
	other.queue_level(1)
	var different := other.offers(loadout, levels, meta)
	_check(float(offers[0]["quality"]) != float(different[0]["quality"]), "런 시드가 카드 품질에 반영되지 않음")
	other.start(hero, loadout, 20261214)
	var json: Dictionary = JSON.parse_string(JSON.stringify(run.snapshot(), "", true, true))
	_check(other.restore(json), "증강 런 복원 실패")
	_check(other.offers(loadout, levels, meta)[0]["instance_id"] == offers[0]["instance_id"], "복원된 후보 ID가 바뀜")
	_check(is_equal_approx(other.offers(loadout, levels, meta)[0]["quality"], offers[0]["quality"]), "복원된 품질이 바뀜")
	if hero.id == "char01":
		_check(other.offers(loadout, levels, meta)[0]["effects"]["domino"] is int, "복원된 횟수가 정수가 아님")
	else:
		_check(other.pack.get("skills")["r"]["area"][0]["effects"]["leaps"] is int, "레이나 도약 횟수가 정수형이 아님")
	var rerolled := run.reroll_offers(loadout, levels, meta)
	_check(rerolled == other.reroll_offers(loadout, levels, meta), "복원 후 RNG 상태 불일치")
	_check(rerolled[0]["instance_id"] != offers[0]["instance_id"], "리롤이 기존 인스턴스를 재사용")
	_check(not run.choose(offers[0]["id"], loadout, offers[0]["instance_id"]), "리롤 전의 카드가 선택됨")
	_check(run.choose(rerolled[0]["id"], loadout, rerolled[0]["instance_id"]), "리롤된 카드 선택 실패")
	_check(run.result_cards()[0]["effects"] == rerolled[0]["effects"], "정산에서 뽑힌 수치가 바뀜")
	var legacy := RUN_SCRIPT.legacy_result_cards(run.pack, run.history)
	_check(legacy[0]["effects"] == run.pack.skills["q"]["area"][0]["effects"], "이전 카드 기록의 최저값 복원")
	for slot in run.pack.skills:
		for branch in CARD_PACK.BRANCHES:
			for card in run.pack.skills[slot][branch]:
				for key in card["roll_max"]:
					var minimum: Variant = card["effects"][key]
					var maximum: Variant = card["roll_max"][key]
					_check(ROLLS.roll(key, minimum, maximum, 0.0) == minimum, "최저 품질 %s/%s" % [card["name"], key])
					var middle: Variant = ROLLS.roll(key, minimum, maximum, 0.5)
					_check(float(middle) >= minf(float(minimum), float(maximum)) - 0.00001 and
						float(middle) <= maxf(float(minimum), float(maximum)) + 0.00001, "중간 품질 %s/%s" % [card["name"], key])
					_check(is_equal_approx(ROLLS.roll(key, minimum, maximum, 1.0), float(maximum)), "최고 품질 %s/%s" % [card["name"], key])
	_check([ROLLS.grade(0.0), ROLLS.grade(0.25), ROLLS.grade(0.55), ROLLS.grade(0.8), ROLLS.grade(0.95)] ==
		[0, 1, 2, 3, 4], "품질 등급 경계")
	_check(ROLLS.stronger("dash_time_scale", 0.7, 0.8, []) == 0.7, "낮을수록 강한 수치 유지")
	_check(ROLLS.stronger("fan_angle", 0.88, 0.28, ["fan_angle"]) == 0.28, "집중 분기 각도 교체")
	_check(ROLLS.stronger("heal_cap", 0.072, 0.06, []) == 0.072, "이전 단계의 높은 수치 유지")
	_check(ROLLS.roll("blades", 3, 5, 0.5) == 5, "중앙 칼날을 포함하는 홀수 생성")


func _check_saved_result() -> void:
	var id := "char01_q_area_1_0"
	var legacy := {"hero_id": "char01", "cards_earned": [id]}
	GameData._apply_runtime_state({"class_id": "char01", "last_battle_result": legacy})
	var previous: Array = GameData.last_battle_result.get("augment_cards", [])
	_check(previous.size() == 1 and previous[0]["effects"].get("domino") == 1,
		"ID만 있는 저장 정산을 기존 최저 수치로 읽어야 함")
	var current := {
		"hero_id": "char01", "cards_earned": [id], "augment_seed": "942736812907654321",
		"augment_cards": [{"instance_id": "saved", "id": id, "quality": 0.9, "grade": 3,
			"effects": {"domino": 2}, "selected": true}],
	}
	var data: Dictionary = JSON.parse_string(JSON.stringify({"class_id": "char01", "last_battle_result": current}))
	GameData._apply_runtime_state(data)
	var recovered: Array = GameData.last_battle_result.get("augment_cards", [])
	_check(recovered.size() == 1 and recovered[0]["instance_id"] == "saved"
		and recovered[0]["effects"]["domino"] is int and recovered[0]["effects"]["domino"] == 2,
		"정산 로드 시 확정 수치와 인스턴스 ID 보존")
	_check(GameData.last_battle_result["augment_seed"] == current["augment_seed"], "정산 시드의 문자열 정밀도 보존")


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
	_check(str(panel.current_upgrades[0]["name"]) == "폭렬권", "레이나 Q 첫 카드 이름 또는 순서 오류")
	var char02_pack: Dictionary = GameData.augment_run.pack.get("skills")
	_check(not char02_pack["q"].has("dash_distance") and not char02_pack["q"].has("dash_duration"),
		"레이나 Q가 시전 중 전진 대시를 사용함")
	_check(is_equal_approx(float(char02_pack["q"].get("range", 0.0)), 4.0)
		and is_equal_approx(float(char02_pack["q"]["area"][0]["effects"]["combo_blast"]), 4.8),
		"레이나 Q 초기 사거리·폭발 범위 확대값")
	var q_impact_times: PackedFloat32Array = char02_pack["q"].get("impact_times", PackedFloat32Array())
	_check(q_impact_times.size() == 3 and is_equal_approx(q_impact_times[0], 2.05)
		and is_equal_approx(q_impact_times[1], 2.35) and is_equal_approx(q_impact_times[2], 2.9),
		"레이나 Q 연속 타격 시점 오류")
	_check(char02_pack["r"].get("impact_times", PackedFloat32Array()).is_empty(), "레이나 R 도약 트리에 Q 타격 시점이 남음")
	var first_offer: Dictionary = panel.current_upgrades[0].duplicate(true)
	panel._show_pack_offers()
	_check(first_offer == panel.current_upgrades[0], "정지 상태에서 카드 UI 갱신 중 수치가 변경됨")
	_check(panel._pack_effect_text(first_offer).contains(
	ROLLS.format_value("combo_blast", first_offer["effects"]["combo_blast"])), "카드 UI에 확정 폭발 반경이 없음")
	var player := stage.get_node("Player") as PlayerCharacter
	var manager := player.get_node("SkillManager")
	var spawner := stage.get_node("MonsterSpawner")
	spawner.set_process(false)
	manager.set_auto_battle(false)
	manager.cooldowns["q"] = 2.0
	panel._choose_pack_card(panel.current_upgrades[0])
	_check(is_equal_approx(manager.get_cooldown("q"), 10.0 / 3.0), "쿨타임 진행률 유지 실패")
	await get_tree().process_frame
	_check(not get_tree().paused, "Lv.1 선택 후 전투 복귀 실패")
	var animation := player.model_animation_player
	_check(animation.get_animation(player.model_clips["KickSpin"]).length > 0.75, "레이나 E의 타격 시점이 클립 범위를 벗어남")
	_check(animation.get_animation(player.model_clips["InsideCrescent"]).length > 2.9, "레이나 Q의 마지막 타격이 클립 범위를 벗어남")
	_check(animation.get_animation(player.model_clips["FlyingKick"]).length > 1.02, "레이나 R의 마지막 타격이 클립 범위를 벗어남")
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
				"player": player.global_position, "width": blade["width"], "targets": manager.get_augment_enemy_snapshot().size(),
				"clock": player.model_animation_player.current_animation_position}
	stage.child_entered_tree.disconnect(record_vfx)
	_check(casts.size() == 1, "진공 참격의 실제 초승달 투사체 개수")
	_check(absf(float(launch_state.get("clock", 0.0)) - 0.75) < 0.06, "레이나 E 투사체의 실제 발사 시간")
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
	_check(enemy.skill_hits.get(GameData.get_equipped_skill("w"), 0) == int(GameData.augment_run.combat_effects(GameData.get_equipped_skill("w"))["spin_hits"]), "회전 가속 확정 수치와 실제 타격 횟수 불일치")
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
	manager.cooldowns["r"] = 0.0
	manager.ultimate_charge = manager.get_ultimate_charge_max()
	_check(manager.try_cast("r", enemy), "연쇄 도약 시전 실패")
	await get_tree().create_timer(2.0).timeout
	var r_id := GameData.get_equipped_skill("r")
	_check(enemy.skill_hits.get(r_id, 0) == 1 and chain_enemy.skill_hits.get(r_id, 0) == 1, "연쇄 도약의 서로 다른 두 대상 타격")
	chain_enemy.free()
	await _check_crowded_leaps(stage, player, manager, enemy)
	await _check_reina_return_and_immunity(player, manager, enemy)
	await _check_maximum_casts(stage, player, manager, enemy)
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
		boss.global_position = player_origin + toward_center.slide(Vector3.UP).normalized() * 6.2
		var q_direction := (boss.global_position - player.global_position).slide(Vector3.UP).normalized()
		var q_side := q_direction.cross(Vector3.UP).normalized()
		var wide_probe := HitProbe.new()
		wide_probe.name = "ReinaQWideHitProbe"
		var wide_probe_model := Node3D.new()
		wide_probe_model.name = "VisualRoot"
		wide_probe.add_child(wide_probe_model)
		stage.add_child(wide_probe)
		wide_probe.set_physics_process(false)
		wide_probe.max_hp = 5000.0
		wide_probe.current_hp = 5000.0
		wide_probe.global_position = player.global_position + q_direction * 4.6 + q_side * 4.9
		var inside_probe := HitProbe.new()
		inside_probe.name = "ReinaQInsideConeProbe"
		var inside_probe_model := Node3D.new()
		inside_probe_model.name = "VisualRoot"
		inside_probe.add_child(inside_probe_model)
		stage.add_child(inside_probe)
		inside_probe.set_physics_process(false)
		inside_probe.max_hp = 5000.0
		inside_probe.current_hp = 5000.0
		inside_probe.global_position = player.global_position + q_direction * 3.4 + q_side * 0.2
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
		var finish_deadline := _skill_finish_deadline(player)
		while player.is_skill_animation_busy() and finish_deadline.time_left > 0.0:
			await get_tree().process_frame
		_check(GameData.battle_damage_by_source.has(GameData.get_equipped_skill("r")), "레이나 R의 실제 타격 기록 누락")
		manager.cooldowns["q"] = 0.0
		var q_cast_origin := player.global_position
		q_direction = (boss.global_position - q_cast_origin).slide(Vector3.UP).normalized()
		q_side = q_direction.cross(Vector3.UP).normalized()
		wide_probe.global_position = q_cast_origin + q_direction * 4.6 + q_side * 4.9
		inside_probe.global_position = q_cast_origin + q_direction * 3.4 + q_side * 0.2
		manager._refresh_enemy_snapshot(1.0)
		var q_run_state: Dictionary = GameData.augment_run.get_state(GameData.get_equipped_skill("q"))
		var q_run_effects: Dictionary = q_run_state.get("effects", {})
		var original_q_blast := float(q_run_effects.get("combo_blast", 0.0))
		# Isolate the forward fan from the separate circular finisher for this geometry check.
		q_run_effects["combo_blast"] = 0.1
		player.set_auto_move_direction(-q_side * 0.12)
		_check(manager.try_cast("q", boss), "Q 폭렬권 시전 실패")
		var q_samples := 0
		var q_movement_allowed := true
		var q_playback_fast := false
		var q_error := 0.0
		var last_charge_pose := 0.0
		finish_deadline = _skill_finish_deadline(player)
		while player.is_skill_animation_busy() and finish_deadline.time_left > 0.0:
			await get_tree().process_frame
			if player.is_skill_animation_busy():
				q_movement_allowed = q_movement_allowed and not player.is_skill_movement_locked() and not player.is_skill_dashing()
				q_playback_fast = q_playback_fast or player.model_animation_player.speed_scale >= 2.15
			var charge := stage.get_node_or_null("ReinaFinisherCharge") as Node3D
			if charge != null and charge.visible:
				q_samples += 1
				var pose := player.model_animation_player.current_animation_position
				last_charge_pose = maxf(last_charge_pose, pose)
				q_error = maxf(q_error, charge.global_position.distance_to(_posed_tip(player, "ball_r")))
		_check(q_samples >= 2 and q_error < 0.12, "Q 응축광이 마무리 발끝에서 분리됨: %.3f" % q_error)
		await get_tree().process_frame
		var leftover_charge := stage.get_node_or_null("ReinaFinisherCharge") as Node3D
		_check(last_charge_pose > 2.5 and (leftover_charge == null or not leftover_charge.visible),
			"Q의 응축광이 실제 마무리 타격에 맞춰 정리되지 않음")
		player.set_auto_move_direction(Vector3.ZERO)
		var q_horizontal_delta := (player.global_position - q_cast_origin).slide(Vector3.UP).length()
		_check(q_movement_allowed and q_horizontal_delta > 0.2,
			"Q 무빙샷 시전 중 이동이 막힘: delta=%.3f allowed=%s" % [q_horizontal_delta, str(q_movement_allowed)])
		_check(q_playback_fast, "레이나 Q 빠른 재생 배율이 적용되지 않음")
		_check(inside_probe.skill_hits.get(GameData.get_equipped_skill("q"), 0) > 0,
			"레이나 Q가 축소된 부채꼴 안쪽 적에게 닿지 않음")
		_check(wide_probe.skill_hits.get(GameData.get_equipped_skill("q"), 0) == 0,
			"레이나 Q가 축소된 부채꼴 바깥쪽 적에게 닿음")
		q_run_effects["combo_blast"] = original_q_blast
		wide_probe.free()
		inside_probe.free()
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


func _check_maximum_casts(stage: Node3D, player: PlayerCharacter, manager: SKILLS, enemy: HitProbe) -> void:
	var original = GameData.augment_run
	var original_cooldowns := manager.cooldowns.duplicate()
	var best := MaximumRun.new()
	var hero := CharacterRegistry.get_by_id("char02")
	var loadout := GameData.skill_loadout
	best.start(hero, loadout, 1)
	for choice in [["e", 5, 0], ["r", 7, 0], ["e", 9, 0], ["e", 11, 0], ["r", 13, 0], ["r", 15, 0]]:
		best.queue_level(choice[1])
		for card in best.offers(loadout, GameData.COMBAT_SKILL_UNLOCK_LEVELS, GameData.skill_meta):
			if card["slot"] == choice[0] and card["branch"] == "focus" and card["path"] == choice[2]:
				_check(best.choose(card["id"], loadout, card["instance_id"]), "최대 품질 카드 선택")
				break
	GameData.augment_run = best
	best.awakened = true
	enemy.global_position = player.global_position + Vector3.FORWARD * 2.0
	enemy.current_hp = enemy.max_hp
	manager._refresh_enemy_snapshot(1.0)
	manager.cooldowns["e"] = 0.0
	var blade_count := [0]
	var track_blades := func(node: Node):
		if str(node.name).begins_with("ReinaWindBlade"):
			blade_count[0] += 1
	stage.child_entered_tree.connect(track_blades)
	_check(manager.try_cast("e", enemy), "최대 칼날 실제 시전")
	await _skill_finish_deadline(player).timeout
	stage.child_entered_tree.disconnect(track_blades)
	_check(blade_count[0] == 9, "최대 품질 칼날 9발이 모두 생성되어야 함")
	var q_id := GameData.get_equipped_skill("q")
	var q_state: Dictionary = best.get_state(q_id)
	var q_cards: Array = best.pack.get("skills")["q"]["focus"]
	var q_fx: Dictionary = q_cards[0]["effects"].duplicate()
	q_fx.merge(q_cards[1]["effects"], true)
	q_fx.merge(q_cards[2]["effects"], true)
	q_state.merge({"tier": 3, "branch": "focus", "path": 0, "effects": q_fx}, true)
	manager.cooldowns["q"] = 0.0
	enemy.skill_hits.erase(q_id)
	enemy.ultimate_clocks.clear()
	enemy.current_hp = enemy.max_hp
	_check(manager.try_cast("q", enemy), "최대 연타 실제 시전")
	await _skill_finish_deadline(player).timeout
	_check(enemy.skill_hits.get(q_id, 0) == 10, "기본 Q 3타와 최대 증강 연타 7회가 실제 적용되어야 함")
	_check(enemy.ultimate_clocks.size() == 10, "최대 Q 연타의 개별 애니메이션 큐")
	if enemy.ultimate_clocks.size() == 10:
		_check(absf(enemy.ultimate_clocks[0] - 2.05) < 0.06 and absf(enemy.ultimate_clocks[1] - 2.35) < 0.06
			and absf(enemy.ultimate_clocks[-1] - 2.9) < 0.06, "레이나 Q 실제 주요 타격 시각")
		_check(enemy.ultimate_clocks[-1] < 3.2, "마지막 Q 타격이 클립 종료 전에 실행되어야 함")
	GameData.augment_run = original
	manager.cooldowns.assign(original_cooldowns)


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
	var r_id := GameData.get_equipped_skill("r")
	var state: Dictionary = GameData.augment_run.get_state(r_id)
	var saved := state.duplicate(true)
	var cards: Array = GameData.augment_run.pack.get("skills")["r"]["area"]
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
		manager.cooldowns["r"] = 0.0
		manager.ultimate_charge = manager.get_ultimate_charge_max()
		_check(manager.try_cast("r", primary), "R %d단계 연쇄 시전" % tier)
		await get_tree().create_timer(1.9).timeout
		for index in targets.size():
			var probe := targets[index]
			var expected := 1 if index <= tier else 0
			_check(int(probe.skill_hits.get(r_id, 0)) == expected, "R %d단계 대상 %d의 실제 타격 수" % [tier, index])
			if expected > 0:
				_check(probe.kick_clock >= 0.45 and probe.kick_clock <= 0.56,
				"R %d단계 대상 %d 타격 시점의 발차기 클립이 범위를 벗어남 (%.3f)" % [tier, index, probe.kick_clock])
				if index > 0:
					var movement := probe.kick_position - targets[index - 1].kick_position
					_check(movement.slide(Vector3.UP).length() > 0.4, "R %d단계 %d차 도약의 수평 이동 누락" % [tier, index])
		_check(player.get_collision_mask_value(2), "연쇄 도약 종료 후 적 충돌 복구")
		for probe in targets:
			_check(probe.unlocked_ultimate_hits == 0 and probe.unzoomed_ultimate_hits == 0,
				"R 도약 후속타 중 이동 잠금 또는 필살 카메라 줌이 풀림")
	for index in range(1, targets.size()):
		targets[index].free()
	var repeats: Array = GameData.augment_run.pack.get("skills")["r"]["focus"]
	var repeat_fx: Dictionary = repeats[0]["effects"].duplicate()
	repeat_fx.merge(repeats[1]["effects"], true)
	repeat_fx.merge(repeats[2]["effects"], true)
	state.merge({"tier": 3, "branch": "focus", "path": 0, "effects": repeat_fx}, true)
	player.global_position = origin
	primary.global_position = origin + positions[0]
	primary.skill_hits.clear()
	manager._refresh_enemy_snapshot(1.0)
	manager.cooldowns["r"] = 0.0
	manager.ultimate_charge = manager.get_ultimate_charge_max()
	_check(manager.try_cast("r", primary), "천공 연격 시전")
	await get_tree().create_timer(1.75).timeout
	_check(int(primary.skill_hits.get(r_id, 0)) == 3 and primary.kick_clock >= 0.45 and primary.kick_clock < 0.54,
		"천공 연격의 같은 대상 3타와 마무리 발차기 클립")
	_check(primary.unlocked_ultimate_hits == 0 and primary.unzoomed_ultimate_hits == 0,
		"R 반복 발차기 중 이동 잠금 또는 필살 카메라 줌이 풀림")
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

	var q_id := GameData.get_equipped_skill("q")
	var q_state: Dictionary = GameData.augment_run.get_state(q_id)
	var saved_q := q_state.duplicate(true)
	var utility: Array = pack_skills["q"]["utility"]
	var q_fx: Dictionary = utility[0]["effects"].duplicate()
	q_fx.merge(utility[3]["effects"], true)
	q_fx.merge(utility[4]["effects"], true)
	q_state.merge({"tier": 3, "branch": "utility", "path": 1, "effects": q_fx}, true)
	manager.cooldowns["q"] = 0.0
	manager.ultimate_charge = 0.0
	_check(manager.try_cast("q", enemy), "Q 무아지경 시전")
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
	manager.cooldowns["q"] = 0.0
	q_state.merge(saved_q, true)


func _skill_finish_deadline(player: PlayerCharacter) -> SceneTreeTimer:
	var animation := player.model_animation_player
	var playback_rate := maxf(absf(animation.get_playing_speed()), 0.01)
	return get_tree().create_timer(animation.current_animation_length / playback_rate + 0.5, false)


func _check_reina_slot_data() -> void:
	var character := CharacterRegistry.get_by_id("char02")
	_check(character != null and is_equal_approx(character.base_hp, 190.0)
		and is_equal_approx(character.base_atk, 35.0) and is_equal_approx(character.base_def, 17.0),
		"레이나 초반 HP/ATK/DEF 강화값")
	var q_skill: SkillData
	var r_skill: SkillData
	for skill: SkillData in character.skills:
		if skill.slot_key == "q":
			q_skill = skill
		elif skill.slot_key == "r":
			r_skill = skill
	_check(q_skill != null and is_equal_approx(q_skill.cooldown, 6.0)
		and is_equal_approx(q_skill.damage_ratio, 4.2) and is_equal_approx(q_skill.cooldown_step, 0.5)
		and is_equal_approx(q_skill.damage_step, 0.55) and q_skill.unlock_level == 7,
		"레이나 Q 교환 쿨타임·피해·단계·리소스 해금 레벨")
	_check(r_skill != null and is_equal_approx(r_skill.cooldown, 4.0)
		and is_equal_approx(r_skill.damage_ratio, 1.8) and is_equal_approx(r_skill.cooldown_step, 0.12)
		and is_equal_approx(r_skill.damage_step, 0.22) and r_skill.unlock_level == 1,
		"레이나 R 교환 쿨타임·피해·단계·리소스 해금 레벨")
	_check(q_skill != null and r_skill != null and is_equal_approx(q_skill.range, 9.0)
		and is_equal_approx(r_skill.range, 9.0), "레이나 Q/R 사거리 변경됨")
	_check(r_skill != null and r_skill.manual_ultimate and r_skill.cast_type == "burst"
		and r_skill.auto_role == "ultimate" and r_skill.auto_min_targets == 6,
		"레이나 R 필살·자동 시전 설정 변경됨")
