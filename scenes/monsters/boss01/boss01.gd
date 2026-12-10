extends "res://scenes/monsters/base_monster.gd"

const ANIMATION_SOURCE = preload("res://scripts/character_animation_source.gd")
const ANIMATION_SOURCE_PATH := "res://assets/rig/exported-model.glb"
const ANIMATION_LIBRARY_NAME: StringName = &"boss01_shared"
const WARNING_SCRIPT = preload("res://scenes/monsters/boss01/boss_attack_warning.gd")
const SLAM_RADIUS := 5.2
const SWEEP_RADIUS := 5.8
const SWEEP_HALF_ANGLE := 0.9075712
const THRUST_LENGTH := 8.0
const THRUST_HALF_WIDTH := 1.1
const PATTERN_WARNINGS := [0.82, 0.72, 0.78]
const INTRO_CLIP := &"boss01_shared/Intro"
const HIT_CLIP := &"boss01_shared/Hit"
const SOURCE_CLIPS: Dictionary = {
	&"Idle": &"Orc_Idle",
	&"Walk": &"Orc_Walk",
	&"Intro": &"Standing_Taunt_Chest_Thump",
	&"Attack": &"Attack_Ground_Pound",
	&"Sweep": &"Two_Handed_Horizontal_Swing",
	&"Thrust": &"Spear_Thrust",
	&"Hit": &"Hit_Chest",
	&"Death": &"Death_D",
}

var model_animation_player: AnimationPlayer
var active_action_clip: StringName = &""
var _attack_serial := 0
var _next_pattern := 0
var _boss_rest_scale := Vector3.ONE


func _ready() -> void:
	monster_id = "boss01"
	max_hp = 1300.0
	move_speed = 1.55
	attack_damage = 34.0
	attack_range = 3.2
	attack_interval = 2.2
	xp_value = 80
	death_visual_duration = 2.4
	super._ready()
	_setup_model_animations()
	# MonsterManager applies the configured visual scale after _ready().
	# Defer the entrance pulse so it starts from that final scale.
	call_deferred("_play_intro")


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if is_dead or model_animation_player == null:
		return
	# The walk clip already animates vertical movement through the hips.
	visual_root.position.y = 0.0
	if _skip_offscreen_locomotion(not active_action_clip.is_empty()):
		return
	var moving := Vector2(velocity.x, velocity.z).length_squared() > 0.1
	_play_model_animation("Walk" if moving else "Idle", false, 0.72 if moving else 1.0)


func _update_movement(delta: float) -> void:
	if active_action_clip == INTRO_CLIP:
		velocity.x = 0.0
		velocity.z = 0.0
		_move_with_gravity(delta)
		return
	super._update_movement(delta)


func perform_attack() -> void:
	can_attack = false
	attack_cooldown_timer = attack_interval
	_attack_serial += 1
	var serial := _attack_serial
	var pattern := _next_pattern
	_next_pattern = (_next_pattern + 1) % PATTERN_WARNINGS.size()
	var facing := _direction_to_target()
	match pattern:
		0:
			_play_model_animation("Attack", true)
			_spawn_warning("circle", facing)
		1:
			_play_model_animation("Sweep", true, 0.8)
			_spawn_warning("sweep", facing)
		2:
			_play_model_animation("Thrust", true)
			_spawn_warning("lane", facing)
	var scene := get_tree().current_scene
	if scene != null and is_instance_valid(target) and _inside_attack(target.global_position, pattern, facing):
		var hints := scene.get_node_or_null("BattleHints")
		if hints != null:
			hints.call("warn_boss_attack")
	var timer := get_tree().create_timer(PATTERN_WARNINGS[pattern], true, false, true)
	timer.timeout.connect(_resolve_attack.bind(serial, pattern, facing))


func _resolve_attack(serial: int, pattern: int, facing: Vector3) -> void:
	if is_dead or serial != _attack_serial:
		return
	if target == null or not is_instance_valid(target):
		return
	var hit := _inside_attack(target.global_position, pattern, facing)
	var impact_offset: Vector3 = facing * [0.0, 2.4, 4.2][pattern]
	_spawn_boss_burst(true, impact_offset, 1.55)
	if pattern == 0 and hit:
		_shake_player_camera(0.14, 0.18)
	if hit and target.has_method("take_damage"):
		target.take_damage(attack_damage, global_position)
		_shake_player_camera(0.12, 0.16)


