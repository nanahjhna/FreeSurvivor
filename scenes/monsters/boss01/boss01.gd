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
const PATTERN_ACTIONS := ["Attack", "Sweep", "Thrust"]
const PATTERN_CONTACT_FRACTIONS := [0.46, 0.48, 0.44]
const PATTERN_SHAPES := ["circle", "sweep", "lane"]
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
var _attack_warning: MeshInstance3D
var _last_pattern := -1
var _attack_committed := false
var _phase_two := false
var _phase_two_attacks := 0
const SIGNATURE_DELAY := 0.32
const SIGNATURE_RECOVERY := 1.55
const BOSS_VISUAL := preload("res://scenes/skills/sword_skill_visual.gd")
var _boss_rest_scale := Vector3.ONE


func _ready() -> void:
	monster_id = "boss01"
	max_hp = 1300.0
	move_speed = 1.55
	attack_damage = 34.0
	attack_range = 7.4
	attack_interval = 2.2
	xp_value = 80
	death_visual_duration = 2.4
	super._ready()
	GameManager.state_changed.connect(_on_game_state_changed)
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
	if active_action_clip == INTRO_CLIP or _attack_committed:
		velocity.x = 0.0
		velocity.z = 0.0
		_move_with_gravity(delta)
		return
	var reach := attack_range
	if not can_attack:
		attack_range = 3.2
	super._update_movement(delta)
	attack_range = reach


func perform_attack() -> void:
	if not is_instance_valid(target) or _attack_committed:
		return
	if not _phase_two and current_hp <= max_hp * 0.5:
		_phase_two = true
		_announce_boss("바이킹 정복자 · 격노")
		_play_model_animation("Intro", true, 1.75)
		_spawn_boss_burst(false, Vector3.ZERO, 2.5)
		_shake_player_camera(0.17, 0.30)
		_attack_committed = true
		can_attack = false
		var opening := get_tree().create_timer(0.85, false, true)
		opening.timeout.connect(_start_signature)
		return
	if _phase_two:
		_phase_two_attacks += 1
		if _phase_two_attacks % 3 == 0:
			_start_signature()
			return
	_commit_attack()


func _start_signature() -> void:
	if is_dead:
		return
	_announce_boss("연속 공격 · 휩쓸기 후 내려찍기")
	_commit_attack(1, true)


func _commit_attack(forced_pattern := -1, follow_up := false, signature_end := false) -> void:
	can_attack = false
	attack_cooldown_timer = attack_interval
	_attack_serial += 1
	var serial := _attack_serial
	var origin := global_position
	var facing := _direction_to_target()
	var motion := Vector3.ZERO
	if target is CharacterBody3D:
		motion = (target as CharacterBody3D).velocity.slide(Vector3.UP)
	var target_point := target.global_position if is_instance_valid(target) else origin + facing
	var distance := origin.slide(Vector3.UP).distance_to(target_point.slide(Vector3.UP))
	var lateral_speed := absf(motion.cross(facing).y)
	var pattern := forced_pattern if forced_pattern >= 0 else _choose_attack_pattern(distance, lateral_speed)
	_last_pattern = pattern
	if pattern != 0:
		var lead := (motion * 0.18).limit_length(0.85)
		facing = (target_point + lead - origin).slide(Vector3.UP).normalized()
	_attack_committed = true
	if visual_root and not facing.is_zero_approx():
		visual_root.rotation.y = atan2(facing.x, facing.z) + (PI if model_faces_negative_z else 0.0)
	var action: String = PATTERN_ACTIONS[pattern]
	var clip := StringName(str(ANIMATION_LIBRARY_NAME) + "/" + action)
	var playback := 1.0
	if model_animation_player != null and model_animation_player.has_animation(clip):
		playback = model_animation_player.get_animation(clip).length * PATTERN_CONTACT_FRACTIONS[pattern] / PATTERN_WARNINGS[pattern]
	_play_model_animation(action, true, playback)
	_spawn_warning(PATTERN_SHAPES[pattern], origin, facing)
	var scene := get_tree().current_scene
	if scene != null and is_instance_valid(target) and _inside_attack(target.global_position, pattern, origin, facing):
		var hints := scene.get_node_or_null("BattleHints")
		if hints != null:
			hints.call("warn_boss_attack")
	var timer := get_tree().create_timer(PATTERN_WARNINGS[pattern], false, true)
	timer.timeout.connect(_resolve_attack.bind(serial, pattern, origin, facing, follow_up, signature_end))


