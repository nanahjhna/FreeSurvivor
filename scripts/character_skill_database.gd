class_name CharacterSkillDatabase
extends RefCounted

## Single source of truth for active combat slots. The combat system exposes
## exactly four skills; old D/F values remain readable only for save migration.
const COMBAT_SLOTS := ["q", "w", "e", "r"]

## Saved IDs replaced when the character's default loadout changed. Entries are
## slot-aware because the same legacy clip name can mean different skills in
## different slots (for example Great_Sword_Kick in Q versus W).
const LEGACY_SLOT_REPLACEMENTS := {
	"char01": {
		"q": {"One_Hand_Club_Combo": "Great_Sword_Kick_Attack"},
		"w": {"Great_Sword_Kick": "Two_Hand_Sword_Combo"},
		"r": {
			"Sword_Regular_A_Rec": "Sword_Dash_RM",
			"Sword_Regular_B_Rec": "Sword_Dash_RM",
			"Sword_Regular_C_RM": "Sword_Dash_RM",
		},
		"d": {
			"Sword_And_Shield_Attack": "Great_Sword_Slide_Attack",
		},
	},
}

## Runtime adapter over the skills embedded in each CharacterData resource.
## Legacy ID lookup remains for save compatibility; new characters need only
## one character .tres with its skill subresources and slot keys.
static func _get_character(character_class_id: String) -> CharacterData:
	return CharacterRegistry.get_by_id(character_class_id)


static func get_runtime_skill_id(character: CharacterData, skill: SkillData, index: int) -> String:
	if not skill.legacy_id.is_empty():
		return skill.legacy_id
	if not skill.id.is_empty():
		return skill.id
	var fallback_kind := "passive" if skill.cast_type == "passive" else "skill"
	var skill_key := skill.slot_key if not skill.slot_key.is_empty() else "%s_%02d" % [fallback_kind, index]
	return "%s_%s" % [character.legacy_id if not character.legacy_id.is_empty() else character.id, skill_key]


static func _is_active_runtime_skill(character: CharacterData, skill: SkillData) -> bool:
	if skill == null or not skill.implemented:
		return false
	if skill.cast_type == "passive":
		return true
	if skill.slot_key in COMBAT_SLOTS:
		return true
	# Legacy character resources keep their slot assignments in skill_loadout
	# while SkillData itself has no slot_key. Only Q/W/E/R references count.
	for slot in COMBAT_SLOTS:
		var assigned := str(character.skill_loadout.get(slot, ""))
		if assigned in [skill.id, skill.legacy_id]:
			return true
	return false


## Returns the stable resource ID for a skill. Runtime loadouts may still use
## legacy IDs for save compatibility, but run-only systems such as the main
## skill must not depend on a mutable slot or legacy alias.
static func get_canonical_skill_id(character_class_id: String, skill_id: String) -> String:
	var candidate := str(skill_id)
	if candidate.is_empty():
		return ""
	var character := _get_character(character_class_id)
	if character != null:
		for index in range(character.skills.size()):
			var skill := character.skills[index]
			if skill == null:
				continue
			var runtime_id := get_runtime_skill_id(character, skill, index)
			if candidate in [skill.id, skill.legacy_id, runtime_id]:
				return skill.id if not skill.id.is_empty() else runtime_id
	var registered := SkillRegistry.get_by_id(candidate)
	if registered != null:
		return registered.id if not registered.id.is_empty() else candidate
	return candidate


static func get_skill_ids(character_class_id: String) -> Array:
	var character := _get_character(character_class_id)
	var result: Array = []
	if character == null:
		return result
	if not character.skills.is_empty():
		for index in range(character.skills.size()):
			var skill := character.skills[index]
			if _is_active_runtime_skill(character, skill):
				result.append(get_runtime_skill_id(character, skill, index))
		return result
	for canonical_id in character.skill_ids:
		var skill := SkillRegistry.get_by_id(canonical_id)
		if not _is_active_runtime_skill(character, skill):
			continue
		result.append(skill.legacy_id if not skill.legacy_id.is_empty() else skill.id)
	return result


