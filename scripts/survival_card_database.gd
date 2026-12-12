class_name SurvivalCardDatabase
extends RefCounted

# Survival-only run upgrades offered on odd-numbered combat level-ups.
# Fields: original number, name, rarity, short effect, bonus key, value.
const CARD_ROWS: Array = [
	["001", "전투 본능", "일반", "모든 피해 +8%", "damage", 0.08],
	["002", "강철의 일격", "일반", "물리 피해 +12%", "physical_damage", 0.12],
	["003", "마력 증폭", "일반", "마법 피해 +12%", "magic_damage", 0.12],
	["004", "급소 포착", "일반", "치명타 확률 +5%p", "crit_chance", 0.05],
	["005", "치명적 일격", "희귀", "치명타 피해 +30%", "crit_damage", 0.30],
	["006", "연속 타격", "희귀", "기본 공격 15% 확률로 추가 공격", "extra_attack", 0.15], # legacy: not offered in active-skill combat
	["007", "처형자", "희귀", "HP 30% 이하 적에게 피해 +25%", "execute_damage", 0.25],
	["008", "거인 사냥꾼", "희귀", "보스 피해 +20%", "boss_damage", 0.20],
	["009", "광전사의 분노", "영웅", "내 HP 50% 이하일 때 피해 +35%", "low_hp_damage", 0.35],
	["010", "파괴의 화신", "전설", "모든 피해 +30%, 받는 피해 +15%", "damage_reckless", 0.30],
	["011", "신속한 손놀림", "일반", "스킬 시전 속도 +10%", "attack_speed", 0.10],
	["012", "빠른 준비", "일반", "스킬 시전 속도 +8%", "attack_speed", 0.08],
	["013", "시전 가속", "일반", "스킬 시전 속도 +12%", "attack_speed", 0.12],
	["014", "전투 리듬", "일반", "스킬 시전 속도 +8%", "attack_speed", 0.08],
	["015", "가속 공격", "희귀", "적 처치 시 스킬 시전 속도 +3%", "kill_attack_speed_rate", 0.03],
	["016", "이중 공격", "희귀", "기본 공격 10% 확률로 추가 공격", "extra_attack", 0.10], # legacy: not offered in active-skill combat
	["017", "폭풍 연격", "희귀", "스킬 시전 속도 +15%", "attack_speed", 0.15],
	["018", "고속 시전", "희귀", "스킬 시전 속도 +12%", "attack_speed", 0.12],
	["019", "무한 연격", "영웅", "물리 스킬 피해 +20%", "physical_damage", 0.20],
	["020", "광란의 춤", "영웅", "적 처치 시 스킬 시전 속도 +20%", "kill_attack_speed_rate", 0.20],
	["021", "강인한 육체", "일반", "최대 HP +15%", "max_hp_percent", 0.15],
	["022", "단단한 피부", "일반", "받는 피해 -8%", "damage_reduction", 0.08],
	["023", "마법 저항", "일반", "받는 마법 피해 -10%", "magic_reduction", 0.10],
	["024", "생명 회복", "일반", "매초 최대 HP의 1% 회복", "hp_regen", 0.01],
	["025", "전투 회복", "희귀", "적 처치 시 HP 회복", "kill_heal", 0.03],
	["026", "보호막 생성", "희귀", "30초마다 최대 HP의 10% 보호막 생성", "shield_regen", 0.10],
	["027", "불굴의 의지", "희귀", "HP 30% 이하일 때 받는 피해 감소", "low_hp_reduction", 0.20],
	["028", "생명 흡수", "희귀", "기본 공격 적중 시 HP 회복", "lifesteal", 0.03], # legacy: no active-skill lifesteal handler
	["029", "최후의 저항", "영웅", "치명적인 피해를 1회 막고 최대 HP의 30% 회복", "last_stand", 1.0],
	["030", "불사의 축복", "전설", "스테이지당 1회 사망 시 HP 50%로 부활", "revive", 1.0],
	["031", "가벼운 발걸음", "일반", "이동 속도 +10%", "move_speed", 0.10],
	["032", "민첩한 회피", "일반", "회피 확률 +5%p", "dodge", 0.05],
	["033", "질주 본능", "일반", "이동 속도 +15%", "move_speed", 0.15],
	["034", "돌파", "일반", "이동 속도 +10%", "move_speed", 0.10],
	["035", "그림자 발걸음", "희귀", "이동 속도 +15%", "move_speed", 0.15],
	["036", "유령 걸음", "희귀", "받는 피해 -20%", "damage_reduction", 0.20],
	["037", "바람의 가호", "희귀", "받는 피해 -10%", "damage_reduction", 0.10],
	["038", "전술 후퇴", "희귀", "이동 속도 +20%", "move_speed", 0.20],
	["039", "잔상", "영웅", "회피 확률 +8%p", "dodge", 0.08],
	["040", "환영의 몸", "영웅", "받는 피해 -12%", "damage_reduction", 0.12],
	["041", "마력 순환", "일반", "스킬 재사용 대기시간 -8%", "cooldown", 0.08],
	["042", "스킬 증폭", "일반", "스킬 피해 +15%", "skill_damage", 0.15],
	["043", "스킬 범위 확장", "일반", "공격 스킬 범위 +18%", "attack_range", 0.18],
	["044", "집중 시전", "일반", "스킬 재사용 대기시간 -8%", "cooldown", 0.08],
	["045", "주문 연마", "희귀", "스킬 피해 +10%", "skill_damage", 0.10],
	["046", "전투 마법사", "희귀", "물리 스킬 피해 +15%", "physical_damage", 0.15],
	["047", "기술 숙련", "희귀", "스킬 재사용 대기시간 -10%", "cooldown", 0.10],
	["048", "강력한 스킬 증폭", "희귀", "스킬 피해 +25%", "skill_damage", 0.25],
	["049", "마력 폭주", "영웅", "스킬 피해 +25%", "skill_damage", 0.25],
	["050", "시간 왜곡", "전설", "스킬 재사용 대기시간 -30%", "cooldown", 0.30],
	["052", "화염 강화", "일반", "화염 계열 직접 피해 +15%", "fire_damage", 0.15],
	["055", "폭발 타격", "희귀", "적 처치 시 폭발 피해 강화", "kill_explosion", 0.10],
	["059", "광역 숙련", "영웅", "범위 공격 피해 +25%", "area_damage", 0.25],
	["061", "전격 무기", "일반", "기본 공격에 추가 번개 피해", "lightning_proc", 0.10], # legacy: not offered in active-skill combat
	["063", "마력 집중", "일반", "마법 피해 +15%", "magic_damage", 0.15],
	["064", "마력 정련", "일반", "마법 피해 +15%", "magic_damage", 0.15],
	["065", "연쇄 번개", "희귀", "기본 공격 시 15% 확률로 주변 적에게 번개 피해", "chain_lightning", 0.15], # legacy: not offered in active-skill combat
	["069", "물리 숙련", "영웅", "물리 스킬 피해 +20%", "physical_damage", 0.20],
	["081", "물리 단련", "일반", "물리 스킬 피해 +10%", "physical_damage", 0.10],
	["082", "광역 범위 확장", "희귀", "공격 스킬 범위 +28%", "attack_range", 0.28],
	["083", "스킬 연마", "일반", "스킬 피해 +10%", "skill_damage", 0.10],
	["084", "광역 강화", "일반", "범위 스킬 피해 +15%", "area_damage", 0.15],
	["085", "물리 증폭", "희귀", "물리 스킬 피해 +15%", "physical_damage", 0.15],
	["086", "물리 집중", "희귀", "물리 스킬 피해 +15%", "physical_damage", 0.15],
	["087", "물리 파동", "희귀", "물리 스킬 피해 +20%", "physical_damage", 0.20],
	["088", "광역 연마", "희귀", "범위 스킬 피해 +15%", "area_damage", 0.15],
	["089", "광역 제압", "영웅", "범위 공격 피해 +25%", "area_damage", 0.25],
	["090", "물리 극대화", "전설", "물리 스킬 피해 +25%", "physical_damage", 0.25],
	["091", "경험의 지혜", "일반", "획득 경험치 +10%", "xp", 0.10],
	["092", "탐욕", "일반", "스테이지 골드 +15%", "gold", 0.15],
	["093", "행운의 별", "일반", "희귀 카드 등장 확률 증가", "rare_weight", 0.05],
	["094", "숙련된 모험가", "일반", "보스 경험치 +20%", "boss_xp", 0.20],
	["095", "빠른 성장", "희귀", "획득 경험치 +20%", "xp", 0.20],
	["096", "황금 손", "희귀", "스테이지 골드 +30%", "gold", 0.30],
	["097", "성장의 축복", "희귀", "즉시 경험치 획득", "instant_xp", 0.50],
	["098", "운명의 선택", "희귀", "레벨업 선택지 추가", "extra_offer", 1.0],
	["099", "초월 성장", "영웅", "획득 경험치 +35%", "xp", 0.35],
	["100", "운명의 지배자", "영웅", "레벨업 선택지 새로고침", "free_reroll", 1.0],
	["101", "경험 구슬 자석", "일반", "주변 경험치 구슬을 끌어당깁니다", "xp_magnet_range", 8.0],
	["102", "생명의 부름", "희귀", "주변 HP 물약을 끌어당깁니다", "potion_magnet_range", 10.0],
	["103", "성소의 수호", "희귀", "성소 발동 시 최대 HP의 15% 보호막 · 8초", "shrine_shield", 0.15]
]