func _resolve_attack(serial: int, pattern: int, origin: Vector3, facing: Vector3, follow_up: bool, signature: bool) -> void:
	if is_dead or serial != _attack_serial:
		return
	_clear_attack_warning()
	_attack_committed = follow_up
	if follow_up:
		var next := get_tree().create_timer(SIGNATURE_DELAY, false, true)
		next.timeout.connect(_finish_signature.bind(serial))
	elif signature:
		attack_cooldown_timer = SIGNATURE_RECOVERY
	var hit := is_instance_valid(target) and _inside_attack(target.global_position, pattern, origin, facing)
	var impact_offset: Vector3 = facing * [0.0, 2.4, 4.2][pattern]
	_spawn_boss_burst(true, origin - global_position + impact_offset, 1.55)
	if pattern == 0 and signature:
		var world := get_parent_node_3d()
		if world:
			BOSS_VISUAL.ground(world, origin, SLAM_RADIUS)
		_shake_player_camera(0.15, 0.22)
	if hit and target.has_method("take_damage"):
		target.take_damage(attack_damage, origin)
		_shake_player_camera(0.12, 0.16)


func _finish_signature(serial: int) -> void:
	if not is_dead and serial == _attack_serial:
		_commit_attack(0, false, true)


func _announce_boss(message: String) -> void:
	var scene := get_tree().current_scene
	if scene != null:
		var hints := scene.get_node_or_null("BattleHints")
		if hints != null:
			hints.call("announce_boss_phase", message)


func _choose_attack_pattern(distance: float, lateral_speed: float) -> int:
	if distance > 5.15:
		return 2
	if distance < 3.0:
		return 1 if _last_pattern == 0 and lateral_speed < 3.0 else 0
	if lateral_speed >= 2.8:
		return 0 if _last_pattern == 1 and distance <= 4.8 else 1
	return 2 if _last_pattern == 1 else 1


func _inside_attack(point: Vector3, pattern: int, origin: Vector3, facing: Vector3) -> bool:
	var to_target := point - origin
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


func _spawn_warning(pattern: String, origin: Vector3, facing: Vector3) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	_clear_attack_warning()
	var warning := MeshInstance3D.new()
	_attack_warning = warning
	warning.set_script(WARNING_SCRIPT)
	warning.set("warning_seconds", PATTERN_WARNINGS[["circle", "sweep", "lane"].find(pattern)])
	scene.add_child(warning)
	match pattern:
		"circle":
			warning.call("show_circle", origin, SLAM_RADIUS)
		"sweep":
			warning.call("show_sweep", origin, facing, SWEEP_RADIUS, SWEEP_HALF_ANGLE)
		"lane":
			warning.call("show_lane", origin, facing, THRUST_LENGTH, THRUST_HALF_WIDTH * 2.0)


func _on_game_state_changed(state: int) -> void:
	if state in [GameManager.GameState.GAME_OVER, GameManager.GameState.VICTORY]:
		_clear_attack_warning()


func _clear_attack_warning() -> void:
	if is_instance_valid(_attack_warning):
		_attack_warning.hide()
		_attack_warning.queue_free()
	_attack_warning = null


func take_damage(amount: float, is_crit: bool = false, source: String = "other") -> void:
	super.take_damage(amount, is_crit, source)
	if not is_dead and (active_action_clip.is_empty() or active_action_clip == HIT_CLIP):
		_play_model_animation("Hit", true)


func die() -> void:
	if is_dead:
		return
	_attack_serial += 1
	_clear_attack_warning()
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
	if is_dead or visual_root == null or process_mode == Node.PROCESS_MODE_DISABLED:
		return
	_announce_boss("초원 외곽의 보스 · 바이킹 정복자")
	_boss_rest_scale = visual_root.scale
	visual_root.scale = _boss_rest_scale * 0.82
	_play_model_animation("Intro", true, 1.20)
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
