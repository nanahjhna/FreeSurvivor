class_name SwordSkillVisual
extends Node3D
## Mesh ribbons are cached. Only material uniforms and transforms animate per cast.

const RIBBON_SHADER := preload("res://scenes/skills/sword_ribbon.gdshader")
const FLOW_MAP := preload("res://scenes/skills/skill_flow.png")
const SPARK_SHADER := preload("res://scenes/skills/sword_spark.gdshader")
const MARTIAL_GLOW_SHADER := preload("res://scenes/skills/martial_glow.gdshader")
const COLORS := {
	"sword_cut": Color("#39b8ff"),
	"sword_sweep": Color("#ff991c"),
	"sword_impact": Color("#ff701f"),
	"sword_combo": Color("#be61ff"),
}
const SEGMENTS := 30
static var _ribbon_meshes: Dictionary = {}
static var _spark_fade: GradientTexture1D
static var _martial_halo: QuadMesh

var _duration := 0.4
var _age := 0.0
var _ribbons: Array[MeshInstance3D] = []
var _materials: Array[ShaderMaterial] = []
var _stretch := 0.0


static func wave(host: Node3D, style: String, step: int, dimensions: Vector3, duration: float, clear_edge := false) -> void:
	var effect := _mount(host, Vector3.ZERO, duration)
	var final_strike := style == "sword_combo" and step == 2
	var volume_boost := 1.28 if final_strike else 1.14
	effect.scale = dimensions * volume_boost
	var color: Color = COLORS[style]
	if final_strike:
		color = Color("#ef8dff")
	var key := "%s_%d" % [style, step]
	if not _ribbon_meshes.has(key):
		_ribbon_meshes[key] = _wave_mesh(style, step)
	var ribbon := effect._renderer(_ribbon_meshes[key], color)
	if clear_edge:
		ribbon.material_override.set_shader_parameter("clear_edge", 1.0)
		ribbon.material_override.render_priority = 4
	effect._particles(34 if final_strike else 17, color, Vector3.FORWARD + Vector3.UP * 0.35, 7.2 if final_strike else 6.1, 2.8, 0.36 if final_strike else 0.31, 0.050 if final_strike else 0.040)
	if final_strike and not OS.has_feature("android"):
		effect._particles(18, color.lightened(0.35), Vector3(0.0, 0.55, -0.35), 8.4, 2.0, 0.42, 0.042)


static func ground(host: Node3D, world_point: Vector3, radius: float) -> void:
	var effect := _mount(host, host.to_local(world_point), 0.68)
	var color: Color = COLORS["sword_impact"]
	if not _ribbon_meshes.has("ring"):
		_ribbon_meshes["ring"] = _ring_mesh()
	if not _ribbon_meshes.has("fractures"):
		_ribbon_meshes["fractures"] = _fracture_mesh()
	var cracks := effect._renderer(_ribbon_meshes["fractures"], color)
	cracks.scale = Vector3(radius * 1.12, 1.0, radius * 1.12)
	var leading := effect._renderer(_ribbon_meshes["ring"], Color("#ffc654"))
	leading.position.y = 0.025
	var echo := effect._renderer(_ribbon_meshes["ring"], color)
	echo.position.y = 0.085
	echo.rotation.y = PI
	effect._stretch = radius * 1.12
	effect._set_ring(1, 0.0, 1.0)
	effect._set_ring(2, 0.0, 0.62)
	var burst := effect._renderer(_cached_spark_mesh(), Color("#ffbd48"))
	burst.position.y = 0.38
	burst.scale = Vector3(2.8, 2.25, 2.8)
	effect._particles(44, Color("#ffb442"), Vector3.UP, 8.0, 5.8, 0.58, 0.18)
	effect._particles(22, Color("#cc6d37"), Vector3.UP, 5.6, 3.2, 0.70, 0.17)
	if not OS.has_feature("android"):
		effect._particles(16, Color("#ffe29a"), Vector3(0.0, 1.0, 0.12), 6.8, 1.9, 0.82, 0.060)


static func spark(host: Node3D, world_point: Vector3, style: String, strength: float = 1.0) -> void:
	var effect := _mount(host, host.to_local(world_point), 0.30)
	effect.scale = Vector3.ONE * strength * 1.32
	var tint: Color = COLORS[style]
	var flashes := effect._renderer(_cached_spark_mesh(), tint)
	flashes.rotation.y = 0.45
	effect._particles(13, tint.lightened(0.2), Vector3.UP, 6.2 * strength, 2.2, 0.34, 0.050)
	if not OS.has_feature("android"):
		effect._particles(7, tint.lightened(0.45), Vector3(0.0, 0.8, -0.2), 7.4 * strength, 1.4, 0.28, 0.034)

