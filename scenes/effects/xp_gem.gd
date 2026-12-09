extends Area3D
class_name PickupGem

signal reward_collected()

const MAGNET_CHECK_INTERVAL := 0.12
const MAGNET_HEIGHT_OFFSET := Vector3(0.0, 0.55, 0.0)
const ITEM_MODEL_ROOT := "res://assets/MadeByJawns_ItchIO_GameItems_v1_0_1/fbx/"
const ITEM_MODEL_PATHS := {
	"Gem": ITEM_MODEL_ROOT + "MadeByJawns_ItchIO_GameItems_v1_0_1_Gem.fbx",
	"Heart": ITEM_MODEL_ROOT + "MadeByJawns_ItchIO_GameItems_v1_0_1_Heart.fbx",
	"Potion": ITEM_MODEL_ROOT + "MadeByJawns_ItchIO_GameItems_v1_0_1_Potion.fbx",
	"FirstAid": ITEM_MODEL_ROOT + "MadeByJawns_ItchIO_GameItems_v1_0_1_FirstAid.fbx",
	"Meat": ITEM_MODEL_ROOT + "MadeByJawns_ItchIO_GameItems_v1_0_1_Meat.fbx",
}
static var _xp_meshes: Array[Dictionary] = []
static var _xp_material: StandardMaterial3D

@export var xp_value: int = 1
@export_enum("경험치", "골드", "회복") var reward_type: String = "경험치"
@export var reward_value: int = 0
@export var gold_reward: int = 0
@export_enum("Heart", "Potion", "FirstAid", "Meat") var recovery_item: String = "Potion"
@export_range(0.0, 1.0, 0.05) var recovery_ratio: float = 0.30
@export_range(0.0, 600.0, 0.5) var lifetime_seconds: float = 0.0
var player: Node3D = null
var magnet_speed: float = 0.0
var max_magnet_speed: float = 24.0
var is_attracted: bool = false
var bob_offset: float = 0.0
var _magnet_range_squared := 0.0
var _magnet_check_remaining := 0.0
var _collected: bool = false
var _animated_visual: Node3D
var _animate_idle := not OS.has_feature("android")

@onready var base_mesh_instance: MeshInstance3D = $MeshInstance3D
@onready var visual_root: Node3D = $ItemVisual
var pickup_label: Label3D


func _ready():
	add_to_group("xp_gems")
	if lifetime_seconds > 0.0:
		get_tree().create_timer(lifetime_seconds, false, true).timeout.connect(queue_free)
	collision_layer = 16  # Layer 5: Pickups
	collision_mask = 1  # Detect Layer 1: Player
	bob_offset = randf() * TAU
	body_entered.connect(_on_body_entered)
	if reward_type == "경험치":
		_build_item_visual("Gem")
		GameData.xp_magnet_range_changed.connect(_on_magnet_range_changed)
		_on_magnet_range_changed(GameData.get_survival_bonus("xp_magnet_range"))
	elif reward_type == "회복":
		_build_item_visual(recovery_item)
		set_physics_process(true)
		_build_pickup_label("HP 회복", Color(1.0, 0.48, 0.48))
	else:
		# Gold is communicated by a compact label; the legacy fallback keeps the
		# old red cylinder behavior if a caller supplies an unknown reward type.
		_build_pickup_label("GOLD", Color(1.0, 0.82, 0.2))
		var material := base_mesh_instance.get_active_material(0).duplicate() as StandardMaterial3D
		base_mesh_instance.material_override = material
		base_mesh_instance.mesh = SphereMesh.new()
		if reward_type == "골드":
			material.albedo_color = Color(1.0, 0.72, 0.12)
			material.emission = Color(1.0, 0.54, 0.05)
			material.emission_enabled = true
		else:
			pickup_label.text = "HP 물약"
			pickup_label.modulate = Color(1.0, 0.48, 0.48)
			base_mesh_instance.mesh = CylinderMesh.new()
			material.albedo_color = Color(0.9, 0.15, 0.18)
			material.emission = Color(0.65, 0.04, 0.06)
			material.emission_enabled = true
	_animated_visual = visual_root if visual_root.get_child_count() > 0 else base_mesh_instance


func _build_pickup_label(text_value: String, color: Color) -> void:
	pickup_label = Label3D.new()
	pickup_label.position = Vector3(0.0, 0.82, 0.0)
	pickup_label.font_size = 36
	pickup_label.pixel_size = 0.009
	pickup_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	pickup_label.no_depth_test = true
	pickup_label.text = text_value
	pickup_label.modulate = color
	add_child(pickup_label)


func _build_item_visual(item_name: String) -> void:
	if item_name == "Gem" and not _xp_meshes.is_empty():
		_add_xp_meshes()
		return
	var model_path := str(ITEM_MODEL_PATHS.get(item_name, ""))
	if model_path.is_empty():
		return
	var packed := load(model_path) as PackedScene
	if packed == null:
		push_warning("Pickup model could not be loaded: " + model_path)
		return
	var instance := packed.instantiate()
	var model := instance as Node3D
	if model == null:
		instance.free()
		return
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
		return

	var target_width := 0.58 if item_name == "Gem" else 1.10
	var target_height := 0.68 if item_name == "Gem" else 1.25
	var uniform_scale := target_width / maxf(0.001, maxf(bounds.size.x, bounds.size.z))
	var height_scale := minf(uniform_scale, target_height / maxf(0.001, bounds.size.y))
	var fit := Vector3(uniform_scale, height_scale, uniform_scale)
	var foot := bounds.get_center()
	foot.y = bounds.position.y
	var fit_transform := Transform3D(Basis.from_scale(fit), -foot * fit)
	if item_name == "Gem":
		for child in meshes:
			var mesh := child as MeshInstance3D
			if mesh != null and mesh.mesh != null:
				_xp_meshes.append({"mesh": mesh.mesh, "transform": fit_transform * _transform_in_asset(mesh, model)})
		model.free()
		_add_xp_meshes()
		return
	model.transform = fit_transform * model.transform
	visual_root.add_child(model)
	base_mesh_instance.visible = false


