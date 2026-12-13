extends SkillEffectBase

func strike(caster: Node3D, direction: Vector3, definition: Dictionary, chain: Dictionary) -> void:
	var branch := str(definition["reina_branch"])
	var stage := int(definition["skill_evolution_stage"])
	var alternate := bool(definition.get("skill_alternate", false))
	var beat := int(definition.get("effect_sequence_index", 0))
	var reach := float(definition["effect_range"])
	var damage := float(definition["resolved_damage"])
	var origin := caster.global_position
	var width := 1.4
	var radius := 0.0
	var angle_limit := 0.40
	var sweep := false
	var color := Color("#ffc16b")
	var skill_level := int(definition.get("reina_skill_level", 1))
	var final_punch := branch == "levelpunch" and skill_level == 3 and beat == 2
	if alternate and branch == "edge":
		reach *= 1.35
	match branch:
		"moving", "center", "spread", "levelspin":
			if branch == "moving" and beat == 4 and chain["hits"].size() < 3:
				return
			if branch == "center":
				origin = chain["origin"]
			radius = reach * 0.5
			if alternate:
				radius *= 1.3 if branch in ["moving", "spread"] else (0.66 if beat == 3 else 1.0)
			if branch == "spread":
				radius *= 1.22
			color = Color("#54efcf") if branch != "center" else Color("#cd8bff")
		"edge", "backsweep", "crescent", "levelsweep":
			sweep = true
			color = Color("#9cffb5")
			if branch == "backsweep" and beat == 1:
				if not chain.get("close_hit", false):
					return
				direction = -direction
				reach *= 0.82 if stage == 2 else 0.62
				color = Color("#a5bcff")
			elif branch == "crescent" and beat == 1:
				reach *= 0.92
				color = Color("#b6ffec")
			elif branch == "levelsweep" and beat == 1:
				direction = -direction
				color = Color("#a5bcff")
		"entry", "landing":
			origin = chain.get("landing", origin)
			if beat == 0:
				chain["landing"] = origin
				reach = minf(reach, 3.2)
			else:
				radius = reach * (0.65 if stage == 2 else 0.49)
				if alternate:
					radius *= 0.72
				if branch == "landing" and beat == 2:
					radius *= 0.58
			color = Color("#ff844d")
		"focus":
			width = 1.5
			color = Color("#ff685a")
		"levelpunch":
			color = Color("#ff685a")
			if final_punch:
				radius = reach * 0.52
		"clearway":
			width = 2.2 if stage == 2 else 1.45
			color = Color("#ffe17b")
	var slot_scale := slot_hitbox_scale(definition)
	var width_scale := slot_width_scale(definition)
	reach *= HITBOX_VISUAL_SCALE * slot_scale
	width *= HITBOX_WIDTH_SCALE * width_scale
	radius *= HITBOX_VISUAL_SCALE * slot_scale
	var single_target := branch in ["chase", "ambush", "focus"] or (branch == "levelpunch" and not final_punch)
	if (single_target or branch == "levelkick") and beat > 0:
		var locked := chain.get("locked") as WeakRef
		var victim := locked.get_ref() as Node3D if locked != null else null
		if _is_hittable(victim) and victim.global_position.distance_to(origin) <= reach + 0.75:
			_motion_hit_color = color
			_motion_hit_flashes = 1
			hit_target(victim, damage, false)
			return
		if not (alternate and branch == "chase" and locked != null and not _is_hittable(victim)):
			return

	_show_strike(caster, origin, direction, reach, width, radius, sweep, color, stage,
		str(definition.get("skill_slot", "")), branch)
	var victims: Array[Node3D] = []
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Node3D
		if not _is_hittable(enemy):
			continue
		var offset := enemy.global_position - origin
		if absf(offset.y) > 2.5:
			continue
		offset.y = 0.0
		var forward := offset.dot(direction)
		var distance := offset.length()
		var inside := forward >= 0.0 and forward <= reach and (offset - direction * forward).length() <= width
		if radius > 0.0:
			inside = distance <= radius
		elif sweep:
			inside = distance <= reach and forward >= distance * angle_limit
		if inside:
			victims.append(enemy)
	if single_target or branch in ["clearway", "levelkick"]:
		victims.sort_custom(func(a: Node3D, b: Node3D) -> bool:
			return (a.global_position - origin).dot(direction) < (b.global_position - origin).dot(direction)
		)
	if single_target and not victims.is_empty():
		chain["locked"] = weakref(victims[0])
		victims.resize(1)
	elif branch == "levelkick" and not victims.is_empty():
		chain["locked"] = weakref(victims[0])
	if branch == "clearway" and not victims.is_empty():
		var first := victims[0]
		var lane_origin := first.global_position
		victims = victims.filter(func(enemy: Node3D) -> bool:
			var behind := (enemy.global_position - lane_origin).slide(Vector3.UP)
			return enemy == first or (behind.dot(direction) > 0.0 and behind.slide(direction).length() <= width)
		)
	_motion_hit_color = color
	_motion_hit_flashes = 6
	var hit_counts: Dictionary = chain["hits"]
	for enemy in victims:
		var offset := (enemy.global_position - origin).slide(Vector3.UP)
		var distance := offset.length()
		var id := enemy.get_instance_id()
		var previous := int(hit_counts.get(id, 0))
		var amount := damage
		if branch == "center" and beat == 3:
			if stage == 2 and previous >= 3:
				amount *= 2.8
			elif previous >= 2:
				amount *= 1.8
		elif branch == "edge":
			if distance >= reach * (0.64 if stage == 2 else 0.76):
				amount *= 1.95 if stage == 2 else 1.55
			else:
				amount *= 0.78
		elif branch == "levelsweep" and beat == 0 and distance >= reach * 0.76:
			amount *= 1.55
		elif branch == "crescent" and beat == 1 and distance >= reach * 0.55:
			amount *= 1.45
		elif branch == "backsweep" and beat == 0 and distance <= reach * 0.50:
			chain["close_hit"] = true
		var push := 0.0
		var push_direction := direction
		if alternate:
			if branch == "clearway" and enemy != victims[0]:
				amount *= 1.5
			elif (branch == "center" and beat == 3) or (branch == "entry" and beat == 1) or (branch == "focus" and beat == 0):
				amount *= 1.65
			elif branch == "ambush" and beat == 0:
				amount *= 1.35
			elif branch == "spread" and beat >= 3:
				amount *= 1.35
			elif branch == "crescent" and beat == 1:
				amount *= 1.35
			elif branch == "landing" and beat >= 1:
				amount *= 1.25
		if branch == "clearway":
			push = 3.5 if stage == 2 or alternate else 2.2
		elif alternate and branch == "backsweep" and beat == 1:
			push = 2.5
		elif branch == "entry" and beat == 1 and stage == 2 and distance > radius * 0.55:
			push = 2.0
			push_direction = offset.normalized()
		hit_counts[id] = previous + 1
		hit_target(enemy, amount, false, push_direction, push, 0.24)


