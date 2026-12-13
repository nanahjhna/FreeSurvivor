extends SkillEffectBase

func strike(caster: Node3D, direction: Vector3, definition: Dictionary, chain: Dictionary) -> void:
	var branch := str(definition["maria_branch"])
	var stage := int(definition["skill_evolution_stage"])
	var alternate := bool(definition.get("skill_alternate", false))
	var beat := int(definition.get("effect_sequence_index", 0))
	var reach := float(definition["effect_range"])
	var damage := float(definition["resolved_damage"])
	var origin := caster.global_position
	var width := 1.5
	var radius := 0.0
	var inner := 0.0
	var color := Color("#ffc169")
	match branch:
		"repel":
			reach *= 0.55
			width = 3.0 if stage == 2 else 2.3
		"longkick":
			reach *= 1.35 if stage == 2 else 1.17
			width = 0.9
			color = Color("#fff3ba")
		"shockstep":
			reach *= 0.90 if stage == 2 else 0.78
			width = 2.8 if stage == 2 else 2.35
			color = Color("#ffdd72")
		"focuscut":
			width = 1.05
			color = Color("#ff9271")
		"crosscut", "spiralcut":
			direction = direction.rotated(Vector3.UP, [0.52, -0.52, 0.0][beat])
			width = 2.0 if branch == "crosscut" else (2.25 if stage == 2 else 1.85)
			if alternate and beat < 2:
				width *= 1.45
			color = [Color("#ffcf71"), Color("#9fcdff"), Color("#fff3cc")][beat]
		"trailcut", "piercedash":
			if beat == 0:
				chain["maria_endpoint"] = origin
			var traveled := (Vector3(chain["maria_endpoint"]) - Vector3(chain["origin"])).slide(Vector3.UP)
			origin = chain["origin"]
			reach = traveled.length()
			if reach < 0.1:
				return
			direction = traveled / reach
			width = 1.6 if stage == 2 else (1.25 if branch == "piercedash" else 1.1)
			color = Color("#86d9ff") if beat == 0 else Color("#c7a2ff")
		"arrivalcut", "crush", "shockring", "quake":
			if beat == 0:
				chain["maria_endpoint"] = origin
			origin = chain["maria_endpoint"]
			if branch == "arrivalcut":
				radius = reach * 0.48
			elif branch == "crush":
				radius = reach * (0.30 if beat == 1 else 0.43)
				color = Color("#ff965a")
			elif branch == "quake":
				radius = reach * (0.88 if beat == 1 else 0.58)
				color = Color("#ffcf71") if beat == 0 else Color("#e59aff")
			else:
				radius = reach * (0.92 if beat == 1 else 0.70)
				inner = reach * (0.70 if beat == 1 else 0.29)
				if alternate:
					radius *= 1.28
				color = Color("#e7c0ff") if beat == 1 else Color("#ffd68b")
	var route_uses_actual_distance := branch in ["trailcut", "piercedash"]
	var slot_scale := slot_hitbox_scale(definition)
	var width_scale := slot_width_scale(definition)
	if not route_uses_actual_distance:
		reach *= HITBOX_VISUAL_SCALE * slot_scale
		width *= HITBOX_WIDTH_SCALE * width_scale
		radius *= HITBOX_VISUAL_SCALE * slot_scale
		inner *= HITBOX_VISUAL_SCALE * slot_scale
	else:
		width *= HITBOX_WIDTH_SCALE * width_scale
	if route_uses_actual_distance:
		_show_hit(caster.global_position, direction, minf(reach, 3.2), width, radius, inner, color, stage)
	else:
		_show_hit(origin, direction, reach, width, radius, inner, color, stage)
	_motion_hit_color = color
	_motion_hit_flashes = 6
	var victims: Array[Node3D] = []
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Node3D
		if enemy == null or enemy.is_queued_for_deletion() or bool(enemy.get("is_dead")):
			continue
		var offset := enemy.global_position - origin
		if absf(offset.y) > 2.5:
			continue
		offset.y = 0.0
		var forward := offset.dot(direction)
		if radius > 0.0:
			if offset.length() < inner or offset.length() > radius:
				continue
		elif forward < 0.0 or forward > reach or offset.slide(direction).length() > width:
			continue
		victims.append(enemy)
	if branch == "focuscut":
		if beat == 0 and not victims.is_empty():
			victims.sort_custom(func(a: Node3D, b: Node3D) -> bool:
				return a.global_position.distance_squared_to(origin) < b.global_position.distance_squared_to(origin)
			)
			chain["maria_target"] = weakref(victims[0])
		var locked := chain.get("maria_target") as WeakRef
		if locked == null:
			return
		victims = victims.filter(func(enemy: Node3D) -> bool: return enemy == locked.get_ref())
	var counts: Dictionary = chain["hits"]
	for enemy in victims:
		var id := enemy.get_instance_id()
		var previous := int(counts.get(id, 0))
		var offset := (enemy.global_position - origin).slide(Vector3.UP)
		var amount := damage
		var push := 0.0
		if branch == "repel":
			push = 4.0 if stage == 2 else 2.5
		elif branch == "longkick" and stage == 2 and offset.dot(direction) >= reach * 0.75:
			amount *= 1.65
		elif branch in ["focuscut", "crosscut", "spiralcut"] and stage == 2 and beat == 2 and previous >= 2:
			amount *= 1.85
		elif branch == "arrivalcut" and stage == 2 and offset.length() < radius * 0.45:
			amount *= 1.65
		elif branch == "crush" and offset.length() < radius * 0.6:
			amount *= 1.55
		elif branch == "shockring":
			push = 2.0
		elif branch == "shockstep":
			push = 3.0 if stage == 2 else 2.2
		elif branch == "quake":
			push = 2.0 if beat == 1 else 0.8
		if alternate:
			match branch:
				"repel":
					amount *= lerpf(1.7, 1.0, clampf(offset.length() / reach, 0.0, 1.0))
				"longkick", "trailcut":
					push = 2.4
				"focuscut":
					if beat == 0:
						amount *= 1.85
				"arrivalcut":
					if offset.length() >= radius * 0.55:
						push = 2.6
				"crush":
					if offset.length() < radius * 0.6:
						amount *= 1.5
				"shockstep":
					if beat == 1:
						amount *= 1.35
				"quake":
					if beat == 1:
						amount *= 1.25
		counts[id] = previous + 1
		hit_target(enemy, amount, false, offset.normalized() if radius > 0.0 else direction, push, 0.24)