func _add_xp_meshes() -> void:
	if _xp_material == null:
		_xp_material = StandardMaterial3D.new()
		_xp_material.albedo_color = Color("#67d9ff")
		_xp_material.emission_enabled = true
		_xp_material.emission = Color("#25bff5")
		_xp_material.emission_energy_multiplier = 1.8
		_xp_material.metallic = 0.12
		_xp_material.roughness = 0.18
	for part in _xp_meshes:
		var mesh := MeshInstance3D.new()
		mesh.mesh = part["mesh"]
		mesh.transform = part["transform"]
		mesh.material_override = _xp_material
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual_root.add_child(mesh)
	base_mesh_instance.hide()


func _transform_in_asset(mesh: Node3D, root: Node3D) -> Transform3D:
	var result := mesh.transform
	var parent: Node = mesh
	while parent != root:
		parent = parent.get_parent()
		if parent is Node3D:
			result = (parent as Node3D).transform * result
	return result


func refresh_label():
	if pickup_label and reward_type == "경험치":
		pickup_label.text = "EXP"


func _physics_process(delta: float):
	if _animate_idle or is_attracted:
		_animated_visual.rotate_y(3.0 * delta)
		_animated_visual.position.y = sin(Time.get_ticks_msec() * 0.005 + bob_offset) * 0.15
	if reward_type == "골드":
		return
	if not is_attracted:
		_magnet_check_remaining -= delta
		if _magnet_check_remaining > 0.0:
			return
		_magnet_check_remaining = MAGNET_CHECK_INTERVAL
	if reward_type != "경험치":
		var magnet_range := GameData.get_survival_bonus("potion_magnet_range")
		_magnet_range_squared = magnet_range * magnet_range if magnet_range > 0.0 else 0.0
		if _magnet_range_squared <= 0.0:
			is_attracted = false
			magnet_speed = 0.0
			return
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Node3D
	if player != null:
		var target_position := player.global_position + MAGNET_HEIGHT_OFFSET
		var current_position := global_position
		if current_position.distance_squared_to(target_position) <= _magnet_range_squared:
			is_attracted = true
			magnet_speed = move_toward(magnet_speed, max_magnet_speed, 48.0 * delta)
			var next_position := current_position.move_toward(target_position, magnet_speed * delta)
			global_position = next_position
			if next_position.distance_squared_to(target_position) <= 0.49:
				collect(player)
			return
	if is_attracted:
		_magnet_check_remaining = MAGNET_CHECK_INTERVAL
	is_attracted = false
	magnet_speed = 0.0


func _on_magnet_range_changed(magnet_range: float) -> void:
	if reward_type != "경험치":
		return
	var enabled := magnet_range > 0.0
	_magnet_range_squared = magnet_range * magnet_range if enabled else 0.0
	if not is_attracted:
		_magnet_check_remaining = randf_range(0.0, MAGNET_CHECK_INTERVAL)
	if not enabled:
		is_attracted = false
		magnet_speed = 0.0
	set_physics_process(enabled and not _collected)


func can_merge_reward() -> bool:
	return not _collected and not is_queued_for_deletion()


func _on_body_entered(body: Node):
	if body.is_in_group("player"):
		collect(body)


func collect(recipient: Node = null):
	if _collected:
		return
	_collected = true
	set_physics_process(false)
	set_deferred("monitoring", false)
	remove_from_group("xp_gems")
	reward_collected.emit()
	var p := recipient if is_instance_valid(recipient) else get_tree().get_first_node_in_group("player")
	if p:
		if reward_type == "경험치" and p.has_method("gain_xp"):
			GameManager.show_tutorial_hint("first_xp", "xp_pickup", Color(0.35, 0.88, 1.0))
			var xp_multiplier := 1.0 + GameData.get_survival_bonus("xp")
			p.gain_xp(maxi(1, int(round(xp_value * xp_multiplier))))
			if gold_reward > 0:
				GameData.player_gold += int(round(gold_reward * (1.0 + GameData.get_survival_bonus("gold"))))
				GameData.currency_changed.emit(GameData.player_gold, GameData.player_gems)
		elif reward_type == "골드":
			GameData.player_gold += int(round(reward_value * (1.0 + GameData.get_survival_bonus("gold"))))
			GameData.currency_changed.emit(GameData.player_gold, GameData.player_gems)
		elif reward_type == "회복" and p.has_method("heal"):
			var max_hp := float(p.get("max_hp"))
			p.heal(max_hp * recovery_ratio, true)
	_play_pickup_sound()

	# Shrink the visible pickup without giving the physics area a zero scale.
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_animated_visual, "scale", Vector3.ZERO, 0.15)
	if pickup_label != null:
		tween.tween_property(pickup_label, "scale", Vector3.ZERO, 0.15)
	tween.chain().tween_callback(queue_free)


func _play_pickup_sound():
	if reward_type != "경험치":
		return
	GameAudio.play_xp_pickup_feedback()
