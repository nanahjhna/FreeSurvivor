class_name PlayerCharacter
extends CharacterBody3D

const DAMAGE_DIRECTION_INDICATOR_SCRIPT = preload("res://scenes/ui/damage_direction_indicator.gd")

signal hp_changed(current_hp, max_hp)
signal shield_changed(current_shield, duration_remaining)
signal exp_changed(current_xp, xp_to_next)
signal leveled_up(new_level)
signal basic_attack_step_changed(next_step: int)
signal died()

@export var is_combat_enabled: bool = true
var preview_only: bool = false
@export var max_hp: float = 100.0
var current_hp: float = 100.0

@export var base_move_speed: float = 6.8
@export var base_attack_damage: float = 15.0
@export var base_attack_speed: float = 1.2
@export var attack_range: float = 3.8
@export_range(1.0, 3.0, 0.1) var character_visual_scale: float = 1.5
@export_range(0.0, 1.0, 0.05) var ranged_attack_move_multiplier: float = 0.5

var current_xp: int = 0
var xp_to_next_level: int = 8
var level: int = 1

var is_dead: bool = false
var auto_attack_timer: float = 0.0
var auto_attack_enabled: bool = false
var touch_move_vector: Vector2 = Vector2.ZERO
var _touch_released := false
var current_move_input: Vector2 = Vector2.ZERO
var _moving_by_input: bool = false
var _auto_move_direction := Vector3.ZERO
var _standing_attack_direction := Vector3.ZERO
var _ranged_aim_direction := Vector3.ZERO
var _ranged_aim_target: Node3D
var _ranged_aim_hold := 0.0
var _pending_ranged_shots: Array[Callable] = []
var manual_attack_cooldown: float = 0.0
var _hp_regen_timer: float = 0.0
var _time_since_last_damage: float = 0.0
var _death_revive_invulnerability_remaining := 0.0
var _damage_direction_layer: CanvasLayer
var _damage_direction_indicator: Control
var card_hit_bonuses: Dictionary = {}
var survival_shield: float = 0.0
var survival_shield_timer: float = 0.0
var skill_shield: float = 0.0
var skill_shield_timer: float = 0.0
var defense_buff_ratio_active: float = 0.0
var defense_buff_timer: float = 0.0
var augment_cast_protection: Dictionary = {}
var augment_timed_buffs: Dictionary = {}
var _augment_cast_finished := Callable()
var last_stand_used: bool = false
var revive_used: bool = false

# References
@onready var visual_root: Node3D = $VisualRoot
@onready var character_model_root: Node3D = $VisualRoot/CharacterModelRoot
const BASIC_FOOTPRINT := preload("res://scenes/skills/damage_footprint.gd")
const PlayerCamera = preload("res://scenes/player/player_camera.gd")
const MovingAttackLegs = preload("res://scenes/player/moving_attack_legs.gd")
@onready var camera_node: PlayerCamera = $CameraPivot/SpringArm3D/Camera3D

var model_animation_player: AnimationPlayer
var model_clips: Dictionary = {}
var character_model: Node3D
var current_appearance := "fighter"
var active_action_clip := ""
const DEFAULT_BASIC_ATTACK_ANIMATION_KEYS := ["Attack", "AttackAlt"]
var _basic_attack_animation_keys := PackedStringArray(DEFAULT_BASIC_ATTACK_ANIMATION_KEYS)
var _basic_attack_index := 0
const MANUAL_BASIC_ATTACK_INPUT_COOLDOWN := 0.18
const BASIC_ATTACK_IMPACT := preload("res://scenes/skills/sword_skill_visual.gd")
const BASIC_ATTACK_TIMINGS := {
	"char01": [Vector2(0.34, 0.82), Vector2(0.39, 0.90), Vector2(0.44, 0.98)],
	"char02": [Vector2(0.24, 0.58), Vector2(0.29, 0.68), Vector2(0.37, 0.80)],
}
var _basic_attack_serial := 0
var _skill_animation_busy := false
var _skill_movement_locked := false
var _skill_animation_sequence := PackedStringArray()
var _skill_animation_sections := PackedFloat32Array()
var _skill_animation_sequence_index: int = -1
var _skill_clip_start_time := 0.0
var _skill_clip_duration := 0.0
var _skill_impact_times := PackedFloat32Array()
var _next_skill_impact := 0
var _skill_impact_callback := Callable()
var _skill_playback_rate := 1.0
var _skill_facing_direction := Vector3.ZERO
var _skill_dash_direction := Vector3.ZERO
var _skill_dash_speed := 0.0
var _skill_dash_remaining := 0.0
var _skill_dash_continues_after_cast := false
var _skill_dash_restore_enemy_mask := false
var _skill_gait_phase := 0.0
var _hit_flash_tween: Tween
var _ranged_attack_busy: bool = false
var _attack_animation_recovery_remaining: float = 0.0
@export_range(0.0, 0.6, 0.01) var rifle_attack_recovery_time: float = 0.18
var equipped_weapon_animation_player: AnimationPlayer
var _weapon_fire_animation_busy: bool = false
var _character_attack_animation_finished: bool = false
const WEAPON_IDLE_ANIMATION := "akidle"
const WEAPON_FIRE_ANIMATION := ""
const LOCOMOTION_BLEND_TIME := 0.22
const ATTACK_BLEND_TIME := 0.14
const SKILL_BLEND_TIME := 0.08
const ACTION_RETURN_BLEND_TIME := 0.18
const HIT_BLEND_TIME := 0.05
const DEATH_BLEND_TIME := 0.10
const SKILL_TURN_SPEED := TAU * 2.5
const HIT_REACTION_TIME := 0.28
const RANGED_ACTIONS := ["Attack", "AttackAlt", "AttackBase", "Cast", "Kick"]
const RANGED_AIM_TURN_SPEED := 17.0
var _has_ranged_weapon := false
var _gait := "Idle"
var _gait_rate := 1.0
var _last_requested_gait := ""
var _walk_reference_speed := 2.7
var _run_reference_speed := 6.8
var _attack_legs: MovingAttackLegs

var damage_number_scene: PackedScene = preload("res://scenes/effects/damage_number.tscn")
const CHAR01_DAMAGE_SOUND: AudioStream = preload("res://assets/audio/char01/damaged_universfield-punch-140236.mp3")
const RIFLE_PROJECTILE_SCENE: PackedScene = preload("res://scenes/skills/rifle_projectile.tscn")
var stat_manager: StatManager = StatManager.new()

func _ready():
	if preview_only:
		return
	add_to_group("player")
	set_character_appearance(GameData.get_leader_id())
	if character_model:
		character_model.visible = true
	# Create and connect independently of model loading so the world-space bar
	# always receives the same hp_changed signal as the HUD bar.
	refresh_persistent_stats()
	collision_layer = 1 # Layer 1: Player
	collision_mask = 35 # Layer 1: Player, Layer 2: Enemies, Layer 6: Environment
	
	# Load persistent stats from GameData
	level = GameData.player_level
	current_xp = GameData.player_current_xp
	xp_to_next_level = GameData.player_xp_to_next
	current_hp = max_hp
	GameData.player_current_hp = current_hp
	
	emit_signal("hp_changed", current_hp, max_hp)
	emit_signal("shield_changed", get_total_shield(), 0.0)
	emit_signal("exp_changed", current_xp, xp_to_next_level)

func _physics_process(delta: float):
	if preview_only or is_dead:
		return
	_death_revive_invulnerability_remaining = maxf(0.0, _death_revive_invulnerability_remaining - delta)
	if _attack_animation_recovery_remaining > 0.0:
		_attack_animation_recovery_remaining = maxf(0.0, _attack_animation_recovery_remaining - delta)
		if _attack_animation_recovery_remaining <= 0.0:
			_ranged_attack_busy = false
	
	if manual_attack_cooldown > 0.0:
		manual_attack_cooldown = max(0.0, manual_attack_cooldown - delta)
	
	_handle_movement(delta)
	if _skill_animation_busy and is_instance_valid(model_animation_player):
		_dispatch_skill_impacts(model_animation_player.current_animation_position)
	_release_aimed_shots()
	_update_hp_regeneration(delta)
	_update_survival_shield(delta)
	_update_skill_shield(delta)
	_update_defense_buff(delta)
	for kind in augment_timed_buffs.keys():
		var buff: Dictionary = augment_timed_buffs[kind]
		buff["time"] -= delta
		if buff["time"] <= 0.0:
			augment_timed_buffs.erase(kind)
	GameData.tick_shrine_buffs(delta)
	
	# 전투 피해는 액티브 스킬을 통해서만 발생합니다. 기존 기본공격 자동 경로는 비활성화합니다.

func set_touch_move(value: Vector2):
	if value == Vector2.ZERO and touch_move_vector != Vector2.ZERO:
		_touch_released = true
	touch_move_vector = value.limit_length(1.0)

func set_auto_move_direction(direction: Vector3) -> void:
	_auto_move_direction = direction.limit_length(1.0)

