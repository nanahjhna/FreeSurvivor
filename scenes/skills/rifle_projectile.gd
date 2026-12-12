extends "res://scenes/skills/skill_effect_base.gd"

@export var speed: float = 28.0
@export var lifetime: float = 1.4

var _direction: Vector3 = Vector3.FORWARD
var _damage: float = 0.0
var _remaining_hits: int = 1
var _hit_targets: Array[Node] = []
var _visual_only: bool = false
var _slot_scale: float = 1.0
@onready var _collider: CollisionShape3D = $CollisionShape3D
@onready var _mesh: MeshInstance3D = $MeshInstance3D


func cast(caster: Node3D, _target: Node3D, cast_direction: Vector3, damage_multiplier: float, definition: Dictionary) -> void:
	var direction := Vector3(cast_direction.x, 0.0, cast_direction.z).normalized()
	if direction.is_zero_approx():
		direction = -caster.global_basis.z
	_direction = direction.normalized()
	var resolved_damage := float(get_meta("resolved_damage", 0.0))
	_damage = resolved_damage if resolved_damage > 0.0 else float(caster.get("base_attack_damage")) * damage_multiplier
	_remaining_hits = maxi(1, int(definition.get("projectile_pierce", 1)))
	_visual_only = (not not (definition.get("visual_only", false)))
	_slot_scale = slot_hitbox_scale(definition)
	apply_definition_visual(definition)
	var muzzle := caster.find_child("Muzzle", true, false) as Node3D
	if muzzle != null:
		global_position = muzzle.global_position
	else:
		global_position = caster.global_position + Vector3.UP * 1.0 + _direction * 0.8
	look_at(global_position + _direction, Vector3.UP)


func _ready() -> void:
	collision_layer = 4
	collision_mask = 2
	monitoring = true
	body_entered.connect(_on_body_entered)
	_slot_scale = slot_hitbox_scale({"skill_slot": str(get_meta("skill_slot", ""))})
	var shape := _collider.shape.duplicate() as SphereShape3D
	shape.radius *= HITBOX_WIDTH_SCALE * _slot_scale
	_collider.shape = shape
	_mesh.scale = Vector3.ONE * HITBOX_VISUAL_SCALE * _slot_scale
	var range_multiplier := maxf(1.0, float(get_meta("range_multiplier", 1.0)))
	scale = Vector3.ONE * range_multiplier
	var effect_range := maxf(0.1, float(get_meta("effect_range", speed * lifetime)))
	lifetime = effect_range / speed


func _physics_process(delta: float) -> void:
	global_position += _direction * speed * delta
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()


func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("enemies") or _hit_targets.has(body):
		return
	_hit_targets.append(body)
	if _visual_only:
		queue_free()
		return
	hit_target(body, _damage, true)
	_remaining_hits -= 1
	if _remaining_hits <= 0:
		queue_free()
