extends Node3D
## Cached ground and volume meshes. These effects never create hitboxes.

enum Shape { DASH, SPIN, CRESCENT, SHOCK, GUARD, RIFT, AFTERSHOCK, ZONE, MARK, SHIELD, HEAL, STUN, BIND, HASTE, CHARGE, AIR_RING, CONTACT }

const SHADER := preload("res://scenes/skills/reina_skill_visual.gdshader")
const RIBBON := preload("res://scenes/skills/sword_ribbon.gdshader")
const AURA := preload("res://scenes/skills/skill_aura.gdshader")
const DEBRIS := preload("res://scenes/skills/skill_impact_debris.gd")
const FLOW_MAP := preload("res://scenes/skills/skill_flow.png")
static var _quad: QuadMesh
static var _shell: SphereMesh
static var _volumes: Dictionary = {}
var _active: Callable
var _tracked_material: ShaderMaterial
var _aura_material: ShaderMaterial
var _tracked_time := 0.0
var _world_pose: Callable


static func focus_contact(host: Node3D, target: Vector3, direction: Vector3, slot: String,
		index: int, final: bool, stacks: int, wind_palette := false) -> void:
	var side := -1.0 if index % 2 == 0 else 1.0
	var tint := Color("#ffe9a1") if final else Color("#ff7452")
	if wind_palette:
		tint = Color("#b288ff") if final else Color("#91dfff")
	var size := (1.65 if final else 1.05) + minf(stacks, 5.0) * 0.07
	var contact := target + Vector3.UP * (0.90 + side * 0.13)
	if slot == "r" or slot == "q":
		var aim := direction.rotated(Vector3.UP, side * (0.69 if slot == "r" else 0.33))
		play(host, contact - aim * size * 0.65, aim, Shape.DASH,
			Vector2(size * 0.65, size), tint, 0.13 if slot == "r" and not final else 0.24, 1.04, 1.9)
	else:
		var aim := direction.rotated(Vector3.UP, side * 0.63)
		var sweep := play(host, contact - aim * size * 0.76, aim, Shape.CRESCENT,
			Vector2.ONE * size, tint, 0.23, 0.93, 1.95)
		sweep.rotate_object_local(Vector3.FORWARD, side * 0.60)


static func haste(player: Node3D, stacks := 1, extended := false) -> void:
	var effect := tracked(player, "ReinaHaste", Vector3.ZERO, Shape.HASTE, Vector2.ONE * 1.25,
		Color("#8deaff"), 1.35, func() -> bool: return player.call("get_augment_buff", "move") > 0.0)
	if effect == null:
		effect = player.get_node_or_null("ReinaHaste")
	if effect != null:
		effect.set_meta("follow_feet", true)
		var mat := (effect.get_child(0) as MeshInstance3D).material_override as ShaderMaterial
		mat.set_shader_parameter("stacks", float(stacks))
		mat.set_shader_parameter("strength", 1.0 + float(player.call("get_augment_buff", "move")) * 1.6)
		mat.set_shader_parameter("extended", extended)


static func charge(player: Node3D) -> void:
	var pulse := attached(player, Vector3.UP * 0.25, Shape.CHARGE, Vector2.ONE * 1.85,
		Color("#ffcc56"), 0.48, 1.9)
	pulse.create_tween().tween_property(pulse, "position:y", 1.55, 0.42)


static func healing(player: Node3D, strength := 1.0) -> void:
	# Keep the recovery cue above the spinning foot and outside the vortex core.
	var pulse := attached(player, Vector3.UP * 2.05, Shape.HEAL, Vector2.ONE * 0.90 * strength,
		Color("#75ff83"), 0.48, 1.95)
	var camera := player.get_viewport().get_camera_3d()
	if camera != null:
		pulse.global_position += camera.global_basis.x * 0.72
		var face := pulse.get_child(0) as MeshInstance3D
		face.global_rotation = camera.global_rotation
	pulse.create_tween().tween_property(pulse, "position:y", 3.05, 0.46)


static func play(host: Node3D, point: Vector3, direction: Vector3, shape: Shape,
		extent: Vector2, tint: Color, duration: float, half_angle := 1.04,
		strength := 1.0, pull_inward := false) -> Node3D:
	var effect := _spawn(host, shape, extent, tint, duration, half_angle, strength, pull_inward)
	effect.top_level = true
	# Extent is already expressed in world metres. The default R spawns under
	# an expanding collision node whose initial transform is one tenth scale.
	effect.global_transform = Transform3D(Basis.IDENTITY, point)
	var heading := direction.slide(Vector3.UP)
	if not heading.is_zero_approx():
		effect.rotation.y = atan2(-heading.x, -heading.z)
	return effect