func has_camera_move_input() -> bool:
	return _moving_by_input

func get_facing_direction() -> Vector3:
	var forward := visual_root.global_basis.z.slide(Vector3.UP)
	return forward.normalized() if not forward.is_zero_approx() else Vector3.BACK

func queue_ranged_shot(direction: Vector3, target: Node3D, release: Callable) -> bool:
	if is_dead or not is_combat_enabled:
		return false
	var aim := direction.slide(Vector3.UP).normalized()
	if aim.is_zero_approx():
		aim = get_facing_direction()
	if not _pending_ranged_shots.is_empty():
		if _ranged_aim_target != target or _ranged_aim_direction.dot(aim) < 0.99:
			return false
	else:
		_ranged_aim_direction = aim
		_ranged_aim_target = target
	_pending_ranged_shots.append(release)
	return true

func _release_aimed_shots() -> void:
	if _pending_ranged_shots.is_empty() or get_facing_direction().dot(_ranged_aim_direction) < 0.9999:
		return
	var shots := _pending_ranged_shots
	var direction := _ranged_aim_direction
	var target := _ranged_aim_target
	_pending_ranged_shots = []
	_ranged_aim_target = null
	_ranged_aim_hold = 0.16
	for release in shots:
		if release.is_valid():
			release.call(direction, target if is_instance_valid(target) else null)

func _handle_movement(delta: float):
	if _skill_dash_remaining > 0.0:
		_handle_skill_dash(delta)
		return
	if _skill_movement_locked:
		_handle_locked_skill_movement(delta)
		return
	# Mobile joystick and PC arrow keys share the same camera-relative movement path.
	var input_vec: Vector2 = touch_move_vector
	if input_vec == Vector2.ZERO:
		input_vec = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	# In mobile shoulder view the camera follows automatically, so the single
	# touch stick remains dedicated to movement while auto-cast handles attacks.
	if touch_move_vector == Vector2.ZERO and camera_node and camera_node.has_method("is_movement_input_locked") and camera_node.is_movement_input_locked():
		input_vec = Vector2.ZERO
	current_move_input = input_vec
	var move_direction := _auto_move_direction
	if input_vec != Vector2.ZERO:
		var right := camera_node.get_movement_right() if camera_node else Vector3.RIGHT
		var down := Vector3(-right.z, 0.0, right.x)
		move_direction = right * input_vec.x + down * input_vec.y
	_moving_by_input = move_direction.length_squared() > 0.0001
	var effective_speed: float = base_move_speed * GameData.move_speed_mult * (1.0 + GameData.get_survival_bonus("move_speed"))
	effective_speed *= 1.0 + get_augment_buff("move")
	if Input.is_key_pressed(KEY_SHIFT) and _moving_by_input:
		effective_speed *= 1.45
	if _ranged_attack_busy:
		effective_speed *= ranged_attack_move_multiplier

	# Gravity
	if not is_on_floor():
		velocity.y -= 19.6 * delta
	else:
		velocity.y = 0.0
	
	var target_velocity := move_direction * effective_speed
	var direct_touch := touch_move_vector != Vector2.ZERO or (_touch_released and move_direction == Vector3.ZERO)
	_touch_released = false
	var acceleration_weight := 1.0 if direct_touch else 1.0 - exp(-14.0 * delta)
	velocity.x = lerpf(velocity.x, target_velocity.x, acceleration_weight)
	velocity.z = lerpf(velocity.z, target_velocity.z, acceleration_weight)
	move_and_slide()

	if _moving_by_input:
		_standing_attack_direction = Vector3.ZERO
	var facing := move_direction if _moving_by_input else _standing_attack_direction
	var aiming := not _pending_ranged_shots.is_empty()
	_ranged_aim_hold = maxf(0.0, _ranged_aim_hold - delta)
	if aiming and is_instance_valid(_ranged_aim_target):
		var to_target := (_ranged_aim_target.global_position - global_position).slide(Vector3.UP)
		if not to_target.is_zero_approx():
			_ranged_aim_direction = to_target.normalized()
	if _ranged_aim_direction != Vector3.ZERO and (aiming or _ranged_attack_busy or _ranged_aim_hold > 0.0):
		facing = _ranged_aim_direction
	elif _skill_animation_busy and _skill_facing_direction != Vector3.ZERO:
		facing = _skill_facing_direction
	if facing.length_squared() > 0.0001:
		var local_facing := global_basis.transposed() * facing
		var heading := atan2(local_facing.x, local_facing.z)
		if aiming:
			visual_root.rotation.y = rotate_toward(visual_root.rotation.y, heading, RANGED_AIM_TURN_SPEED * delta)
		elif _skill_animation_busy and _skill_facing_direction != Vector3.ZERO:
			visual_root.rotation.y = rotate_toward(visual_root.rotation.y, heading, SKILL_TURN_SPEED * delta)
		else:
			var turn_speed := 22.0 if touch_move_vector != Vector2.ZERO else 9.0
			visual_root.rotation.y = lerp_angle(visual_root.rotation.y, heading, 1.0 - exp(-turn_speed * delta))
	visual_root.rotation.z = lerpf(visual_root.rotation.z, -input_vec.x * 0.075, 1.0 - exp(-10.0 * delta))

	# Actual post-collision movement, so the gait also slows when walking into walls.
	var actual_velocity := get_real_velocity()
	_animate_character(delta, Vector2(actual_velocity.x, actual_velocity.z).length())


func _handle_locked_skill_movement(delta: float) -> void:
	# R/ultimate owns the character until its final animation clip completes.
	# Keep gravity and collision active, but ignore joystick, arrow keys, and
	# auto-move so a held direction cannot slide the player out of the cast.
	current_move_input = Vector2.ZERO
	_moving_by_input = false
	velocity.x = 0.0
	velocity.z = 0.0
	if not is_on_floor():
		velocity.y -= 19.6 * delta
	else:
		velocity.y = 0.0
	move_and_slide()
	if _skill_facing_direction.length_squared() > 0.0001:
		var local_facing := global_basis.transposed() * _skill_facing_direction
		var heading := atan2(local_facing.x, local_facing.z)
		visual_root.rotation.y = rotate_toward(visual_root.rotation.y, heading, SKILL_TURN_SPEED * delta)
	visual_root.rotation.z = lerpf(visual_root.rotation.z, 0.0, 1.0 - exp(-10.0 * delta))
	var actual_velocity := get_real_velocity()
	_animate_character(delta, Vector2(actual_velocity.x, actual_velocity.z).length())

func _handle_skill_dash(delta: float) -> void:
	_skill_dash_remaining = maxf(0.0, _skill_dash_remaining - delta)
	if not is_on_floor() or velocity.y > 0.0:
		velocity.y -= 19.6 * delta
	else:
		velocity.y = 0.0
	velocity.x = _skill_dash_direction.x * _skill_dash_speed
	velocity.z = _skill_dash_direction.z * _skill_dash_speed
	var dash_start := global_position
	move_and_slide()
	if GameData.augment_run.battle_level_cap() > 0:
		var manager := get_node_or_null("SkillManager")
		if manager != null:
			manager.on_maria_dash_moved(dash_start, global_position)

	# The dash owns movement for its full duration; joystick and auto-move input
	# are ignored until it finishes.
	current_move_input = Vector2.ZERO
	_moving_by_input = false
	var local_facing := global_basis.transposed() * _skill_dash_direction
	var heading := atan2(local_facing.x, local_facing.z)
	visual_root.rotation.y = rotate_toward(visual_root.rotation.y, heading, SKILL_TURN_SPEED * delta)
	visual_root.rotation.z = lerpf(visual_root.rotation.z, 0.0, 1.0 - exp(-10.0 * delta))
	var actual_velocity := get_real_velocity()
	_animate_character(delta, Vector2(actual_velocity.x, actual_velocity.z).length())
	if _skill_dash_remaining <= 0.0:
		_stop_skill_dash()
		if augment_cast_protection.get("dash_immune", false):
			if augment_cast_protection.get("immune_to_finish", false):
				augment_cast_protection["immune"] = true
			else:
				grant_augment_buff("immune", 1.0, float(augment_cast_protection.get("post_immune_time", 0.0)))


func _stop_skill_dash() -> void:
	_skill_dash_remaining = 0.0
	_skill_dash_continues_after_cast = false
	if _skill_dash_restore_enemy_mask:
		set_collision_mask_value(2, true)
		_skill_dash_restore_enemy_mask = false
	_skill_dash_speed = 0.0
	_skill_dash_direction = Vector3.ZERO
	velocity.x = 0.0
	velocity.z = 0.0


func is_skill_dashing() -> bool:
	return _skill_dash_remaining > 0.0


