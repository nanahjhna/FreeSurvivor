extends Area3D
class_name PickupGem

const XP_IDLE_SHADER := preload("res://scenes/effects/xp_gem_idle.gdshader")
const MAGNET_CHECK_INTERVAL := 0.12
const MAGNET_HEIGHT_OFFSET := Vector3(0.0, 0.55, 0.0)
static var _xp_idle_material: ShaderMaterial

@export var xp_value: int = 1
@export_enum("경험치", "골드") var reward_type: String = "경험치"
@export var reward_value: int = 0
@export var gold_reward: int = 0
@export_range(0.0, 600.0, 0.5) var lifetime_seconds: float = 0.0
var player: Node3D = null
var magnet_speed: float = 0.0
var max_magnet_speed: float = 24.0
var is_attracted: bool = false
var bob_offset: float = 0.0
var _magnet_range_squared := 0.0
var _magnet_check_remaining := 0.0
var _collected: bool = false

@onready var base_mesh_instance: MeshInstance3D = $MeshInstance3D
var pickup_label: Label3D


func _ready():
	add_to_group("xp_gems")
	if lifetime_seconds > 0.0:
		get_tree().create_timer(lifetime_seconds, false, true).timeout.connect(queue_free)
	collision_layer = 16  # Layer 5: Pickups
	collision_mask = 1  # Detect Layer 1: Player
	bob_offset = randf() * TAU
	body_entered.connect(_on_body_entered)
	if reward_type != "경험치":
		# XP is already communicated by the bottom EXP bar.  A Label3D on every
		# gem becomes a stack of overlapping "EXP" labels when a crowd is
		# collected at once, so only the rarer non-XP pickups get floating text.
		pickup_label = Label3D.new()
		pickup_label.position = Vector3(0.0, 0.65, 0.0)
		pickup_label.font_size = 36
		pickup_label.pixel_size = 0.009
		pickup_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		pickup_label.no_depth_test = true
		add_child(pickup_label)
		var material := base_mesh_instance.get_active_material(0).duplicate() as StandardMaterial3D
		base_mesh_instance.material_override = material
		base_mesh_instance.mesh = SphereMesh.new()
		if reward_type == "골드":
			pickup_label.text = "GOLD"
			pickup_label.modulate = Color(1.0, 0.82, 0.2)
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
	else:
		if _xp_idle_material == null:
			_xp_idle_material = ShaderMaterial.new()
			_xp_idle_material.shader = XP_IDLE_SHADER
		base_mesh_instance.material_override = _xp_idle_material
		base_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		base_mesh_instance.extra_cull_margin = 0.18
		GameData.xp_magnet_range_changed.connect(_on_magnet_range_changed)
		_on_magnet_range_changed(GameData.get_survival_bonus("xp_magnet_range"))


func refresh_label():
	if pickup_label and reward_type == "경험치":
		pickup_label.text = "EXP"


func _physics_process(delta: float):
	if reward_type != "경험치":
		base_mesh_instance.rotate_y(3.0 * delta)
		base_mesh_instance.position.y = sin(Time.get_ticks_msec() * 0.005 + bob_offset) * 0.15
		return
	if not is_attracted:
		_magnet_check_remaining -= delta
		if _magnet_check_remaining > 0.0:
			return
		_magnet_check_remaining = MAGNET_CHECK_INTERVAL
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
	set_deferred("monitorable", false)
	var p := recipient if is_instance_valid(recipient) else get_tree().get_first_node_in_group("player")
	if p and p.has_method("gain_xp"):
		if reward_type == "경험치":
			var xp_multiplier := 1.0 + GameData.get_survival_bonus("xp")
			p.gain_xp(maxi(1, int(round(xp_value * xp_multiplier))))
			if gold_reward > 0:
				GameData.player_gold += int(round(gold_reward * (1.0 + GameData.get_survival_bonus("gold"))))
				GameData.currency_changed.emit(GameData.player_gold, GameData.player_gems)
		elif reward_type == "골드":
			GameData.player_gold += int(round(reward_value * (1.0 + GameData.get_survival_bonus("gold"))))
			GameData.currency_changed.emit(GameData.player_gold, GameData.player_gems)
	_play_pickup_sound()

	# Shrink the visible pickup without giving the physics area a zero scale.
	var tween := create_tween().set_parallel(true)
	tween.tween_property(base_mesh_instance, "scale", Vector3.ZERO, 0.15)
	if pickup_label != null:
		tween.tween_property(pickup_label, "scale", Vector3.ZERO, 0.15)
	tween.chain().tween_callback(queue_free)


func _play_pickup_sound():
	if reward_type != "경험치":
		return
	GameAudio.play_xp_pickup_feedback()
