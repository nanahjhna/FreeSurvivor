extends "res://scenes/skills/skill_effect_base.gd"

@export var damage: float = 65.0
var hit_targets: Array[Node] = []
var lifetime: float = 0.55
var _footprint_ground_y := 0.0
var _slot_scale := 1.0
@onready var _collider: CollisionShape3D = $CollisionShape3D

func cast(caster: Node3D, _target: Node3D, direction: Vector3, damage_multiplier: float, definition: Dictionary) -> void:
	apply_definition_visual(definition)
	setup(caster.global_position, damage_multiplier)
	_footprint_ground_y = caster.global_position.y
	project_damage_footprint(_collider.shape, _collider.global_transform, _footprint_ground_y)
	if _motion_style in ["knee_punch", "crescent_finisher"]:
		var radius := maxf(0.1, float(get_meta("effect_range", 8.5))) * HITBOX_VISUAL_SCALE * _slot_scale
		var center := caster.global_position + Vector3.UP * 0.9
		var fist := caster.get_node_or_null("MartialSkillVisual")
		if fist != null:
			center.y = maxf(center.y, Vector3(fist.call("slam_contact")).y)
		REINA_VISUAL.play(self, center, direction, REINA_VISUAL.Shape.AIR_RING,
			Vector2.ONE * radius, _motion_hit_color, lifetime, 1.04, 1.84)
		if not definition.get("visual_only", false):
			var camera := caster.get_viewport().get_camera_3d()
			if camera != null and camera.has_method("shake"):
				camera.call("shake", 0.13, 0.16)

func setup(origin: Vector3, dmg_mult: float):
	global_position = origin + Vector3(0, 0.5, 0)
	var resolved_damage := float(get_meta("resolved_damage", 0.0))
	damage = resolved_damage if resolved_damage > 0.0 else 65.0 * dmg_mult

func _ready():
	collision_layer = 4 # Layer 3: PlayerAttacks
	collision_mask = 2  # Layer 2: Enemies
	body_entered.connect(_on_body_entered)
	
	var effect_range := maxf(0.1, float(get_meta("effect_range", 8.5)))
	var size_multiplier := effect_range / 8.5
	var visual_scale := HITBOX_VISUAL_SCALE
	_slot_scale = slot_hitbox_scale({"skill_slot": str(get_meta("skill_slot", ""))})
	scale = Vector3(0.1, 0.1, 0.1) * size_multiplier * visual_scale * _slot_scale
	var tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "scale", Vector3.ONE * size_multiplier * visual_scale * _slot_scale, lifetime).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.set_parallel(false)
	tween.tween_callback(queue_free)

func _physics_process(_delta: float):
	project_damage_footprint(_collider.shape, _collider.global_transform, _footprint_ground_y)
	if not monitoring:
		return
	for body in get_overlapping_bodies():
		if body.is_in_group("enemies") and not hit_targets.has(body):
			hit_targets.append(body)
			hit_target(body, damage, true)

func _on_body_entered(body: Node):
	if body.is_in_group("enemies") and not hit_targets.has(body):
		hit_targets.append(body)
		hit_target(body, damage, true)