func start_skill_dash(direction: Vector3, distance: float, duration: float, during_cast: bool = false,
		arc_height := 0.0, continues_after_cast := false, pass_enemies := false) -> bool:
	if is_dead or preview_only or (is_skill_animation_busy() and not during_cast):
		return false
	var flat_direction := direction.slide(Vector3.UP)
	if flat_direction.is_zero_approx() or distance <= 0.0 or duration <= 0.0:
		return false
	_skill_dash_direction = flat_direction.normalized()
	_skill_dash_speed = distance / duration
	_skill_dash_remaining = duration
	_skill_dash_continues_after_cast = continues_after_cast
	if pass_enemies and get_collision_mask_value(2):
		set_collision_mask_value(2, false)
		_skill_dash_restore_enemy_mask = true
	if arc_height > 0.0:
		velocity.y = sqrt(2.0 * 19.6 * arc_height)
	velocity.x = _skill_dash_direction.x * _skill_dash_speed
	velocity.z = _skill_dash_direction.z * _skill_dash_speed
	return true


func _animate_character(delta: float, horizontal_speed: float) -> void:
	if not is_instance_valid(model_animation_player):
		return
	var was_moving := _gait != "Idle"
	var motion_threshold := 0.16 if was_moving else 0.28
	if horizontal_speed < motion_threshold:
		_gait = "Idle"
	else:
		var run_threshold := _run_reference_speed * (0.46 if _gait == "Run" else 0.56)
		_gait = "Run" if horizontal_speed >= run_threshold and model_clips.has("Run") else "Walk"
		if not model_clips.has(_gait):
			_gait = "Run" if model_clips.has("Run") else "Idle"
	var clip: StringName = model_clips.get(_gait, &"")
	var gait_reference := _walk_reference_speed if _gait == "Walk" else _run_reference_speed
	var target_rate := 1.0 if _gait == "Idle" else clampf(horizontal_speed / gait_reference, 0.25, 1.85)
	_gait_rate = lerpf(_gait_rate, target_rate, 1.0 - exp(-14.0 * delta))
	if _gait == "Idle":
		_skill_gait_phase = 0.0
	var in_action := not active_action_clip.is_empty()
	var moving_attack := _ranged_attack_busy and in_action and _gait != "Idle"
	if is_instance_valid(_attack_legs) and (moving_attack or _attack_legs.active):
		_attack_legs.update_motion(delta, clip, _gait_rate, moving_attack)
	if in_action:
		return
	var playback_rate := _gait_rate if _gait != "Idle" else 1.0
	if not is_equal_approx(model_animation_player.speed_scale, playback_rate):
		model_animation_player.speed_scale = playback_rate
	var desired_clip := str(model_clips.get(_gait, ""))
	if _last_requested_gait != _gait or str(model_animation_player.current_animation) != desired_clip or not model_animation_player.is_playing():
		_last_requested_gait = _gait
		_play_model_animation(_gait)


func set_character_appearance(character_id: String):
	var definition := PlayerManager.get_definition(character_id)
	if definition.is_empty():
		push_warning("등록되지 않은 플레이어 ID입니다: %s" % character_id)
		return
	current_appearance = character_id
	var character_data := CharacterRegistry.get_by_id(character_id)
	_has_ranged_weapon = character_data.attack_style == "ranged" if character_data != null else character_id == "archer"
	if is_instance_valid(model_animation_player) and model_animation_player.animation_finished.is_connected(_on_model_animation_finished):
		model_animation_player.animation_finished.disconnect(_on_model_animation_finished)
	_clear_skill_animation()
	model_animation_player = null
	model_clips.clear()
	active_action_clip = ""
	_basic_attack_animation_keys = PackedStringArray(DEFAULT_BASIC_ATTACK_ANIMATION_KEYS)
	if character_data != null and not character_data.basic_attack_animation_keys.is_empty():
		_basic_attack_animation_keys = character_data.basic_attack_animation_keys
	_basic_attack_index = 0
	basic_attack_step_changed.emit(get_basic_attack_combo_step())
	_skill_gait_phase = 0.0
	_ranged_attack_busy = false
	_gait = "Idle"
	_gait_rate = 1.0
	_last_requested_gait = ""
	_attack_legs = null
	_standing_attack_direction = Vector3.ZERO
	_pending_ranged_shots.clear()
	_ranged_aim_target = null
	_ranged_aim_direction = Vector3.ZERO
	_ranged_aim_hold = 0.0
	_attack_animation_recovery_remaining = 0.0
	if is_instance_valid(equipped_weapon_animation_player) and equipped_weapon_animation_player.animation_finished.is_connected(_on_equipped_weapon_animation_finished):
		equipped_weapon_animation_player.animation_finished.disconnect(_on_equipped_weapon_animation_finished)
	equipped_weapon_animation_player = null
	_weapon_fire_animation_busy = false
	_character_attack_animation_finished = false
	character_model = null
	for child in character_model_root.get_children():
		character_model_root.remove_child(child)
		child.queue_free()
	character_model = PlayerManager.create_model(character_id, character_model_root)
	if character_model:
		# Match the player silhouette to the enlarged standard monsters while
		# keeping movement and combat collision sizes unchanged.
		character_model.scale *= Vector3.ONE * character_visual_scale
		character_model.visible = true
		_setup_model_animations()
		if is_combat_enabled or preview_only:
			_attach_character_weapon(character_id)
		_setup_gait(character_data, float(definition.get("base_spd", base_move_speed)))


func ensure_preview_idle() -> bool:
	## Keep UI portraits and hero-detail previews alive without enabling combat.
	## The preview actor intentionally skips _physics_process, so AnimationPlayer
	## must be resumed explicitly whenever a model or action preview is replaced.
	if not preview_only or not is_instance_valid(model_animation_player):
		return false
	var idle_clip := str(model_clips.get("Idle", ""))
	if idle_clip.is_empty() or not model_animation_player.has_animation(idle_clip):
		return false
	var animation := model_animation_player.get_animation(idle_clip)
	if animation != null:
		animation.loop_mode = Animation.LOOP_LINEAR
	model_animation_player.process_mode = Node.PROCESS_MODE_ALWAYS
	model_animation_player.active = true
	model_animation_player.speed_scale = 1.0
	if str(model_animation_player.current_animation) != idle_clip or not model_animation_player.is_playing():
		model_animation_player.play(idle_clip, 0.12)
	model_animation_player.advance(0.0)
	return true

func _setup_gait(data: CharacterData, class_speed: float) -> void:
	_walk_reference_speed = maxf(0.1, class_speed * 0.42)
	_run_reference_speed = maxf(0.1, class_speed)
	if data == null:
		return
	var model_scale := absf(character_model.scale.y)
	if data.walk_animation_speed > 0.0:
		_walk_reference_speed = maxf(0.1, data.walk_animation_speed * model_scale)
	if data.run_animation_speed > 0.0:
		_run_reference_speed = maxf(0.1, data.run_animation_speed * model_scale)
	if model_clips.get("Walk", "") == model_clips.get("Run", ""):
		_walk_reference_speed = _run_reference_speed
	if not _has_ranged_weapon or preview_only or data.moving_attack_leg_roots.is_empty() or model_animation_player == null:
		return
	var walk_clip: StringName = model_clips.get("Walk", &"")
	var run_clip: StringName = model_clips.get("Run", &"")
	for node in character_model.find_children("*", "Skeleton3D", true, false):
		var skeleton := node as Skeleton3D
		if skeleton.find_bone(data.moving_attack_leg_roots[0]) < 0:
			continue
		var layer := MovingAttackLegs.new()
		if layer.configure(skeleton, model_animation_player, data.moving_attack_leg_roots, walk_clip, run_clip):
			skeleton.add_child(layer)
			_attack_legs = layer
			return
		layer.free()


