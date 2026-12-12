extends CharacterBody3D
class_name BaseMonster

signal died(monster)

@export var max_hp: float = 30.0
@export var move_speed: float = 3.2
@export var attack_damage: float = 6.0
@export var attack_range: float = 1.4
@export var attack_interval: float = 1.0
@export var xp_value: int = 1
@export var monster_id: String = "zombie"
@export var death_visual_duration: float = 0.4
@export var model_faces_negative_z: bool = false

const DAMAGE_NUMBER_SCENE: PackedScene = preload("res://scenes/effects/damage_number.tscn")
const XP_GEM_SCENE: PackedScene = preload("res://scenes/effects/xp_gem.tscn")
const HIT_BURST_SCENE: PackedScene = preload("res://scenes/effects/hit_burst.tscn")
const HIT_BURSTS_PER_FRAME := 6
const ANDROID_HIT_BURSTS_PER_FRAME := 3
## Damage numbers are feedback only; cap their creation during dense area hits.
const DAMAGE_NUMBERS_PER_FRAME := 10
## Keep ordinary combat drops modest so permanent growth does not outpace the
## rewarded-ad economy. Stage-clear and ad rewards use separate paths.
const MONSTER_XP_REWARD_MULTIPLIER := 0.25
const MONSTER_GOLD_REWARD_MULTIPLIER := 0.25

static var _hit_burst_frame := -1
static var _hit_bursts_in_frame := 0
static var _damage_number_frame := -1
static var _damage_numbers_in_frame := 0

var current_hp: float
var target: Node3D = null
var can_attack: bool = true
var attack_cooldown_timer: float = 0.0
var is_dead: bool = false
var card_statuses: Dictionary = {}
var damage_popup_cooldown: float = 0.0
var hit_flash_cooldown: float = 0.0
var hit_burst_cooldown: float = 0.0
var knockback_velocity := Vector3.ZERO
var knockback_remaining := 0.0
var _knockback_during_stun := false
var augment_debuffs: Dictionary = {}
var augment_launch_speed := 0.0
var _model_animator: AnimationPlayer
var _animator_process_mode: Node.ProcessMode
var _visual_visibility: VisibleOnScreenNotifier3D
var _hit_flash_tween: Tween
var _hit_flash_rest_scale := Vector3.ONE

@onready var visual_root: Node3D = $VisualRoot

func _ready():
	add_to_group("enemies")
	collision_layer = 2  # Layer 2: Enemies
	collision_mask = 33 # Layer 1: Player and Layer 6: Environment; enemies don't collide with each other.
	current_hp = max_hp

func _physics_process(delta: float):
	if is_dead:
		return
	for kind in augment_debuffs.keys():
		var sources: Dictionary = augment_debuffs[kind]
		for source in sources.keys():
			var status: Dictionary = sources[source]
			status["time"] -= delta
			if status["time"] <= 0.0:
				sources.erase(source)
		if sources.is_empty():
			augment_debuffs.erase(kind)
	damage_popup_cooldown = maxf(0.0, damage_popup_cooldown - delta)
	hit_flash_cooldown = maxf(0.0, hit_flash_cooldown - delta)
	hit_burst_cooldown = maxf(0.0, hit_burst_cooldown - delta)
	if not card_statuses.is_empty():
		_tick_card_statuses(delta)
		if is_dead:
			return
	
	if not can_attack:
		attack_cooldown_timer -= delta * (1.0 - get_augment_debuff("attack_slow"))
		if attack_cooldown_timer <= 0.0:
			can_attack = true
	
	_find_target()
	if get_augment_debuff("stun") > 0.0:
		if _knockback_during_stun and knockback_remaining > 0.0:
			knockback_remaining = maxf(0.0, knockback_remaining - delta)
			velocity.x = knockback_velocity.x
			velocity.z = knockback_velocity.z
		else:
			velocity.x = 0.0
			velocity.z = 0.0
		_move_with_gravity(delta)
		return
	_update_movement(delta)


func grant_augment_debuff(kind: String, source: String, amount: float, duration: float) -> void:
	if amount <= 0.0 or duration <= 0.0:
		return
	var statuses: Dictionary = augment_debuffs.get_or_add(kind, {})
	statuses[source] = {"amount": amount, "time": duration}


func get_augment_debuff(kind: String) -> float:
	var value := 0.0
	for status in augment_debuffs.get(kind, {}).values():
		if kind in ["armor", "vulnerable"]:
			value += float(status["amount"])
		else:
			value = maxf(value, float(status["amount"]))
	return minf(value, 0.5) if kind in ["armor", "vulnerable"] else value


