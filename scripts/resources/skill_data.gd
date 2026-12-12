class_name SkillData
extends Resource

@export var id: String = ""
@export var legacy_id: String = ""
@export var champion_id: String = ""
@export var champion_name: String = ""
@export var slot_key: String = ""
@export var reference_name: String = ""
@export_multiline var reference_description: String = ""
@export var icon: String = "✨"
@export var icon_url: String = ""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var cost: int = 0
@export var cooldown: float = 0.0
@export var damage_ratio: float = 0.0
@export var cooldown_step: float = 0.0
@export var damage_step: float = 0.0
@export var range: float = 10.0
@export var unlock_level: int = 1
## Allows this skill to be triggered by hand when equipped in the R slot.
@export var manual_ultimate: bool = false
@export var cast_type: String = "unassigned"
## Semantic animation key looked up in CharacterData.animation_aliases.
@export var animation_key: String = "AttackAlt"
## Optional branch-specific animation keys used by run-only skill evolution.
@export var evolution_animation_keys: Dictionary = {}
## Positive values protect the skill animation and cap playback at this many seconds.
@export var animation_duration: float = 0.0
## Optional ordered animation aliases for a combo skill.
@export var animation_sequence: PackedStringArray = PackedStringArray()
## Delay from animation start until the hit effect is created.
@export var impact_delay: float = 0.0
## Optional forward movement for dash skills. Zero keeps the caster in place.
@export_range(0.0, 20.0, 0.1) var dash_distance: float = 0.0
## Time base for dash_distance. Scaled by skill playback rate at cast time.
@export_range(0.0, 3.0, 0.01) var dash_duration: float = 0.0
## Optional temporary shield granted when the skill starts, based on magic power.
@export var shield_magic_ratio: float = 0.0
@export_range(0.0, 10.0, 0.1) var shield_duration: float = 0.0
@export_range(0.0, 10.0, 0.05) var defense_buff_ratio: float = 0.0
@export_range(0.0, 30.0, 0.1) var defense_buff_duration: float = 0.0
## Optional effect timings for a combo skill, measured from cast start.
@export var effect_sequence_delays: PackedFloat32Array = PackedFloat32Array()
## Optional per-effect damage ratios for a combo skill.
@export var effect_sequence_damage_ratios: PackedFloat32Array = PackedFloat32Array()
@export var bonus_type: String = "physical"
@export var effect_scene: PackedScene
@export var effect_color: Color = Color.WHITE
## Presentation preset for the registered effect scene.
@export_enum("legacy", "sword_cut", "sword_sweep", "sword_impact", "sword_combo",
	"maria_kick", "maria_combo", "maria_dash", "maria_slam") var effect_visual: String = "legacy"
## Limb-mounted presentation and cue times in seconds on the source clip.
@export var motion_vfx: String = ""
@export var motion_vfx_times: PackedFloat32Array = []
## Optional BinbunVFX Vol.2 scene used by the retro-magic effect adapter.
@export var retro_vfx_scene: String = ""
@export var uses_magic_power: bool = false
@export var cast_pattern: String = ""
@export var projectile_count: int = 1
@export var spread_radians: float = 0.0
@export var projectile_pierce: int = 1
@export_range(0.25, 3.0, 0.05) var wave_width_multiplier: float = 1.0
## Character-specific forgiveness for directional hitboxes. Visual scale stays
## independent so a narrow-looking projectile can still have a fair contact
## margin without changing unrelated characters.
@export_range(0.5, 3.0, 0.05) var hitbox_width_multiplier: float = 1.0
@export_range(0.5, 2.0, 0.05) var hitbox_range_multiplier: float = 1.0
@export_range(0.0, 20.0, 0.1) var knockback_distance: float = 0.0
@export_range(0.0, 2.0, 0.01) var knockback_duration: float = 0.0
## Minimum nearby enemies required before auto battle considers an area skill.
@export var auto_min_targets: int = 2
## Optional weight used by the auto-battle utility score. Slot defaults are used when zero.
@export var auto_priority: float = 0.0
## Semantic role used by the situation-aware auto-battle planner.
## Empty values are inferred from cast_type, bonus_type, slot, and dash data.
@export var auto_role: String = ""
## Extra score when this skill can affect an elite or boss.
@export var auto_boss_bonus: float = 0.0
## Extra score for reducing immediate incoming threat.
@export var auto_threat_weight: float = 0.0
## Fraction of damage that may be wasted before a candidate is rejected.
@export_range(0.0, 1.0, 0.05) var auto_overkill_tolerance: float = 0.15
@export var heal_ratio: float = 0.0
@export var passive_handler: String = ""
@export var regen_delay: float = 0.0
@export var hp_regen_ratio: float = 0.0
@export var implemented: bool = false
@export var support_status: String = "unimplemented"


func to_game_dictionary() -> Dictionary:
	return {
		"name": display_name if not display_name.is_empty() else reference_name,
		"icon": icon,
		"desc": description if not description.is_empty() else reference_description,
		"base_cd": cooldown,
		"base_dmg_ratio": damage_ratio,
		"cd_step": cooldown_step,
		"dmg_step": damage_step,
		"cost_base": cost,
		"range": range,
		"unlock_level": unlock_level,
		"manual_ultimate": manual_ultimate,
		"cast_type": cast_type,
		"animation_key": animation_key,
		"evolution_animation_keys": evolution_animation_keys,
		"animation_duration": animation_duration,
		"animation_sequence": animation_sequence,
		"impact_delay": impact_delay,
		"dash_distance": dash_distance,
		"dash_duration": dash_duration,
		"shield_magic_ratio": shield_magic_ratio,
		"shield_duration": shield_duration,
		"defense_buff_ratio": defense_buff_ratio,
		"defense_buff_duration": defense_buff_duration,
		"effect_sequence_delays": effect_sequence_delays,
		"effect_sequence_damage_ratios": effect_sequence_damage_ratios,
		"bonus_type": bonus_type,
		"effect_scene": effect_scene.resource_path if effect_scene != null else "",
		"visual_color": effect_color.to_html(false),
		"effect_visual": effect_visual,
		"motion_vfx": motion_vfx,
		"motion_vfx_times": motion_vfx_times,
		"retro_vfx_scene": retro_vfx_scene,
		"uses_magic_power": uses_magic_power,
		"cast_pattern": cast_pattern,
		"projectile_count": projectile_count,
		"spread_radians": spread_radians,
		"projectile_pierce": projectile_pierce,
		"wave_width_multiplier": wave_width_multiplier,
		"hitbox_width_multiplier": hitbox_width_multiplier,
		"hitbox_range_multiplier": hitbox_range_multiplier,
		"knockback_distance": knockback_distance,
		"knockback_duration": knockback_duration,
		"auto_min_targets": auto_min_targets,
		"auto_priority": auto_priority,
		"auto_role": auto_role,
		"auto_boss_bonus": auto_boss_bonus,
		"auto_threat_weight": auto_threat_weight,
		"auto_overkill_tolerance": auto_overkill_tolerance,
		"heal_ratio": heal_ratio,
		"passive_handler": passive_handler,
		"regen_delay": regen_delay,
		"hp_regen_ratio": hp_regen_ratio,
		"game_ready": implemented,
		"game_support_status": support_status
	}
