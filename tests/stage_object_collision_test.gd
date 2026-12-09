extends Node

const VIKING_SCENERY := preload("res://scenes/stages/viking_stage_scenery.gd")

var failures: Array[String] = []


func _ready() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error("STAGE OBJECT COLLISION TEST: " + message)


func _run() -> void:
	var scenery := VIKING_SCENERY.new() as Node3D
	scenery.preview_only = false
	add_child(scenery)
	scenery.build_landmarks()
	scenery.build_conservative_settlement()
	scenery.build_road_details()
	await get_tree().process_frame

	var solid_count := 0
	var expected_solid_names := {
		"RuneStone_1": true,
		"RuneStone_2": true,
		"Box_1": true,
		"Box_2": true,
		"Barn_1_1": true,
		"Tower_1_1": true,
		"Fence_2_1": true,
		"Platform_1_Stairs": true,
	}
	var seen_solid_names := {}

	for child in scenery.get_children():
		var body := child as StaticBody3D
		if body == null:
			continue
		solid_count += 1
		seen_solid_names[child.name] = true
		_check(body.collision_layer == 32, "%s is not on the environment collision layer" % child.name)
		_check(body.collision_mask == 3, "%s does not collide with player/enemy layers" % child.name)
		var shape: CollisionShape3D
		for body_child in body.get_children():
			if body_child is CollisionShape3D:
				shape = body_child as CollisionShape3D
				break
		_check(shape != null and shape.shape is BoxShape3D, "%s is missing a box collision shape" % child.name)
		if shape != null and shape.shape is BoxShape3D:
			var box := shape.shape as BoxShape3D
			_check(box.size.x >= 0.1 and box.size.y >= 0.1 and box.size.z >= 0.1, "%s collision box collapsed" % child.name)
			_check(shape.position.y >= 0.0, "%s collision box sinks below the ground" % child.name)

	_check(solid_count == 10, "expected 10 solid scenery objects, found %d" % solid_count)
	for expected_name in expected_solid_names:
		_check(seen_solid_names.has(expected_name), "solid scenery object missing: %s" % expected_name)

	var platform := scenery.get_node_or_null("Platform_2_1")
	_check(platform != null and not platform is StaticBody3D, "low decorative platform should remain passable")

	if failures.is_empty():
		print("STAGE_OBJECT_COLLISION_TEST_OK: %d solid props" % solid_count)
		get_tree().quit(0)
	else:
		print("STAGE_OBJECT_COLLISION_TEST_FAILED: ", failures)
		get_tree().quit(1)