func augment_armor() -> float:
	# Normalize against the old damage so a target without an augment debuff
	# takes the same amount. Monsters without armor data use a reference of 20.
	return 20.0 * (1.0 - get_augment_debuff("armor"))

func apply_card_status(status: String, damage: float):
	var effect: Dictionary = card_statuses.get(status, {"until_tick": 1.0})
	effect.damage = damage
	effect.ticks = 3
	card_statuses[status] = effect

func _tick_card_statuses(delta: float):
	for status in card_statuses.keys():
		var effect: Dictionary = card_statuses[status]
		effect.until_tick -= delta
		if effect.until_tick <= 0.0:
			effect.until_tick += 1.0
			effect.ticks -= 1
			take_damage(float(effect.damage), false, "card_effect")
			if effect.ticks == 0:
				card_statuses.erase(status)
			if is_dead:
				return

func _find_target():
	if target == null or not is_instance_valid(target):
		var p = get_tree().get_first_node_in_group("player")
		if p and is_instance_valid(p):
			target = p

func _update_movement(delta: float):
	if target == null or not is_instance_valid(target):
		return
	
	var to_target = target.global_position - global_position
	to_target.y = 0.0
	var dist = to_target.length()
	
	if dist > 0.1:
		var target_rot: float = atan2(to_target.x, to_target.z) + (PI if model_faces_negative_z else 0.0)
		if visual_root:
			visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_rot, 8.0 * delta)
		else:
			rotation.y = lerp_angle(rotation.y, target_rot, 8.0 * delta)
	
	if knockback_remaining > 0.0:
		knockback_remaining = maxf(0.0, knockback_remaining - delta)
		velocity.x = knockback_velocity.x
		velocity.z = knockback_velocity.z
		if knockback_remaining <= 0.0:
			knockback_velocity = Vector3.ZERO
	elif dist > attack_range:
		var dir = to_target.normalized()
		velocity.x = dir.x * move_speed
		velocity.z = dir.z * move_speed
		
		# Slight bobbing while walking
		if visual_root:
			visual_root.position.y = sin(Time.get_ticks_msec() * 0.012) * 0.08
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		if can_attack:
			perform_attack()
	
	_move_with_gravity(delta)

func _move_with_gravity(delta: float) -> void:
	if augment_launch_speed > 0.0:
		velocity.y = augment_launch_speed
		augment_launch_speed = 0.0
	elif is_on_floor():
		velocity.y = 0.0
		if velocity.is_zero_approx() and get_platform_velocity().is_zero_approx():
			return
	else:
		velocity.y -= 19.6 * delta
	if knockback_remaining <= 0.0 and augment_debuffs.has("slow"):
		var slow_factor := 1.0 - get_augment_debuff("slow")
		velocity.x *= slow_factor
		velocity.z *= slow_factor
	move_and_slide()

func _track_model_visibility(animator: AnimationPlayer) -> void:
	_model_animator = animator
	_animator_process_mode = animator.process_mode
	_visual_visibility = VisibleOnScreenNotifier3D.new()
	_visual_visibility.aabb = AABB(Vector3(-1.35, -0.35, -1.35), Vector3(2.7, 3.7, 2.7))
	visual_root.add_child(_visual_visibility)

func _skip_offscreen_locomotion(has_action: bool) -> bool:
	if not is_instance_valid(_visual_visibility):
		return false
	if has_action or _visual_visibility.is_on_screen():
		_resume_model_animation()
		return false
	if _model_animator.process_mode != Node.PROCESS_MODE_DISABLED:
		_model_animator.process_mode = Node.PROCESS_MODE_DISABLED
	return true

func _resume_model_animation() -> void:
	if is_instance_valid(_model_animator) and _model_animator.process_mode != _animator_process_mode:
		_model_animator.process_mode = _animator_process_mode

func apply_knockback(direction: Vector3, distance: float, duration: float, during_stun := false) -> void:
	if is_dead or distance <= 0.0 or duration <= 0.0:
		return
	var flat := direction
	flat.y = 0.0
	if flat.length_squared() <= 0.0001:
		return
	knockback_velocity = flat.normalized() * (distance / duration)
	knockback_remaining = duration
	_knockback_during_stun = during_stun

