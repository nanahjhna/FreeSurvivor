extends Node3D

const KIT_ROOT := "res://assets/map/Viking World - Stylized Environment/FBX/"
const ROCKS := "Nature/Rocks and Stones/"
const RUNE_SHADER := preload("res://scenes/stages/viking_rune_stone.gdshader")
const PALETTE := {
	&"stone": Color("#858a87"),
	&"wood": Color("#95744d"),
	&"hay": Color("#c8a75e"),
	&"rope": Color("#b19a6c"),
	&"shield": Color("#954b38"),
	&"metal": Color("#626e74"),
}
# Collision is deliberately smaller than the rendered bounds so a player or
# enemy does not snag on visual overhangs, roofs, foliage, or FBX origin noise.
# Values are local X/Y/Z factors applied to the fitted visual bounds.
const COLLISION_PROFILES := {
	&"RuneStone_1": Vector3(0.76, 0.94, 0.76),
	&"RuneStone_2": Vector3(0.76, 0.94, 0.76),
	&"Box_1": Vector3(0.84, 0.98, 0.84),
	&"Box_2": Vector3(0.84, 0.98, 0.84),
	&"Barn_1_1": Vector3(0.86, 0.92, 0.86),
	&"Tower_1_1": Vector3(0.78, 0.94, 0.78),
	&"Fence_2_1": Vector3(0.96, 0.88, 0.52),
	&"Platform_1_Stairs": Vector3(0.90, 0.84, 0.72),
}

var preview_only := false
var _scenes: Dictionary = {}
var _materials: Dictionary = {}


func build_landmarks() -> void:
	# Look north from the start: rune stones to the left, supply stop to
	# the right. The low decking is just southwest of the starting area.
	_place(ROCKS + "RuneStone_1.fbx", &"rune", Vector3(-12.8, 0, -14.3), 1.25, -0.18, 1.55, true)
	_place(ROCKS + "RuneStone_2.fbx", &"rune", Vector3(-15.7, 0, -18.1), 1.0, 0.35, 1.3, true)
	_place("Other/Box_1.fbx", &"wood", Vector3(9.3, 0, -8.4), 1.5, 0.20, 1.12, true)
	_place("Other/Box_2.fbx", &"wood", Vector3(7.9, 0, -7.3), 1.0, -0.23, 0.80, true)
	_place("Other/Hay_1.fbx", &"hay", Vector3(9.6, 0, -6.3), 1.3, -0.2, 0.55)
	_place("Other/Rope_1.fbx", &"rope", Vector3(7.6, 0, -5.9), 0.75, -0.40, 0.28)
	_place("Weapons/Shield_1.fbx", &"shield", Vector3(9.5, 0.06, -7.43), 0.76, 0.1, 0.84)
	# This is a low visual deck, not a step collider. Keeping it passable
	# prevents an invisible ankle-height snag in the early combat route.
	_place("Palisade and Fences/Platform_2_1.fbx", &"wood", Vector3(-8.4, 0, 5.5), 3.0, 0.20, 0.16)


func build_conservative_settlement() -> void:
	# The perimeter silhouette is now physically solid. Small props below stay
	# decorative so the arena does not become a maze during dense combat.
	_place("Buildings/Barn_1_1.fbx", &"wood", Vector3(-39.0, 0, -43.0), 8.0, 0.18, 4.8, true)
	_place("Buildings/Tower_1_1.fbx", &"stone", Vector3(39.0, 0, -43.0), 5.2, -0.32, 6.2, true)
	_place("Palisade and Fences/Fence_2_1.fbx", &"wood", Vector3(-28.5, 0, -43.5), 5.4, 0.02, 2.4, true)
	_place("Palisade and Fences/Fence_2_1.fbx", &"wood", Vector3(-22.5, 0, -43.5), 5.4, 0.02, 2.4, true)
	_place("Palisade and Fences/Fence_2_1.fbx", &"wood", Vector3(27.0, 0, -43.5), 5.4, 0.02, 2.4, true)
	_place("Palisade and Fences/Platform_1_Stairs.fbx", &"wood", Vector3(-18.0, 0, 12.5), 3.8, -0.35, 0.9, true)

	# Small points of interest stay close to the existing supply stop.
	_place("Other/Bench_1.fbx", &"wood", Vector3(12.3, 0, -4.5), 1.7, 0.24, 1.0)
	_place("Props/Table_1.fbx", &"wood", Vector3(14.0, 0, -7.2), 2.1, -0.15, 1.25)
	_place("Other/Log_1.fbx", &"wood", Vector3(5.8, 0, 9.1), 2.4, 0.42, 0.8)
	_place("Other/Hay_2.fbx", &"hay", Vector3(11.4, 0, -5.3), 1.1, 0.28, 1.0)
	_place("Props/RoadSign_A.fbx", &"wood", Vector3(-4.8, 0, -18.2), 1.0, -0.40, 2.2)
	_place("Other/Tothem_1.fbx", &"wood", Vector3(-23.0, 0, -12.0), 1.0, 0.18, 2.2)


func build_road_details() -> void:
	_stone_group(Vector3(-13.2, 0, -15.8), 1.0, -0.7)
	_stone_group(Vector3(-16.2, 0, -19.5), 0.75, 0.42)
	_stone_group(Vector3(10.8, 0, -8.4), 1.0, 0.31)
	_stone_group(Vector3(-9.5, 0, 7.0), 1.0, 1.7)
	_stone_group(Vector3(-24.4, 0, -40.3), 0.80, -0.4)
	_stone_group(Vector3(-12.0, 0, -53.5), 1.1, 1.0)
	_stone_group(Vector3(-1.6, 0, -34.0), 1.15, -1.35)
	_stone_group(Vector3(19.0, 0, 39.5), 1.0, 0.7)