static func get_registered_character_ids() -> Array[String]:
	var ids: Array[String] = []
	for character in CharacterRegistry.all():
		var legacy_id := character.legacy_id if not character.legacy_id.is_empty() else character.id
		if not get_skill_ids(legacy_id).is_empty():
			ids.append(legacy_id)
	return ids


static func has_skill_assignment(character_class_id: String) -> bool:
	return not get_skill_ids(character_class_id).is_empty()


static func get_source_clip(character: CharacterData, animation_key: String) -> String:
	if character == null or animation_key.is_empty():
		return ""
	var aliases: Variant = character.animation_aliases.get(animation_key, [animation_key])
	var candidates: Array = aliases if aliases is Array else [aliases]
	for alias in candidates:
		if character.animation_source_clips.has(alias):
			return str(character.animation_source_clips[alias])
	return str(character.animation_source_clips.get(animation_key, animation_key))


static func get_skill_set(character_class_id: String) -> Dictionary:
	var skills: Dictionary = {}
	var character := _get_character(character_class_id)
	if character == null:
		return skills
	if not character.skills.is_empty():
		for index in range(character.skills.size()):
			var skill := character.skills[index]
			if _is_active_runtime_skill(character, skill):
				var key := get_runtime_skill_id(character, skill, index)
				skills[key] = skill.to_game_dictionary()
		return skills
	for skill_id in get_skill_ids(character_class_id):
		var skill := SkillRegistry.get_by_id(str(skill_id))
		if skill != null:
			skills[str(skill_id)] = skill.to_game_dictionary()
	return skills


static func get_default_levels(character_class_id: String) -> Dictionary:
	var levels: Dictionary = {}
	for skill_id in get_skill_ids(character_class_id):
		levels[skill_id] = 1
	return levels


static func get_default_loadout(character_class_id: String) -> Dictionary:
	var character := _get_character(character_class_id)
	var result: Dictionary = {}
	for slot in COMBAT_SLOTS:
		result[slot] = ""
	if character == null:
		return result
	if not character.skills.is_empty():
		for index in range(character.skills.size()):
			var skill := character.skills[index]
			if skill == null or not skill.implemented or skill.cast_type in ["passive", "unassigned"]:
				continue
			if skill.slot_key in COMBAT_SLOTS:
				result[skill.slot_key] = get_runtime_skill_id(character, skill, index)
		return result
	for slot in character.skill_loadout:
		if not COMBAT_SLOTS.has(str(slot)):
			continue
		var canonical_id := str(character.skill_loadout[slot])
		var skill := SkillRegistry.get_by_id(canonical_id)
		if skill == null or not skill.implemented or skill.cast_type in ["passive", "unassigned"]:
			continue
		result[str(slot)] = skill.legacy_id if not skill.legacy_id.is_empty() else skill.id
	return result


## Combat slots granted when a hero profile is created.
static func get_starting_loadout(character_class_id: String) -> Dictionary:
	return get_default_loadout(character_class_id)


static func normalize_saved_skill_id(character_class_id: String, slot: String, skill_id: String) -> String:
	var candidate := str(skill_id)
	if candidate.is_empty():
		return candidate
	var class_key := character_class_id
	if not LEGACY_SLOT_REPLACEMENTS.has(class_key):
		var character := _get_character(class_key)
		if character != null and not character.id.is_empty():
			class_key = character.id
	var replacements: Dictionary = LEGACY_SLOT_REPLACEMENTS.get(class_key, {}).get(str(slot), {})
	if replacements.has(candidate):
		candidate = str(replacements[candidate])
	return canonicalize_skill_id(character_class_id, candidate)


static func canonicalize_skill_id(character_class_id: String, skill_id: String) -> String:
	var candidate := str(skill_id)
	if candidate.is_empty():
		return candidate
	var skill_set := get_skill_set(character_class_id)
	if skill_set.has(candidate):
		return candidate
	var legacy_skill := SkillRegistry.get_by_id(candidate)
	if legacy_skill == null or legacy_skill.animation_key.is_empty():
		return candidate
	for canonical_id in get_skill_ids(character_class_id):
		var canonical_skill := SkillRegistry.get_by_id(str(canonical_id))
		if canonical_skill != null and canonical_skill.animation_key == legacy_skill.animation_key:
			return str(canonical_id)
	return candidate