static func colored_spark(host: Node3D, world_point: Vector3, color: Color, strength: float, particles: int) -> void:
	var effect := _mount(host, host.to_local(world_point), 0.25)
	effect.scale = Vector3.ONE * strength
	effect._renderer(_cached_spark_mesh(), color).rotation.y = 0.45
	if _martial_halo == null:
		_martial_halo = QuadMesh.new()
		_martial_halo.size = Vector2(1.6, 1.6)
	var halo := MeshInstance3D.new()
	halo.mesh = _martial_halo
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = MARTIAL_GLOW_SHADER
	material.set_shader_parameter("tint", color)
	material.set_shader_parameter("radial", true)
	halo.material_override = material
	effect._materials.append(material)
	effect.add_child(halo)
	var camera := effect.get_viewport().get_camera_3d()
	if camera != null and not halo.global_position.is_equal_approx(camera.global_position):
		halo.global_rotation = camera.global_rotation
	effect._particles(particles, color, Vector3.UP, 5.0 * strength, 2.2, 0.24, 0.048)

static func colored_ring(host: Node3D, world_point: Vector3, color: Color) -> void:
	var effect := _mount(host, host.to_local(world_point), 0.32)
	if not _ribbon_meshes.has("ring"):
		_ribbon_meshes["ring"] = _ring_mesh()
	var ring := effect._renderer(_ribbon_meshes["ring"], color)
	ring.scale = Vector3(0.35, 1.0, 0.35)
	effect.create_tween().tween_property(ring, "scale", Vector3(2.25, 1.0, 2.25), 0.30).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


static func augment_ring(host: Node3D, point: Vector3, radius: float, color: Color, duration: float, destination := Vector3.INF) -> void:
	var effect := _mount(host, host.to_local(point + Vector3.UP * 0.06), duration)
	if not _ribbon_meshes.has("ring"):
		_ribbon_meshes["ring"] = _ring_mesh()
	var ring := effect._renderer(_ribbon_meshes["ring"], color)
	ring.scale = Vector3(radius * 0.42, 1.0, radius * 0.42)
	var tween := effect.create_tween().set_parallel()
	tween.tween_property(ring, "scale", Vector3(radius, 1.0, radius), minf(duration * 0.7, 0.34))
	if destination.is_finite():
		tween.tween_property(effect, "global_position", destination + Vector3.UP * 0.06, duration)


static func augment_blade(host: Node3D, origin: Vector3, destination: Vector3, width: float, color: Color, duration: float) -> void:
	var direction := (destination - origin).slide(Vector3.UP)
	if direction.is_zero_approx():
		return
	var effect := _mount(host, host.to_local(origin + Vector3.UP * 0.12), duration)
	effect.rotation.y = atan2(-direction.x, -direction.z)
	var blade := effect._renderer(augment_blade_mesh(), color)
	blade.scale = Vector3(width, 0.7, direction.length())


static func augment_blade_mesh() -> Mesh:
	if not _ribbon_meshes.has("sword_cut_0"):
		_ribbon_meshes["sword_cut_0"] = _wave_mesh("sword_cut", 0)
	return _ribbon_meshes["sword_cut_0"]


static func augment_crescent_mesh() -> Mesh:
	if not _ribbon_meshes.has("reina_crescent"):
		var mesh := SurfaceTool.new()
		mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
		for layer in range(3):
			var points := PackedVector3Array()
			var edges := PackedVector3Array()
			for index in range(SEGMENTS + 1):
				var t := float(index) / SEGMENTS
				var taper := pow(maxf(0.0, sin(PI * t)), 0.72)
				var span := (t * 2.0 - 1.0) * (1.0 - layer * 0.12)
				points.append(Vector3(span, 0.10 + 0.32 * taper + layer * 0.13,
					-taper * 0.80 + layer * 0.31))
				edges.append(Vector3(0.0, -0.28, 1.0) * maxf(0.002, taper * (0.32 - layer * 0.08)))
			_ribbon(mesh, points, edges, 1.0 - layer * 0.22)
		_ribbon_meshes["reina_crescent"] = mesh.commit()
	return _ribbon_meshes["reina_crescent"]


static func augment_vortex(host: Node3D, origin: Vector3, destination: Vector3, radius: float, color: Color, duration: float) -> void:
	var effect := _mount(host, host.to_local(origin + Vector3.UP * 0.12), duration)
	if not _ribbon_meshes.has("sword_sweep_0"):
		_ribbon_meshes["sword_sweep_0"] = _wave_mesh("sword_sweep", 0)
	for level in range(3):
		var ribbon := effect._renderer(_ribbon_meshes["sword_sweep_0"], color.lightened(0.15 * level))
		var width := radius * (0.55 + 0.25 * level)
		ribbon.scale = Vector3(width, 0.38, width)
		ribbon.position.y = 0.32 * level
		ribbon.rotation.y = level * 1.9
	var tween := effect.create_tween().set_parallel()
	tween.tween_property(effect, "rotation:y", TAU * 1.8, duration)
	tween.tween_property(effect, "global_position", destination + Vector3.UP * 0.12, duration)


