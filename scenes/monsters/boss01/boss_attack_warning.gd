extends MeshInstance3D

var warning_seconds := 0.82
const WARNING_LIFT := 0.08


func show_circle(center: Vector3, radius: float) -> void:
	global_position = center + Vector3.UP * WARNING_LIFT
	_build_fan(radius, 2.0 * PI, 0.0)
	_fade_out()


func show_sweep(center: Vector3, facing: Vector3, radius: float, half_angle: float) -> void:
	global_position = center + Vector3.UP * WARNING_LIFT
	_build_fan(radius, half_angle * 2.0, atan2(facing.x, facing.z) - half_angle)
	_fade_out()


func show_lane(center: Vector3, facing: Vector3, length: float, width: float) -> void:
	global_position = center + Vector3.UP * WARNING_LIFT
	var forward := Vector2(facing.x, facing.z).normalized()
	var side := Vector2(-forward.y, forward.x) * width * 0.5
	var start := Vector2.ZERO
	var finish := forward * length
	_build_polygon([
		Vector3(start.x + side.x, 0.0, start.y + side.y),
		Vector3(start.x - side.x, 0.0, start.y - side.y),
		Vector3(finish.x - side.x, 0.0, finish.y - side.y),
		Vector3(finish.x + side.x, 0.0, finish.y + side.y),
	])
	_fade_out()


func _build_fan(radius: float, angle: float, start_angle: float) -> void:
	var points: Array[Vector3] = [Vector3.ZERO]
	var segments := 48 if angle > PI else 24
	for index in range(segments + 1):
		var current_angle := start_angle + angle * float(index) / float(segments)
		points.append(Vector3(sin(current_angle) * radius, 0.0, cos(current_angle) * radius))
	var triangles: Array[Vector3] = []
	for index in range(1, points.size() - 1):
		triangles.append_array([points[0], points[index], points[index + 1]])
	_build_triangles(triangles)
	if angle >= TAU - 0.001:
		points.remove_at(0)
	_add_outline(points)


func _build_polygon(points: Array[Vector3]) -> void:
	_build_triangles([points[0], points[1], points[2], points[0], points[2], points[3]])
	_add_outline(points)


func _add_outline(points: Array[Vector3]) -> void:
	var outline := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.no_depth_test = true
	material.render_priority = 12
	material.albedo_color = Color("#ff9d57")
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in points.size():
		var a := points[i]
		var b := points[(i + 1) % points.size()]
		var side := (b - a).cross(Vector3.UP).normalized() * 0.085
		for p in [a - side, a + side, b - side, b - side, a + side, b + side]:
			surface.add_vertex(p)
	outline.mesh = surface.commit()
	outline.material_override = material
	outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(outline)
	var pulse := create_tween()
	pulse.tween_property(material, "albedo_color", Color("#ffe2b1"), warning_seconds)


func _build_triangles(vertices: Array[Vector3]) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	material.albedo_color = Color(0.65, 0.09, 0.025, 0.26)
	material.emission_enabled = true
	material.emission = Color(1.0, 0.05, 0.01)
	material.emission_energy_multiplier = 0.8
	material.no_depth_test = true
	material.render_priority = 11
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	for vertex in vertices:
		surface.add_vertex(vertex)
	surface.generate_normals()
	mesh = surface.commit()
	material_override = material


func _fade_out() -> void:
	var tween := create_tween()
	tween.tween_interval(warning_seconds)
	tween.tween_callback(queue_free)