const RARITY_WEIGHTS := {"일반": 55, "희귀": 30, "영웅": 12, "전설": 3}
const MAX_PICKS := {"일반": 5, "희귀": 3, "영웅": 2, "전설": 1}
# Kept in CARD_ROWS for save/replay compatibility, but excluded from new offers.
# The legacy entries have no active-skill handler; 093, 098, and 100 are
# card-system augments removed from new selections.
const INACTIVE_ACTIVE_COMBAT_CARD_IDS := {
	"006": true, "016": true, "028": true, "061": true, "065": true, "093": true, "098": true, "100": true,
	"012": true, "014": true, "023": true, "034": true, "044": true, "045": true, "049": true,
	"064": true, "083": true, "086": true, "094": true, "102": true,
}

static func all_ids() -> Array[String]:
	var result: Array[String] = []
	for row in CARD_ROWS:
		var id := str(row[0])
		if not INACTIVE_ACTIVE_COMBAT_CARD_IDS.has(id):
			result.append(id)
	return result

static func get_card(card_id: String) -> Dictionary:
	for row in CARD_ROWS:
		if str(row[0]) == card_id:
			return {"id": row[0], "name": row[1], "grade": row[2], "description": row[3], "type": "survival_bonus", "stat": row[4], "value": row[5]}
	if card_id.begins_with("skill_"):
		for augment in get_skill_augment_pool():
			if str(augment.get("id", "")) == card_id:
				return augment
		var parts := card_id.split("_")
		if parts.size() == 5 and parts[3] == "3":
			return _build_skill_branch_card(parts[1], parts[2], 3, int(parts[4]))
		if parts.size() == 4:
			if parts[2] == "linear":
				return _build_linear_upgrade(parts[1], int(parts[3]))
			if parts[2] == "evo":
				return _build_skill_evolution_card(parts[1], int(parts[3]))
			return _build_skill_branch_card(parts[1], parts[2], int(parts[3]))
	if card_id.begins_with("augment_global_"):
		for augment in _universal_augment_cards():
			if str(augment.get("id", "")) == card_id:
				return augment
	return {}