func _attach_character_weapon(character_id: String) -> void:
	if character_model == null:
		return
	var character_data := CharacterRegistry.get_by_id(character_id)
	if character_data == null or character_data.weapon_scene == null:
		return
	var weapon_scene := character_data.weapon_scene
	var weapon_bone_name := character_data.weapon_bone_name
	var skeleton_nodes := character_model.find_children("*", "Skeleton3D", true, false)
	var skeleton: Skeleton3D = null
	var resolved_bone_index := -1
	for skeleton_node in skeleton_nodes:
		if not is_instance_valid(skeleton_node):
			continue
		var candidate := skeleton_node as Skeleton3D
		if candidate == null:
			continue
		var bone_index := candidate.find_bone(weapon_bone_name)
		if bone_index < 0:
			for index in range(candidate.get_bone_count()):
				var candidate_bone := candidate.get_bone_name(index).to_lower()
				if candidate_bone.ends_with("_r_hand") or candidate_bone.ends_with("right_hand") or candidate_bone.ends_with("righthand"):
					bone_index = index
					break
		if bone_index >= 0:
			skeleton = candidate
			resolved_bone_index = bone_index
			break

	var weapon_node := weapon_scene.instantiate()
	var weapon := weapon_node as Node3D
	if weapon == null:
		weapon_node.queue_free()
		push_warning("캐릭터 무기 씬의 루트가 Node3D가 아닙니다: %s" % weapon_scene.resource_path)
		return

	var attachment_parent: Node3D
	var inherited_bone_scale := Vector3.ONE
	var model_units_per_rig_unit := 1.0
	if skeleton != null:
		if preview_only:
			skeleton.process_mode = Node.PROCESS_MODE_ALWAYS
		# Use model space so the weapon follows the actor's display scale,
		# without inheriting the rig's unit conversion (0.01 on char01).
		var skeleton_to_model := character_model.global_transform.affine_inverse() * skeleton.global_transform
		model_units_per_rig_unit = absf(skeleton_to_model.basis.get_scale().x)
		var hand_rest := skeleton_to_model * skeleton.get_bone_global_rest(resolved_bone_index)
		inherited_bone_scale = hand_rest.basis.get_scale().abs()
		var attachment := BoneAttachment3D.new()
		attachment.name = "CharacterWeaponAttachment"
		attachment.bone_name = skeleton.get_bone_name(resolved_bone_index)
		skeleton.add_child(attachment)
		attachment_parent = attachment
	else:
		push_warning("손 뼈를 찾지 못해 캐릭터 손 위치에 무기를 고정합니다: %s (%s)" % [character_id, weapon_bone_name])
		var fallback_mount := Node3D.new()
		fallback_mount.name = "CharacterWeaponFallbackMount"
		fallback_mount.position = Vector3(0.36, 1.08, -0.04)
		character_model.add_child(fallback_mount)
		attachment_parent = fallback_mount
	weapon.name = "EquippedWeapon"
	attachment_parent.add_child(weapon)
	weapon.visible = true
	for hidden_node_name in character_data.weapon_hidden_nodes:
		var unwanted_mesh := weapon.find_child(hidden_node_name, true, false) as VisualInstance3D
		if unwanted_mesh != null:
			unwanted_mesh.visible = false

	var grip_local_position := character_data.weapon_grip_position
	var grip_point := weapon.find_child("GripPoint", true, false) as Node3D
	if grip_point != null:
		grip_local_position = weapon.to_local(grip_point.global_position)
	var inverse_bone_scale := Vector3.ONE / inherited_bone_scale.maxf(0.0001)
	var rotation_basis := Basis.from_euler(character_data.weapon_mount_rotation_degrees * PI / 180.0)
	var mount_basis := Basis.from_scale(inverse_bone_scale) * rotation_basis * Basis.from_scale(character_data.weapon_mount_scale)
	var palm_position := character_data.weapon_mount_position * inverse_bone_scale
	weapon.transform = Transform3D(mount_basis, palm_position - mount_basis * grip_local_position)
	if skeleton != null and not character_data.weapon_support_bone_name.is_empty():
		var support := preload("res://scenes/player/weapon_support_hand.gd").new()
		if support.configure(skeleton, resolved_bone_index, weapon, model_animation_player, character_data, model_units_per_rig_unit):
			skeleton.add_child(support)
		else:
			support.free()

	var weapon_animation_nodes := weapon.find_children("*", "AnimationPlayer", true, false)
	for animation_node in weapon_animation_nodes:
		if not is_instance_valid(animation_node):
			continue
		var weapon_player := animation_node as AnimationPlayer
		if weapon_player != null and weapon_player.has_animation(WEAPON_IDLE_ANIMATION):
			equipped_weapon_animation_player = weapon_player
			if preview_only:
				weapon_player.process_mode = Node.PROCESS_MODE_ALWAYS
			var idle_animation := weapon_player.get_animation(WEAPON_IDLE_ANIMATION)
			if idle_animation != null:
				idle_animation.loop_mode = Animation.LOOP_LINEAR
			weapon_player.play(WEAPON_IDLE_ANIMATION, 0.12)
			break


func set_character_2d_mode(enabled: bool):
	set_character_appearance("fighter_2d" if enabled else "fighter")

func _handle_auto_attack(delta: float):
	if not auto_attack_enabled or _ranged_attack_busy:
		if _ranged_attack_busy:
			auto_attack_timer = 0.0
		return
	if _skill_animation_busy or not active_action_clip.is_empty():
		return
	var skill_manager := get_node_or_null("SkillManager")
	if skill_manager and skill_manager.has_method("should_use_basic_attack") and not skill_manager.call("should_use_basic_attack"):
		return
	if not _pending_ranged_shots.is_empty():
		return
	var speed_multiplier := clampf(GameData.attack_speed_mult * (1.0 + GameData.get_survival_bonus("attack_speed") + GameData.get_survival_bonus("kill_attack_speed")), 0.5, 2.5)
	var effective_aspd = base_attack_speed * speed_multiplier
	auto_attack_timer += delta * effective_aspd
	
	if auto_attack_timer >= 1.0:
		var target = _find_closest_enemy(attack_range * (1.0 + GameData.get_survival_bonus("attack_range")))
		if target and _perform_auto_attack(target):
			auto_attack_timer = 0.0

func try_manual_attack() -> bool:
	# 기본공격 입력은 가로 수동 전투 HUD에서만 호출합니다. 세로 전투는
	# 기존 액티브 스킬·자동 시전 규칙을 그대로 사용합니다.
	if preview_only or is_dead or not is_combat_enabled:
		return false
	if GameManager.current_location != GameManager.Location.BATTLE or GameManager.current_state != GameManager.GameState.PLAYING:
		return false
	if manual_attack_cooldown > 0.0 or _skill_animation_busy or _ranged_attack_busy:
		return false
	var target := _find_closest_enemy(attack_range * (1.0 + GameData.get_survival_bonus("attack_range")))
	var direction := get_facing_direction()
	if is_instance_valid(target):
		var to_target := (target.global_position - global_position).slide(Vector3.UP)
		if not to_target.is_zero_approx():
			direction = to_target.normalized()
	if not _moving_by_input and not direction.is_zero_approx():
		_standing_attack_direction = direction
	_release_basic_attack(direction, target)
	return true

func get_basic_attack_combo_step() -> int:
	return _basic_attack_index + 1

func get_basic_attack_combo_size() -> int:
	return maxi(1, _basic_attack_animation_keys.size())

func set_auto_attack(enabled: bool):
	# 저장 데이터와 기존 호출 호환용입니다. 기본공격 자동 시전은 항상 비활성화합니다.
	auto_attack_enabled = false

func _find_closest_enemy(max_dist: float) -> Node3D:
	var enemies = get_tree().get_nodes_in_group("enemies")
	var closest: Node3D = null
	var min_d: float = max_dist
	
	for enemy in enemies:
		if is_instance_valid(enemy) and not enemy.get("is_dead"):
			var d = global_position.distance_to(enemy.global_position)
			if d < min_d:
				min_d = d
				closest = enemy
	return closest

func _perform_auto_attack(target: Node3D) -> bool:
	var dir_to_target := (target.global_position - global_position).normalized()
	if _has_ranged_weapon:
		return queue_ranged_shot(dir_to_target, target, _release_basic_attack)
	_release_basic_attack(dir_to_target, target)
	return true

