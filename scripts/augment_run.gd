extends RefCounted

const ROLLS := preload("res://scripts/augment_effect_rolls.gd")
const SKILL_DB_PATH := "res://scripts/character_skill_database.gd"
const COMBAT_SLOTS: Array[String] = ["q", "w", "e", "r"]
const BRANCHES: Array[String] = ["area", "focus", "utility"]

var pack: Resource = null
var pending_levels: Array[int] = []
var history: Array[String] = []
var selected_cards: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _instance_number := 0
var _trees: Dictionary = {}
var _states: Dictionary = {}
var _offer: Array[Dictionary] = []
var awakened := false


func battle_level_cap() -> int:
	return 25 if pack != null and pack.get("branching") else 0


func all_evolved() -> bool:
	if battle_level_cap() == 0 or _states.size() != 4:
		return false
	for state in _states.values():
		if int(state["tier"]) != 3:
			return false
	return true


func _card_index(tier: int, path: int) -> int:
	return 0 if tier == 1 else (1 + 2 * path + tier - 2)


func combat_effects(skill_id: String) -> Dictionary:
	var effects: Dictionary = get_state(skill_id).get("effects", {}).duplicate()
	if not awakened:
		return effects
	ROLLS.awaken(effects)
	return effects


func start(hero: Resource, loadout: Dictionary, seed_value: Variant = null) -> void:
	pack = null
	pending_levels.clear()
	history.clear()
	selected_cards.clear()
	_trees.clear()
	_states.clear()
	_offer.clear()
	awakened = false
	_instance_number = 0
	if seed_value == null:
		_rng.randomize()
	else:
		_rng.seed = int(seed_value)
	var pack_path := str(hero.get("augment_card_pack_path")) if hero != null else ""
	if hero == null or pack_path.is_empty():
		return
	pack = load(pack_path) as Resource
	if pack == null or not bool(pack.get("enabled")):
		pack = null
		return
	var errors: PackedStringArray = pack.call("validate", hero)
	if not errors.is_empty():
		push_error("%s 증강 검증 실패: %s" % [str(hero.get("id")), "; ".join(errors)])
		pack = null
		return
	var skill_db: Script = load(SKILL_DB_PATH) as Script
	if skill_db == null:
		pack = null
		return
	for slot in COMBAT_SLOTS:
		var id := str(loadout.get(slot, ""))
		var canonical := str(skill_db.call("get_canonical_skill_id", str(hero.get("id")), id))
		var pack_skills: Dictionary = pack.get("skills")
		for source_slot in pack_skills:
			var tree: Dictionary = pack_skills[source_slot]
			if tree["id"] == canonical:
				_trees[id] = {"slot": source_slot, "tree": tree}
				_states[id] = {"tier": 0, "branch": "", "effects": {}, "overflow": 0}
				break


func queue_level(level: int) -> void:
	if battle_level_cap() > 0 and level >= battle_level_cap():
		return
	if pack != null and level > 0 and level % 2 == 1:
		pending_levels.append(level)


func get_state(skill_id: String) -> Dictionary:
	return _states.get(skill_id, {})


# Fast recovery is relative to the first card in this branch, not the base skill.
func has_shortened_branch_cooldown(skill_id: String) -> bool:
	var state := get_state(skill_id)
	if battle_level_cap() == 0 or int(state.get("tier", 0)) < 2:
		return false
	var cards: Array = _trees[skill_id]["tree"][state["branch"]]
	var index := _card_index(state["tier"], state["path"])
	return float(cards[index]["cooldown"]) < float(cards[0]["cooldown"])


func cooldown(skill_id: String, fallback: float, slot: String) -> float:
	var state := get_state(skill_id)
	if state.is_empty():
		return fallback
	var tree: Dictionary = _trees[skill_id]["tree"]
	var tier := int(state["tier"])
	var branch := str(state["branch"])
	if battle_level_cap() > 0:
		var base_cd := float(tree["cooldown"])
		var card_cd := base_cd if tier == 0 else float(tree[branch][_card_index(tier, int(state.get("path", 0)))]["cooldown"])
		return maxf(3.0 if slot == "r" else 1.5, card_cd - (maxf(0.0, base_cd - card_cd) * 0.2 if awakened else 0.0))
	var cd := float(tree["cooldown"]) if tier == 0 else float(tree[branch][tier - 1]["cooldown"])
	if branch == "utility":
		cd *= pow(1.0 - float(tree["overflow"]["utility_cd"]), int(state["overflow"]))
	return maxf(3.0 if slot == "r" else 1.5, cd)