static func _branch_info(branch: String) -> Dictionary:
	match branch:
		"piercing":
			return {"label": "관통 경로", "behavior": "직선으로 적을 관통하고 전방 압박을 강화합니다."}
		"burst":
			return {"label": "폭발 경로", "behavior": "착지 지점에 광역 폭발을 만들어 무리를 쓸어냅니다."}
	return {"label": "기본 경로", "behavior": "스킬의 기본 공격 방식을 강화합니다."}

static func _build_skill_branch_card(slot: String, branch: String, stage: int, specialization: int = 1) -> Dictionary:
	var skill_id := GameData.get_equipped_skill(slot)
	var meta: Dictionary = GameData.skill_meta.get(skill_id, {})
	if meta.is_empty() or str(meta.get("cast_type", "")) in ["heal", "passive", "unassigned"]:
		return {}
	var paths := _get_character_skill_paths(skill_id)
	var label := "기본 강화"
	var behavior := "스킬의 기본 공격 방식을 강화합니다."
	var tree_step := "1"
	if stage > 1:
		if not paths.has(branch):
			return {}
		var path: Array = paths[branch]
		tree_step = "1-%d" % (paths.keys().find(branch) + 1)
		if stage == 2:
			label = str(path[0])
			behavior = str(path[1])
		else:
			tree_step += "-%d" % specialization
			var ending: Array = preload("res://scripts/skill_specializations.gd").get_specialization(branch, specialization)
			# Specialization 1 keeps the original ending from branch data for compatibility.
			if specialization == 1 and path.size() >= 4:
				ending = [path[2], path[3]]
			label = str(ending[0])
			behavior = str(ending[1])
	var bonus := 0.12 if stage == 1 else 0.0
	var range_bonus := 0.08 if stage == 1 else 0.0
	var id_suffix := ""
	if stage == 3 and specialization > 1:
		id_suffix = "_%d" % specialization
	return {
		"id": "skill_%s_%s_%d%s" % [slot, branch, stage, id_suffix],
		"name": "%s · %s" % [meta.get("name", slot.to_upper()), label],
		"grade": ["일반", "희귀", "영웅"][stage - 1],
		"description": "%s · %s · %s%s" % [slot.to_upper(), tree_step, behavior, " · 피해 +12% · 범위 +8%" if stage == 1 else ""],
		"type": "skill_branch_evolution",
		"stat": "skill_evolution",
		"value": 1.0,
		"slot": slot,
		"skill_id": skill_id,
		"branch": branch,
		"branch_label": label,
		"branch_behavior": behavior,
		"tree_step": tree_step,
		"specialization": specialization,
		"stage": stage,
		"skill_damage_bonus": bonus,
		"range_bonus": range_bonus,
		"total_skill_damage_bonus": 0.12,
		"total_range_bonus": 0.08,
		"cooldown_reduction": 0.0,
	}

