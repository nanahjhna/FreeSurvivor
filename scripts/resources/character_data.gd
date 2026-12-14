class_name CharacterData
extends Resource

@export var id: String = ""
@export var legacy_id: String = ""
@export var display_name: String = ""
@export var title: String = ""
@export var role: String = ""
@export var grade: String = "R"
@export var icon: String = "⚔️"
@export var color: Color = Color.WHITE
@export var unlocked: bool = true
## Diamonds required to unlock this character. Zero means the character is
## always available and does not use the character shop.
@export var unlock_cost_gems: int = 0
@export var model_scene: PackedScene
@export var model_scale: Vector3 = Vector3.ONE
@export var roster_preview_scale: Vector3 = Vector3.ONE
@export var detail_preview_scale: Vector3 = Vector3.ONE
@export_storage var animation_profile: String = ""
## Semantic action name -> ordered clip-name candidates from this model's AnimationPlayer.
## Example: {"AttackAlt": ["Bow_Release_RT", "Attack"]}
@export var animation_aliases: Dictionary = {}
## Legacy compatibility field. New combat uses explicit active SkillData entries instead of basic attacks.
@export var basic_attack_animation_keys := PackedStringArray()
## Optional GLB containing animations for this character's skeleton.
@export_file("*.glb", "*.gltf") var animation_source_path: String = ""
## Runtime animation name -> clip name in animation_source_path.
@export var animation_source_clips: Dictionary = {}
@export var animation_min_lengths: Dictionary = {}
## Source bone name to target bone name for models using a different rig.
@export var animation_bone_map: Dictionary = {}
## Reference ground speeds for the imported walk and run clips at the model's original scale.
## A value of zero uses the class's base movement speed to estimate the cadence.
@export var walk_animation_speed: float = 0.0
@export var run_animation_speed: float = 0.0
## Top leg bones whose locomotion tracks can be retained during a moving ranged attack.
@export var moving_attack_leg_roots: PackedStringArray = []
@export var base_str: int = 1
@export var base_agi: int = 1
@export var base_vit: int = 1
@export var base_int: int = 1
@export var base_dex: int = 1
@export var base_luk: int = 1
@export var base_hp: float = 100.0
@export var base_atk: float = 10.0
@export var base_def: float = 5.0
@export var base_spd: float = 6.0
## Character-owned skill definitions. These are embedded subresources in this
## .tres file so the character's effects and animation choices stay together.
@export var skills: Array[SkillData] = []
@export_file("*.tres") var augment_card_pack_path: String = ""
# Legacy migration fields. New characters should fill `skills` instead.
@export_storage var skill_ids: Array[String] = []
@export_storage var skill_loadout: Dictionary = {}
## Combat slot -> sound file path played when this character casts that slot.
## Example: {"q": "res://assets/audio/char01/q_example.mp3"}
@export var skill_sounds: Dictionary = {}
## Slot -> sound start time on the unscaled animation timeline.
@export var skill_sound_delays: Dictionary = {}
## Optional voice slot layered over the other attack sounds in combat.
@export var skill_voice_layer_slot: String = ""
## Optional independent voice clip played alongside each equipped skill sound.
@export_file("*.mp3", "*.wav", "*.ogg") var skill_voice_layer_path: String = ""
## Optional slots that receive the voice layer. Empty keeps the legacy all-slot behavior.
@export var skill_voice_layer_slots: PackedStringArray = PackedStringArray()
@export var signature_skill: String = ""
@export var weapon_name: String = ""
@export_enum("melee", "ranged") var attack_style: String = "melee"
@export var weapon_scene: PackedScene
@export var weapon_bone_name: String = ""
## Point to align with the mount, measured from the weapon scene root.
@export var weapon_grip_position: Vector3 = Vector3.ZERO
@export var weapon_hidden_nodes: PackedStringArray = []
## Offset on the hand, measured in character model units.
@export var weapon_mount_position: Vector3 = Vector3.ZERO
@export var weapon_mount_rotation_degrees: Vector3 = Vector3.ZERO
@export var weapon_mount_scale: Vector3 = Vector3.ONE
## Optional second grip. The supporting wrist's parents form the forearm and upper arm.
@export var weapon_support_bone_name: String = ""
## Contact point on the weapon, relative to the weapon scene root.
@export var weapon_support_grip_position: Vector3 = Vector3.ZERO
## Contact point relative to the supporting wrist, in character model units.
@export var weapon_support_palm_offset: Vector3 = Vector3.ZERO
## Supporting wrist rotation relative to the weapon.
@export var weapon_support_rotation_degrees: Vector3 = Vector3.ZERO
## Imported animation names that use the second grip. Empty applies to all clips.
@export var weapon_support_clips: PackedStringArray = []
@export var combat_style: String = ""
@export_multiline var description: String = ""
@export var appearance: String = ""


func get_base_attributes() -> Dictionary:
	return {"STR": base_str, "AGI": base_agi, "VIT": base_vit, "INT": base_int, "DEX": base_dex, "LUK": base_luk}


func get_character_skill_ids() -> Array[String]:
	var result: Array[String] = []
	if not skills.is_empty():
		for index in range(skills.size()):
			var skill := skills[index]
			if skill == null:
				continue
			if not skill.legacy_id.is_empty():
				result.append(skill.legacy_id)
			elif not skill.id.is_empty():
				result.append(skill.id)
			else:
				var kind := "passive" if skill.cast_type == "passive" else "skill"
				result.append("%s_%s_%02d" % [legacy_id if not legacy_id.is_empty() else id, kind, index])
		return result
	return skill_ids.duplicate()


func to_legacy_dictionary() -> Dictionary:
	return {
		"id": legacy_id if not legacy_id.is_empty() else id,
		"registry_id": id,
		"legacy_id": legacy_id,
		"name": display_name,
		"title": title,
		"role": role,
		"grade": grade,
		"icon": icon,
		"color": color,
		"unlocked": unlocked,
		"unlock_cost_gems": unlock_cost_gems,
		"model_scene": model_scene.resource_path if model_scene != null else "",
		"model_scale": model_scale,
		"roster_preview_scale": roster_preview_scale,
		"detail_preview_scale": detail_preview_scale,
		"animation_profile": animation_profile,
		"animation_aliases": animation_aliases.duplicate(true),
		"base_attributes": get_base_attributes(),
		"base_hp": base_hp,
		"base_atk": base_atk,
		"base_def": base_def,
		"base_spd": base_spd,
		"skill_ids": get_character_skill_ids(),
		"skill_loadout": skill_loadout.duplicate(true),
		"signature_skill": signature_skill,
		"weapon_name": weapon_name,
		"attack_style": attack_style,
		"weapon_scene": weapon_scene.resource_path if weapon_scene != null else "",
		"weapon_bone_name": weapon_bone_name,
		"weapon_mount_position": weapon_mount_position,
		"weapon_mount_rotation_degrees": weapon_mount_rotation_degrees,
		"weapon_mount_scale": weapon_mount_scale,
		"combat_style": combat_style,
		"desc": description,
		"appearance": appearance
	}