func definition(skill_id: String, base: Dictionary) -> Dictionary:
	var state := get_state(skill_id)
	if state.is_empty():
		return base
	var effective := base.duplicate()
	var tree: Dictionary = _trees[skill_id]["tree"]
	for key in ["dash_distance", "dash_duration"]:
		if tree.has(key):
			effective[key] = tree[key]
	var branching := battle_level_cap() > 0
	if int(state["tier"]) == 0 and not branching:
		return effective
	var effects := combat_effects(skill_id)
	effective["run_augment"] = effects.duplicate()
	effective["augment_branch"] = state["branch"]
	var reina: bool = branching and pack.get("character_id") == "char02"
	effective["reina_branching"] = reina
	effective["maria_branching"] = branching and not reina
	effective["augment_tier"] = state["tier"]
	effective["augment_shape"] = "arc" if branching and tree["id"] == "Great_Sword_Kick_Attack" and state["branch"] == "focus" else tree["shape"]
	effective["augment_damage_ratios"] = tree.get("additional_damage", {})
	effective["range"] = float(tree.get("range", base.get("range", 1.0))) * float(effects.get("size", 1.0))
	if tree.has("half_width"):
		effective["reina_half_width" if reina else "maria_half_width"] = float(tree["half_width"])
	effective["dash_distance"] = float(effects.get("dash", float(effective.get("dash_distance", 0.0)) * float(effects.get("dash_scale", 1.0))))
	if reina:
		effective["dash_duration"] = float(effective.get("dash_duration", 0.0)) * float(effects.get("dash_time_scale", 1.0))
	if tree.has("impact_times"):
		effective["effect_sequence_delays"] = tree["impact_times"]
		var ratios := PackedFloat32Array()
		for weight in tree["impact_weights"]:
			ratios.append(float(weight) * float(base.get("base_dmg_ratio", 1.0)))
		effective["effect_sequence_damage_ratios"] = ratios
	return effective


func offers(loadout: Dictionary, unlocks: Dictionary, meta: Dictionary) -> Array[Dictionary]:
	if not _offer.is_empty():
		return _offer.duplicate(true)
	while not pending_levels.is_empty():
		var level := pending_levels[0]
		var branching := battle_level_cap() > 0
		if level > 31 and not _can_breakthrough():
			break
		for slot in COMBAT_SLOTS:
			var unlock_level := int(unlocks[slot])
			var id := str(loadout.get(slot, ""))
			if not _trees.has(id) or unlock_level > level:
				continue
			var state := get_state(id)
			var tier := int(state["tier"])
			if level <= 7:
				if unlock_level == level and tier == 0:
					for branch in BRANCHES:
						_offer.append(_make_offer(slot, id, branch, 1, meta))
			elif branching:
				if tier == 1:
					for path in range(2):
						_offer.append(_make_offer(slot, id, state["branch"], 2, meta, path))
				elif tier == 2:
					_offer.append(_make_offer(slot, id, state["branch"], 3, meta, int(state["path"])))
			elif tier > 0 and tier < 4:
				_offer.append(_make_offer(slot, id, state["branch"], tier + 1, meta))
			elif level >= 33 and tier == 4 and int(state["overflow"]) < 5:
				_offer.append(_make_offer(slot, id, state["branch"], 5, meta))
		if not _offer.is_empty():
			if level > 7 and not branching:
				_offer.shuffle()
				_offer.resize(mini(3, _offer.size()))
			return _offer.duplicate(true)
		pending_levels.pop_front()
	pending_levels.clear()
	return []


func _can_breakthrough() -> bool:
	if _states.size() != 4:
		return false
	for state in _states.values():
		if state["tier"] != 4:
			return false
	return true