func _is_hittable(enemy: Node3D) -> bool:
	return is_instance_valid(enemy) and not enemy.is_queued_for_deletion() and not bool(enemy.get("is_dead"))


func _show_strike(caster: Node3D, origin: Vector3, direction: Vector3, reach: float, width: float, radius: float, sweep: bool, color: Color, stage: int, skill_slot: String, branch: String) -> void:
	configure_footprint({"motion_vfx": "hurricane" if radius > 0.0 else ("crescent" if sweep else "flying_kick"), "visual_color": color.to_html(), "augment_count": stage, "skill_slot": skill_slot, "reina_branch": branch})
	if skill_slot == "q":
		REINA_VISUAL.attached(caster, Vector3.UP * 0.07, REINA_VISUAL.Shape.CONTACT,
			Vector2.ONE * 0.82, Color("#8deaff"), 0.24, 1.45)
	var shape: Shape3D
	var pose := Transform3D.IDENTITY
	var point := origin
	if radius > 0.0:
		var circle := CylinderShape3D.new()
		circle.radius = radius
		shape = circle
	else:
		var lane := BoxShape3D.new()
		lane.size = Vector3(width * 2.0 if not sweep else reach * 1.45, 1.0, reach)
		shape = lane
		point += direction * reach * 0.5
		pose = pose.looking_at(direction)
	pose.origin = point
	project_damage_footprint(shape, pose, origin.y)
