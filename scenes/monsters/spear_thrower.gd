extends "res://scenes/monsters/base_monster.gd"

const PROJECTILE_SCENE: PackedScene = preload("res://scenes/monsters/skeleton/skeleton_projectile.tscn")
const ANIMATION_SOURCE = preload("res://scripts/character_animation_source.gd")
const ANIMATION_SOURCE_PATH: String = "res://assets/rig/exported-model.glb"
const ANIMATION_LIBRARY_NAME: StringName = &"spear_thrower_source"
const MIN_KEEP_DISTANCE: float = 4.2
const PROJECTILE_SPEED: float = 9.0
const SOURCE_CLIPS: Dictionary = {
	&"Idle": &"Zombie_Idle",
	&"Walk": &"Zombie_Walk",
	&"Attack": &"Spear_Throw",
	&"Hit": &"Zombie_Reaction_Hit",
	&"Death": &"Zombie_Death",
}

var model_animation_player: AnimationPlayer
var active_action_clip: StringName = &""


func _ready() -> void:
	monster_id = "spear_thrower"
	max_hp = 30.0
	move_speed = 2.4
	attack_damage = 6.0
	attack_range = 9.0
	attack_interval = 2.4
	xp_value = 3
	death_visual_duration = 1.2
	super._ready()
	_setup_model_animations()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if is_dead or model_animation_player == null:
		return
	if _skip_offscreen_locomotion(not active_action_clip.is_empty()):
		return
	var moving := Vector2(velocity.x, velocity.z).length_squared() > 0.1
	_play_model_animation("Walk" if moving else "Idle")


func _update_movement(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return

	var to_target := target.global_position - global_position
	to_target.y = 0.0
	var distance := to_target.length()
	if distance > 0.1:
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

	var projectile := PROJECTILE_SCENE.instantiate() as Area3D
	if projectile == null:
		return
	var scene := get_tree().current_scene
	if scene == null:
		projectile.free()
		return
	projectile.set("speed", PROJECTILE_SPEED)
	scene.add_child(projectile)
	projectile.global_position = global_position + Vector3(0.0, 1.2, 0.0)
	var aim_position := target.global_position + Vector3(0.0, 0.8, 0.0)
	var fire_direction := (aim_position - projectile.global_position).normalized()
	projectile.call("setup", fire_direction, attack_damage)
	_play_model_animation("Attack", true)


func take_damage(amount: float, is_crit: bool = false, source: String = "other") -> void:
	super.take_damage(amount, is_crit, source)
	if not is_dead:
		_play_model_animation("Hit", true)


func die() -> void:
	if is_dead:
		return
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
		ANIMATION_LIBRARY_NAME
	):
		push_warning("창 투척자 애니메이션을 몬스터 리그에 적용하지 못했습니다.")
		return
	model_animation_player.animation_finished.connect(_on_model_animation_finished)
	_track_model_visibility(model_animation_player)


func _on_model_animation_finished(animation_name: StringName) -> void:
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
