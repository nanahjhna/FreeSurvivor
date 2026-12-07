extends Node3D
## Lightweight procedural impact burst for melee and skill hits.
## Batch the sparks of each hit and share their meshes and materials.

static var _styles: Dictionary = {}

var _critical := false
var _heavy := false
var _burst_color := Color("#ffc857")
var _ring: MeshInstance3D
var _flash: OmniLight3D
var _sparks: MultiMesh
var _spark_start: Array[Vector3] = []
var _spark_end: Array[Vector3] = []
var _spark_rotation: Array[Basis] = []


func setup(critical: bool = false, heavy: bool = false) -> void:
	_critical = critical
	_heavy = heavy
	_burst_color = Color("#ff593d") if critical else (Color("#ff9f43") if heavy else Color("#ffd166"))
	_build_visuals()
	_play_burst()


func _build_visuals() -> void:
	if _ring != null:
		return
	var style := _get_style()
	_ring = MeshInstance3D.new()
	_ring.name = "ImpactRing"
	_ring.mesh = style["ring"]
	_ring.rotation.x = PI * 0.5
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)

	var spark_count := 12 if _critical else (8 if _heavy else 5)
	_sparks = MultiMesh.new()
	_sparks.transform_format = MultiMesh.TRANSFORM_3D
	_sparks.mesh = style["spark"]
	_sparks.instance_count = spark_count
	# Include the entire burst so culling does not depend on the initial poses.
	_sparks.custom_aabb = AABB(Vector3(-2.2, -2.2, -2.2), Vector3(4.4, 4.4, 4.4))
	for index in range(spark_count):
		var angle := TAU * float(index) / float(spark_count)
		var start := Vector3(cos(angle) * 0.18, 0.06, sin(angle) * 0.18)
		var direction := Vector3(start.x, randf_range(-0.05, 0.22), start.z).normalized()
		var distance := randf_range(0.75, 1.35) if not _critical else randf_range(1.05, 1.75)
		_spark_start.append(start)
		_spark_end.append(direction * distance)
		_spark_rotation.append(Basis(Vector3.UP, -angle))
	var sparks_visual := MultiMeshInstance3D.new()
	sparks_visual.multimesh = _sparks
	sparks_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_update_sparks(0.0)
	add_child(sparks_visual)

	if (_critical or _heavy) and not OS.has_feature("android"):
		_flash = OmniLight3D.new()
		_flash.name = "ImpactFlash"
		_flash.light_color = _burst_color
		_flash.light_energy = 3.5 if not _critical else 6.5
		_flash.omni_range = 2.8 if not _critical else 3.8
		_flash.shadow_enabled = false
		add_child(_flash)


func _get_style() -> Dictionary:
	var key := 2 if _critical else (1 if _heavy else 0)
	if not _styles.has(key):
		var ring := TorusMesh.new()
		ring.inner_radius = 0.30 if _critical else 0.22
		ring.outer_radius = 0.38 if _critical else 0.29
		ring.rings = 20
		ring.ring_segments = 8
		ring.material = _make_material(_burst_color, 2.8)
		var spark := BoxMesh.new()
		spark.size = Vector3(0.07, 0.07, 0.58 if _critical else 0.42)
		spark.material = _make_material(_burst_color.lightened(0.18), 3.6)
		_styles[key] = {"ring": ring, "spark": spark}
	return _styles[key]


func _update_sparks(progress: float) -> void:
	var scale_basis := Basis.from_scale(Vector3.ONE.lerp(Vector3(0.35, 0.35, 0.18), progress))
	for index in range(_spark_start.size()):
		var origin := _spark_start[index].lerp(_spark_end[index], progress)
		_sparks.set_instance_transform(index, Transform3D(_spark_rotation[index] * scale_basis, origin))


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
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_ring, "scale", Vector3(1.65, 1.65, 1.65) if not _critical else Vector3(2.0, 2.0, 2.0), duration)
	tween.tween_property(_ring, "rotation:y", TAU * 0.5, duration)
	tween.tween_method(_update_sparks, 0.0, 1.0, duration)
	if _flash != null:
		tween.tween_property(_flash, "light_energy", 0.0, duration * 0.7)
	tween.chain().tween_callback(queue_free)