static func _get_character_skill_paths(skill_id: String) -> Dictionary:
	var canonical_id := CharacterSkillDatabase.get_canonical_skill_id(GameData.get_leader_id(), skill_id)
	var maria_paths: Dictionary = preload("res://scripts/maria_skill_branches.gd").BRANCHES.get(canonical_id, {})
	if not maria_paths.is_empty():
		return maria_paths
	return preload("res://scripts/reina_skill_branches.gd").BRANCHES.get(canonical_id, {})


static func uses_linear_skill_levels() -> bool:
	# Kept as a compatibility hook for older callers. All current heroes use
	# the same 1 -> 3 -> 2 branch tree.
	return false

static func get_reina_skill_rank(skill_id: String) -> int:
	if skill_id.is_empty():
		return 0
	if not GameData.is_survival_skill_unlocked(skill_id):
		return 0
	return GameData.get_skill_evolution_level(skill_id)


static func get_reina_missing_requirements(skill_id: String) -> PackedStringArray:
	var missing := PackedStringArray()
	if skill_id.is_empty() or GameData.is_survival_skill_unlocked(skill_id):
		return missing
	var slot := ""
	for candidate in CharacterSkillDatabase.COMBAT_SLOTS:
		if GameData.get_equipped_skill(candidate) == skill_id:
			slot = candidate
			break
	if not slot.is_empty():
		missing.append("전투 Lv.%d 해금" % GameData.get_skill_unlock_level_for_slot(slot))
	return missing


