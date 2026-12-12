extends RefCounted

static func recommendation(upgrade: Dictionary, hp_ratio: float) -> Dictionary:
	if str(upgrade.get("type", "")) == "skill_augment":
		var skill_name := str(upgrade.get("skill_name", upgrade.get("name", "스킬")))
		if str(upgrade.get("effect_kind", "")) == "branch":
			return {"score": 3.2, "reason": "%s 공격 방식·이펙트 변화" % skill_name}
		return {"score": 1.35, "reason": "%s에 직접 적용" % skill_name}
	var stat := str(upgrade.get("stat", ""))
	var value := float(upgrade.get("value", 0.0))
	if stat == "skill_evolution":
		var slot := str(upgrade.get("slot", "")).to_upper()
		var stage := int(upgrade.get("stage", 1))
		return {"score": 2.0 + float(stage) * 0.35, "reason": "%s 스킬 행동 변화 · %d단계" % [slot, stage]}
	var before := 0.0
	var after := 0.0
	var changes := skill_damage_changes(upgrade)
	for change in changes:
		before += float(change.before)
		after += float(change.after)
	if before > 0.0:
		var gain := maxf(0.0, (after - before) / before)
		# Weight narrow bonuses by the share of equipped attack skills affected.
		var coverage := float(changes.size()) / maxf(1.0, skill_damage_changes({"stat": "damage"}).size())
		var risk := 0.55 if stat == "damage_reckless" and hp_ratio <= 0.40 else 1.0
		return {"score": gain * coverage * risk, "reason": "적용 스킬 피해 합계 +%.0f%% · %d개 적용" % [gain * 100.0, changes.size()]}
	match stat:
		"attack_range":
			var ranges_before := 0.0
			var ranges_after := 0.0
			for slot in CharacterSkillDatabase.COMBAT_SLOTS:
				var meta: Dictionary = GameData.skill_meta.get(GameData.get_equipped_skill(slot), {})
				if preload("res://scripts/skill_range.gd").supports_range_upgrade(meta):
					ranges_before += _preview_skill_range(meta, "", 0.0)
					ranges_after += _preview_skill_range(meta, stat, value)
			var gain := maxf(0.0, ranges_after - ranges_before) / maxf(ranges_before, 0.001)
			return {"score": gain * 0.8, "reason": "장착 공격 스킬 범위 평균 +%.0f%%" % (gain * 100.0)}
		"damage_reduction":
			var current := GameData.get_survival_bonus(stat)
			var reduction := maxf(0.0, clampf(current + value, -0.5, 0.75) - clampf(current, -0.5, 0.75))
			return {"score": reduction * (2.2 if hp_ratio <= 0.30 else 1.0), "reason": "받는 피해 %.0f%%p 감소" % (reduction * 100.0)}
		"last_stand", "revive":
			if GameData.get_survival_bonus(stat) < 1.0:
				return {"score": 0.55 if hp_ratio <= 0.30 else 0.20, "reason": "치명적인 피해를 버틸 기회 1회"}
		"kill_heal", "hp_regen":
			return {"score": value * (6.0 if hp_ratio <= 0.30 else 2.0), "reason": "회복으로 낮아진 체력 보완" if hp_ratio <= 0.30 else "전투 중 체력 회복"}
		"cooldown":
			return {"score": value, "reason": "스킬을 더 자주 사용"}
		"xp", "instant_xp":
			return {"score": value * (0.65 if stat == "xp" else 0.25), "reason": "다음 전투 레벨을 앞당김"}
		"move_speed", "dodge", "max_hp_percent":
			return {"score": value * 0.6, "reason": str(upgrade.get("description", ""))}
	return {"score": 0.0, "reason": ""}

