extends Node3D

const INFECTED := preload("res://scenes/monsters/monster01/monster01.tscn")

class Target extends Node3D:
	var hits := 0

	func take_damage(_amount: float, _origin: Vector3) -> void:
		hits += 1


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var victim := Target.new()
	add_child(victim)
	var infected := INFECTED.instantiate() as BaseMonster
	add_child(infected)
	infected.set_physics_process(false)
	infected.target = victim
	victim.position.z = 1.0
	infected.perform_attack()
	var passed := victim.hits == 0
	await get_tree().create_timer(0.36).timeout
	passed = passed and victim.hits == 1

	infected.perform_attack()
	victim.position.z = 4.0
	await get_tree().create_timer(0.36).timeout
	passed = passed and victim.hits == 1

	victim.position.z = 1.0
	infected.perform_attack()
	infected.is_dead = true
	await get_tree().create_timer(0.36).timeout
	passed = passed and victim.hits == 1
	print("INFECTED_ATTACK_TIMING_TEST: ", "PASS" if passed else "FAIL")
	get_tree().quit(0 if passed else 1)