func perform_attack():
	can_attack = false
	attack_cooldown_timer = attack_interval
	
	# Attack punch animation
	if visual_root:
		var tween = create_tween()
		tween.tween_property(visual_root, "position:z", -0.4, 0.1)
		tween.tween_property(visual_root, "position:z", 0.0, 0.15)
	
	if target and is_instance_valid(target) and target.has_method("take_damage"):
		var dist = global_position.distance_to(target.global_position)
		if dist <= attack_range + 0.8:
			target.take_damage(attack_damage, global_position)

func take_damage(amount: float, is_crit: bool = false, source: String = "other"):
	if is_dead:
		return
	if augment_debuffs.has("armor"):
		amount *= 120.0 / (100.0 + augment_armor())
	amount *= 1.0 + get_augment_debuff("vulnerable")

	if GameManager.current_location == GameManager.Location.BATTLE and amount > 0.0:
		var totals := GameData.battle_damage_by_source
		totals[source] = float(totals.get(source, 0.0)) + minf(current_hp, amount)
	current_hp -= amount
	_show_damage_popup(amount, is_crit)
	_flash_hit()
	_show_hit_burst(amount, is_crit)
	var hit_sfx := get_tree().root.get_node_or_null("SfxManager")
	if hit_sfx and hit_sfx.has_method("play_3d"):
		var hit_sound := "hit_crit" if is_crit else ("hit_heavy" if amount >= 25.0 else "hit_light")
		hit_sfx.play_3d(hit_sound, global_position, -5.0)
	
	if current_hp <= 0.0:
		die()

func _flash_hit():
	if hit_flash_cooldown > 0.0:
		return
	hit_flash_cooldown = 0.10
	if visual_root:
		if _hit_flash_tween != null and _hit_flash_tween.is_running():
			_hit_flash_tween.kill()
		else:
			_hit_flash_rest_scale = visual_root.scale
		_hit_flash_tween = create_tween()
		_hit_flash_tween.tween_property(visual_root, "scale", _hit_flash_rest_scale * Vector3(1.2, 0.8, 1.2), 0.06)
		_hit_flash_tween.tween_property(visual_root, "scale", _hit_flash_rest_scale, 0.1)

func _show_hit_burst(amount: float, is_crit: bool) -> void:
	if hit_burst_cooldown > 0.0 or HIT_BURST_SCENE == null:
		return
	var frame := Engine.get_process_frames()
	if frame != _hit_burst_frame:
		_hit_burst_frame = frame
		_hit_bursts_in_frame = 0
	var frame_limit := ANDROID_HIT_BURSTS_PER_FRAME if OS.has_feature("android") else HIT_BURSTS_PER_FRAME
	if _hit_bursts_in_frame >= frame_limit:
		return
	_hit_bursts_in_frame += 1
	hit_burst_cooldown = 0.12
	var burst := HIT_BURST_SCENE.instantiate()
	get_tree().current_scene.add_child(burst)
	burst.global_position = global_position + Vector3(0.0, 0.9, 0.0)
	if burst.has_method("setup"):
		burst.setup(is_crit, amount >= 25.0)

func _show_damage_popup(amount: float, is_crit: bool = false):
	if damage_popup_cooldown > 0.0:
		return
	var frame := Engine.get_process_frames()
	if frame != _damage_number_frame:
		_damage_number_frame = frame
		_damage_numbers_in_frame = 0
	if _damage_numbers_in_frame >= DAMAGE_NUMBERS_PER_FRAME:
		return
	_damage_numbers_in_frame += 1
	damage_popup_cooldown = 0.10
	var popup = DAMAGE_NUMBER_SCENE.instantiate()
	get_tree().current_scene.add_child(popup)
	popup.global_position = global_position + Vector3(0, 1.8, 0)
	popup.setup(amount, is_crit, false)

