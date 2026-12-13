extends RefCounted
## One stationary world-space surface per hit. UV top is the forward edge.
enum Form { RAM, CUT, THRUST, FAULT, JET, CYCLONE, SICKLE, BURST, BLAST, SPLIT, POP, SHATTER, KICK, PUNCH }
const SHADER := preload("res://scenes/skills/impact_stroke.gdshader")
static var _surface: QuadMesh


# A confirmed contact is a single camera-facing surface, even in crowds.
static func hit(host: Node3D, point: Vector3, tint: Color, heavy: bool, sword: bool, bonus := 0.0,
		accent := -1, beat := 0) -> void:
	var camera := host.get_viewport().get_camera_3d()
	if camera == null:
		return
	var size := (1.10 if heavy else 0.71) if sword else (0.93 if heavy else 0.58)
	var force := clampf(bonus, 0.0, 1.35)
	size *= 1.0 + force * 0.63
	tint = tint.lerp(Color("#ff742b") if sword else Color("#ff4eaf"), minf(0.9, force))
	var form := Form.SPLIT if sword else Form.POP
	var duration := 0.20 if sword else 0.15
	var basis := camera.global_basis.orthonormalized()
	# A point attack can have almost no visible hand-to-target distance.
	# Shape the same contact surface into a fracture, rising kick or alternating fist.
	if accent >= 0:
		form = accent
		var side := 1.0 if beat % 2 == 0 else -1.0
		var angle := 0.37 if sword else (1.12 if form == Form.KICK else 0.28)
		basis = basis.rotated(basis.z, angle * side)
		size = (1.62 if heavy else 1.02) * (1.0 + force * 0.48)
		duration = 0.26 if heavy else (0.12 if form == Form.PUNCH else 0.17)
	_spawn(host, Transform3D(basis.scaled(Vector3.ONE * size), point), form,
		tint, duration, 0.0, beat, heavy, 0, 0.0, force, 0.0, 0.0)


static func play(host: Node3D, origin: Vector3, facing: Vector3, form: Form,
		reach: float, width: float, angle: float, tint: Color, duration: float,
		beat := 0, heavy := false, tier := 0, inner := 0.0, force := 0.0, flow := 0.0, core := 0.0) -> void:
	if reach <= 0.01:
		return
	var heading := facing.slide(Vector3.UP).normalized()
	if heading.is_zero_approx():
		heading = Vector3.FORWARD
	var right := heading.cross(Vector3.UP)
	var lane := form in [Form.RAM, Form.THRUST, Form.JET]
	var radial := form in [Form.FAULT, Form.CYCLONE, Form.BLAST]
	var half_depth := reach if radial else reach * 0.5
	var center := origin if radial else origin + heading * half_depth
	var tilt := 0.0
	if form == Form.CUT:
		tilt = 0.12 if heavy else (0.46 if beat % 2 == 0 else -0.46)
	elif form == Form.SICKLE:
		tilt = -0.62
	var axis := right * (width if lane else reach) + Vector3.UP * tilt
	var pose := Transform3D(Basis(axis, heading * half_depth, Vector3.UP), center)
	_spawn(host, pose, form, tint, duration, angle, beat, heavy, tier, inner / reach, force, flow, core)


static func _spawn(host: Node3D, pose: Transform3D, form: Form, tint: Color, duration: float,
		angle: float, beat: int, heavy: bool, tier: int, hole: float, force: float, flow: float, core: float) -> void:
	if _surface == null:
		_surface = QuadMesh.new()
		_surface.size = Vector2.ONE * 2.0
	var stroke := MeshInstance3D.new()
	stroke.name = "ImpactStroke"
	stroke.mesh = _surface
	stroke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stroke.top_level = true
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("form", int(form))
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("half_angle", angle)
	mat.set_shader_parameter("beat", float(beat))
	mat.set_shader_parameter("power", (1.0 if heavy else 0.0) + 0.15 * tier)
	mat.set_shader_parameter("hole", hole)
	mat.set_shader_parameter("amplify", clampf(force, 0.0, 1.5))
	mat.set_shader_parameter("flow", clampf(flow, -1.0, 1.0))
	mat.set_shader_parameter("core_radius", core)
	stroke.material_override = mat
	host.add_child(stroke)
	stroke.global_transform = pose
	var tween := stroke.create_tween()
	tween.tween_method(func(t: float): mat.set_shader_parameter("phase", t), 0.0, 1.0, duration)
	tween.tween_callback(stroke.queue_free)
