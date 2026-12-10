extends Area3D
class_name SkillEffectBase

const HITBOX_RANGE_SCALE: float = 0.5
const IMPACT_VISUAL := preload("res://scenes/skills/sword_skill_visual.gd")
const DAMAGE_FOOTPRINT := preload("res://scenes/skills/damage_footprint.gd")

var damage_source := "other"
var _motion_hit_color := Color.WHITE
var _motion_hit_flashes := 0
var _motion_style := ""
var _footprint: DAMAGE_FOOTPRINT


var _border_style := ""
var _border_color := Color.WHITE
var _augment_count := 0

func configure_footprint(definition: Dictionary) -> void:
	_border_style = str(definition.get("motion_vfx", ""))
	_border_color = Color.from_string(str(definition.get("visual_color", "")), Color.WHITE)
	if _border_style.is_empty():
		var sword := str(definition.get("effect_visual", ""))
		if IMPACT_VISUAL.COLORS.has(sword):
			_border_style = "ground_impact" if definition.get("cast_pattern", "") == "ground_impact" else sword
			_border_color = Color("#ffbc54")
	_augment_count = int(definition.get("augment_count", 0))

func project_damage_footprint(shape: Shape3D, pose: Transform3D, ground_y: float) -> void:
	if _border_style.is_empty():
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
