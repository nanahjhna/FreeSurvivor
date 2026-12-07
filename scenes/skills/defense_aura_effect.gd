extends "res://scenes/skills/skill_effect_base.gd"

var _duration := 1.2
var _elapsed := 0.0
var _ring: MeshInstance3D
var _caster: Node3D
var _expanded := false

func cast(caster: Node3D, _target: Node3D, _direction: Vector3, _damage_multiplier: float, definition: Dictionary) -> void:
	_caster = caster
	global_position = caster.global_position
	global_position.y = 0.05
	_duration = maxf(0.6, float(definition.get("defense_buff_duration", 2.5)))
	_build_ring()
	_spawn_expand_tween()

func _build_ring() -> void:
	_ring = MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.7
	mesh.outer_radius = 1.0
	mesh.rings = 24
	mesh.ring_segments = 16
	_ring.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.12, 0.12, 0.75)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.15, 0.15, 1.0)
	mat.emission_energy_multiplier = 2.2
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = false
	_ring.material_override = mat
	_ring.scale = Vector3(0.2, 1.0, 0.2)
	add_child(_ring)

func _spawn_expand_tween() -> void:
	var tween := create_tween()
	tween.tween_property(_ring, "scale", Vector3(2.2, 1.0, 2.2), 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func(): _expanded = true)

func _process(delta: float) -> void:
	_elapsed += delta
	if _ring == null:
		return
	if is_instance_valid(_caster):
		global_position.x = _caster.global_position.x
		global_position.z = _caster.global_position.z
		global_position.y = 0.05
	if _expanded:
		var pulse := 1.0 + sin((_elapsed - 0.25) * 6.0) * 0.04
		_ring.scale = Vector3(2.2 * pulse, 1.0, 2.2 * pulse)
	if _duration - _elapsed <= 0.4:
		var mat := _ring.material_override as StandardMaterial3D
		if mat:
			var t := clampf((_duration - _elapsed) / 0.4, 0.0, 1.0)
			mat.albedo_color.a = 0.75 * t
			mat.emission_energy_multiplier = 2.2 * t
	if _elapsed >= _duration:
		queue_free()