func _inside_attack(point: Vector3, pattern: int, facing: Vector3) -> bool:
	var to_target := point - global_position
	to_target.y = 0.0
	var distance := to_target.length()
	var hit := false
	match pattern:
		0:
			hit = distance <= SLAM_RADIUS
		1:
			hit = distance <= SWEEP_RADIUS and distance > 0.1 and facing.dot(to_target.normalized()) >= cos(SWEEP_HALF_ANGLE)
		2:
			var forward_distance := to_target.dot(facing)
			var side_distance := absf(to_target.cross(facing).y)
			hit = forward_distance >= 0.0 and forward_distance <= THRUST_LENGTH and side_distance <= THRUST_HALF_WIDTH

	return hit


func _direction_to_target() -> Vector3:
	if target != null and is_instance_valid(target):
		var direction := target.global_position - global_position
		direction.y = 0.0
		if direction.length_squared() > 0.001:
			return direction.normalized()
	return -global_transform.basis.z


func _spawn_warning(pattern: String, facing: Vector3) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var warning := MeshInstance3D.new()
	warning.set_script(WARNING_SCRIPT)
	scene.add_child(warning)
	match pattern:
		"circle":
			warning.call("show_circle", global_position, SLAM_RADIUS)
		"sweep":
			warning.call("show_sweep", global_position, facing, SWEEP_RADIUS, SWEEP_HALF_ANGLE)
		"lane":
			warning.call("show_lane", global_position, facing, THRUST_LENGTH, THRUST_HALF_WIDTH * 2.0)


func take_damage(amount: float, is_crit: bool = false, source: String = "other") -> void:
	super.take_damage(amount, is_crit, source)
	if not is_dead and (active_action_clip.is_empty() or active_action_clip == HIT_CLIP):
		_play_model_animation("Hit", true)


func die() -> void:
	if is_dead:
		return
	_attack_serial += 1
	super.die()
	_play_model_animation("Death", true)


func _setup_model_animations() -> void:
	var model := get_node_or_null("VisualRoot/Model") as Node3D
	if model == null:
		return
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		push_warning("boss01.glb에서 AnimationPlayer를 찾지 못했습니다.")
		return
	model_animation_player = players[0] as AnimationPlayer
	if not ANIMATION_SOURCE.apply_source_clips(
		model,
		model_animation_player,
		ANIMATION_SOURCE_PATH,
		SOURCE_CLIPS,
		ANIMATION_LIBRARY_NAME
	):
		push_warning("boss01 공용 애니메이션을 모델 리그에 적용하지 못했습니다.")
		return
	model_animation_player.animation_finished.connect(_on_model_animation_finished)
	_track_model_visibility(model_animation_player)


func _on_model_animation_finished(animation_name: StringName) -> void:
	if animation_name == active_action_clip:
		active_action_clip = &""


func _play_model_animation(action: String, force: bool = false, speed: float = 1.0) -> void:
	if model_animation_player == null:
		return
	var animation_name := StringName(str(ANIMATION_LIBRARY_NAME) + "/" + action)
	if not model_animation_player.has_animation(animation_name):
		return
	if force:
		_resume_model_animation()
		active_action_clip = animation_name
		model_animation_player.play(animation_name, 0.12, speed)
		return
	if not active_action_clip.is_empty() and model_animation_player.is_playing():
		return
	if model_animation_player.current_animation != animation_name or not model_animation_player.is_playing():
		model_animation_player.play(animation_name, 0.16, speed)


func _play_intro() -> void:
	if is_dead or visual_root == null:
		return
	_boss_rest_scale = visual_root.scale
	visual_root.scale = _boss_rest_scale * 0.82
	_play_model_animation("Intro", true, 1.6)
	_spawn_boss_burst(false, Vector3.ZERO, 1.25)
	_shake_player_camera(0.08, 0.14)
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(visual_root, "scale", _boss_rest_scale, 0.42)


func _spawn_boss_burst(critical: bool = true, offset: Vector3 = Vector3.ZERO, scale_multiplier: float = 1.0) -> void:
	var scene := get_tree().current_scene
	if scene == null or HIT_BURST_SCENE == null:
		return
	var burst := HIT_BURST_SCENE.instantiate()
	scene.add_child(burst)
	burst.global_position = global_position + offset + Vector3(0.0, 0.08, 0.0)
	burst.scale = Vector3.ONE * scale_multiplier
	if burst.has_method("setup"):
		burst.setup(critical, true)


func _shake_player_camera(strength: float, duration: float) -> void:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	var camera := player.get_node_or_null("CameraPivot/SpringArm3D/Camera3D")
	if camera != null and camera.has_method("shake"):
		camera.call("shake", strength, duration)
