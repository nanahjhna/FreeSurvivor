extends Resource

const ROLLS := preload("res://scripts/augment_effect_rolls.gd")
const SKILL_DB_PATH := "res://scripts/character_skill_database.gd"
const COMBAT_SLOTS: Array[String] = ["q", "w", "e", "r"]
const BRANCHES := ["area", "focus", "utility"]
const EFFECT_KEYS := ["angle", "armor", "armor_ignore", "armor_time", "attack_slow", "attack_slow_time", "blade_return", "blades", "boss_bonus", "charge_gain", "charge_refund", "combo_blast", "crit", "dash", "dash_guard", "dash_immune", "dash_scale", "domino", "domino_blast", "domino_ring", "echo", "echo_scale", "echo_waves", "execute", "extra_final", "finisher", "first_bonus", "follow_dash", "guard", "heal", "heal_cap", "heal_primary", "immune", "kill_dash", "leap_ring", "leaps", "lift", "move", "move_time", "outer_blast", "post_guard", "post_guard_time", "post_immune_time", "primary", "pull", "pursuit", "push", "rapid", "refund", "repeat", "repeat_blast", "repeat_ratio", "rift", "rift_delay", "rift_lanes", "shield", "shield_time", "shockwaves", "size", "slow", "slow_time", "speed", "stack_cap", "stacks", "steady", "stun", "tornadoes", "trail", "vulnerable", "vulnerable_time", "zone_duration"]
const TOGGLES := ["blade_return", "dash_immune", "follow_dash", "heal_primary", "immune", "outer_blast", "repeat_blast", "steady"]

@export var pack_id: String
@export var character_id: String
@export var display_name: String
@export var version := 1
@export var enabled := true
@export var skills: Dictionary
@export var branching := false
@export var randomized := false

const BRANCHING_NUMBERS := ["domino_power", "domino_transfer", "move_per_hit", "move_cap", "move_extend", "last_size", "last_angle", "lifesteal", "low_hp_leech", "trail_width", "evade_refund", "quake_damage", "quake_distance", "quake_final_size", "quake_final_power", "aftershock"]
const BRANCHING_FLAGS := ["immune_to_finish"]
const REINA_NUMBERS := ["leap_time", "hunt_range", "last_lift", "last_boss", "dash_time_scale", "rebound",
	"last_all", "radial_push", "spin_speed", "spin_hits", "stack_final", "low_hp_heal", "blade_reach",
	"blade_speed", "blade_power", "return_power", "return_width", "fan_angle", "central_power",
	"mark_combo", "mark_qw", "blast_power", "inner_power", "rapid_finish", "counter_power",
	"counter_cap", "evade_charge", "evade_cap"]
const REINA_FLAGS := ["hunt_extend", "rebound_immune", "rooted", "converge"]


static func title(branch: String) -> String:
	return str({"area": "광역형", "focus": "집중형", "utility": "유틸형"}.get(branch, ""))


static func tint(branch: String) -> Color:
	match branch:
		"area": return Color("#ffbe64")
		"focus": return Color("#82caff")
		"utility": return Color("#8ae2a5")
	return Color.WHITE


