extends Area3D
class_name SkillEffectBase

## Shared combat readability tuning. The old 0.5 value made crowded waves
## visually impressive but mechanically too narrow, especially for line and
## spin skills. Keep these values in one place so hitboxes and projected
## footprints can be tuned together.
const HITBOX_RANGE_SCALE: float = 0.75
const HITBOX_WIDTH_SCALE: float = 1.18
const HITBOX_VISUAL_SCALE: float = 1.18
const NON_W_HITBOX_SCALE: float = 1.50
const Q_E_WIDTH_SCALE: float = 0.80
const ULTIMATE_HITBOX_SCALE: float = 2.00
const IMPACT_VISUAL := preload("res://scenes/skills/sword_skill_visual.gd")
const DAMAGE_FOOTPRINT := preload("res://scenes/skills/damage_footprint.gd")
const REINA_VISUAL := preload("res://scenes/skills/reina_skill_visual.gd")
const MARIA_VISUAL := preload("res://scenes/skills/maria_skill_visual.gd")

static func slot_hitbox_scale(definition: Dictionary) -> float:
	match str(definition.get("skill_slot", "")):
		"w":
			return 1.0
		"r":
			return ULTIMATE_HITBOX_SCALE
		"q", "e":
			return NON_W_HITBOX_SCALE
	return 1.0

static func slot_width_scale(definition: Dictionary) -> float:
	match str(definition.get("skill_slot", "")):
		"q", "e":
			return Q_E_WIDTH_SCALE
	return 1.0

var damage_source := "other"
var _motion_hit_color := Color.WHITE
var _motion_hit_flashes := 0
var _motion_style := ""
var _footprint: DAMAGE_FOOTPRINT


var _border_style := ""
var _border_color := Color.WHITE
var _augment_count := 0
var _footprint_disabled := false

func configure_footprint(definition: Dictionary) -> void:
	# CHAR01 Q is an airborne kick/impact wave. Its damage footprint reads as
	# an unrelated pair of footsteps on the ground, so keep the attack cue in
	# the travelling wave and omit only this slot's ground projection.
	_footprint_disabled = (
		str(definition.get("skill_slot", "")) == "q" \
		and str(definition.get("effect_visual", "")) == MARIA_VISUAL.KICK
	) or (
		str(definition.get("skill_slot", "")) == "q" \
		and definition.has("reina_branch")
	)
	if _footprint_disabled:
		_border_style = ""
		return
	_border_style = str(definition.get("motion_vfx", ""))
	_border_color = Color.from_string(str(definition.get("visual_color", "")), Color.WHITE)
	if _border_style.is_empty():
		var sword := str(definition.get("effect_visual", ""))
		if MARIA_VISUAL.FOOTPRINTS.has(sword):
			_border_style = MARIA_VISUAL.FOOTPRINTS[sword]
			_border_color = MARIA_VISUAL.COLORS[sword]
		elif IMPACT_VISUAL.COLORS.has(sword):
			_border_style = "ground_impact" if definition.get("cast_pattern", "") == "ground_impact" else sword
			_border_color = Color("#ffbc54")
	_augment_count = int(definition.get("augment_count", 0))

func project_damage_footprint(shape: Shape3D, pose: Transform3D, ground_y: float) -> void:
	if _footprint_disabled or _border_style.is_empty():
		return
	if _footprint == null:
		_footprint = DAMAGE_FOOTPRINT.new()
		_footprint.name = "DamageFootprint"
		_footprint.configure(_border_style, _border_color, _augment_count)
		add_child(_footprint)
	_footprint.project_shape(shape, pose, ground_y)

func hit_target(body: Node, amount: float, critical: bool, knockback_direction: Vector3 = Vector3.ZERO, knockback_distance: float = 0.0, knockback_duration: float = 0.0) -> void:
	if _motion_hit_flashes > 0 and body is Node3D:
		var host := get_parent_node_3d()
		if host != null:
			_motion_hit_flashes -= 1
			IMPACT_VISUAL.colored_spark(host, body.global_position + Vector3.UP * 0.85, _motion_hit_color, 0.94, 6)
	if body is BaseMonster:
		body.take_damage(amount, critical, damage_source)
		if knockback_distance > 0.0 and knockback_duration > 0.0:
			body.apply_knockback(knockback_direction, knockback_distance, knockback_duration)
	elif body.has_method("take_damage"):
		body.call("take_damage", amount, critical)

## All active skill scenes share this cast contract so the manager can create
## them from skill data without knowing each concrete effect class.
func cast(
	_caster: Node3D,
	_target: Node3D,
	_direction: Vector3,
	_damage_multiplier: float,
	_definition: Dictionary
) -> void:
	push_warning("SkillEffectBase.cast() must be implemented by a concrete skill effect.")


func apply_definition_visual(definition: Dictionary) -> void:
	var color_text := str(definition.get("visual_color", ""))
	_motion_style = str(definition.get("motion_vfx", ""))
	if not _motion_style.is_empty():
		var legacy_mesh := get_node_or_null("MeshInstance3D") as MeshInstance3D
		if legacy_mesh != null:
			legacy_mesh.hide()
		_motion_hit_color = Color.from_string(color_text, Color.WHITE)
		_motion_hit_flashes = 3
		return
	if color_text.is_empty():
		return
	var mesh := get_node_or_null("MeshInstance3D") as MeshInstance3D
	if mesh == null:
		return
	var effect_color := Color.from_string(color_text, Color.WHITE)
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(effect_color.r, effect_color.g, effect_color.b, 0.62)
	material.emission_enabled = true
	material.emission = effect_color
	material.emission_energy_multiplier = 2.7
	mesh.material_override = material