func _release_basic_attack(dir_to_target: Vector3, target: Node3D) -> void:
	if is_dead or _basic_attack_animation_keys.is_empty():
		return
	if not _has_ranged_weapon and not _moving_by_input:
		_standing_attack_direction = Vector3(dir_to_target.x, 0.0, dir_to_target.z)
	var animation_key := _basic_attack_animation_keys[_basic_attack_index]
	var heavy_finisher := current_appearance == "char01" and _basic_attack_index == _basic_attack_animation_keys.size() - 1
	var timings: Array = BASIC_ATTACK_TIMINGS.get(current_appearance, [])
	var timing: Vector2 = timings[_basic_attack_index] if not _has_ranged_weapon and _basic_attack_index < timings.size() else Vector2(0.22, 0.0)
	if not _play_model_animation(animation_key, true, timing.y):
		return
	_basic_attack_index = (_basic_attack_index + 1) % _basic_attack_animation_keys.size()
	basic_attack_step_changed.emit(get_basic_attack_combo_step())
	_basic_attack_serial += 1
	var serial := _basic_attack_serial
	var action_clip := active_action_clip
	manual_attack_cooldown = maxf(MANUAL_BASIC_ATTACK_INPUT_COOLDOWN, timing.x + 0.09)
	await get_tree().create_timer(timing.x, false, true).timeout
	if is_dead or serial != _basic_attack_serial or _skill_animation_busy or active_action_clip != action_clip:
		return
	var reach := attack_range * (1.0 + GameData.get_survival_bonus("attack_range"))
	if not _has_ranged_weapon:
		_show_basic_attack_footprint(reach)
	if not is_instance_valid(target) or bool(target.get("is_dead")):
		return
	if global_position.distance_to(target.global_position) >= reach:
		return
	if _has_ranged_weapon:
		_spawn_ranged_attack_visual(target, dir_to_target)
	if randf() * 100.0 >= stat_manager.hit_rate():
		return
	var is_critical := randf() * 100.0 < minf(80.0, stat_manager.crit_rate() + GameData.get_survival_bonus("crit_chance") * 100.0)
	var dmg = base_attack_damage * GameData.attack_damage_mult * (1.0 + GameData.get_survival_bonus("damage") + GameData.get_survival_bonus("damage_reckless") + GameData.get_survival_bonus("physical_damage"))
	var monster_target: BaseMonster = target as BaseMonster
	if monster_target != null and (not not (MonsterManager.get_definition(monster_target.monster_id).get("is_boss", false))):
		dmg *= 1.0 + GameData.get_survival_bonus("boss_damage")
	if current_hp <= max_hp * 0.5:
		dmg *= 1.0 + GameData.get_survival_bonus("low_hp_damage")
	if monster_target != null and monster_target.current_hp <= monster_target.max_hp * 0.3:
		dmg *= 1.0 + GameData.get_survival_bonus("execute_damage")
	if is_critical:
		dmg *= 1.5 + GameData.get_survival_bonus("crit_damage")
	if monster_target != null and not card_hit_bonuses.is_empty():
		dmg = _apply_card_hit_effects(monster_target, dmg)
	if target.has_method("take_damage"):
		if not _has_ranged_weapon:
			var tint := Color("#58e7b7") if current_appearance == "char02" else Color("#ffc45c")
			BASIC_ATTACK_IMPACT.colored_spark(get_tree().current_scene, target.global_position + Vector3.UP * 0.8, tint, 1.30 if heavy_finisher else 0.95, 10 if heavy_finisher else 7)
		target.take_damage(dmg, is_critical, "basic")
		if randf() < GameData.get_survival_bonus("extra_attack"):
			target.take_damage(dmg * 0.8, false, "basic")
		if randf() < GameData.get_survival_bonus("lightning_proc"):
			target.take_damage(dmg * 0.5, false, "basic")
		if randf() < GameData.get_survival_bonus("chain_lightning"):
			var bounced := 0
			for enemy in get_tree().get_nodes_in_group("enemies"):
				if enemy != target and is_instance_valid(enemy) and global_position.distance_to(enemy.global_position) <= 8.0:
					enemy.take_damage(dmg * 0.5, false, "basic")
					bounced += 1
					if bounced >= 2:
						break


func _spawn_ranged_attack_visual(target: Node3D, direction: Vector3) -> void:
	var effect := RIFLE_PROJECTILE_SCENE.instantiate() as SkillEffectBase
	if effect == null:
		return
	get_tree().current_scene.add_child(effect)
	effect.cast(self, target, direction, 0.0, {
		"visual_color": Color(1.0, 0.58, 0.16, 1.0).to_html(false),
		"projectile_pierce": 1,
		"visual_only": true
	})

func on_monster_killed(_monster: Node):
	GameData.survival_kills += 1
	if GameData.get_survival_bonus("kill_attack_speed_rate") > 0.0:
		var speed_cap := 0.15 if GameData.survival_card_counts.has("015") else 0.20
		GameData.survival_bonuses["kill_attack_speed"] = minf(speed_cap, GameData.get_survival_bonus("kill_attack_speed") + GameData.get_survival_bonus("kill_attack_speed_rate"))
	var heal_amount := max_hp * GameData.get_survival_bonus("kill_heal") if GameData.survival_kills % 15 == 0 else 0.0
	if heal_amount > 0.0:
		heal(heal_amount)
	if GameData.get_survival_bonus("kill_explosion") > 0.0 and randf() < GameData.get_survival_bonus("kill_explosion"):
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(enemy) and global_position.distance_to(enemy.global_position) <= 4.0:
				enemy.take_damage(base_attack_damage, false, "card_effect")

func _apply_card_hit_effects(monster: BaseMonster, damage: float) -> float:
	if monster.current_hp <= monster.max_hp * 0.4:
		damage *= 1.0 + float(card_hit_bonuses.get("finisher", 0.0))
	damage += max_hp * float(card_hit_bonuses.get("shield_bash", 0.0))
	if monster.card_statuses.has("bleed"):
		damage += float(card_hit_bonuses.get("blood_burst", 0.0))
	if monster.card_statuses.has("burn"):
		damage += float(card_hit_bonuses.get("flame_burst", 0.0))
	for status in ["bleed", "burn"]:
		if card_hit_bonuses.has(status):
			monster.apply_card_status(status, float(card_hit_bonuses[status]))
	return damage

func _show_basic_attack_footprint(reach: float) -> void:
	var world := get_tree().current_scene
	if world == null or reach <= 0.0:
		return
	var footprint := BASIC_FOOTPRINT.new()
	footprint.name = "BasicAttackFootprint"
	var tint := Color("#58e7b7") if current_appearance == "char02" else Color("#ffc45c")
	footprint.configure("basic_attack", tint)
	world.add_child(footprint)
	var shape := SphereShape3D.new()
	shape.radius = reach
	footprint.project_shape(shape, Transform3D(Basis.IDENTITY, global_position), global_position.y)
	var tween := footprint.create_tween()
	tween.tween_interval(0.30)
	tween.tween_callback(footprint.queue_free)


func gain_xp(amount: int):
	if is_dead:
		return
	var level_cap: int = GameData.augment_run.battle_level_cap()
	if level_cap > 0 and level >= level_cap:
		return
	current_xp += amount
	var gained_level = false
	var new_skill_points := 0
	while current_xp >= xp_to_next_level:
		current_xp -= xp_to_next_level
		level += 1
		xp_to_next_level = GameData.get_survival_xp_to_next_level(level)
		gained_level = true
		if level_cap > 0 and level >= level_cap:
			current_xp = xp_to_next_level
			break
		if level % 2 == 0:
			var restored_hp := heal(max_hp * 0.12, false)
			var subtitle_text := "Lv.%d · HP +%d 회복" % [level, roundi(restored_hp)] if restored_hp > 0.0 else "Lv.%d · HP 가득 참" % level
			show_combat_subtitle(subtitle_text, Color(0.25, 1.0, 0.42))
		else:
			new_skill_points += 1
			GameData.augment_run.queue_level(level)
	GameData.player_level = level
	GameData.player_current_xp = current_xp
	GameData.player_xp_to_next = xp_to_next_level
	if gained_level:
		GameAudio.play_assigned_feedback()
		var unlocked_slot := ""
		for slot in CharacterSkillDatabase.COMBAT_SLOTS:
			if GameData.get_skill_unlock_level_for_slot(slot) == level:
				unlocked_slot = slot
				break
		if unlocked_slot != "":
			var unlocked_skill_id := GameData.get_equipped_skill(unlocked_slot)
			var unlocked_name := str(GameData.skill_meta.get(unlocked_skill_id, {}).get("name", unlocked_slot.to_upper()))
			show_combat_subtitle("%s ?? ?? ? %s" % [unlocked_slot.to_upper(), unlocked_name], Color("#ebc47a"))
		emit_signal("leveled_up", level)
	if new_skill_points > 0 and GameManager.current_location == GameManager.Location.BATTLE:
		if GameManager.current_state == GameManager.GameState.PLAYING and not GameData.get_augment_offers().is_empty():
			GameManager.enter_level_up()
	if level_cap > 0 and level == level_cap:
		try_augment_awakening()
	
	emit_signal("exp_changed", current_xp, xp_to_next_level)


func try_augment_awakening() -> void:
	var run = GameData.augment_run
	if run.battle_level_cap() == 0 or level < run.battle_level_cap() or run.awakened or not run.all_evolved():
		return
	var manager := get_node_or_null("SkillManager")
	var previous := {}
	for slot in CharacterSkillDatabase.COMBAT_SLOTS:
		previous[slot] = GameData.get_effective_skill_cooldown(slot)
	run.awakened = true
	for slot in CharacterSkillDatabase.COMBAT_SLOTS:
		if manager != null:
			manager.rescale_augment_cooldown(slot, previous[slot])
		GameData.augment_changed.emit(slot, 3)
	var gold := Color("#ffd378")
	if run.pack.get("character_id") == "char02":
		gold = Color("#a5d9ff")
		var wind := preload("res://scenes/skills/reina_skill_visual.gd")
		wind.attached(self, Vector3.UP * 0.75, wind.Shape.AIR_RING, Vector2.ONE * 2.35, gold, 0.65, 1.6)
	else:
		preload("res://scenes/skills/maria_skill_visual.gd").awakening(self)
	UiFeedback.show_augment_selection_fx("최종 각성 · 증강 효과 +20%", gold)
	show_combat_subtitle("최종 각성 · 증강 효과 +20%", gold)

func heal(amount: float, show_popup: bool = true) -> float:
	if is_dead:
		return 0.0
	var previous_hp := current_hp
	current_hp = min(current_hp + amount, max_hp)
	var restored_hp := current_hp - previous_hp
	GameData.player_current_hp = current_hp
	emit_signal("hp_changed", current_hp, max_hp)
	if show_popup and restored_hp > 0.0:
		_show_damage_popup(restored_hp, false, true)
	return restored_hp