func validate(hero: Resource) -> PackedStringArray:
	var errors := PackedStringArray()
	var hero_id := str(hero.get("id")) if hero != null else ""
	if hero == null or character_id != hero_id or pack_id.is_empty():
		errors.append("카드팩의 캐릭터 또는 ID 불일치")
		return errors
	var skill_db: Script = load(SKILL_DB_PATH) as Script
	if skill_db == null:
		errors.append("스킬 DB 로드 실패")
		return errors
	var loadout: Dictionary = skill_db.call("get_default_loadout", hero_id)
	if skills.size() != 4:
		errors.append("스킬 트리 4개 필요")
	for slot in COMBAT_SLOTS:
		var tree: Dictionary = skills.get(slot, {})
		var skill_id := str(tree.get("id", ""))
		var expected := str(skill_db.call("get_canonical_skill_id", hero_id, str(loadout.get(slot, ""))))
		if skill_id.is_empty() or skill_id != expected or not str(tree.get("shape", "")) in ["line", "arc", "circle"]:
			errors.append("%s 트리의 스킬 ID 또는 판정 오류" % slot)
		var minimum := 3.0 if slot == "r" else 1.5
		if float(tree.get("cooldown", 0)) < minimum:
			errors.append("%s 기본 쿨타임 오류" % slot)
		if branching and (float(tree.get("range", 0)) <= 0.0 or (tree.get("shape") == "line" and float(tree.get("half_width", 0)) <= 0.0)):
			errors.append("%s 기본 판정 크기 오류" % slot)
		var ratios: Dictionary = tree.get("additional_damage", {})
		for key in ratios:
			if not key in ["domino", "domino_blast", "domino_ring", "rift", "zone", "shockwave", "outer_blast", "leap", "leap_ring", "blades", "tornado", "combo_blast", "combo_hit", "combo_echo", "rapid", "rapid_final"] or float(ratios[key]) <= 0.0:
				errors.append("%s 추가 피해 계수 오류 (%s)" % [slot, key])
		if tree.has("impact_times") and tree["impact_times"].size() != tree.get("impact_weights", []).size():
			errors.append("%s 타격 시각·계수 개수 불일치" % slot)
		for branch in BRANCHES:
			var cards: Array = tree.get(branch, [])
			if cards.size() != (5 if branching else 4):
				errors.append("%s/%s 진화 카드 수 오류" % [slot, branch])
			for index in cards.size():
				var card: Dictionary = cards[index]
				var tier := index + 1
				var path := 0
				if branching and index > 0:
					tier = 2 + (index - 1) % 2
					path = 1 if index >= 3 else 0
				var id := card_id(slot, branch, tier, path)
				if str(card.get("name", "")).is_empty() or str(card.get("description", "")).is_empty() or float(card.get("cooldown", 0)) < minimum:
					errors.append("%s 이름·설명·쿨타임 오류" % id)
				var effects: Dictionary = card.get("effects", {})
				if effects.is_empty():
					errors.append("%s 효과 누락" % id)
				for key in effects:
					var value: Variant = effects[key]
					var reina_key: bool = character_id == "char02" and (key in REINA_NUMBERS or key in REINA_FLAGS)
					var toggle: bool = key in TOGGLES or (branching and key in BRANCHING_FLAGS) or (reina_key and key in REINA_FLAGS)
					var valid_key: bool = key in EFFECT_KEYS or reina_key or (branching and (key in BRANCHING_NUMBERS or key in BRANCHING_FLAGS))
					if not valid_key or (toggle and not value is bool) or (not toggle and (not (value is int or value is float) or float(value) <= 0.0)):
						errors.append("%s 효과 파라미터 오류 (%s)" % [id, key])
				if randomized:
					var maximums: Dictionary = card.get("roll_max", {})
					var replace: Array = card.get("replace_effects", [])
					for key in effects:
						if not effects[key] is bool and not maximums.has(key):
							errors.append("%s 랜덤 범위 누락 (%s)" % [id, key])
					for key in maximums:
						var base_roll: Variant = effects.get(key)
						var maximum: Variant = maximums[key]
						if not ROLLS.LABELS.has(key) or not (base_roll is int or base_roll is float) or not (maximum is int or maximum is float):
							errors.append("%s 랜덤 효과 오류 (%s)" % [id, key])
							continue
						var direction := -1.0 if ROLLS.is_lower(key, replace) else 1.0
						if not is_finite(float(maximum)) or float(maximum) <= 0.0 or direction * (float(maximum) - float(base_roll)) < 0.0:
							errors.append("%s 랜덤 범위 방향 오류 (%s)" % [id, key])
						if key in ROLLS.COUNTS and (not base_roll is int or not maximum is int or (key == "blades" and int(maximum - base_roll) % 2 != 0)):
							errors.append("%s 랜덤 횟수 오류 (%s)" % [id, key])
						if float(maximum) > maxf(float(base_roll), float(ROLLS.CAPS.get(key, INF))):
							errors.append("%s 효과 상한 초과 (%s)" % [id, key])
	return errors


func card_id(slot: String, branch: String, tier: int, path := 0) -> String:
	if branching:
		return "%s_%s_%s_%d_%d" % [character_id, slot, branch, tier, path]
	return "%s_%s_%s_%02d" % [character_id, slot, branch, tier]