static func _build_linear_upgrade(slot: String, stage: int) -> Dictionary:
	var skill_id := GameData.get_equipped_skill(slot)
	var canonical_id := CharacterSkillDatabase.get_canonical_skill_id(GameData.get_leader_id(), skill_id)
	var descriptions: Array = preload("res://scripts/reina_skill_levels.gd").EFFECTS.get(canonical_id, [])
	var advanced: bool = preload("res://scripts/reina_skill_levels.gd").REQUIREMENTS.has(canonical_id)
	var next_rank := stage + (0 if advanced else 1)
	if descriptions.is_empty() or stage < 1 or next_rank > 3:
		return {}
	var name := str(GameData.skill_meta.get(skill_id, {}).get("name", slot.to_upper()))
	var description := "%s의 기본 기술을 배웁니다." % name if next_rank == 1 else str(descriptions[next_rank - 2])
	return {"id": "skill_%s_linear_%d" % [slot, stage], "type": "skill_branch_evolution",
		"slot": slot, "skill_id": skill_id, "branch": "linear", "stage": stage, "value": 1.0,
		"name": name, "branch_label": "배우기" if next_rank == 1 else "Lv.%d" % next_rank, "branch_behavior": description,
		"description": description, "tree_step": str(stage), "stat": "skill_evolution",
		"grade": "영웅" if next_rank == 3 else "일반"}


static func get_skill_tree_nodes(slot: String, preview_branch: String = "") -> Dictionary:
	var skill_id := GameData.get_equipped_skill(slot)
	var paths := _get_character_skill_paths(skill_id)
	if paths.is_empty():
		return {}
	var root := _build_skill_branch_card(slot, "base", 1)
	var nodes := {"1": root}
	var branch_index := 0
	for branch in paths:
		var style := _build_skill_branch_card(slot, branch, 2)
		style.tree_step = "1-%d" % (branch_index + 1)
		nodes[style.tree_step] = style
		branch_index += 1
	var selected_branch := GameData.get_skill_evolution_branch(skill_id)
	if selected_branch == "base":
		selected_branch = preview_branch
	if selected_branch.is_empty() or not paths.has(selected_branch):
		return nodes
	var selected_index := paths.keys().find(selected_branch) + 1
	for specialization in [1, 2]:
		var ending := _build_skill_branch_card(slot, selected_branch, 3, specialization)
		if ending.is_empty():
			continue
		ending.tree_step = "1-%d-%d" % [selected_index, specialization]
		nodes[ending.tree_step] = ending
	return nodes

static func _build_skill_evolution_card(slot: String, stage: int) -> Dictionary:
	var skill_id := GameData.get_equipped_skill(slot)
	if skill_id.is_empty():
		return {}
	var meta: Dictionary = GameData.skill_meta.get(skill_id, {})
	if meta.is_empty() or str(meta.get("cast_type", "")) in ["heal", "passive", "unassigned"]:
		return {}
	var skill_name := str(meta.get("name", slot.to_upper() + " 스킬"))
	var safe_stage := clampi(stage, 1, 2)
	var damage_bonus := 0.12
	var range_bonus := 0.08 if safe_stage == 1 else 0.07
	var total_damage_bonus := 0.12 if safe_stage == 1 else 0.24
	var total_range_bonus := 0.08 if safe_stage == 1 else 0.15
	var cooldown_reduction := 0.0 if safe_stage == 1 else 0.10
	var stage_name := "핵심 연계" if safe_stage == 1 else "스킬 진화"
	var description := "%s %s 누적 피해 +%d%% · 누적 범위 +%d%%" % [slot.to_upper(), skill_name, roundi(total_damage_bonus * 100.0), roundi(total_range_bonus * 100.0)]
	if cooldown_reduction > 0.0:
		description += " · 재사용 대기시간 -%d%%" % roundi(cooldown_reduction * 100.0)
	return {
		"id": "skill_%s_evo_%d" % [slot, safe_stage],
		"name": "%s · %s" % [skill_name, stage_name],
		"grade": "일반" if safe_stage == 1 else "희귀",
		"description": description,
		"type": "skill_evolution",
		"stat": "skill_evolution",
		"value": 1.0,
		"slot": slot,
		"skill_id": skill_id,
		"stage": safe_stage,
		"skill_damage_bonus": damage_bonus,
		"range_bonus": range_bonus,
		"total_skill_damage_bonus": total_damage_bonus,
		"total_range_bonus": total_range_bonus,
		"cooldown_reduction": cooldown_reduction,
	}

static func _get_skill_evolution_offers(count: int = 3) -> Array[Dictionary]:
	var candidates: Array[Array] = []
	for slot in CharacterSkillDatabase.COMBAT_SLOTS:
		var offers := _get_slot_evolution_offers(slot)
		if not offers.is_empty():
			candidates.append(offers)
	candidates.shuffle()
	var result: Array[Dictionary] = []
	for offers in candidates:
		if offers.size() <= count - result.size():
			result.append_array(offers)
		if result.size() >= count:
			break
	if result.is_empty() and count > 0 and not candidates.is_empty():
		result.append(candidates[0][0])
	return result