func show_combat_subtitle(text: String, color: Color = Color(1.0, 0.82, 0.22)) -> void:
	if text.is_empty() or not is_inside_tree():
		return
	var label := Label3D.new()
	label.name = "CombatSubtitle"
	label.process_mode = Node.PROCESS_MODE_ALWAYS
	label.text = text
	label.font_size = 44
	label.pixel_size = 0.008
	label.outline_size = 12
	label.outline_modulate = Color(0.06, 0.07, 0.10, 1.0)
	label.modulate = color
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	get_tree().current_scene.add_child(label)
	label.global_position = global_position + Vector3(0.0, 2.5, 0.0)
	label.scale = Vector3.ONE * 0.78
	var tween := label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "scale", Vector3.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "global_position", label.global_position + Vector3(0.0, 0.75, 0.0), 1.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.45).set_delay(0.9)
	tween.set_parallel(false)
	tween.tween_callback(label.queue_free)

func refresh_persistent_stats():
	var char_id := GameData.get_leader_id()
	var character: Dictionary = GameData.characters.get(char_id, {})
	stat_manager.setup_from_class(char_id, character)
	base_move_speed = stat_manager.base_spd * stat_manager.move_speed_multiplier()
	base_attack_damage = stat_manager.phys_atk()
	# Legacy basic-attack compatibility value; active skills use cast_speed().
	base_attack_speed = 1.2 * stat_manager.cast_speed()
	var old_max_hp := max_hp
	max_hp = GameData.get_max_player_hp(stat_manager)
	if old_max_hp > 0.0:
		current_hp = clampf(current_hp + max_hp - old_max_hp, 0.0, max_hp)
	else:
		current_hp = max_hp
	GameData.player_current_hp = current_hp
	if is_inside_tree():
		emit_signal("hp_changed", current_hp, max_hp)

func _update_hp_regeneration(delta: float):
	if current_hp >= max_hp:
		_hp_regen_timer = 0.0
		return
	_time_since_last_damage += delta
	_hp_regen_timer += delta
	var elapsed := _hp_regen_timer
	if _hp_regen_timer < 1.0:
		elapsed = delta
	else:
		_hp_regen_timer = 0.0
	var healing_rate := stat_manager.hp_recovery_rate() + max_hp * GameData.get_survival_bonus("hp_regen")
	var skill_manager := get_node_or_null("SkillManager")
	if skill_manager != null and skill_manager.has_method("get_passive_regen_amount"):
		healing_rate += float(skill_manager.call("get_passive_regen_amount", elapsed)) / maxf(elapsed, 0.001)
	if _hp_regen_timer == 0.0:
		current_hp = minf(max_hp, current_hp + healing_rate * elapsed)
	else:
		return
	GameData.player_current_hp = current_hp
	emit_signal("hp_changed", current_hp, max_hp)

func _update_survival_shield(delta: float):
	var shield_rate := GameData.get_survival_bonus("shield_regen")
	if shield_rate <= 0.0:
		return
	survival_shield_timer += delta
	if survival_shield_timer >= 30.0:
		survival_shield_timer = 0.0
		survival_shield = minf(max_hp * 0.5, survival_shield + max_hp * shield_rate)
		emit_signal("shield_changed", get_total_shield(), maxf(skill_shield_timer, survival_shield_timer))

func grant_skill_shield(amount: float, duration: float) -> void:
	skill_shield = maxf(skill_shield, maxf(0.0, amount))
	skill_shield_timer = maxf(skill_shield_timer, maxf(0.0, duration))
	emit_signal("shield_changed", get_total_shield(), maxf(skill_shield_timer, survival_shield_timer))

func grant_defense_buff(buff_ratio: float, duration: float) -> void:
	defense_buff_ratio_active = maxf(defense_buff_ratio_active, maxf(0.0, buff_ratio))
	defense_buff_timer = maxf(defense_buff_timer, maxf(0.0, duration))


func grant_augment_buff(kind: String, amount: float, duration: float) -> void:
	if amount > 0.0 and duration > 0.0:
		augment_timed_buffs[kind] = {"amount": amount, "time": duration}


func get_augment_buff(kind: String) -> float:
	return float(augment_timed_buffs.get(kind, {}).get("amount", 0.0))

func _update_defense_buff(delta: float) -> void:
	if defense_buff_timer <= 0.0:
		return
	defense_buff_timer = maxf(0.0, defense_buff_timer - delta)
	if defense_buff_timer <= 0.0:
		defense_buff_ratio_active = 0.0

func get_total_shield() -> float:
	return maxf(0.0, skill_shield + survival_shield)

func _update_skill_shield(delta: float) -> void:
	if skill_shield_timer <= 0.0:
		return
	skill_shield_timer = maxf(0.0, skill_shield_timer - delta)
	if skill_shield_timer <= 0.0:
		skill_shield = 0.0
		emit_signal("shield_changed", get_total_shield(), maxf(skill_shield_timer, survival_shield_timer))

func take_damage(amount: float, source_position: Variant = null):
	_apply_incoming_damage(amount, stat_manager.phys_def(), false, source_position)

func take_magic_damage(amount: float, source_position: Variant = null):
	_apply_incoming_damage(amount, stat_manager.mag_def(), true, source_position)

func _apply_incoming_damage(amount: float, defense: float, is_magic: bool = false, source_position: Variant = null):
	if is_dead or _death_revive_invulnerability_remaining > 0.0:
		return
	if amount > 0.0 and is_skill_dashing() and augment_cast_protection.get("dash_immune", false) and augment_cast_protection.has("evade_refund"):
		var manager := get_node_or_null("SkillManager")
		if manager != null:
			manager.on_augment_dash_blocked()
	if amount > 0.0 and augment_cast_protection.get("immune", false):
		var manager := get_node_or_null("SkillManager")
		if manager != null:
			manager.on_reina_immune_blocked()
	if get_augment_buff("immune") > 0.0 or bool(augment_cast_protection.get("immune", false)) or (is_skill_dashing() and bool(augment_cast_protection.get("dash_immune", false))):
		return
	if randf() * 100.0 < stat_manager.perfect_dodge():
		return
	if randf() * 100.0 < stat_manager.evasion():
		return
	var reduction := GameData.get_survival_bonus("damage_reduction")
	if is_magic:
		reduction += GameData.get_survival_bonus("magic_reduction")
	if current_hp <= max_hp * 0.3:
		reduction += GameData.get_survival_bonus("low_hp_reduction")
	var effective_defense := maxf(0.0, defense) * (1.0 + defense_buff_ratio_active)
	var reduced_damage := amount * 100.0 / (100.0 + effective_defense) * (1.0 - clampf(reduction, -0.5, 0.75))
	var guard := maxf(get_augment_buff("guard"), float(augment_cast_protection.get("guard", 0.0)))
	if is_skill_dashing():
		guard = maxf(guard, float(augment_cast_protection.get("dash_guard", 0.0)))
	reduced_damage *= 1.0 - clampf(guard, 0.0, 0.75)
	if reduced_damage > 0.0:
		_time_since_last_damage = 0.0
		if source_position is Vector3:
			_show_damage_direction(source_position)
	var absorbed := minf(skill_shield, reduced_damage)
	skill_shield -= absorbed
	reduced_damage -= absorbed
	var survival_absorbed := minf(survival_shield, reduced_damage)
	survival_shield -= survival_absorbed
	reduced_damage -= survival_absorbed
	if absorbed > 0.0 or survival_absorbed > 0.0:
		emit_signal("shield_changed", get_total_shield(), maxf(skill_shield_timer, survival_shield_timer))
	current_hp = max(0.0, current_hp - reduced_damage)
	if current_hp <= 0.0 and GameData.get_survival_bonus("last_stand") > 0.0 and not last_stand_used:
		last_stand_used = true
		current_hp = max_hp * 0.3
	elif current_hp <= 0.0 and GameData.get_survival_bonus("revive") > 0.0 and not revive_used:
		revive_used = true
		current_hp = max_hp * 0.5
	GameData.player_current_hp = current_hp
	emit_signal("hp_changed", current_hp, max_hp)
	_show_damage_popup(reduced_damage, false, false, "", true)
	if reduced_damage > 0.0:
		_play_damage_sound()
	if current_hp <= 0.0:
		die()
	elif reduced_damage > 0.0:
		_flash_red()
		if camera_node != null and camera_node.has_method("shake"):
			var damage_ratio := clampf(reduced_damage / maxf(1.0, max_hp), 0.0, 1.0)
			camera_node.call("shake", clampf(0.07 + damage_ratio * 0.16, 0.07, 0.22), 0.16)
		if not bool(augment_cast_protection.get("steady", false)):
			_play_model_animation("Hit", true)

