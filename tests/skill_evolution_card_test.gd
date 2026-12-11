extends Node

const REINA_HIT := preload("res://scenes/skills/reina_branch_hit.gd")

class Target extends Node3D:
	var is_dead := false
	var total := 0.0
	func take_damage(amount: float, _critical: bool) -> void:
		total += amount

var failures: Array[String] = []

func _ready() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error("SKILL_EVOLUTION_CARD_TEST: " + message)

func _run() -> void:
	var manager := preload("res://scenes/skills/skill_manager.gd").new()
	for hero in ["char01", "char02"]:
		GameData.party_slots.assign([hero])
		GameData.leader_index = 0
		GameData._set_character_skill_set(hero)
		for slot in CharacterSkillDatabase.COMBAT_SLOTS:
			for branch_index in 3:
				for ending_index in 2:
					GameData.begin_survival_run()
					GameData.player_level = 7
					var initial := SurvivalCardDatabase._get_slot_evolution_offers(slot)
					_check(initial.size() == 1 and initial[0].tree_step == "1", "기본 강화 카드 누락")
					GameData.apply_upgrade(initial[0])
					var branches := SurvivalCardDatabase._get_slot_evolution_offers(slot)
					_check(branches.size() == 3, "세 스타일 카드가 필요함")
					var branch: Dictionary = branches[branch_index]
					GameData.apply_upgrade(branch)
					var finals := SurvivalCardDatabase._get_slot_evolution_offers(slot)
					_check(finals.size() == 2 and finals.all(func(card: Dictionary) -> bool: return card.branch == branch.branch), "선택 분기의 두 특화 카드가 필요함")
					var final_card: Dictionary = finals[ending_index]
					_check(SurvivalCardDatabase.get_card(final_card.id).tree_step == final_card.tree_step, "특화 카드 ID 조회 실패")
					GameData.apply_upgrade(final_card)
					var id := str(final_card.skill_id)
					var original: Dictionary = GameData.skill_meta[id]
					var evolved: Dictionary = manager._apply_skill_evolution(original, id)
					_check(evolved.animation_key == original.animation_key and evolved.skill_alternate == (ending_index == 1), "원래 모션 또는 특화 연결 실패")
					_check(SurvivalCardDatabase._get_slot_evolution_offers(slot).is_empty(), "완성 스킬의 카드가 다시 나옴")
	manager.free()
	_check_reina_hit_patterns()
	_check_maria_hit_patterns()
	if failures.is_empty():
		print("SKILL_EVOLUTION_CARD_TEST_OK")
		get_tree().quit(0)
	else:
		print("SKILL_EVOLUTION_CARD_TEST_FAILED: ", failures)
		get_tree().quit(1)

func _check_maria_hit_patterns() -> void:
	var caster := Node3D.new()
	add_child(caster)
	var hit := preload("res://scenes/skills/maria_branch_hit.gd").new()
	caster.add_child(hit)
	var near := _target(Vector3(0, 0, -2))
	var far := _target(Vector3(0, 0, -7))
	var side := _target(Vector3(2.2, 0, -2))
	var definition := {"maria_branch": "repel", "effect_range": 6.0, "resolved_damage": 10.0, "skill_evolution_stage": 2}
	var chain := {"hits": {}, "origin": Vector3.ZERO}
	hit.strike(caster, Vector3.FORWARD, definition, chain)
	_check(near.total > 0 and side.total > 0 and far.total == 0, "밀어차기의 넓고 짧은 판정 실패")
	definition["maria_branch"] = "longkick"
	var side_before := side.total
	hit.strike(caster, Vector3.FORWARD, definition, chain)
	_check(far.total > 10 and side.total == side_before, "직선 충격의 좁은 폭 또는 끝거리 피해 실패")
	definition["maria_branch"] = "focuscut"
	chain = {"hits": {}, "origin": Vector3.ZERO}
	for beat in 3:
		definition["effect_sequence_index"] = beat
		hit.strike(caster, Vector3.FORWARD, definition, chain)
	_check(int(chain.hits.get(near.get_instance_id(), 0)) == 3 and chain.hits.size() == 1, "집중 검격 대상 고정 실패")
	definition["effect_sequence_index"] = 0
	definition["maria_branch"] = "trailcut"
	caster.position = Vector3(0, 0, -4)
	var near_before := near.total
	var far_before := far.total
	hit.strike(caster, Vector3.FORWARD, definition, chain)
	_check(near.total > near_before and far.total == far_before, "돌진 궤적이 실제 이동 거리를 벗어남")
	definition["maria_branch"] = "shockring"
	caster.position = Vector3.ZERO
	var middle := _target(Vector3(0, 0, 3))
	var outer := _target(Vector3(0, 0, 5))
	hit.strike(caster, Vector3.FORWARD, definition, chain)
	_check(middle.total > 0 and outer.total == 0, "첫 외곽 충격파 범위 실패")
	definition["effect_sequence_index"] = 1
	hit.strike(caster, Vector3.FORWARD, definition, chain)
	_check(outer.total > 0 and middle.total == 10.0, "두 번째 충격파는 첫 고리 바깥만 타격해야 함")
	caster.free()
	for target in [near, far, side, middle, outer]:
		target.free()