func _stone_group(center: Vector3, group_scale: float, yaw: float) -> void:
	_place(ROCKS + "Stone_1.fbx", &"stone", center, 0.85 * group_scale, yaw, 0.42)
	var side := Vector3(1.1, 0.0, 0.0).rotated(Vector3.UP, yaw) * group_scale
	var rear := Vector3(-0.6, 0.0, 0.85).rotated(Vector3.UP, yaw) * group_scale
	_place(ROCKS + "Stone_4.fbx", &"stone", center + side, 0.48 * group_scale, yaw + 0.8, 0.27)
	_place(ROCKS + "Stone_6.fbx", &"stone", center + rear, 0.60 * group_scale, yaw - 0.4, 0.32)


func _place(
	file_name: String, palette: StringName, origin: Vector3, width: float, yaw: float,
	max_height: float, solid: bool = false
) -> void:
	var packed := _get_scene(file_name)
	if packed == null:
		return
	var instance := packed.instantiate()
	var model := instance as Node3D
	if model == null:
		instance.free()
		return

	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		meshes.push_front(model)
	var bounds := AABB()
	var has_mesh := false
	for child in meshes:
		var mesh := child as MeshInstance3D
		if mesh.mesh == null:
			continue
		var local_bounds := mesh.get_aabb()
		var mesh_bounds: AABB = _transform_in_asset(mesh, model) * local_bounds
		bounds = bounds.merge(mesh_bounds) if has_mesh else mesh_bounds
		has_mesh = true
		_style_mesh(mesh, palette, solid)
	if not has_mesh:
		model.free()
		return

	var pose := Transform3D.IDENTITY
	if palette == &"shield":
		if bounds.size.y < minf(bounds.size.x, bounds.size.z) * 0.5:
			pose = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
		pose = Transform3D(Basis(Vector3.RIGHT, -0.15), Vector3.ZERO) * pose
		bounds = pose * bounds
	# Normalize the disparate FBX scales and origins before placing on the ground.
	var uniform_scale := width / maxf(0.001, maxf(bounds.size.x, bounds.size.z))
	var height_scale := minf(uniform_scale, max_height / maxf(0.001, bounds.size.y))
	var fit := Vector3(uniform_scale, height_scale, uniform_scale)
	var foot := bounds.get_center()
	foot.y = bounds.position.y
	model.transform = Transform3D(Basis.from_scale(fit), -foot * fit) * pose * model.transform

	var prop: Node3D
	if solid and not preview_only:
		var profile_value: Variant = COLLISION_PROFILES.get(file_name.get_file().get_basename(), Vector3(0.84, 0.92, 0.84))
		var collision_profile: Vector3 = profile_value if profile_value is Vector3 else Vector3(0.84, 0.92, 0.84)
		prop = _make_solid(bounds.size * fit, collision_profile)
	else:
		prop = Node3D.new()
	prop.name = file_name.get_file().get_basename()
	prop.position = origin
	prop.rotation.y = yaw
	prop.add_child(model)
	add_child(prop)


func _get_scene(file_name: String) -> PackedScene:
	if not _scenes.has(file_name):
		var path := KIT_ROOT + file_name
		var packed: PackedScene
		if ResourceLoader.exists(path, "PackedScene"):
			packed = load(path) as PackedScene
		if packed == null:
			push_warning("Viking World prop could not be loaded: " + path)
		_scenes[file_name] = packed
	return _scenes[file_name] as PackedScene


func _transform_in_asset(mesh: Node3D, root: Node3D) -> Transform3D:
	var result := mesh.transform
	var parent: Node = mesh
	while parent != root:
		parent = parent.get_parent()
		if parent is Node3D:
			result = (parent as Node3D).transform * result
	return result


func _style_mesh(mesh: MeshInstance3D, palette: StringName, solid: bool) -> void:
	if not solid:
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for surface in range(mesh.mesh.get_surface_count()):
		var original := mesh.get_active_material(surface) as BaseMaterial3D
		if original != null and original.albedo_texture != null:
			continue
		if palette == &"rune":
			var bounds := mesh.get_aabb()
			var material := ShaderMaterial.new()
			material.shader = RUNE_SHADER
			material.set_shader_parameter("mesh_min", bounds.position)
			material.set_shader_parameter("mesh_size", bounds.size)
			mesh.set_surface_override_material(surface, material)
			continue
		var key := palette
		if palette == &"shield" and original != null and original.resource_name.to_lower().begins_with("met"):
			key = &"metal"
		if not _materials.has(key):
			var material := StandardMaterial3D.new()
			material.albedo_color = PALETTE[key]
			material.roughness = 0.56 if key == &"metal" else 0.91
			if key == &"metal":
				material.metallic = 0.35
			_materials[key] = material
		mesh.set_surface_override_material(surface, _materials[key])


func _make_solid(size: Vector3, collision_profile: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 32
	body.collision_mask = 3
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(
		maxf(0.1, size.x * collision_profile.x),
		maxf(0.1, size.y * collision_profile.y),
		maxf(0.1, size.z * collision_profile.z)
	)
	collision.shape = box
	collision.position.y = box.size.y * 0.5
	body.add_child(collision)
	return body