static func attached(host: Node3D, offset: Vector3, shape: Shape, extent: Vector2,
		tint: Color, duration: float, strength := 1.0, direction := Vector3.ZERO) -> Node3D:
	var effect := _spawn(host, shape, extent, tint, duration, 1.04, strength, false)
	effect.position = offset
	if not direction.is_zero_approx():
		effect.rotation.y = atan2(-direction.x, -direction.z)
	return effect


static func on_limb(host: Node3D, anchor: Callable, direction: Vector3, shape: Shape,
		extent: Vector2, tint: Color, duration: float, strength: float) -> Node3D:
	var effect := play(host, anchor.call(), direction, shape, extent, tint, duration, 1.04, strength)
	effect.call("bind_world_pose", func(node: Node3D) -> void: node.global_position = anchor.call())
	return effect


static func limb_streak(host: Node3D, anchor: Callable, end: Vector3, width: float,
		tint: Color, duration: float, strength: float) -> Node3D:
	var effect := play(host, anchor.call(), Vector3.FORWARD, Shape.DASH, Vector2(width, 1.0),
		tint, duration, 1.04, strength)
	effect.call("bind_world_pose", func(node: Node3D) -> void:
		var start: Vector3 = anchor.call()
		var reach := end - start
		if reach.length_squared() < 0.0025:
			node.hide()
			return
		node.show()
		node.global_position = start + reach * 0.5
		var up := Vector3.RIGHT if absf(reach.normalized().dot(Vector3.UP)) > 0.98 else Vector3.UP
		node.global_basis = Basis.looking_at(reach, up).scaled_local(Vector3(1.0, 1.0, reach.length() * 0.54)))
	return effect


func bind_world_pose(update: Callable) -> void:
	_world_pose = update
	process_priority = 15
	_world_pose.call(self)
	set_process(true)


static func tracked(host: Node3D, key: String, offset: Vector3, shape: Shape, extent: Vector2,
		tint: Color, strength: float, active: Callable) -> Node3D:
	var previous := host.get_node_or_null(key)
	if is_instance_valid(previous) and previous.is_queued_for_deletion():
		previous.name = "Expired" + key
	if host.has_node(key) or not active.call():
		return null
	var effect := _spawn(host, shape, extent, tint, 1.0, 1.04, strength, false, active)
	effect.name = key
	effect.position = offset
	return effect


func _process(delta: float) -> void:
	if _world_pose.is_valid():
		_world_pose.call(self)
	if not _active.is_valid():
		return
	if not _active.call():
		queue_free()
		return
	if bool(get_meta("follow_feet", false)):
		var player := get_parent() as Node3D
		if is_instance_valid(player):
			global_position = _feet_center(player) + Vector3.UP * 0.035
			global_rotation.y = player.global_rotation.y
	_tracked_time += delta
	_tracked_material.set_shader_parameter("phase", (0.5 + 0.5 * sin(_tracked_time * 7.0)) * 0.32)
	_tracked_material.set_shader_parameter("drift", _tracked_time)
	if _aura_material != null:
		_aura_material.set_shader_parameter("drift", _tracked_time)


static func _feet_center(player: Node3D) -> Vector3:
	var model := player.get("character_model") as Node3D
	if is_instance_valid(model):
		var rigs := model.find_children("*", "Skeleton3D", true, false)
		if not rigs.is_empty():
			var rig := rigs[0] as Skeleton3D
			var points := PackedVector3Array()
			for bone_name in ["mixamorigLeftFoot", "mixamorigRightFoot", "foot_l", "foot_r"]:
				var bone := rig.find_bone(bone_name)
				if bone >= 0:
					points.append(rig.to_global(rig.get_bone_global_pose(bone).origin))
			if not points.is_empty():
				var center := Vector3.ZERO
				for point in points:
					center += point
				center /= float(points.size())
				center.y = player.global_position.y
				return center
	return player.global_position