static func _mount(host: Node3D, offset: Vector3, duration: float) -> SwordSkillVisual:
	var effect := SwordSkillVisual.new()
	effect.name = "SwordSkillVisual"
	effect._duration = maxf(0.10, duration)
	effect.position = offset
	host.add_child(effect)
	return effect


func _renderer(mesh: Mesh, color: Color) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = mesh
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = RIBBON_SHADER
	material.set_shader_parameter("flow_map", FLOW_MAP)
	material.set_shader_parameter("edge_color", color)
	material.set_shader_parameter("core_color", color.lightened(0.86))
	mesh_instance.material_override = material
	_ribbons.append(mesh_instance)
	_materials.append(material)
	add_child(mesh_instance)
	return mesh_instance


func _particles(count: int, color: Color, heading: Vector3, speed: float, gravity: float, lifetime: float, thickness: float = 0.035) -> void:
	var particles := GPUParticles3D.new()
	particles.emitting = false
	particles.one_shot = true
	particles.explosiveness = 0.93
	particles.amount = maxi(1, ceili(count * 0.5)) if OS.has_feature("android") else count
	particles.lifetime = lifetime
	particles.visibility_aabb = AABB(Vector3(-7, -3, -7), Vector3(14, 10, 14))
	var process := ParticleProcessMaterial.new()
	process.direction = heading
	process.spread = 60.0
	process.initial_velocity_min = speed * 0.42
	process.initial_velocity_max = speed
	process.gravity = Vector3.DOWN * gravity
	process.particle_flag_align_y = true
	process.scale_min = 0.50
	process.scale_max = 1.45
	if _spark_fade == null:
		_spark_fade = GradientTexture1D.new()
		_spark_fade.gradient = Gradient.new()
		_spark_fade.gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		_spark_fade.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 0.83, 0.45, 0.85), Color(1, 0.54, 0.32, 0)])
	process.color_ramp = _spark_fade
	particles.process_material = process
	var mesh := QuadMesh.new()
	mesh.size = Vector2(thickness * 3.4, 0.42)
	var material := ShaderMaterial.new()
	material.shader = SPARK_SHADER
	material.set_shader_parameter("spark_color", color)
	mesh.material = material
	particles.draw_pass_1 = mesh
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(particles)
	particles.emitting = true


func _process(delta: float) -> void:
	_age += delta
	if _age >= _duration:
		queue_free()
		return
	var phase := _age / _duration
	for material in _materials:
		material.set_shader_parameter("phase", phase)
		material.set_shader_parameter("intensity", 1.0 - smoothstep(0.22, 1.0, phase))
	if _stretch > 0.0:
		var lead := clampf(_age / 0.27, 0.0, 1.0)
		var echo := clampf((_age - 0.055) / 0.31, 0.0, 1.0)
		_set_ring(1, lead, 1.0)
		_set_ring(2, echo, 0.62)
		_materials[3].set_shader_parameter("intensity", 1.0 - smoothstep(0.045, 0.19, _age))


func _set_ring(index: int, progress: float, strength: float) -> void:
	var radius := _stretch * lerpf(0.12, 1.0, ease(progress, 0.6))
	_ribbons[index].scale = Vector3(radius, 1.0, radius)
	_materials[index].set_shader_parameter("intensity", strength * smoothstep(0, 0.075, progress) * (1.0 - smoothstep(0.52, 1.0, progress)))


static func _wave_mesh(style: String, step: int) -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sweep := style == "sword_sweep"
	var final_strike := style == "sword_combo" and step == 2
	var lean := 0.15 if sweep else (-0.8 if step == 1 else 0.82)
	var reach := 1.68 if final_strike else 1.48
	var layers: Array[Vector4] = [Vector4(1.0, 0.0, 0.0, 1.0),
		Vector4(0.94, 0.36, -0.19, 0.90), Vector4(0.76, 0.80, 0.20, 0.62),
		Vector4(0.58, 0.60, -0.08, 0.46)]
	if sweep or final_strike:
		layers.append(Vector4(1.04, 0.94, -0.25, 0.76))
		layers.append(Vector4(0.82, 0.70, 0.12, 0.54))
	if final_strike:
		layers.append(Vector4(0.92, 0.51, 0.06, 0.94))
		layers.append(Vector4(-0.78, 0.42, -0.18, 0.72))
	for layer_index in layers.size():
		var layer := layers[layer_index]
		var tilt := -0.58 if final_strike and layer_index == layers.size() - 1 else lean
		var points := PackedVector3Array()
		var edges := PackedVector3Array()
		for index in range(SEGMENTS + 1):
			var t := float(index) / SEGMENTS
			var side := t * 2.0 - 1.0
			var taper := maxf(0.002, pow(sin(t * PI), 0.88))
			var belly := 1.34 if sweep or final_strike else 1.04
			points.append(Vector3(side * reach * layer.x, side * tilt + layer.z + taper * 0.16,
				-belly * taper + layer.y + side * 0.19))
			var width := (0.60 if sweep or final_strike else 0.48) * taper
			edges.append(Vector3(0, -0.57, 1.0) * width * (1.0 if layer.y == 0.0 else 0.56))
		_ribbon(mesh, points, edges, layer.w)
	return mesh.commit()


