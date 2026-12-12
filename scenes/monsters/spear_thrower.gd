extends "res://scenes/monsters/base_monster.gd"

const PROJECTILE_SCENE: PackedScene = preload("res://scenes/monsters/skeleton/skeleton_projectile.tscn")
const ANIMATION_SOURCE = preload("res://scripts/character_animation_source.gd")
const ANIMATION_SOURCE_PATH: String = "res://assets/rig/exported-model.glb"
const ANIMATION_LIBRARY_NAME: StringName = &"spear_thrower_source"
const MIN_KEEP_DISTANCE: float = 4.2
const PROJECTILE_SPEED: float = 9.0
const THROW_CLIP := &"spear_thrower_source/Attack"
const THROW_RELEASE_TIME := 0.65
const THROW_READY_TIME := 0.35
const THROW_VISUAL := preload("res://scenes/skills/sword_skill_visual.gd")
const SOURCE_CLIPS: Dictionary = {
	&"Idle": &"Neutral_Idle",
	&"Walk": &"Unarmed_Walk_Forward",
	&"Retreat": &"Unarmed_Walk_Back",
	&"Attack": &"Spear_Throw",
	&"Hit": &"Hit_Chest",
	&"Death": &"Death_B",
}

var model_animation_player: AnimationPlayer
var active_action_clip: StringName = &""
var _throw_pending := false
var _throw_ready_shown := false
var _throw_rig: Skeleton3D
var _throw_hand := -1


func _ready() -> void:
	monster_id = "spear_thrower"
	max_hp = 30.0
	move_speed = 2.4
	attack_damage = 6.0
	attack_range = 9.0
	attack_interval = 2.4
	xp_value = 3
	death_visual_duration = 2.2
	super._ready()
	_setup_model_animations()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if is_dead or model_animation_player == null:
		return
	if _throw_pending and model_animation_player.current_animation == THROW_CLIP:
		var time := model_animation_player.current_animation_position
		if time >= THROW_RELEASE_TIME:
			_release_throw()
		elif time >= THROW_READY_TIME and not _throw_ready_shown:
			_throw_ready_shown = true
			THROW_VISUAL.colored_spark(get_parent_node_3d(), _throw_origin(), Color("#ffe6a8"), 0.36, 3)
	if _skip_offscreen_locomotion(not active_action_clip.is_empty()):
		return
	var horizontal_velocity := Vector3(velocity.x, 0.0, velocity.z)
	if horizontal_velocity.length_squared() <= 0.1:
		_play_model_animation("Idle")
	else:
		var retreating := is_instance_valid(target) and horizontal_velocity.dot(target.global_position - global_position) < 0.0
		_play_model_animation("Retreat" if retreating else "Walk")


func _update_movement(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return

	var to_target := target.global_position - global_position
	to_target.y = 0.0
	var distance := to_target.length()
	if distance > 0.1 and active_action_clip != THROW_CLIP:
		var target_rotation := atan2(to_target.x, to_target.z) + (PI if model_faces_negative_z else 0.0)
		if visual_root:
			visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_rotation, 7.0 * delta)
		else:
			rotation.y = lerp_angle(rotation.y, target_rotation, 7.0 * delta)

	var direction := to_target.normalized()
	if knockback_remaining > 0.0:
		knockback_remaining = maxf(0.0, knockback_remaining - delta)
		velocity.x = knockback_velocity.x
		velocity.z = knockback_velocity.z
		if knockback_remaining <= 0.0:
			knockback_velocity = Vector3.ZERO
	elif active_action_clip == THROW_CLIP:
		velocity.x = 0.0
		velocity.z = 0.0
	elif distance > attack_range:
		velocity.x = direction.x * move_speed
		velocity.z = direction.z * move_speed
	elif distance < MIN_KEEP_DISTANCE:
		velocity.x = -direction.x * move_speed * 0.65
		velocity.z = -direction.z * move_speed * 0.65
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		if can_attack:
			perform_attack()

	_move_with_gravity(delta)


func perform_attack() -> void:
	can_attack = false
	attack_cooldown_timer = attack_interval
	if target == null or not is_instance_valid(target):
		return
	if model_animation_player != null and model_animation_player.has_animation(THROW_CLIP):
		_throw_pending = true
		_throw_ready_shown = false
		_play_model_animation("Attack", true)
	else:
		_release_throw()


func _release_throw() -> void:
	_throw_pending = false
	if is_dead or get_augment_debuff("stun") > 0.0 or target == null or not is_instance_valid(target):
		return
	var scene := get_tree().current_scene
	if scene == null:
		return
	var projectile := PROJECTILE_SCENE.instantiate() as Area3D
	if projectile == null:
		return
	projectile.set("speed", PROJECTILE_SPEED)
	scene.add_child(projectile)
	projectile.global_position = _throw_origin()
	THROW_VISUAL.colored_spark(get_parent_node_3d(), projectile.global_position, Color("#dbc398"), 0.45, 4)
	var aim_position := target.global_position + Vector3(0.0, 0.8, 0.0)
	var fire_direction := (aim_position - projectile.global_position).normalized()
	projectile.call("setup", fire_direction, attack_damage)


func _throw_origin() -> Vector3:
	if _throw_hand >= 0 and is_instance_valid(_throw_rig):
		return _throw_rig.to_global(_throw_rig.get_bone_global_pose(_throw_hand).origin)
	return global_position + Vector3.UP * 1.2


func take_damage(amount: float, is_crit: bool = false, source: String = "other") -> void:
	super.take_damage(amount, is_crit, source)
	if not is_dead and active_action_clip != THROW_CLIP:
		_play_model_animation("Hit", true)


func die() -> void:
	if is_dead:
		return
	_throw_pending = false
	super.die()
	_play_model_animation("Death", true)


func _setup_model_animations() -> void:
	var model := get_node_or_null("VisualRoot/Model") as Node3D
	if model == null:
		return
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		return
	model_animation_player = players[0] as AnimationPlayer
	if not ANIMATION_SOURCE.apply_source_clips(
		model,
		model_animation_player,
		ANIMATION_SOURCE_PATH,
		SOURCE_CLIPS,
		ANIMATION_LIBRARY_NAME,
		[&"Idle", &"Walk", &"Retreat"],
		&"Idle",
		&"Rest_Pose_RT"
	):
		push_warning("창 투척자 애니메이션을 몬스터 리그에 적용하지 못했습니다.")
		return
	_throw_rig = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_throw_hand = _throw_rig.find_bone(&"mixamorigRightHand")
	model_animation_player.animation_finished.connect(_on_model_animation_finished)
	_track_model_visibility(model_animation_player)


func _on_model_animation_finished(animation_name: StringName) -> void:
	if animation_name == THROW_CLIP and _throw_pending:
		_release_throw()
	if animation_name == active_action_clip:
		active_action_clip = &""


func _play_model_animation(action: String, force: bool = false) -> void:
	if model_animation_player == null:
		return
	var animation_name := StringName(str(ANIMATION_LIBRARY_NAME) + "/" + action)
	if not model_animation_player.has_animation(animation_name):
		return
	if force:
		_resume_model_animation()
		active_action_clip = animation_name
		model_animation_player.play(animation_name, 0.12)
		return
	if not active_action_clip.is_empty() and model_animation_player.is_playing():
		return
	if model_animation_player.current_animation != animation_name or not model_animation_player.is_playing():
		model_animation_player.play(animation_name, 0.16)
