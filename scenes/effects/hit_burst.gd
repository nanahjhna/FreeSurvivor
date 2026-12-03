extends Node3D
## Lightweight procedural impact burst for melee and skill hits.
## It intentionally uses a few unshaded meshes instead of imported textures so
## dense waves remain readable on mobile without adding asset or draw-call debt.

var _critical := false
var _heavy := false
var _burst_color := Color("#ffc857")
var _ring: MeshInstance3D
var _flash: OmniLight3D
var _parts: Array[MeshInstance3D] = []
var _tween: Tween


func setup(critical: bool = false, heavy: bool = false) -> void:
	_critical = critical
	_heavy = heavy
	_burst_color = Color("#ff593d") if critical else (Color("#ff9f43") if heavy else Color("#ffd166"))
	_build_visuals()
	_play_burst()


func _build_visuals() -> void:
	if _ring != null:
		return
	var material := _make_material(_burst_color, 2.8)
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.22 if not _critical else 0.30
	ring_mesh.outer_radius = 0.29 if not _critical else 0.38
	ring_mesh.rings = 20
	ring_mesh.ring_segments = 8
	_ring = MeshInstance3D.new()
	_ring.name = "ImpactRing"
	_ring.mesh = ring_mesh
	_ring.rotation.x = PI * 0.5
	_ring.material_override = material
	add_child(_ring)

	var spark_count := 12 if _critical else (8 if _heavy else 5)
	for index in range(spark_count):
		var angle := TAU * float(index) / float(spark_count)
		var spark := MeshInstance3D.new()
		spark.name = "Spark_%02d" % index
		var spark_mesh := BoxMesh.new()
		spark_mesh.size = Vector3(0.07, 0.07, 0.42 if not _critical else 0.58)
		spark.mesh = spark_mesh
		spark.material_override = _make_material(_burst_color.lightened(0.18), 3.6)
		spark.position = Vector3(cos(angle) * 0.18, 0.06, sin(angle) * 0.18)
		spark.rotation.y = -angle
		add_child(spark)
		_parts.append(spark)

	if _critical or _heavy:
		_flash = OmniLight3D.new()
		_flash.name = "ImpactFlash"
		_flash.light_color = _burst_color
		_flash.light_energy = 3.5 if not _critical else 6.5
		_flash.omni_range = 2.8 if not _critical else 3.8
		_flash.shadow_enabled = false
		add_child(_flash)


func _make_material(color: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(color.r, color.g, color.b, 0.95)
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	material.no_depth_test = true
	return material


func _play_burst() -> void:
	var duration := 0.34 if not _critical else 0.46
	_ring.scale = Vector3(0.18, 0.18, 0.18)
	_ring.rotation.y = 0.0
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(_ring, "scale", Vector3(1.65, 1.65, 1.65) if not _critical else Vector3(2.0, 2.0, 2.0), duration)
	_tween.tween_property(_ring, "rotation:y", TAU * 0.5, duration)
	if _flash != null:
		_tween.tween_property(_flash, "light_energy", 0.0, duration * 0.7)
	for spark in _parts:
		var direction := Vector3(spark.position.x, randf_range(-0.05, 0.22), spark.position.z).normalized()
		var distance := randf_range(0.75, 1.35) if not _critical else randf_range(1.05, 1.75)
		_tween.tween_property(spark, "position", direction * distance, duration)
		_tween.tween_property(spark, "scale", Vector3(0.35, 0.35, 0.18), duration)
	_tween.set_parallel(false)
	_tween.tween_callback(queue_free)
