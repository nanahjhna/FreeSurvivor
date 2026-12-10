extends "res://scenes/monsters/base_monster.gd"

var model_animation_player: AnimationPlayer
var model_clips: Dictionary = {}
var active_action_clip: String = ""
var _pending_strike := false
const ATTACK_CONTACT_FRACTION := 0.42
const IMPACT_VISUAL := preload("res://scenes/skills/sword_skill_visual.gd")


func _ready():
	monster_id = "infected"
	max_hp = 35.0
	move_speed = 3.2
	attack_damage = 7.0
	attack_range = 1.6
	attack_interval = 1.0
	xp_value = 1
	death_visual_duration = 1.0
	super._ready()
	_setup_model_animations()


func _physics_process(delta: float):
	super._physics_process(delta)
	if is_dead or model_animation_player == null:
		return
	if _skip_offscreen_locomotion(not active_action_clip.is_empty()):
		return
	var moving := Vector2(velocity.x, velocity.z).length_squared() > 0.1
	_play_model_animation("Walk" if moving else "Idle")


func perform_attack():
	if _pending_strike or not is_instance_valid(target):
		return
	can_attack = false
	attack_cooldown_timer = attack_interval
	_pending_strike = true
	var heavy := monster_id == "infected_boss" or has_meta("elite_variant")
	var windup := minf(0.46 if heavy else 0.28, attack_interval * 0.75)
	var clip_name := str(model_clips.get("Attack", ""))
	if model_animation_player != null and not clip_name.is_empty():
		var clip := model_animation_player.get_animation(clip_name)
		var speed := maxf(0.1, clip.length * ATTACK_CONTACT_FRACTION / windup)
		_play_model_animation("Attack", true, speed)
	get_tree().create_timer(windup, false, true).timeout.connect(_resolve_strike.bind(weakref(target), heavy))


func _update_movement(delta: float) -> void:
	if _pending_strike:
		velocity.x = 0.0
		velocity.z = 0.0
		_move_with_gravity(delta)
		return
	super._update_movement(delta)


func _resolve_strike(locked_target: WeakRef, heavy: bool) -> void:
	if is_dead or not _pending_strike:
		return
	_pending_strike = false
	var victim := locked_target.get_ref() as Node3D
	if heavy and is_instance_valid(get_parent_node_3d()):
		IMPACT_VISUAL.ground(get_parent_node_3d(), global_position, attack_range)
	if is_instance_valid(victim) and victim.has_method("take_damage"):
		if global_position.distance_to(victim.global_position) <= attack_range + 0.8:
			victim.take_damage(attack_damage, global_position)


func take_damage(amount: float, is_crit: bool = false, source: String = "other"):
	super.take_damage(amount, is_crit, source)
	var attack_clip := str(model_clips.get("Attack", ""))
	if not is_dead and not _pending_strike and (attack_clip.is_empty() or active_action_clip != attack_clip):
		_play_model_animation("Hit", true)


func die():
	if is_dead:
		return
	_pending_strike = false
	super.die()
	_play_model_animation("Death", true)


func _setup_model_animations():
	var model := get_node_or_null("VisualRoot/Model") as Node3D
	if model == null:
		return
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		return
	model_animation_player = players[0] as AnimationPlayer
	for animation_name in model_animation_player.get_animation_list():
		var clip_name := str(animation_name)
		var clip_key := clip_name.get_slice("/", 1) if clip_name.contains("/") else clip_name
		model_clips[clip_key] = clip_name
	for clip_key in ["Idle", "Walk"]:
		if model_clips.has(clip_key):
			var clip := model_animation_player.get_animation(str(model_clips[clip_key]))
			if clip != null:
				clip.loop_mode = Animation.LOOP_LINEAR
	model_animation_player.animation_finished.connect(_on_model_animation_finished)
	_track_model_visibility(model_animation_player)
	_play_model_animation("Idle")


func _on_model_animation_finished(animation_name: StringName):
	if str(animation_name) == active_action_clip:
		active_action_clip = ""


func _play_model_animation(clip_key: String, action: bool = false, speed: float = 1.0):
	if model_animation_player == null or not model_clips.has(clip_key):
		return
	var clip_name := str(model_clips[clip_key])
	if action:
		_resume_model_animation()
		active_action_clip = clip_name
		model_animation_player.play(clip_name, 0.12, speed)
		return
	if not active_action_clip.is_empty() and model_animation_player.is_playing():
		return
	if str(model_animation_player.current_animation) != clip_name or not model_animation_player.is_playing():
		model_animation_player.play(clip_name, 0.16)