## Display estimates from the active character and the proposed card.
static func describe(upgrade: Dictionary) -> String:
	if str(upgrade.get("type", "")) == "skill_augment":
		var skill_name := str(upgrade.get("skill_name", upgrade.get("name", "스킬")))
		if str(upgrade.get("effect_kind", "")) == "branch":
			return "%s\n%s\n실제 타격 방식과 이펙트가 바뀝니다." % [skill_name, str(upgrade.get("branch_behavior", upgrade.get("description", "")))]
		return str(upgrade.get("description", "%s 전용 강화" % skill_name))
	var stat := str(upgrade.get("stat", ""))
	var value := float(upgrade.get("value", 0.0))
	if stat == "skill_evolution":
		var slot := str(upgrade.get("slot", "")).to_upper()
		var stage := int(upgrade.get("stage", 1))
		var skill_name := str(upgrade.get("name", "%s 스킬" % slot)).split(" · ")[0]
		var damage := roundi(float(upgrade.get("total_skill_damage_bonus", upgrade.get("skill_damage_bonus", 0.0))) * 100.0)
		var range_bonus := roundi(float(upgrade.get("total_range_bonus", upgrade.get("range_bonus", 0.0))) * 100.0)
		var cooldown := roundi(float(upgrade.get("cooldown_reduction", 0.0)) * 100.0)
		var branch_behavior := str(upgrade.get("branch_behavior", "스킬 공격 방식 변화"))
		var text := "%s %s · %d단계\n%s\n누적 피해 +%d%% · 누적 범위 +%d%%" % [slot, skill_name, stage, branch_behavior, damage, range_bonus]
		if cooldown > 0:
			text += " · 재사용 대기시간 -%d%%" % cooldown
		return text
	var current := GameData.get_survival_bonus(stat)
	match stat:
		"damage_reduction":
			var before := 50.0 * (1.0 - clampf(current, -0.5, 0.75))
			var after := 50.0 * (1.0 - clampf(current + value, -0.5, 0.75))
			return "피격 피해 예시    %s → %s" % [String.num(before, 1), String.num(after, 1)]
		"hp_regen":
			var hp := GameData.get_max_player_hp()
			var base := GameData.get_character_stat_manager(GameData.get_leader_id()).hp_recovery_rate()
			return "초당 회복    %s → %s" % [String.num(base + hp * current, 1), String.num(base + hp * (current + value), 1)]
	var application := _skill_application_summary(upgrade)
	return _effect_summary(upgrade) if application.is_empty() else application


static func _effect_summary(upgrade_data: Dictionary) -> String:
	var stat := str(upgrade_data.get("stat", ""))
	var value := float(upgrade_data.get("value", 0.0))
	var current := GameData.get_survival_bonus(stat)
	if stat in ["last_stand", "revive"]:
		return "%d회 → 1회" % roundi(current)
	if stat in ["free_reroll", "extra_offer"]:
		return "%d회 → %d회" % [roundi(current), roundi(current + value)]
	if stat in ["xp_magnet_range", "potion_magnet_range"]:
		return "%.1fm → %.1fm" % [current, current + value]
	if stat == "instant_xp":
		return ""
	return "누적 %+d%% → %+d%%" % [roundi(current * 100.0), roundi((current + value) * 100.0)]

static func skill_damage_changes(upgrade_data: Dictionary) -> Array[Dictionary]:
	var stat := str(upgrade_data.get("stat", ""))
	var value := float(upgrade_data.get("value", 0.0))
	var damage_stats := ["damage", "damage_reckless", "skill_damage", "physical_damage", "magic_damage", "fire_damage", "area_damage"]
	var changes: Array[Dictionary] = []
	if stat not in damage_stats:
		return changes
	for slot in CharacterSkillDatabase.COMBAT_SLOTS:
		var skill_id := GameData.get_equipped_skill(slot)
		var meta: Dictionary = GameData.skill_meta.get(skill_id, {})
		if meta.is_empty() or str(meta.get("cast_type", "")) in ["heal", "passive"] or not _damage_card_applies(stat, meta):
			continue
		changes.append({
			"slot": slot.to_upper(),
			"name": str(meta.get("name", "")),
			"before": roundi(_preview_skill_damage(skill_id, meta, "", 0.0)),
			"after": roundi(_preview_skill_damage(skill_id, meta, stat, value)),
			"range_before": _preview_skill_range(meta, "", 0.0),
			"range_after": _preview_skill_range(meta, stat, value),
		})
	return changes


static func _skill_application_summary(upgrade_data: Dictionary) -> String:
	var stat := str(upgrade_data.get("stat", ""))
	var damage_stats := ["damage", "damage_reckless", "skill_damage", "physical_damage", "magic_damage", "fire_damage", "area_damage"]
	if stat in damage_stats:
		var results := PackedStringArray()
		for change in skill_damage_changes(upgrade_data):
			results.append("%s %d → %d · 범위 %.1f → %.1f" % [change.slot, change.before, change.after, change.range_before, change.range_after])
		if results.is_empty():
			return "장착한 스킬 중 피해 적용 대상 없음" if stat != "area_damage" else "범위 피해 적용 대상 없음"
		var lines := PackedStringArray()
		for index in range(0, results.size(), 2):
			var line := results[index]
			if index + 1 < results.size():
				line += "     " + results[index + 1]
			lines.append(line)
		return "예상 스킬 피해\n" + "\n".join(lines)
	if stat in ["attack_speed", "kill_attack_speed_rate", "cooldown", "attack_range"]:
		var affected := PackedStringArray()
		for slot in CharacterSkillDatabase.COMBAT_SLOTS:
			var meta: Dictionary = GameData.skill_meta.get(GameData.get_equipped_skill(slot), {})
			if meta.is_empty():
				continue
			if stat == "attack_range" and not preload("res://scripts/skill_range.gd").supports_range_upgrade(meta):
				continue
			affected.append(slot.to_upper())
		return "적용 슬롯  " + " · ".join(affected) if not affected.is_empty() else "장착한 스킬 중 적용 대상 없음"
	if stat in ["execute_damage", "boss_damage", "low_hp_damage", "kill_explosion"]:
		return "기본 스킬 피해 예상치에는 미반영"
	return ""

