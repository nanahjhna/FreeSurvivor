extends "res://scenes/skills/skill_effect_base.gd"

@export var damage: float = 38.0
var direction: Vector3 = Vector3.FORWARD
var hit_targets: Array[Node] = []
var lifetime: float = 0.65
var _footprint_ground_y := 0.0
var _slot_scale := 1.0
@onready var _collider: CollisionShape3D = $CollisionShape3D

func cast(caster: Node3D, _target: Node3D, cast_direction: Vector3, damage_multiplier: float, definition: Dictionary) -> void:
	apply_definition_visual(definition)
	setup(caster.global_position, cast_direction, damage_multiplier)
	if not _motion_style.is_empty():
		if _motion_style == "crescent":
			var box := _collider.shape as BoxShape3D
			REINA_VISUAL.attached(self, Vector3(0.0, -0.16, 0.0), REINA_VISUAL.Shape.CRESCENT,
				Vector2(box.size.x * 1.02, -_collider.position.z + box.size.z * 0.5),
				_motion_hit_color, lifetime * 0.70, 1.65)
		_footprint_ground_y = caster.global_position.y
		project_damage_footprint(_collider.shape, _collider.global_transform, _footprint_ground_y)

func setup(origin: Vector3, dir: Vector3, dmg_mult: float):
	global_position = origin + Vector3(0, 0.8, 0)
	direction = dir.slide(Vector3.UP).normalized()
	if direction.is_zero_approx():
		direction = Vector3.FORWARD
	var resolved_damage := float(get_meta("resolved_damage", 0.0))
	damage = resolved_damage if resolved_damage > 0.0 else 38.0 * dmg_mult
	look_at(global_position + direction, Vector3.UP)

func _ready():
	collision_layer = 4 # Layer 3: PlayerAttacks
	collision_mask = 2  # Layer 2: Enemies
	body_entered.connect(_on_body_entered)
	
	# Scale expands forward
	var range_multiplier := maxf(1.0, float(get_meta("range_multiplier", 1.0)))
	var effect_range := maxf(0.1, float(get_meta("effect_range", 3.5)))
	var length_multiplier := effect_range / 3.5
	var hitbox := $CollisionShape3D.shape.duplicate() as BoxShape3D
	hitbox.size *= HITBOX_RANGE_SCALE
	hitbox.size.x *= maxf(0.5, float(get_meta("hitbox_width_multiplier", 1.0)))
	hitbox.size.z *= maxf(0.5, float(get_meta("hitbox_range_multiplier", 1.0)))
	$CollisionShape3D.shape = hitbox
	var visual_scale := HITBOX_VISUAL_SCALE
	_slot_scale = slot_hitbox_scale({"skill_slot": str(get_meta("skill_slot", ""))})
	scale = Vector3(0.5 * range_multiplier, 0.5 * range_multiplier, 0.2 * length_multiplier) * visual_scale * _slot_scale
	var expanded_scale := Vector3(2.5 * range_multiplier, 1.2 * range_multiplier, 2.8 * length_multiplier) * visual_scale * _slot_scale
	var tween = create_tween()
	tween.tween_property(self, "scale", expanded_scale, lifetime * 0.7).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(queue_free)

func _physics_process(_delta: float):
	project_damage_footprint(_collider.shape, _collider.global_transform, _footprint_ground_y)
	if not monitoring:
		return
	# Damage any enemies in the overlapping bodies
	for body in get_overlapping_bodies():
		if body.is_in_group("enemies") and not hit_targets.has(body):
			hit_targets.append(body)
			hit_target(body, damage, true)

func _on_body_entered(body: Node):
	if body.is_in_group("enemies") and not hit_targets.has(body):
		hit_targets.append(body)
		hit_target(body, damage, true)