func _show_damage_direction(source_position: Vector3) -> void:
	if _damage_direction_indicator == null or not is_instance_valid(_damage_direction_indicator):
		_damage_direction_layer = CanvasLayer.new()
		_damage_direction_layer.layer = 90
		add_child(_damage_direction_layer)
		_damage_direction_indicator = Control.new()
		_damage_direction_indicator.set_script(DAMAGE_DIRECTION_INDICATOR_SCRIPT)
		_damage_direction_indicator.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_damage_direction_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_damage_direction_layer.add_child(_damage_direction_indicator)
	_damage_direction_indicator.call("show_from_world", self, source_position)

func _play_damage_sound() -> void:
	if preview_only or current_appearance != "char01":
		return
	var audio := AudioStreamPlayer.new()
	audio.stream = CHAR01_DAMAGE_SOUND
	audio.volume_db = -8.0
	audio.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	add_child(audio)
	audio.finished.connect(audio.queue_free)
	audio.play()

func _flash_red():
	if _hit_flash_tween != null and _hit_flash_tween.is_running():
		return
	_hit_flash_tween = create_tween()
	_hit_flash_tween.tween_property(visual_root, "scale", Vector3(1.15, 0.85, 1.15), 0.08)
	_hit_flash_tween.tween_property(visual_root, "scale", Vector3.ONE, 0.12)

func _show_damage_popup(amount: float, is_crit: bool = false, is_heal: bool = false, custom_text: String = "", is_incoming: bool = false):
	if damage_number_scene:
		var popup = damage_number_scene.instantiate()
		get_tree().current_scene.add_child(popup)
		popup.global_position = global_position + Vector3(0, 1.8, 0)
		# Always start the normal popup lifecycle first. The old custom-text
		# branch changed the label without calling setup(), so its tween and
		# queue_free callback were never created and MISS text stayed in the
		# stage forever.
		popup.setup(amount, is_crit, is_heal)
		var lbl := popup.get_node_or_null("Label3D") as Label3D
		if custom_text != "":
			if lbl:
				lbl.text = custom_text
				lbl.modulate = Color(1.0, 0.8, 0.1)
		if is_incoming and lbl:
			lbl.modulate = Color(1.0, 0.08, 0.08)

func die():
	if is_dead:
		return
	is_dead = true
	velocity = Vector3.ZERO
	_moving_by_input = false
	_pending_ranged_shots.clear()
	_ranged_aim_target = null
	_clear_skill_animation()
	if _hit_flash_tween != null and _hit_flash_tween.is_running():
		_hit_flash_tween.kill()
		visual_root.scale = Vector3.ONE
	emit_signal("died")
	if not _play_model_animation("Death", true):
		var tween = create_tween()
		tween.tween_property(visual_root, "rotation:x", -PI / 2.0, 0.4)
		tween.tween_callback(GameManager.game_over)

func revive_from_death() -> void:
	if not is_dead:
		return
	is_dead = false
	current_hp = max_hp
	GameData.player_current_hp = current_hp
	velocity = Vector3.ZERO
	current_move_input = Vector2.ZERO
	_auto_move_direction = Vector3.ZERO
	_moving_by_input = false
	_pending_ranged_shots.clear()
	_ranged_aim_target = null
	_ranged_aim_hold = 0.0
	_time_since_last_damage = 0.0
	_death_revive_invulnerability_remaining = 3.0
	active_action_clip = ""
	_ranged_attack_busy = false
	_character_attack_animation_finished = false
	_weapon_fire_animation_busy = false
	if model_animation_player != null:
		model_animation_player.stop()
		model_animation_player.speed_scale = 1.0
	if visual_root != null:
		visual_root.rotation.x = 0.0
	_play_model_animation("Idle")
	emit_signal("hp_changed", current_hp, max_hp)


func _setup_model_animations():
	if character_model == null:
		return
	var players := character_model.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		var character_data := CharacterRegistry.get_by_id(current_appearance)
		if character_data == null or character_data.animation_source_path.is_empty():
			return
		# The playable GLB contains the skeleton, while its motion library is
		# retargeted from the shared source GLB. Create the missing target player
		# so the external library can be applied to models that ship without an
		# embedded AnimationPlayer.
		var generated_player := AnimationPlayer.new()
		generated_player.name = "CharacterAnimationPlayer"
		generated_player.root_node = NodePath("..")
		character_model.add_child(generated_player)
		players.append(generated_player)
	model_animation_player = players[0] as AnimationPlayer
	if model_animation_player == null:
		return
	var character_data := CharacterRegistry.get_by_id(current_appearance)
	if character_data != null and not character_data.animation_source_path.is_empty():
		var loader := preload("res://scripts/character_animation_source.gd")
		loader.apply_to(character_model, model_animation_player, character_data)
	if preview_only:
		model_animation_player.process_mode = Node.PROCESS_MODE_ALWAYS
	model_clips.clear()
	var configured_aliases := PlayerManager.get_animation_aliases(current_appearance)
	if not configured_aliases.is_empty():
		for alias in configured_aliases:
			_map_animation_alias(str(alias), configured_aliases[alias])
	else:
		_map_animation_alias("Idle", ["Idle"])
		_map_animation_alias("Walk", ["Walk", "Run"])
		_map_animation_alias("Run", ["Run", "Walk"])
		_map_animation_alias("AttackAlt", ["Attack"])
		_map_animation_alias("Death", ["Death"])
	for clip_key in ["Idle", "Walk", "Run"]:
		var unarmed_key: String = "Unarmed" + clip_key
		if not is_combat_enabled and not preview_only and model_clips.has(unarmed_key):
			model_clips[clip_key] = model_clips[unarmed_key]
		if model_clips.has(clip_key):
			var clip := model_animation_player.get_animation(model_clips[clip_key])
			if clip:
				clip.loop_mode = Animation.LOOP_LINEAR
	var action_keys := ["Attack", "AttackAlt", "AttackBase", "Cast", "Kick", "Hit", "Death"]
	action_keys.append_array(_basic_attack_animation_keys)
	if is_combat_enabled:
		for skill: Dictionary in CharacterSkillDatabase.get_skill_set(current_appearance).values():
			action_keys.append(str(skill.get("animation_key", "")))
			for sequence_key in skill.get("animation_sequence", PackedStringArray()):
				action_keys.append(str(sequence_key))
	var available_basic_keys := PackedStringArray()
	for basic_key in _basic_attack_animation_keys:
		if model_clips.has(basic_key):
			available_basic_keys.append(basic_key)
	if not available_basic_keys.is_empty():
		_basic_attack_animation_keys = available_basic_keys
	var gait_clips := [model_clips.get("Idle"), model_clips.get("Walk"), model_clips.get("Run")]
	for clip_key in action_keys:
		if model_clips.has(clip_key) and model_clips[clip_key] not in gait_clips:
			var action_clip := model_animation_player.get_animation(model_clips[clip_key])
			if action_clip:
				action_clip.loop_mode = Animation.LOOP_NONE
	if not model_animation_player.animation_finished.is_connected(_on_model_animation_finished):
		model_animation_player.animation_finished.connect(_on_model_animation_finished)
	_play_model_animation("Idle")


func _map_animation_alias(alias: String, candidates: Variant):
	var candidate_list: Array = candidates if candidates is Array else [str(candidates)]
	for candidate in candidate_list:
		if model_animation_player != null and model_animation_player.has_animation(candidate):
			model_clips[alias] = candidate
			return


func _on_model_animation_finished(animation_name: StringName):
	if str(animation_name) != active_action_clip:
		return
	if _skill_animation_busy:
		var has_next_clip := _skill_animation_sequence_index + 1 < _skill_animation_sequence.size()
		_dispatch_skill_impacts(_skill_clip_duration, not has_next_clip)
		if has_next_clip:
			_skill_clip_start_time += _skill_clip_duration
			_skill_animation_sequence_index += 1
			if _play_skill_animation_sequence_clip():
				return
		var cast_finished := _augment_cast_finished
		_clear_skill_animation()
		if cast_finished.is_valid() and not is_dead:
			cast_finished.call()
	active_action_clip = ""
	if is_dead and str(animation_name) == str(model_clips.get("Death", "")):
		GameManager.game_over()
		return
	if _ranged_attack_busy:
		_character_attack_animation_finished = true
		if not _weapon_fire_animation_busy:
			_begin_attack_animation_recovery()


func _on_equipped_weapon_animation_finished(animation_name: StringName) -> void:
	if str(animation_name) != WEAPON_FIRE_ANIMATION:
		return
	_weapon_fire_animation_busy = false
	if _character_attack_animation_finished and _ranged_attack_busy:
		_begin_attack_animation_recovery()


func _begin_attack_animation_recovery() -> void:
	if equipped_weapon_animation_player != null and equipped_weapon_animation_player.has_animation(WEAPON_IDLE_ANIMATION):
		equipped_weapon_animation_player.play(WEAPON_IDLE_ANIMATION, 0.14)
	_attack_animation_recovery_remaining = rifle_attack_recovery_time
	if _attack_animation_recovery_remaining <= 0.0:
		_ranged_attack_busy = false