static func has_skill_evolution_offers() -> bool:
	for slot in CharacterSkillDatabase.COMBAT_SLOTS:
		if not _get_slot_evolution_offers(slot).is_empty():
			return true
	return false

static func _get_slot_evolution_offers(slot: String) -> Array[Dictionary]:
	var skill_id := GameData.get_equipped_skill(slot)
	var branch := GameData.get_skill_evolution_branch(skill_id)
	var offers: Array[Dictionary] = []
	var level := GameData.get_skill_evolution_level(skill_id)
	if skill_id.is_empty() or level >= 3 or not GameData.is_survival_skill_unlocked(skill_id):
		return offers
	var skill_paths := _get_character_skill_paths(skill_id)
	if skill_paths.is_empty():
		return offers
	match level:
		0:
			var base := _build_skill_branch_card(slot, "base", 1)
			if not base.is_empty():
				offers.append(base)
		1:
			for branch_id in skill_paths:
				offers.append(_build_skill_branch_card(slot, branch_id, 2))
		2:
			for ending in [1, 2]:
				var offer := _build_skill_branch_card(slot, branch, 3, ending)
				if not offer.is_empty():
					offers.append(offer)
	return offers

static func get_category(stat: String) -> String:
	if stat == "skill_evolution":
		return "attack"
	if stat in ["max_hp_percent", "damage_reduction", "magic_reduction", "low_hp_reduction", "shield_regen", "shrine_shield", "last_stand", "revive"]:
		return "defense"
	if stat in ["hp_regen", "kill_heal", "lifesteal"]:
		return "recovery"
	if stat in ["move_speed", "dodge", "xp", "gold", "rare_weight", "instant_xp", "extra_offer", "free_reroll", "xp_magnet_range", "potion_magnet_range"]:
		return "utility"
	return "attack"

static func get_category_name(stat: String) -> String:
	match get_category(stat):
		"defense": return "방어"
		"recovery": return "회복"
		"utility": return "성장·유틸"
	return "공격"

static func get_recommendation(card: Dictionary, _class_id: String = "") -> Dictionary:
	if str(card.get("type", "")) == "skill_augment":
		var skill_name := str(card.get("skill_name", card.get("name", "스킬")))
		if str(card.get("effect_kind", "")) == "branch":
			return {"score": 3.2, "reason": "%s 공격 방식과 이펙트를 바꾸는 카드" % skill_name}
		return {"score": 1.35, "reason": "%s에 직접 적용" % skill_name}
	var stat := str(card.get("stat", ""))
	if stat == "skill_evolution":
		var slot := str(card.get("slot", "")).to_upper()
		var stage := int(card.get("stage", 1))
		var branch_label := str(card.get("branch_label", "진화"))
		return {"score": 2.0 + float(stage) * 0.35, "reason": "%s · %s 경로 선택 · %d단계" % [slot, branch_label, stage]}
	var affected := PackedStringArray()
	for slot in CharacterSkillDatabase.COMBAT_SLOTS:
		var meta: Dictionary = GameData.skill_meta.get(GameData.get_equipped_skill(slot), {})
		if meta.is_empty() or str(meta.get("cast_type", "")) in ["heal", "passive"]:
			continue
		var magic := bool(meta.get("uses_magic_power", false))
		if (stat == "damage" or stat == "skill_damage"
			or (stat == "attack_range" and preload("res://scripts/skill_range.gd").supports_range_upgrade(meta))
			or (stat == "physical_damage" and not magic)
			or (stat == "magic_damage" and magic)
			or (stat == "fire_damage" and meta.get("bonus_type") == "fire")
			or (stat == "area_damage" and meta.get("bonus_type") == "area")):
			affected.append(str(meta.get("name", slot)))
	if not affected.is_empty():
		return {"score": affected.size(), "reason": "적용 · " + " · ".join(affected)}
	return {"score": 0, "reason": get_category_name(stat)}

