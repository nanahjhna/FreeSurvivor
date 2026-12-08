class_name XpPickupField
extends Node3D

const PICKUP_SCENE := preload("res://scenes/effects/xp_gem.tscn")
const ANDROID_PICKUP_LIMIT := 72
const PICKUP_LIFETIME := 45.0
const EXPIRY_CHECK_INTERVAL := 0.25

@export_range(1, 120) var pickup_limit := 120

var _elapsed := 0.0
var _expiry_check_remaining := EXPIRY_CHECK_INTERVAL
var _expires_at: Dictionary[PickupGem, float] = {}
var _expired_pickups: Array[PickupGem] = []


func _ready() -> void:
	if OS.has_feature("android"):
		pickup_limit = mini(pickup_limit, ANDROID_PICKUP_LIMIT)
	set_process(false)


func drop_xp(world_position: Vector3, amount: int) -> void:
	var deadline := _elapsed + PICKUP_LIFETIME
	if _expires_at.size() >= pickup_limit:
		var nearest: PickupGem
		var nearest_distance := INF
		for pickup in _expires_at:
			if not pickup.can_merge_reward():
				continue
			var distance := world_position.distance_squared_to(pickup.global_position)
			if distance < nearest_distance:
				nearest_distance = distance
				nearest = pickup
		if nearest != null:
			nearest.xp_value += amount
			_expires_at[nearest] = deadline
			return

	var pickup := PICKUP_SCENE.instantiate() as PickupGem
	pickup.xp_value = amount
	add_child(pickup)
	pickup.global_position = world_position
	var forget_pickup := _forget_pickup.bind(pickup)
	pickup.reward_collected.connect(forget_pickup, CONNECT_ONE_SHOT)
	pickup.tree_exiting.connect(forget_pickup, CONNECT_ONE_SHOT)
	_expires_at[pickup] = deadline
	set_process(true)


func _process(delta: float) -> void:
	_elapsed += delta
	_expiry_check_remaining -= delta
	if _expiry_check_remaining > 0.0:
		return
	_expiry_check_remaining = EXPIRY_CHECK_INTERVAL
	_expired_pickups.clear()
	for pickup in _expires_at:
		if _expires_at[pickup] <= _elapsed:
			_expired_pickups.append(pickup)
	for pickup in _expired_pickups:
		pickup.queue_free()
		_forget_pickup(pickup)
	_expired_pickups.clear()


func _forget_pickup(pickup: PickupGem) -> void:
	_expires_at.erase(pickup)
	if _expires_at.is_empty():
		set_process(false)