func _make_offer(slot: String, skill_id: String, branch: String, tier: int, meta: Dictionary, path := 0) -> Dictionary:
	var entry: Dictionary = _trees[skill_id]
	var tree: Dictionary = entry["tree"]
	var skill: Dictionary = meta.get(skill_id, {})
	var state := get_state(skill_id)
	var before := cooldown(skill_id, 1.0, slot)
	var card: Dictionary
	if tier == 5:
		var overflow: Dictionary = tree["overflow"]
		var pct := roundi(float(overflow[branch]) * 100.0)
		var description := "주 대상에게 주는 피해가 %d%% 증가합니다." % pct if branch == "focus" else "스킬 피해가 %d%% 증가합니다." % pct
		if branch == "utility":
			description = "스킬 피해가 %d%% 증가하고 쿨타임이 %d%% 감소합니다." % [pct, roundi(float(overflow["utility_cd"]) * 100.0)]
		var after := before * (1.0 - float(overflow["utility_cd"])) if branch == "utility" else before
		card = {"name": "한계 돌파", "description": description, "cooldown": maxf(3.0 if slot == "r" else 1.5, after)}
	elif battle_level_cap() > 0:
		card = tree[branch][_card_index(tier, path)].duplicate(true)
	else:
		card = tree[branch][tier - 1].duplicate(true)
	card.merge({
		"id": str(pack.call("card_id", entry["slot"], branch, tier, path)),
		"slot": slot, "skill_id": skill_id, "skill_name": skill.get("name", ""),
		"icon": skill.get("icon", "◆"), "branch": branch, "tier": tier,
		"before_cd": before, "level": pending_levels[0], "overflow": int(state["overflow"]) + 1
	})
	if battle_level_cap() > 0:
		card["path"] = path
		card["max_tier"] = 3
		if pack.get("character_id") == "char02":
			card["branch_label"] = tree[branch][0]["name"]
	if bool(pack.get("randomized")):
		_instantiate_offer(card, state)
	return card


func _roll_quality() -> float:
	return _rng.randf()


func _instantiate_offer(card: Dictionary, state: Dictionary) -> void:
	var maximums: Dictionary = card["roll_max"]
	var baseline: Dictionary = card["effects"].duplicate()
	var variable_effect := false
	_instance_number += 1
	card["instance_id"] = "%s:%d:%s" % [seed_text(), _instance_number, card["id"]]
	card["selected"] = false
	card["before_effects"] = {}
	card["effective_min"] = {}
	card["effective_max"] = {}
	var replace: Array = card.get("replace_effects", [])
	for key in maximums:
		var before: Variant = state["effects"].get(key)
		var minimum: Variant = baseline[key]
		var maximum: Variant = maximums[key]
		if before != null:
			card["before_effects"][key] = before
		card["effective_min"][key] = ROLLS.stronger(key, before, minimum, replace)
		card["effective_max"][key] = ROLLS.stronger(key, before, maximum, replace)
		variable_effect = variable_effect or card["effective_min"][key] != card["effective_max"][key]
	var quality := _roll_quality() if variable_effect else -1.0
	card["quality"] = quality
	card["grade"] = ROLLS.grade(quality) if variable_effect else -1
	for key in maximums:
		var result: Variant = ROLLS.roll(key, baseline[key], maximums[key], quality)
		card["effects"][key] = ROLLS.stronger(key, card["before_effects"].get(key), result, replace)


func reroll_offers(loadout: Dictionary, unlocks: Dictionary, meta: Dictionary) -> Array[Dictionary]:
	if _offer.is_empty() or pack == null or not bool(pack.get("randomized")):
		return _offer.duplicate(true)
	_offer.clear()
	return offers(loadout, unlocks, meta)