static func _damage_card_applies(stat: String, meta: Dictionary) -> bool:
	var uses_magic: bool = (not not (meta.get("uses_magic_power", false)))
	if stat == "physical_damage":
		return not uses_magic
	if stat == "magic_damage":
		return uses_magic
	if stat == "fire_damage":
		return str(meta.get("bonus_type", "")) == "fire"
	if stat == "area_damage":
		return str(meta.get("bonus_type", "")) == "area"
	return true

static func _preview_skill_damage(skill_id: String, meta: Dictionary, bonus_stat: String, bonus_value: float) -> float:
	var stats := GameData.get_character_stat_manager(GameData.get_leader_id())
	var uses_magic: bool = (not not (meta.get("uses_magic_power", false)))
	var power := stats.mag_atk() if uses_magic else stats.phys_atk()
	power *= GameData.attack_damage_mult
	var level := int(GameData.skill_levels.get(skill_id, 1))
	var ratio := float(meta.get("base_dmg_ratio", 0.0)) + float(meta.get("dmg_step", 0.0)) * float(level - 1)
	var multiplier := 1.0 + GameData.get_survival_bonus("damage") + GameData.get_survival_bonus("damage_reckless") + GameData.get_survival_bonus("skill_damage")
	multiplier += GameData.get_survival_bonus("magic_damage") if uses_magic else GameData.get_survival_bonus("physical_damage")
	if str(meta.get("bonus_type", "")) == "fire":
		multiplier += GameData.get_survival_bonus("fire_damage")
	if str(meta.get("bonus_type", "")) == "area":
		multiplier += GameData.get_survival_bonus("area_damage")
	if bonus_stat == "damage" or bonus_stat == "damage_reckless" or bonus_stat == "skill_damage":
		multiplier += bonus_value
	elif bonus_stat == "physical_damage" and not uses_magic:
		multiplier += bonus_value
	elif bonus_stat == "magic_damage" and uses_magic:
		multiplier += bonus_value
	elif bonus_stat == "fire_damage" and str(meta.get("bonus_type", "")) == "fire":
		multiplier += bonus_value
	elif bonus_stat == "area_damage" and str(meta.get("bonus_type", "")) == "area":
		multiplier += bonus_value
	var sequence := PackedFloat32Array(meta.get("effect_sequence_damage_ratios", PackedFloat32Array()))
	if sequence.size() > 0:
		var base_ratio := maxf(0.001, float(meta.get("base_dmg_ratio", 1.0)))
		var sequence_total := 0.0
		for hit_ratio in sequence:
			sequence_total += float(hit_ratio) * ratio / base_ratio
		return power * sequence_total * multiplier
	return power * ratio * multiplier


static func _preview_skill_range(meta: Dictionary, bonus_stat: String, bonus_value: float) -> float:
	var supports_range := preload("res://scripts/skill_range.gd").supports_range_upgrade(meta)
	var attack_range_bonus := GameData.get_survival_bonus("attack_range") if supports_range else 0.0
	if bonus_stat == "attack_range" and supports_range:
		attack_range_bonus += bonus_value
	var damage_bonus := GameData.get_survival_bonus("damage")
	damage_bonus += GameData.get_survival_bonus("damage_reckless")
	damage_bonus += GameData.get_survival_bonus("skill_damage")
	var uses_magic: bool = (not not (meta.get("uses_magic_power", false)))
	damage_bonus += GameData.get_survival_bonus("magic_damage") if uses_magic else GameData.get_survival_bonus("physical_damage")
	if str(meta.get("bonus_type", "")) == "fire":
		damage_bonus += GameData.get_survival_bonus("fire_damage")
	if str(meta.get("bonus_type", "")) == "area":
		damage_bonus += GameData.get_survival_bonus("area_damage")
	if bonus_stat in ["damage", "damage_reckless", "skill_damage"]:
		damage_bonus += bonus_value
	elif bonus_stat == "physical_damage" and not uses_magic:
		damage_bonus += bonus_value
	elif bonus_stat == "magic_damage" and uses_magic:
		damage_bonus += bonus_value
	elif bonus_stat == "fire_damage" and str(meta.get("bonus_type", "")) == "fire":
		damage_bonus += bonus_value
	elif bonus_stat == "area_damage" and str(meta.get("bonus_type", "")) == "area":
		damage_bonus += bonus_value
	var range_multiplier := preload("res://scripts/skill_range.gd").multiplier(attack_range_bonus, damage_bonus)
	return maxf(0.1, float(meta.get("range", 8.0))) * range_multiplier