static func draw_offers(count: int, _picked: Dictionary, _rare_bonus: float = 0.0) -> Array[Dictionary]:
	return _get_skill_evolution_offers(count)


## Vampire-survivors-like run deck. Each equipped Q/W/E/R skill contributes
## three behavior cards plus three focused stat cards. Non-skill global cards
## remain readable for old save/history data but are excluded from new offers.
static func _universal_augment_cards() -> Array[Dictionary]:
	return [
		{"id": "augment_global_power", "name": "전투 본능", "grade": "일반", "description": "모든 피해 +8%", "type": "survival_bonus", "stat": "damage", "value": 0.08},
		{"id": "augment_global_cadence", "name": "마력 순환", "grade": "일반", "description": "모든 스킬 재사용 대기시간 -7%", "type": "survival_bonus", "stat": "cooldown", "value": 0.07},
		{"id": "augment_global_reach", "name": "넓은 전장", "grade": "일반", "description": "공격 스킬 범위 +10%", "type": "survival_bonus", "stat": "attack_range", "value": 0.10},
		{"id": "augment_global_guard", "name": "단단한 피부", "grade": "일반", "description": "받는 피해 -8%", "type": "survival_bonus", "stat": "damage_reduction", "value": 0.08},
		{"id": "augment_global_stride", "name": "가벼운 발걸음", "grade": "일반", "description": "이동 속도 +10%", "type": "survival_bonus", "stat": "move_speed", "value": 0.10},
		{"id": "augment_global_wisdom", "name": "경험의 지혜", "grade": "일반", "description": "획득 경험치 +12%", "type": "survival_bonus", "stat": "xp", "value": 0.12},
	]


static func _build_skill_augment_card(slot: String, skill_id: String, effect_kind: String, branch: String = "") -> Dictionary:
	var meta: Dictionary = GameData.skill_meta.get(skill_id, {})
	if meta.is_empty():
		return {}
	var skill_name := str(meta.get("name", slot.to_upper() + " 스킬"))
	var prefix := "%s %s" % [slot.to_upper(), skill_name]
	if effect_kind == "branch":
		var paths := _get_character_skill_paths(skill_id)
		if not paths.has(branch):
			return {}
		var path: Array = paths[branch]
		return {
			"id": "skill_aug_%s_branch_%s" % [skill_id, branch],
			"name": "%s · %s" % [skill_name, str(path[0])],
			"grade": "희귀",
			"description": "%s · %s" % [prefix, str(path[1])],
			"type": "skill_augment",
			"stat": "skill_evolution",
			"value": 1.0,
			"slot": slot,
			"skill_id": skill_id,
			"skill_name": skill_name,
			"effect_kind": effect_kind,
			"branch": branch,
			"branch_label": str(path[0]),
			"branch_behavior": str(path[1]),
			"stage": 3,
			"specialization": 1,
			"skill_damage_bonus": 0.0,
			"range_bonus": 0.0,
		}
	var stat := "skill_damage" if effect_kind == "damage" else ("attack_range" if effect_kind == "range" else "cooldown")
	var copy := _focused_augment_copy(skill_id, skill_name, effect_kind)
	var suffix := str(copy.get("name", "강타 연마"))
	var description := "%s · %s" % [prefix, str(copy.get("effect", "피해 +12%"))]
	var value := 0.12 if effect_kind == "damage" else (0.14 if effect_kind == "range" else 0.08)
	return {
		"id": "skill_aug_%s_%s" % [skill_id, effect_kind],
		"name": "%s · %s" % [skill_name, suffix],
		"grade": "일반",
		"description": description,
		"type": "skill_augment",
		"stat": stat,
		"value": value,
		"slot": slot,
		"skill_id": skill_id,
		"skill_name": skill_name,
		"effect_kind": effect_kind,
	}