func die():
	if is_dead:
		return
	is_dead = true
	set_physics_process(false)
	if _hit_flash_tween != null and _hit_flash_tween.is_running():
		_hit_flash_tween.kill()
		visual_root.scale = _hit_flash_rest_scale
	emit_signal("died", self)
	
	# Remove from group and disable collisions
	remove_from_group("enemies")
	collision_layer = 0
	collision_mask = 0
	
	# Spawn XP Gem
	_spawn_xp_gem()
	
	# Add Kill count to GameManager
	GameManager.add_kill()
	var monster_definition := MonsterManager.get_definition(monster_id)
	var is_boss: bool = (not not (monster_definition.get("is_boss", false)))
	var death_sfx := get_tree().root.get_node_or_null("SfxManager")
	if death_sfx and death_sfx.has_method("play_3d"):
		death_sfx.play_3d("boss_defeat" if is_boss else "enemy_death", global_position, -4.0)
	var boss_reward_multiplier := float(get_meta("boss_reward_multiplier", 1.0)) if is_boss else 1.0
	var elite_reward_multiplier := float(get_meta("elite_reward_multiplier", 1.0))
	var gold_drop := maxi(1, roundi(float(monster_definition.get("gold", 25)) * MONSTER_GOLD_REWARD_MULTIPLIER))
	var manual_reward_multiplier := GameManager.get_manual_landscape_reward_multiplier()
	GameManager.add_dungeon_gold(int(round(gold_drop * (1.0 + GameData.get_survival_bonus("gold")) * boss_reward_multiplier * elite_reward_multiplier * manual_reward_multiplier)))
	GameData.record_monster_kill(monster_id)
	var player := get_tree().get_first_node_in_group("player")
	if player and player.has_method("on_monster_killed"):
		player.on_monster_killed(self)
	if is_boss:
		GameManager.register_boss_defeat()
	
	# Keep the imported death animation visible before removing the monster.
	if visual_root:
		var tween = create_tween()
		tween.set_parallel(true)
		if (not not (monster_definition.get("fall_on_death", true))):
			tween.tween_property(visual_root, "rotation:x", PI * 0.5, 0.25)
		tween.tween_property(visual_root, "scale", Vector3.ZERO, 0.2).set_delay(death_visual_duration - 0.2)
		tween.set_parallel(false)
		tween.tween_callback(queue_free)
	else:
		queue_free()

func _spawn_xp_gem():
	if XP_GEM_SCENE:
		var monster_definition := MonsterManager.get_definition(monster_id)
		var is_boss: bool = (not not (monster_definition.get("is_boss", false)))
		var boss_bonus := 1.0 + GameData.get_survival_bonus("boss_xp") if is_boss else 1.0
		if is_boss:
			boss_bonus *= float(get_meta("boss_reward_multiplier", 1.0))
		boss_bonus *= float(get_meta("elite_reward_multiplier", 1.0))
		var amount := maxi(1, roundi(xp_value * 8 * MONSTER_XP_REWARD_MULTIPLIER * boss_bonus * GameManager.get_manual_landscape_reward_multiplier()))
		var offset := Vector3(0.0, 0.5, 0.0)
		var stage := get_tree().current_scene
		var pickup_field := stage.get_node_or_null("XpPickupField") as XpPickupField
		if pickup_field != null:
			pickup_field.drop_xp(global_position + offset, amount)
		else:
			var gem := XP_GEM_SCENE.instantiate() as PickupGem
			gem.xp_value = amount
			gem.lifetime_seconds = XpPickupField.PICKUP_LIFETIME
			_place_pickup(gem, offset)
		if is_boss:
			_spawn_recovery_pickup()

func _spawn_recovery_pickup() -> void:
	var pickup := XP_GEM_SCENE.instantiate() as PickupGem
	if pickup == null:
		return
	pickup.reward_type = "회복"
	pickup.recovery_item = ["Heart", "Potion", "FirstAid", "Meat"][randi_range(0, 3)]
	pickup.recovery_ratio = 0.30
	pickup.lifetime_seconds = 60.0
	_place_pickup(pickup, Vector3(0.9, 0.5, 0.0))

func _place_pickup(new_pickup: PickupGem, offset: Vector3):
	# Recovery items are individual heal charges and must never be merged into
	# an existing pickup when the XP crowd cap is reached.
	if new_pickup.reward_type == "회복":
		get_tree().current_scene.add_child(new_pickup)
		new_pickup.global_position = global_position + offset
		return
	var existing_pickups := get_tree().get_nodes_in_group("xp_gems")
	if existing_pickups.size() >= 120:
		for existing in existing_pickups:
			var pickup := existing as PickupGem
			if not is_instance_valid(pickup) or not pickup.can_merge_reward():
				continue
			if pickup.reward_type != new_pickup.reward_type:
				continue
			if new_pickup.reward_type == "경험치":
				pickup.xp_value += new_pickup.xp_value
				pickup.gold_reward += new_pickup.gold_reward
			else:
				pickup.reward_value += new_pickup.reward_value
			new_pickup.free()
			return
	get_tree().current_scene.add_child(new_pickup)
	new_pickup.global_position = global_position + offset