static func _ring_mesh() -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var points := PackedVector3Array()
	var edges := PackedVector3Array()
	for index in range(SEGMENTS * 2 + 1):
		var t := float(index) / (SEGMENTS * 2)
		var radial := Vector3(cos(t * TAU), 0, sin(t * TAU))
		var jagged := 0.035 * sin(t * TAU * 13.0) + 0.016 * sin(t * TAU * 23.0)
		points.append(radial * (0.93 + jagged))
		edges.append(radial * (0.070 + 0.026 * sin(t * TAU * 7.0)))
	_ribbon(mesh, points, edges, 1.0)
	return mesh.commit()


static func _fracture_mesh() -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 835926
	for spoke in range(16):
		var angle := float(spoke) * TAU / 10.0 + rng.randf_range(-0.12, 0.12)
		var radial := Vector3(cos(angle), 0, sin(angle))
		var side := radial.cross(Vector3.UP)
		var points := PackedVector3Array([radial * 0.025])
		var length := rng.randf_range(0.78, 1.16)
		for step in range(1, 6):
			points.append(radial * length * (float(step) / 5.0) + side * rng.randf_range(-0.055, 0.055))
		var thickness := rng.randf_range(0.014, 0.027)
		var edges := PackedVector3Array([side * thickness, side * thickness, side * thickness,
			side * thickness * 0.62, side * thickness * 0.36, side * 0.001])
		_ribbon(mesh, points, edges, 0.86)
		var tip := points[2] + radial * rng.randf_range(0.16, 0.27) + side * (0.12 if spoke % 2 == 0 else -0.12)
		var fork := points[2].lerp(tip, 0.56) + side * 0.03
		_ribbon(mesh, PackedVector3Array([points[2], fork, tip]),
			PackedVector3Array([side * thickness * 0.5, side * thickness * 0.30, side * 0.001]), 0.73)
		var fork_tip := points[3] + radial * rng.randf_range(0.10, 0.22) - side * 0.10
		_ribbon(mesh, PackedVector3Array([points[3], points[3].lerp(fork_tip, 0.5), fork_tip]),
			PackedVector3Array([side * thickness * 0.42, side * thickness * 0.22, side * 0.001]), 0.62)
	return mesh.commit()


static func _spark_mesh() -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(7):
		var angle := TAU * float(index) / 7.0
		var radial := Vector3(cos(angle), sin(angle), 0)
		var side := radial.cross(Vector3.FORWARD)
		var length := 0.72 + 0.30 * sin(float(index) * 2.1)
		_ribbon(mesh, PackedVector3Array([Vector3.ZERO, radial * (length * 0.26), radial * length]),
			PackedVector3Array([side * 0.10, side * 0.072, side * 0.005]), 1.0)
	return mesh.commit()


static func _cached_spark_mesh() -> Mesh:
	if not _ribbon_meshes.has("spark"):
		_ribbon_meshes["spark"] = _spark_mesh()
	return _ribbon_meshes["spark"]


static func _ribbon(mesh: SurfaceTool, points: PackedVector3Array, edges: PackedVector3Array, opacity: float) -> void:
	for index in range(points.size() - 1):
		var u0 := float(index) / (points.size() - 1)
		var u1 := float(index + 1) / (points.size() - 1)
		var near_left := points[index] - edges[index]
		var near_right := points[index] + edges[index]
		var far_left := points[index + 1] - edges[index + 1]
		var far_right := points[index + 1] + edges[index + 1]
		_vertex(mesh, near_left, Vector2(u0, 0), opacity)
		_vertex(mesh, far_left, Vector2(u1, 0), opacity)
		_vertex(mesh, near_right, Vector2(u0, 1), opacity)
		_vertex(mesh, near_right, Vector2(u0, 1), opacity)
		_vertex(mesh, far_left, Vector2(u1, 0), opacity)
		_vertex(mesh, far_right, Vector2(u1, 1), opacity)


static func _vertex(mesh: SurfaceTool, point: Vector3, uv: Vector2, opacity: float) -> void:
	mesh.set_uv(uv)
	mesh.set_color(Color(1, 1, 1, opacity))
	mesh.add_vertex(point)