static func slam(host: Node3D, caster: Node3D, direction: Vector3, radius: float,
		tint: Color, duration: float, strength: float, shake_camera := true,
		blast_center := Vector3.INF) -> void:
	var floor := caster.global_position + Vector3.UP * 0.10
	var contact := floor + direction.slide(Vector3.UP).normalized() * minf(radius * 0.33, 1.1)
	var limb := caster.get_node_or_null("MartialSkillVisual")
	if limb != null and limb.has_method("slam_contact"):
		var hand: Vector3 = limb.call("slam_contact")
		var offset := (hand - floor).slide(Vector3.UP).limit_length(minf(radius * 0.52, 1.8))
		contact = floor + offset
	var center := floor if not blast_center.is_finite() else blast_center + Vector3.UP * 0.10
	var effect := play(host, center, direction, Shape.SHOCK, Vector2.ONE * radius,
		tint, duration, 1.04, strength)
	effect.get_node("ImpactVolume").global_position = contact
	if shake_camera:
		var camera := caster.get_viewport().get_camera_3d()
		if camera != null and camera.has_method("shake"):
			camera.call("shake", clampf(strength * 0.075, 0.11, 0.20), 0.16)


static func _spawn(host: Node3D, shape: Shape, extent: Vector2, tint: Color,
		duration: float, half_angle: float, strength: float, pull_inward: bool, active := Callable()) -> Node3D:
	var effect := new()
	effect.name = "ReinaSkillVisual"
	var quad := MeshInstance3D.new()
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = Vector2(2.0, 2.0)
	quad.mesh = _quad
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.rotation.x = -PI * 0.5
	quad.scale = Vector3(extent.x, extent.y, 1.0)
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("flow_map", FLOW_MAP)
	material.set_shader_parameter("pattern", int(shape))
	material.set_shader_parameter("tint", tint)
	material.set_shader_parameter("half_angle", half_angle)
	material.set_shader_parameter("strength", strength)
	material.set_shader_parameter("pull_inward", pull_inward)
	material.render_priority = 3
	quad.material_override = material
	effect.add_child(quad)
	host.add_child(effect)
	effect.set_process(active.is_valid())
	if shape == Shape.GUARD or shape == Shape.SHIELD:
		effect._aura_material = _add_aura(effect, extent, tint, shape == Shape.SHIELD)
	if active.is_valid():
		effect._active = active
		effect._tracked_material = material
		return effect
	var tween := effect.create_tween().set_parallel(true)
	tween.tween_method(func(phase: float): material.set_shader_parameter("phase", phase), 0.0, 1.0, duration)
	if shape == Shape.SHOCK:
		var debris := DEBRIS.add_to(effect, extent, clampf(extent.x * 0.65, 0.85, 3.5), tint)
		tween.tween_method(func(p: float): debris.material_override.set_shader_parameter("phase", p), 0.0, 1.0, duration)
	elif shape == Shape.SPIN or shape == Shape.CRESCENT or shape == Shape.DASH:
		_add_volume(effect, tween, shape, extent, tint, duration, strength, pull_inward, half_angle)
	elif effect._aura_material != null:
		tween.tween_method(func(p: float):
			effect._aura_material.set_shader_parameter("drift", p * duration)
			effect._aura_material.set_shader_parameter("opacity", 1.0 - smoothstep(0.62, 1.0, p))
		, 0.0, 1.0, duration)
	tween.chain().tween_callback(effect.queue_free)
	return effect


static func _add_aura(effect: Node3D, extent: Vector2, tint: Color, barrier: bool) -> ShaderMaterial:
	if _shell == null:
		_shell = SphereMesh.new()
		_shell.radius = 1.0
		_shell.height = 1.0
		_shell.is_hemisphere = true
		_shell.radial_segments = 32
		_shell.rings = 12
	var shell := MeshInstance3D.new()
	shell.mesh = _shell
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shell.scale = Vector3(extent.x * 0.88, extent.x * (1.12 if barrier else 0.47), extent.y * 0.88)
	var material := ShaderMaterial.new()
	material.shader = AURA
	material.set_shader_parameter("flow_map", FLOW_MAP)
	material.set_shader_parameter("tint", tint)
	material.set_shader_parameter("barrier", barrier)
	material.render_priority = 4
	shell.material_override = material
	effect.add_child(shell)
	return material


