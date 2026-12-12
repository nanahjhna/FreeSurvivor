extends RefCounted
## One cached surface for the dust, stone chips and sparks of a ground impact.

const MATERIAL := preload("res://scenes/skills/skill_impact_debris.gdshader")
const FLOW_MAP := preload("res://scenes/skills/skill_flow.png")
static var _mesh: ArrayMesh


static func add_to(host: Node3D, extent: Vector2, lift: float, tint: Color) -> MeshInstance3D:
	if _mesh == null:
		_mesh = _build()
	var debris := MeshInstance3D.new()
	debris.name = "ImpactVolume"
	debris.mesh = _mesh
	debris.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	debris.custom_aabb = AABB(Vector3(-extent.x * 1.4, -0.5, -extent.y * 1.4),
		Vector3(extent.x * 2.8, lift * 2.0 + 1.5, extent.y * 2.8))
	var material := ShaderMaterial.new()
	material.shader = MATERIAL
	material.render_priority = 5
	material.set_shader_parameter("flow_map", FLOW_MAP)
	material.set_shader_parameter("reach", extent)
	material.set_shader_parameter("lift", lift)
	material.set_shader_parameter("tint", tint)
	debris.material_override = material
	host.add_child(debris)
	return debris


static func _build() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quad := PackedVector3Array([Vector3(-1, -1, 0), Vector3(1, -1, 0), Vector3(-1, 1, 0),
		Vector3(-1, 1, 0), Vector3(1, -1, 0), Vector3(1, 1, 0)])
	var rock := PackedVector3Array([Vector3(-0.78, 0.32, -0.61), Vector3(0.92, -0.12, -0.39),
		Vector3(0.61, 0.03, 0.85), Vector3(-0.55, -0.16, 0.48), Vector3(0.10, 0.69, -0.05),
		Vector3(-0.15, -0.57, 0.12)])
	for kind in range(3):
		var count: int = [12, 14, 18][kind]
		for piece in range(count):
			surface.set_uv2(Vector2(piece + kind * 17, kind))
			if kind == 1:
				for side in range(4):
					var next := (side + 1) % 4
					for cap in [4, 5]:
						var a := rock[side]
						var b := rock[next]
						var c := rock[cap]
						var normal := (b - a).cross(c - a).normalized()
						if normal.dot((a + b + c) / 3.0) < 0.0:
							normal = -normal
						surface.set_normal(normal)
						surface.set_uv(Vector2.ZERO)
						for vertex in [a, b, c]:
							surface.add_vertex(vertex)
			else:
				surface.set_normal(Vector3.BACK)
				for vertex in quad:
					surface.set_uv(Vector2(vertex.x, -vertex.y) * 0.5 + Vector2.ONE * 0.5)
					surface.add_vertex(vertex)
	return surface.commit()