func _show_hit(origin: Vector3, direction: Vector3, reach: float, width: float, radius: float, inner: float, color: Color, stage: int) -> void:
	if inner > 0.0:
		var ring := MeshInstance3D.new()
		var mesh := TorusMesh.new()
		mesh.inner_radius = inner
		mesh.outer_radius = radius
		mesh.rings = 24
		mesh.ring_segments = 10
		ring.mesh = mesh
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color = Color(color, 0.72)
		ring.material_override = material
		add_child(ring)
		ring.global_position = origin + Vector3.UP * 0.09
		ring.scale.y = 0.04
		create_tween().tween_property(material, "albedo_color:a", 0.0, 0.24)
		return
	configure_footprint({"motion_vfx": "ground_impact" if radius > 0.0 else "sword_sweep", "visual_color": color.to_html(), "augment_count": stage})
	var pose := Transform3D.IDENTITY
	if radius > 0.0:
		var circle := CylinderShape3D.new()
		circle.radius = radius
		pose.origin = origin
		project_damage_footprint(circle, pose, origin.y)
		IMPACT_VISUAL.ground(self, origin, radius)
	else:
		var lane := BoxShape3D.new()
		lane.size = Vector3(width * 2.0, 1.0, reach)
		pose = pose.looking_at(direction)
		pose.origin = origin + direction * reach * 0.5
		project_damage_footprint(lane, pose, origin.y)
		IMPACT_VISUAL.colored_spark(self, pose.origin + Vector3.UP * 0.22, color, 1.0, 5)