func choose(id: String, loadout: Dictionary, instance_id := "") -> bool:
	for card in _offer:
		if card["id"] != id or pending_levels.is_empty() or card["level"] != pending_levels[0]:
			continue
		if not instance_id.is_empty() and card.get("instance_id", "") != instance_id:
			continue
		var skill_id := str(card["skill_id"])
		if loadout.get(card["slot"], "") != skill_id:
			return false
		var state := get_state(skill_id)
		var tier := int(card["tier"])
		if tier == 5:
			if not _can_breakthrough() or int(state["overflow"]) >= 5 or state["branch"] != card["branch"]:
				return false
			state["overflow"] += 1
			var overflow: Dictionary = _trees[skill_id]["tree"]["overflow"]
			state["effects"]["overflow_damage"] = float(overflow[card["branch"]]) * int(state["overflow"])
		else:
			if int(state["tier"]) + 1 != tier or (tier > 1 and state["branch"] != card["branch"]) or history.has(id):
				return false
			state["tier"] = tier
			state["branch"] = card["branch"]
			if card.has("path"):
				state["path"] = card["path"]
			state["effects"].merge(card["effects"], true)
		state["name"] = card["name"]
		state["description"] = card["description"]
		history.append(id)
		if card.has("instance_id"):
			card["selected"] = true
			selected_cards.append({
				"instance_id": card["instance_id"], "id": id, "quality": card["quality"],
				"grade": card["grade"], "effects": card["effects"].duplicate(), "selected": true,
			})
		pending_levels.pop_front()
		_offer.clear()
		return true
	return false


func snapshot() -> Dictionary:
	if pack == null:
		return {}
	# JSON stores numbers as doubles. Preserve the full signed 64-bit RNG state.
	return {
		"pack_id": pack.get("pack_id"), "seed": str(_rng.seed), "rng_state": str(_rng.state),
		"instance_number": _instance_number, "pending_levels": pending_levels.duplicate(),
		"states": _states.duplicate(true), "offer": _offer.duplicate(true), "awakened": awakened,
		"history": history.duplicate(), "selected_cards": selected_cards.duplicate(true),
	}


func restore(saved: Dictionary) -> bool:
	# Start with the current hero/loadout before restoring a matching run.
	if pack == null or saved.get("pack_id") != pack.get("pack_id") or not saved.has_all(["seed", "rng_state"]):
		return false
	var saved_states: Dictionary = saved.get("states", {})
	for id in saved_states:
		if not _states.has(id):
			return false
	_rng.seed = int(str(saved["seed"]))
	_rng.state = int(str(saved["rng_state"]))
	_instance_number = int(saved.get("instance_number", 0))
	awakened = bool(saved.get("awakened", false))
	pending_levels.clear()
	for level in saved.get("pending_levels", []):
		pending_levels.append(int(level))
	history.assign(saved.get("history", []))
	_offer.assign(saved.get("offer", []).duplicate(true))
	selected_cards.assign(saved.get("selected_cards", []).duplicate(true))
	for id in saved_states:
		_states[id] = saved_states[id].duplicate(true)
		ROLLS.restore_counts(_states[id].get("effects", {}))
	for card in _offer:
		for field in ["effects", "effective_min", "effective_max", "before_effects"]:
			ROLLS.restore_counts(card.get(field, {}))
	restore_result_counts(selected_cards)
	return true


func seed_text() -> String:
	return str(_rng.seed) if pack != null else ""


func result_cards() -> Array[Dictionary]:
	return selected_cards.duplicate(true)


static func restore_result_counts(cards: Array) -> void:
	for card in cards:
		if card is Dictionary and card.get("effects") is Dictionary:
			ROLLS.restore_counts(card["effects"])


static func legacy_result_cards(card_pack: Resource, ids: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if card_pack == null or not bool(card_pack.get("randomized")) or ids.is_empty():
		return result
	var definitions := {}
	var skills: Dictionary = card_pack.get("skills")
	for slot in skills:
		for branch in BRANCHES:
			var cards: Array = skills[slot][branch]
			for index in cards.size():
				var tier := 1 if index == 0 else 2 + (index - 1) % 2
				var path := int(index >= 3)
				definitions[card_pack.call("card_id", slot, branch, tier, path)] = cards[index]["effects"]
	for id in ids:
		if definitions.has(id):
			result.append({"id": id, "effects": definitions[id].duplicate(), "selected": true})
	return result
