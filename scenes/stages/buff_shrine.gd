extends Area3D
class_name BuffShrine

const SHRINE_MODEL_PATHS := {
	"attack": "res://assets/MadeByJawns_ItchIO_GameItems_v1_0_1/fbx/MadeByJawns_ItchIO_GameItems_v1_0_1_Lightning.fbx",
	"speed": "res://assets/MadeByJawns_ItchIO_GameItems_v1_0_1/fbx/MadeByJawns_ItchIO_GameItems_v1_0_1_Star.fbx",
	"xp_magnet": "res://assets/MadeByJawns_ItchIO_GameItems_v1_0_1/fbx/MadeByJawns_ItchIO_GameItems_v1_0_1_Orb.fbx",
	"defense": "res://assets/MadeByJawns_ItchIO_GameItems_v1_0_1/fbx/MadeByJawns_ItchIO_GameItems_v1_0_1_Orb.fbx",
	"heal": "res://assets/MadeByJawns_ItchIO_GameItems_v1_0_1/fbx/MadeByJawns_ItchIO_GameItems_v1_0_1_Orb.fbx",
}

@export var buff_id: String = "attack"

var _consumed := false
var _elapsed := 0.0
var _label: Label3D
var _glow: MeshInstance3D
var _model_root: Node3D


func _ready() -> void:
	add_to_group("buff_shrines")
	collision_layer = 16 # Pickups
	collision_mask = 1 # Player
	monitoring = true
	monitorable = true
	body_entered.connect(_on_body_entered)
	_build_visual()


func _process(delta: float) -> void:
	if _consumed:
		return
	_elapsed += delta
	if _glow != null:
		_glow.position.y = 2.35 + sin(_elapsed * 2.2) * 0.10
		_glow.rotation.y += delta * 1.4
		var pulse := 1.0 + sin(_elapsed * 2.2) * 0.08
		_glow.scale = Vector3.ONE * pulse
	if _label != null:
		_label.position.y = 3.85 + sin(_elapsed * 2.2) * 0.06


func _build_visual() -> void:
	var definition := GameData.get_shrine_buff_definition(buff_id)
	if definition.is_empty():
		return
	var color_value: Variant = definition.get("color", Color(0.5, 0.8, 1.0))
	var glow_color: Color = color_value if color_value is Color else Color(0.5, 0.8, 1.0)

	var visual_root := Node3D.new()
	visual_root.name = "ShrineVisual"
	add_child(visual_root)
	_model_root = _load_model(str(SHRINE_MODEL_PATHS.get(buff_id, SHRINE_MODEL_PATHS["heal"])))
	if _model_root != null:
		visual_root.add_child(_model_root)

	var base := MeshInstance3D.new()
	base.name = "GlowBase"
	var base_mesh := CylinderMesh.new()
	base_mesh.top_radius = 1.35
	base_mesh.bottom_radius = 1.5
	base_mesh.height = 0.08
	base.mesh = base_mesh
	base.position.y = 0.04
	base.material_override = _make_glow_material(glow_color, 0.28, 1.4)
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual_root.add_child(base)

	_glow = MeshInstance3D.new()
	_glow.name = "GlowOrb"
	var orb_mesh := SphereMesh.new()
	orb_mesh.radius = 0.28
	orb_mesh.height = 0.56
	orb_mesh.radial_segments = 16
	orb_mesh.rings = 8
	_glow.mesh = orb_mesh
	_glow.position = Vector3(0.0, 2.35, 0.0)
	_glow.material_override = _make_glow_material(glow_color, 0.88, 4.0)
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual_root.add_child(_glow)

	_label = Label3D.new()
	_label.name = "ShrineLabel"
	_label.position = Vector3(0.0, 3.85, 0.0)
	_label.text = "%s\n%s" % [str(definition.get("name", "버프 성소")), str(definition.get("effect_text", "버프 적용"))]
	_label.font_size = 52
	_label.pixel_size = 0.009
	_label.modulate = glow_color.lightened(0.22)
	_label.outline_size = 15
	_label.outline_modulate = Color(0.02, 0.04, 0.08, 0.96)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_label)

	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.35
	shape.shape = sphere
	shape.position.y = 1.15
	add_child(shape)


func _load_model(model_path: String) -> Node3D:
	var packed := load(model_path) as PackedScene
	if packed == null:
		push_warning("Buff shrine model could not be loaded: " + model_path)
		return null
	var model := packed.instantiate() as Node3D
	if model == null:
		return null
	var bounds := AABB()
	var has_mesh := false
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		meshes.push_front(model)
	for child in meshes:
		var mesh := child as MeshInstance3D
		if mesh == null or mesh.mesh == null:
			continue
		var mesh_bounds: AABB = _transform_in_asset(mesh, model) * mesh.get_aabb()
		bounds = bounds.merge(mesh_bounds) if has_mesh else mesh_bounds
		has_mesh = true
	if not has_mesh or bounds.size.y <= 0.01:
		model.free()
		return null

	var target_width := 2.25
	var target_height := 2.75
	var uniform_scale := target_width / maxf(0.001, maxf(bounds.size.x, bounds.size.z))
	var height_scale := minf(uniform_scale, target_height / maxf(0.001, bounds.size.y))
	var fit := Vector3(uniform_scale, height_scale, uniform_scale)
	var foot := bounds.get_center()
	foot.y = bounds.position.y
	model.transform = Transform3D(Basis.from_scale(fit), -foot * fit) * model.transform
	return model


func _transform_in_asset(mesh: Node3D, root: Node3D) -> Transform3D:
	var result := mesh.transform
	var parent: Node = mesh
	while parent != root:
		parent = parent.get_parent()
		if parent is Node3D:
			result = (parent as Node3D).transform * result
	return result


func _make_glow_material(color: Color, alpha: float, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(color.r, color.g, color.b, alpha)
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	material.roughness = 0.35
	return material


func is_available_for_hint() -> bool:
	return not _consumed and not is_queued_for_deletion()


func _on_body_entered(body: Node3D) -> void:
	if _consumed or not body.is_in_group("player"):
		return
	_consumed = true
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	var result := GameData.activate_shrine_buff(buff_id, body)
	var message := str(result.get("message", "버프가 적용되었습니다."))
	GameManager.show_tutorial_hint("first_shrine", "shrine", _get_glow_color())
	if body.has_method("show_combat_subtitle"):
		body.call("show_combat_subtitle", message, _get_glow_color())
	else:
		UiFeedback.show_info(message)
	if _label != null:
		_label.text = "활성화됨\n%s" % str(GameData.get_shrine_buff_definition(buff_id).get("name", "버프 성소"))
		_label.modulate = Color(0.72, 1.0, 0.78, 0.95)
	if _glow != null:
		var tween := create_tween().set_parallel(true)
		tween.tween_property(_glow, "scale", Vector3.ONE * 2.6, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.set_parallel(false)
		tween.tween_interval(0.18)
		tween.tween_callback(queue_free)
	else:
		queue_free()


func _get_glow_color() -> Color:
	var value: Variant = GameData.get_shrine_buff_definition(buff_id).get("color", Color(0.5, 0.8, 1.0))
	return value if value is Color else Color(0.5, 0.8, 1.0)