static func _add_volume(effect: Node3D, tween: Tween, shape: Shape, extent: Vector2,
		tint: Color, duration: float, strength: float, pull_inward: bool, half_angle: float) -> void:
	if not _volumes.has(shape):
		_volumes[shape] = _build_volume(shape)
	var volume := MeshInstance3D.new()
	volume.name = "FlowVolume"
	volume.mesh = _volumes[shape]
	volume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = RIBBON
	material.set_shader_parameter("flow_map", FLOW_MAP)
	material.set_shader_parameter("vapor", 1.0 if shape == Shape.SPIN else 0.16)
	material.set_shader_parameter("sweep_angle", half_angle if shape == Shape.CRESCENT else 0.0)
	material.set_shader_parameter("core_color", tint.lightened(0.78))
	material.set_shader_parameter("edge_color", tint)
	material.set_shader_parameter("clear_edge", 1.0)
	material.render_priority = 4
	volume.material_override = material
	effect.add_child(volume)
	var height := clampf(extent.x * 0.59, 0.9, 3.2) * minf(1.32, 0.86 + strength * 0.22)
	volume.scale = Vector3(extent.x, height, extent.y)
	if shape == Shape.SPIN:
		var rotation_amount := -TAU * 0.65 if pull_inward else TAU * 0.75
		tween.tween_property(volume, "rotation:y", rotation_amount, duration)
	tween.tween_method(func(phase: float):
		material.set_shader_parameter("phase", phase)
		material.set_shader_parameter("intensity", 1.0 - smoothstep(0.48, 1.0, phase))
	, 0.0, 1.0, duration)


static func _build_volume(shape: Shape) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# A primary sheet carries the silhouette, with shorter torn wisps at other heights.
	var count := 7 if shape == Shape.SPIN else 5
	var segments := 32
	for strip in range(count):
		var points := PackedVector3Array()
		var edges := PackedVector3Array()
		for index in range(segments + 1):
			var t := float(index) / segments
			var seed := strip * 2.39996
			var taper := maxf(0.001, sin(t * PI))
			match shape:
				Shape.SPIN:
					var angle := seed + t * (3.7 + 1.62 * cos(seed))
					var radial := Vector3(cos(angle), 0, sin(angle))
					var rise := t * (0.70 + 0.30 * sin(seed)) + 0.08 * sin(seed + t * 5.0)
					var radius := 0.32 + t * 0.53 + 0.065 * sin(angle * 2.0 + seed)
					points.append(radial * radius + Vector3.UP * (0.08 + rise))
					edges.append((Vector3.UP + radial * 0.44) * taper * (0.22 + 0.10 * cos(seed)))
				Shape.CRESCENT:
					var angle := (t * 2.0 - 1.0) * (1.0 - strip * 0.067)
					var radial := Vector3(sin(angle), 0, -cos(angle))
					points.append(radial * (0.90 - strip * 0.060) + Vector3.UP * (0.18 + 0.24 * sin(angle * 2.0 + seed) + 0.085 * strip))
					edges.append((radial * 0.13 + Vector3.UP * (0.19 + 0.10 * cos(seed))) * taper)
				Shape.DASH:
					var twist := seed + t * 2.65
					var spread := (1.0 - t) * 0.69 + taper * 0.20
					points.append(Vector3(sin(twist) * spread, 0.15 + spread * (0.38 + 0.36 * cos(twist)),
						lerpf(0.94 - strip * 0.055, -0.94 + strip * 0.022, t)))
					edges.append(Vector3(cos(twist) * 0.24, sin(twist) * 0.28, 0.045) * taper)
		for index in range(segments):
			for corner in [0, 1, 2, 2, 1, 3]:
				var row: int = index + (int(corner) >> 1)
				var side: int = int(corner) & 1
				surface.set_uv(Vector2(float(row) / segments, float(side)))
				surface.set_color(Color.WHITE)
				surface.add_vertex(points[row] + edges[row] * (side * 2.0 - 1.0))
	if shape == Shape.SPIN:
		# The broader veil and its narrow outer streamers share a draw call.
		# The red vertex channel identifies the veil's cylindrical UVs.
		for segment in range(32):
			for row in range(6):
				for corner in [Vector2i(0,0), Vector2i(1,0), Vector2i(0,1),
						Vector2i(0,1), Vector2i(1,0), Vector2i(1,1)]:
					var u: float = (segment + corner.x) / 32.0
					var v: float = (row + corner.y) / 6.0
					var angle := u * TAU
					var radius := 0.19 + pow(v, 1.38) * 0.65 + 0.048 * sin(angle * 3.0 - v * 4.0)
					var height := v * (1.18 + 0.17 * sin(angle * 2.0 + v))
					var point := Vector3(cos(angle) * radius + 0.095 * v * v, height, sin(angle) * radius)
					surface.set_uv(Vector2(u, v))
					surface.set_color(Color(0, 1, 1))
					surface.add_vertex(point)
	return surface.commit()