func _play_model_animation(clip_key: String, action: bool = false, animation_duration: float = 0.0) -> bool:
	if is_dead and clip_key != "Death":
		return false
	if model_animation_player == null or not model_clips.has(clip_key):
		return false
	var clip_name := str(model_clips[clip_key])
	if action:
		if clip_key == "Hit" and (not active_action_clip.is_empty() or _ranged_attack_busy):
			return false
		var firing := not is_dead and _has_ranged_weapon and clip_key in RANGED_ACTIONS
		if is_instance_valid(_attack_legs):
			if firing:
				_attack_legs.sync_phase(model_animation_player.current_animation, model_animation_player.current_animation_position)
			elif clip_key == "Death":
				_attack_legs.active = false
				_attack_legs.influence = 0.0
		active_action_clip = clip_name
		_ranged_attack_busy = firing
		_attack_animation_recovery_remaining = 0.0
		if _ranged_attack_busy:
			_character_attack_animation_finished = false
			_weapon_fire_animation_busy = _play_equipped_weapon_fire_animation()
		model_animation_player.speed_scale = _skill_playback_rate if _skill_animation_busy else 1.0
		var clip := model_animation_player.get_animation(clip_name)
		var blend_time := SKILL_BLEND_TIME if _skill_animation_busy else ATTACK_BLEND_TIME
		if clip_key == "Hit":
			blend_time = HIT_BLEND_TIME
		elif clip_key == "Death":
			blend_time = DEATH_BLEND_TIME
		if clip_key == "Hit" and clip.length > HIT_REACTION_TIME:
			model_animation_player.play_section(clip_name, 0.0, HIT_REACTION_TIME, blend_time)
		elif animation_duration > 0.0 and animation_duration < clip.length:
			model_animation_player.play_section(clip_name, 0.0, animation_duration, blend_time)
		else:
			model_animation_player.play(clip_name, blend_time)
		return true
	if not active_action_clip.is_empty() and model_animation_player.is_playing():
		return true
	if str(model_animation_player.current_animation) != clip_name or not model_animation_player.is_playing():
		var phase := 0.0
		var previous := model_animation_player.assigned_animation
		var returning_from_action := not previous.is_empty() and previous not in [model_clips.get("Idle", ""), model_clips.get("Walk", ""), model_clips.get("Run", "")]
		if clip_key != "Idle":
			if previous == model_clips.get("Walk", "") or previous == model_clips.get("Run", ""):
				if model_animation_player.is_playing() and model_animation_player.current_animation_length > 0.0:
					phase = model_animation_player.current_animation_position / model_animation_player.current_animation_length
			elif is_instance_valid(_attack_legs) and _attack_legs.active:
				phase = _attack_legs.gait_phase()
			elif returning_from_action:
				phase = _skill_gait_phase
		_skill_gait_phase = 0.0
		model_animation_player.play(clip_name, ACTION_RETURN_BLEND_TIME if returning_from_action else LOCOMOTION_BLEND_TIME)
		if phase > 0.0:
			model_animation_player.seek(fposmod(phase, 1.0) * model_animation_player.get_animation(clip_name).length)
	return true


func _play_equipped_weapon_fire_animation() -> bool:
	if not is_instance_valid(equipped_weapon_animation_player):
		return false
	if WEAPON_FIRE_ANIMATION.is_empty():
		return false
	if not equipped_weapon_animation_player.has_animation(WEAPON_FIRE_ANIMATION):
		return false
	equipped_weapon_animation_player.play(WEAPON_FIRE_ANIMATION, 0.06)
	return true


func is_skill_animation_busy() -> bool:
	return _skill_animation_busy or _ranged_attack_busy


func set_skill_movement_locked(locked: bool) -> void:
	_skill_movement_locked = locked
	if locked:
		current_move_input = Vector2.ZERO
		_moving_by_input = false
		velocity.x = 0.0
		velocity.z = 0.0


func is_skill_movement_locked() -> bool:
	return _skill_movement_locked


func _clear_skill_animation() -> void:
	if camera_node != null and camera_node.has_method("set_ultimate_zoom"):
		camera_node.set_ultimate_zoom(false)
	augment_cast_protection = {}
	_augment_cast_finished = Callable()
	if not _skill_dash_continues_after_cast or is_dead:
		_stop_skill_dash()
	set_skill_movement_locked(false)
	_skill_animation_busy = false
	_skill_animation_sequence = PackedStringArray()
	_skill_animation_sections = PackedFloat32Array()
	_skill_animation_sequence_index = -1
	_skill_clip_start_time = 0.0
	_skill_clip_duration = 0.0
	_skill_impact_times = PackedFloat32Array()
	_next_skill_impact = 0
	_skill_impact_callback = Callable()
	_skill_playback_rate = 1.0
	_skill_facing_direction = Vector3.ZERO


func _dispatch_skill_impacts(clip_position: float, final_frame: bool = false) -> void:
	var elapsed := _skill_clip_start_time + clip_position
	while _next_skill_impact < _skill_impact_times.size():
		var index := _next_skill_impact
		if not final_frame and _skill_impact_times[index] > elapsed:
			break
		_next_skill_impact += 1
		if _skill_impact_callback.is_valid():
			_skill_impact_callback.call(index)


func _play_skill_animation_sequence_clip(duration: float = 0.0) -> bool:
	var clip_key := _skill_animation_sequence[_skill_animation_sequence_index]
	var clip := model_animation_player.get_animation(model_clips[clip_key])
	if clip == null:
		return false
	if _skill_animation_sequence_index < _skill_animation_sections.size():
		duration = _skill_animation_sections[_skill_animation_sequence_index]
		# Replaying the same clip must start at its first pose.
		if _skill_animation_sequence_index > 0:
			model_animation_player.stop(true)
	_skill_clip_duration = minf(duration, clip.length) if duration > 0.0 else clip.length
	return _play_model_animation(clip_key, true, _skill_clip_duration)


func get_skill_playback_rate() -> float:
	var bonus := GameData.get_survival_bonus("attack_speed") + GameData.get_survival_bonus("kill_attack_speed_rate")
	return clampf(stat_manager.cast_speed() * GameData.attack_speed_mult * (1.0 + bonus), 0.5, 2.5)

func hold_reina_finisher_pose() -> void:
	if not _skill_animation_busy or not is_instance_valid(model_animation_player):
		return
	var clip := model_animation_player.current_animation
	model_animation_player.speed_scale = _skill_playback_rate * 0.06
	get_tree().create_timer(0.045, false).timeout.connect(func() -> void:
		if _skill_animation_busy and is_instance_valid(model_animation_player) and model_animation_player.current_animation == clip:
			model_animation_player.speed_scale = _skill_playback_rate)


func set_skill_facing_direction(direction: Vector3) -> void:
	_skill_facing_direction = direction.slide(Vector3.UP).normalized()


func play_skill_animation(
	skill_key: String, skill_id: String, impact_times: PackedFloat32Array,
	on_impact: Callable, playback_rate: float, facing_direction: Vector3,
	animation_override: Dictionary = {}, lock_movement: bool = false, on_finished: Callable = Callable()
) -> bool:
	if is_dead or is_skill_animation_busy() or not is_instance_valid(model_animation_player):
		return false
	var meta: Dictionary = animation_override if not animation_override.is_empty() else GameData.skill_meta.get(skill_id, {})
	var sequence_value: Variant = meta.get("animation_sequence", PackedStringArray())
	var sequence := PackedStringArray()
	if sequence_value is PackedStringArray or sequence_value is Array:
		for clip in sequence_value:
			if not str(clip).is_empty():
				sequence.append(str(clip))
	if sequence.is_empty():
		var animation_key := str(meta.get("animation_key", ""))
		sequence.append(animation_key if not animation_key.is_empty() else PlayerManager.get_skill_animation_key(skill_id, skill_key))
	for clip_key in sequence:
		if not model_clips.has(clip_key):
			return false
		var clip := model_animation_player.get_animation(model_clips[clip_key])
		if clip == null or clip.loop_mode != Animation.LOOP_NONE:
			return false
	var previous := model_animation_player.current_animation
	if previous == model_clips.get("Walk", "") or previous == model_clips.get("Run", ""):
		if model_animation_player.is_playing() and model_animation_player.current_animation_length > 0.0:
			_skill_gait_phase = model_animation_player.current_animation_position / model_animation_player.current_animation_length
	_skill_animation_sequence = sequence
	_skill_animation_sections = PackedFloat32Array(meta.get("animation_sections", PackedFloat32Array()))
	_skill_animation_sequence_index = 0
	_skill_impact_times = impact_times
	_skill_impact_callback = on_impact
	_augment_cast_finished = on_finished
	_skill_playback_rate = playback_rate
	set_skill_facing_direction(facing_direction)
	_skill_animation_busy = true
	set_skill_movement_locked(lock_movement)
	var duration := float(meta.get("animation_duration", 0.0)) if sequence.size() == 1 else 0.0
	if _play_skill_animation_sequence_clip(duration):
		return true
	_clear_skill_animation()
	return false