func _check_reina_hit_patterns() -> void:
	var caster := Node3D.new()
	add_child(caster)
	var effect := REINA_HIT.new()
	caster.add_child(effect)
	var front := _target(Vector3(0, 0, -2))
	var far := _target(Vector3(0, 0, -5))
	var rear := _target(Vector3(0, 0, 2))
	var definition := {"reina_branch": "chase", "effect_range": 6.0, "resolved_damage": 10.0, "skill_evolution_stage": 2}
	var chain := {"hits": {}, "origin": Vector3.ZERO}
	for beat in 3:
		definition["effect_sequence_index"] = beat
		effect.strike(caster, Vector3.FORWARD, definition, chain)
	_check(front.total == 30.0 and far.total == 0.0, "추격이 첫 대상에만 세 번 피해를 줘야 함")
	definition["reina_branch"] = "edge"
	definition["effect_sequence_index"] = 0
	effect.strike(caster, Vector3.FORWARD, definition, chain)
	_check(far.total > front.total - 30.0 and rear.total == 0.0, "끝거리 피해가 전방 바깥쪽에서 더 커야 함")
	definition["reina_branch"] = "backsweep"
	effect.strike(caster, Vector3.FORWARD, definition, chain)
	definition["effect_sequence_index"] = 1
	effect.strike(caster, Vector3.FORWARD, definition, chain)
	_check(rear.total > 0.0, "가까운 적 명중 후 되차기가 뒤쪽 적을 타격해야 함")
	caster.position = Vector3(10, 0, 0)
	var moved := _target(Vector3(10, 0, -1))
	definition["effect_sequence_index"] = 0
	definition["reina_branch"] = "center"
	var before := front.total
	effect.strike(caster, Vector3.FORWARD, definition, chain)
	_check(moved.total == 0.0 and front.total > before, "중심 회전 판정은 시전 위치에 남아야 함")
	definition["reina_branch"] = "moving"
	effect.strike(caster, Vector3.FORWARD, definition, chain)
	_check(moved.total > 0.0, "이동 회전 판정은 현재 위치를 따라야 함")
	caster.position = Vector3.ZERO
	chain = {"hits": {}, "origin": Vector3.ZERO}
	definition["reina_branch"] = "focus"
	var front_before := front.total
	var far_before := far.total
	for beat in 4:
		definition["effect_sequence_index"] = beat
		effect.strike(caster, Vector3.FORWARD, definition, chain)
	_check(front.total - front_before == 40.0 and far.total == far_before, "집중 연타가 첫 대상에게만 피해를 줘야 함")
	definition["reina_branch"] = "entry"
	definition["effect_sequence_index"] = 0
	effect.strike(caster, Vector3.FORWARD, definition, chain)
	var rear_before := rear.total
	caster.position = Vector3(10, 0, 0)
	definition["effect_sequence_index"] = 1
	effect.strike(caster, Vector3.FORWARD, definition, chain)
	_check(rear.total > rear_before, "돌입 막타는 착지점 주변의 적을 타격해야 함")
	caster.free()
	for target in [front, far, rear, moved]:
		target.free()

func _target(position: Vector3) -> Target:
	var target := Target.new()
	add_child(target)
	target.position = position
	target.add_to_group("enemies")
	return target
