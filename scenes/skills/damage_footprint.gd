extends MeshInstance3D
## A horizontal projection of the live physics shape, with no collision.

const FOOTPRINT_SHADER := preload("res://scenes/skills/damage_footprint.gdshader")
const MOTIFS := {"flying_kick": 0, "hurricane": 1, "crescent": 2,
	"knee_punch": 3, "crescent_finisher": 3, "punch_combo": 4, "punch_elbow": 5, "sword_impact": 6, "ground_impact": 7, "sword_combo": 8, "sword_cut": 9, "sword_sweep": 10}
static var _plane: PlaneMesh
const GROUND_OFFSET := 0.055

var _material: ShaderMaterial
var _age := 0.0


func configure(style: String, color: Color, stacks := 0) -> void:
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hide()
	if _plane == null:
		_plane = PlaneMesh.new()
		_plane.size = Vector2.ONE
	mesh = _plane
	_material = ShaderMaterial.new()
	_material.shader = FOOTPRINT_SHADER
	_material.set_shader_parameter("flow_map", preload("res://scenes/skills/skill_flow.png"))
	_material.set_shader_parameter("tint", color)
	_material.set_shader_parameter("stacks", stacks)
	_material.set_shader_parameter("motif", int(MOTIFS.get(style, 0)))
	_material.render_priority = 2
	material_override = _material


func project_shape(shape: Shape3D, pose: Transform3D, ground_y: float) -> void:
	var size: Vector2
	var round_footprint := false
	if shape is BoxShape3D:
		size = Vector2(shape.size.x * pose.basis.x.length(), shape.size.z * pose.basis.z.length())
	elif shape is CylinderShape3D or shape is SphereShape3D:
		size = Vector2(pose.basis.x.length(), pose.basis.z.length()) * (shape.radius * 2.0)
		round_footprint = true
	else:
		hide()
		return
	if minf(size.x, size.y) <= 0.001:
		hide()
		return
	var forward := pose.basis.z.slide(Vector3.UP).normalized()
	if forward.is_zero_approx():
		forward = Vector3.BACK
	var right := Vector3.UP.cross(forward)
	var center := Vector3(pose.origin.x, ground_y + GROUND_OFFSET, pose.origin.z)
	global_transform = Transform3D(Basis(right * size.x, Vector3.UP, forward * size.y), center)
	_material.set_shader_parameter("footprint_size", size)
	_material.set_shader_parameter("round_footprint", round_footprint)
	show()


func _process(delta: float) -> void:
	_age += delta
	_material.set_shader_parameter("age", _age)