static func _focused_augment_copy(skill_id: String, _skill_name: String, effect_kind: String) -> Dictionary:
	# Give the three repeatable stat cards a skill-specific fantasy instead of
	# presenting the same generic "damage/range/cooldown" wording four times.
	var presets := {
		"char02_flying_kick": {
			"damage": ["연쇄 발차기", "발차기 피해 +12%"], "range": ["돌입 거리", "돌입 범위 +14%"], "cooldown": ["재돌입", "재사용 대기시간 -8%"]},
		"char02_hurricane_kick": {
			"damage": ["회전의 무게", "회전 타격 피해 +12%"], "range": ["회오리 반경", "회전 범위 +14%"], "cooldown": ["회전 가속", "재사용 대기시간 -8%"]},
		"char02_inside_crescent": {
			"damage": ["초승달 날", "초승달 피해 +12%"], "range": ["곡선 확장", "초승달 범위 +14%"], "cooldown": ["연속 베기", "재사용 대기시간 -8%"]},
		"char02_flying_knee_punch": {
			"damage": ["필살 연타", "무릎·주먹 피해 +12%"], "range": ["착지 범위", "착지 폭발 범위 +14%"], "cooldown": ["재점화", "재사용 대기시간 -8%"]},
		"Great_Sword_Kick_Attack": {
			"damage": ["묵직한 발끝", "대검 킥 피해 +12%"], "range": ["발차기 선", "대검 킥 범위 +14%"], "cooldown": ["발놀림", "재사용 대기시간 -8%"]},
		"Two_Hand_Sword_Combo": {
			"damage": ["검격 압력", "연속 검격 피해 +12%"], "range": ["검무 폭", "연속 검격 범위 +14%"], "cooldown": ["연격 준비", "재사용 대기시간 -8%"]},
		"Sword_Dash_RM": {
			"damage": ["돌진 절개", "돌진 참격 피해 +12%"], "range": ["돌진 궤적", "돌진 참격 범위 +14%"], "cooldown": ["재돌진", "재사용 대기시간 -8%"]},
		"Great_Sword_Jump_Attack": {
			"damage": ["낙하 중량", "도약 참격 피해 +12%"], "range": ["지면 균열", "착지 충격 범위 +14%"], "cooldown": ["도약 준비", "재사용 대기시간 -8%"]},
	}
	var skill_copy: Dictionary = presets.get(skill_id, {})
	var values: Array = skill_copy.get(effect_kind, [])
	if values.size() == 2:
		return {"name": values[0], "effect": values[1]}
	match effect_kind:
		"damage": return {"name": "강타 연마", "effect": "피해 +12%"}
		"range": return {"name": "넓은 궤적", "effect": "범위 +14%"}
	return {"name": "짧은 호흡", "effect": "재사용 대기시간 -8%"}


static func get_skill_augment_pool() -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	for slot in CharacterSkillDatabase.COMBAT_SLOTS:
		var skill_id := GameData.get_equipped_skill(slot)
		if skill_id.is_empty() or not GameData.is_survival_skill_unlocked(skill_id):
			continue
		var paths := _get_character_skill_paths(skill_id)
		for branch in paths:
			var branch_card := _build_skill_augment_card(slot, skill_id, "branch", str(branch))
			if not branch_card.is_empty():
				pool.append(branch_card)
		for effect_kind in ["damage", "range", "cooldown"]:
			var stat_card := _build_skill_augment_card(slot, skill_id, effect_kind)
			if not stat_card.is_empty():
				pool.append(stat_card)
	return pool


static func _is_augment_available(card: Dictionary, picked: Dictionary) -> bool:
	var id := str(card.get("id", ""))
	var count := int(picked.get(id, 0))
	var max_picks := 1 if str(card.get("effect_kind", "")) == "branch" else 3
	if count >= max_picks:
		return false
	if str(card.get("effect_kind", "")) == "branch":
		var skill_id := str(card.get("skill_id", ""))
		var selected_branch := GameData.get_skill_evolution_branch(skill_id)
		if not selected_branch.is_empty() and selected_branch != str(card.get("branch", "")):
			return false
	return true


static func draw_augment_offers(count: int, picked: Dictionary, _rare_bonus: float = 0.0) -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	for card in get_skill_augment_pool():
		if _is_augment_available(card, picked):
			candidates.append(card)
	candidates.shuffle()
	var result: Array[Dictionary] = []
	while result.size() < count and not candidates.is_empty():
		var index := randi_range(0, candidates.size() - 1)
		result.append(candidates[index])
		candidates.remove_at(index)
	return result
