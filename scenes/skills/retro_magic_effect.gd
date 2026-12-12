extends "res://scenes/skills/skill_effect_base.gd"

## Adapter that lets the BinbunVFX Vol.2 Node3D scenes participate in the
## game's Area3D-based damage pipeline without changing the vendor assets.
@export var vfx_scene_path: String = ""
@export_range(0.25, 3.0, 0.05) var vfx_scale: float = 1.0

var direction := Vector3.FORWARD
var damage: float = 0.0
var _remaining_range: float = 0.2
var _moving := false
var _hit_ids: Array[int] = []
var _vfx: Node3D
var _speed: float = 15.0
var _slot_scale: float = 1.0

@onready var _hit_shape: CollisionShape3D = $CollisionShape3D

func _ready() -> void:
	collision_layer = 4
	collision_mask = 2
	monitoring = true
	monitorable = false
	_slot_scale = slot_hitbox_scale({"skill_slot": str(get_meta("skill_slot", ""))})

func cast(caster: Node3D, _target: Node3D, cast_direction: Vector3, damage_multiplier: float, definition: Dictionary) -> void:
	direction = cast_direction.slide(Vector3.UP).normalized()
	if direction.is_zero_approx():
		direction = -caster.global_basis.z.slide(Vector3.UP).normalized()
	damage = float(get_meta("resolved_damage", 0.0))
	if damage <= 0.0:
		damage = 30.0 * damage_multiplier
	var effect_range := maxf(2.0, float(get_meta("effect_range", 6.0)))
	_slot_scale = slot_hitbox_scale(definition)
	var configured_path := str(definition.get("retro_vfx_scene", vfx_scene_path))
	_moving = configured_path.contains("/projectile/") or configured_path.contains("/mega_projectile/")
	if _moving:
		global_position = caster.global_position + Vector3.UP * 0.9
		look_at(global_position + direction, Vector3.UP)
		_remaining_range = effect_range
		_speed = 15.0 if configured_path.contains("/projectile/") else 12.0
		_set_box_shape()
	else:
		var impact_offset := minf(effect_range * 0.42, 3.4)
		global_position = caster.global_position + direction * impact_offset + Vector3.UP * 0.05
		if configured_path.contains("/pillar/"):
			global_position = caster.global_position + Vector3.UP * 0.02
		_remaining_range = 0.24
		_set_burst_shape(effect_range)
	_spawn_vfx(configured_path)

func _set_box_shape() -> void:
	var box := BoxShape3D.new()
	box.size = Vector3(1.55, 1.25, 1.8)
	box.size *= HITBOX_WIDTH_SCALE * _slot_scale
	_hit_shape.shape = box
	_hit_shape.disabled = false

func _set_burst_shape(effect_range: float) -> void:
	var sphere := SphereShape3D.new()
	sphere.radius = clampf(effect_range * 0.48 * HITBOX_VISUAL_SCALE * _slot_scale, 1.35, 3.6 * HITBOX_VISUAL_SCALE * _slot_scale)
	_hit_shape.shape = sphere
	_hit_shape.disabled = false

func _spawn_vfx(path: String) -> void:
	if path.is_empty():
		return
	var packed := load(path) as PackedScene
	if packed == null:
		push_warning("Binbun VFX 씬을 불러오지 못했습니다: %s" % path)
		return
	_vfx = packed.instantiate() as Node3D
	if not is_instance_valid(_vfx):
		return
	# Blast/pillar controllers default to looping. Set one_shot before entering
	# the tree so their autoplay path also respects the single cast lifetime.
	if _vfx.has_method("play"):
		_vfx.set("one_shot", true)
	add_child(_vfx)
	if is_instance_valid(_vfx):
		_vfx.position = Vector3.ZERO
		_vfx.scale = Vector3.ONE * vfx_scale * HITBOX_VISUAL_SCALE * _slot_scale
	if _vfx.has_method("play"):
		_vfx.call("play")
	elif _vfx.has_method("open"):
		_vfx.call("open")
	var vfx_lifetime := 1.9 if not _moving else maxf(0.9, _remaining_range / _speed + 0.45)
	get_tree().create_timer(vfx_lifetime, false).timeout.connect(_free_vfx)

func _free_vfx() -> void:
	if is_instance_valid(_vfx):
		_vfx.queue_free()

func _physics_process(delta: float) -> void:
	_check_hits()
	if _moving:
		var travel := minf(_speed * delta, _remaining_range)
		global_position += direction * travel
		_remaining_range -= travel
	else:
		_remaining_range -= delta
	if _remaining_range <= 0.0:
		queue_free()

func _check_hits() -> void:
	for body in get_overlapping_bodies():
		_hit_body(body)

func _hit_body(body: Node) -> void:
	if not is_instance_valid(body) or not body.is_in_group("enemies"):
		return
	var id := body.get_instance_id()
	if _hit_ids.has(id):
		return
	_hit_ids.append(id)
	hit_target(body, damage, false)
