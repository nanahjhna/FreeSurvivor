extends Node

const VFX := preload("res://scenes/skills/sword_skill_visual.gd")
const REINA := preload("res://scenes/skills/reina_skill_visual.gd")
const REINA_COMBAT := preload("res://scenes/skills/reina_augment_combat.gd")
const MARIA := preload("res://scenes/skills/maria_skill_visual.gd")
const SKILL_EFFECT_BASE := preload("res://scenes/skills/skill_effect_base.gd")
const REINA_STYLES := ["flying_kick", "hurricane", "crescent", "knee_punch", "crescent_finisher"]
const MARIA_QUAKE_RADIUS_SCALE := 0.86
const HITBOX_RANGE_SCALE := SKILL_EFFECT_BASE.HITBOX_RANGE_SCALE
const HITBOX_WIDTH_SCALE := SKILL_EFFECT_BASE.HITBOX_WIDTH_SCALE
const HITBOX_VISUAL_SCALE := SKILL_EFFECT_BASE.HITBOX_VISUAL_SCALE
const MAX_JOBS := 144
const MAX_ZONES := 4
const MAX_TRAVEL_VISUALS := 24
var manager: Node
var _jobs: Array[Dictionary] = []
var _zones := 0
var _travel_pool: Array[MeshInstance3D] = []
var _traveling: Array[Dictionary] = []
var reina := REINA_COMBAT.new()


func _ready() -> void:
	reina.combat = self


func advance(delta: float) -> void:
	reina.advance(delta)
	_advance_travel_visuals(delta)
	var ready: Array[Callable] = []
	for index in range(_jobs.size() - 1, -1, -1):
		var job := _jobs[index]
		job["time"] -= delta
		if job["time"] <= 0.00001:
			ready.push_front(job["action"])
			_jobs.remove_at(index)
	for action in ready:
		if _playing():
			action.call()


func clear() -> void:
	reina.clear()
	_jobs.clear()
	_zones = 0
	for entry in _traveling:
		var blade: MeshInstance3D = entry["mesh"]
		blade.hide()
		_travel_pool.append(blade)
	_traveling.clear()


func _advance_travel_visuals(delta: float) -> void:
	for index in range(_traveling.size() - 1, -1, -1):
		var entry := _traveling[index]
		var blade: MeshInstance3D = entry["mesh"]
		entry["age"] += delta
		var progress := clampf(float(entry["age"]) / float(entry["duration"]), 0.0, 1.0)
		if progress >= 1.0:
			blade.hide()
			_travel_pool.append(blade)
			_traveling.remove_at(index)
		else:
			blade.global_position = Vector3(entry["origin"]).lerp(entry["end"], progress)
			blade.material_override.set_shader_parameter("phase", progress)
			blade.material_override.set_shader_parameter("intensity", 1.0 - smoothstep(0.7, 1.0, progress))


func _travel_blade(origin: Vector3, end: Vector3, width: float, color: Color, duration: float,
		crescent := false, outlined := false) -> void:
	var direction := _flat(end - origin)
	if direction.is_zero_approx() or _traveling.size() >= MAX_TRAVEL_VISUALS:
		return
	var blade: MeshInstance3D
	if _travel_pool.is_empty():
		blade = MeshInstance3D.new()
		blade.top_level = true
		blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := ShaderMaterial.new()
		material.shader = VFX.RIBBON_SHADER
		material.set_shader_parameter("flow_map", VFX.FLOW_MAP)
		blade.material_override = material
		add_child(blade)
	else:
		blade = _travel_pool.pop_back()
	blade.mesh = VFX.augment_crescent_mesh() if crescent else VFX.augment_blade_mesh()
	blade.material_override.set_shader_parameter("edge_color", color)
	blade.material_override.set_shader_parameter("core_color", color.lightened(0.86))
	blade.material_override.set_shader_parameter("phase", 0.0)
	blade.material_override.set_shader_parameter("intensity", 1.0)
	var strong_edge := crescent or outlined
	blade.material_override.set_shader_parameter("clear_edge", 1.0 if strong_edge else 0.0)
	blade.material_override.render_priority = 4 if strong_edge else 0
	var height := Vector3.UP * (0.66 if strong_edge else 0.12)
	var visual_width := width * HITBOX_VISUAL_SCALE
	blade.global_position = origin + height
	blade.rotation.y = atan2(-direction.x, -direction.z)
	blade.scale = Vector3(visual_width * 1.20, 1.02, 1.22) if strong_edge else Vector3(visual_width, 0.7, 1.0)
	blade.show()
	_traveling.append({"mesh": blade, "origin": origin + height, "end": end + height, "age": 0.0, "duration": duration})


func _later(delay: float, action: Callable) -> bool:
	if _jobs.size() < MAX_JOBS:
		_jobs.append({"time": delay, "action": action})
		return true
	return false


func _playing() -> bool:
	return GameManager.current_state == GameManager.GameState.PLAYING and is_instance_valid(manager.player) and not manager.player.is_dead


func _world() -> Node3D:
	return manager.player.get_parent_node_3d()


func _near(point: Vector3, radius: float) -> Array[BaseMonster]:
	var result: Array[BaseMonster] = []
	for candidate in manager.get_augment_enemy_snapshot():
		var enemy := candidate as BaseMonster
		if _live(enemy) and absf(enemy.global_position.y - point.y) <= 2.5 and _flat(enemy.global_position - point).length_squared() <= radius * radius:
			result.append(enemy)
	return result


func _live(enemy: BaseMonster) -> bool:
	return is_instance_valid(enemy) and not enemy.is_dead and not enemy.is_queued_for_deletion()


func _flat(vector: Vector3) -> Vector3:
	return vector.slide(Vector3.UP)


func _large(enemy: BaseMonster) -> bool:
	return manager._is_enemy_boss(enemy) or manager._is_enemy_elite(enemy)


func _extra_damage(ctx: Dictionary, kind: String) -> float:
	return float(ctx["full_damage"]) * float(ctx["damage_ratios"].get(kind, 0.0))


func _closest(point: Vector3, reach: float, excluded: Dictionary) -> BaseMonster:
	var chosen: BaseMonster
	var distance := INF
	for enemy in _near(point, reach):
		var next_distance := enemy.global_position.distance_squared_to(point)
		if not excluded.has(enemy.get_instance_id()) and next_distance < distance:
			chosen = enemy
			distance = next_distance
	return chosen


func begin_cast(ctx: Dictionary) -> void:
	if ctx.get("reina_branching", false):
		reina.begin(ctx)
		return
	var fx: Dictionary = ctx["fx"]
	if fx.has("pursuit"):
		_follow_pack(float(fx["pursuit"]), 0.55)
	var style := str(ctx["visual_style"])
	if style == "flying_kick" and manager.player.is_skill_dashing():
		_reina_dash(ctx, ctx["direction"])
	if style == "knee_punch" and fx.has("charge_gain"):
		REINA.tracked(manager.player, "ReinaCharge", Vector3.UP * 0.27, REINA.Shape.CHARGE,
			Vector2.ONE * 1.42, Color("#ffd96d"), 1.35, func() -> bool:
				return manager.get_ultimate_charge() < manager.get_ultimate_charge_max())
	if fx.has("guard") or fx.has("immune") or fx.has("dash_guard") or fx.has("dash_immune") or fx.has("steady"):
		if style in REINA_STYLES:
			MARIA.protection(manager.player, "Reina")
		elif MARIA.COLORS.has(ctx["maria_visual"]):
			MARIA.protection(manager.player)
		else:
			VFX.augment_ring(_world(), manager.player.global_position, 1.55, ctx["color"], 0.4)


func _reina_color(ctx: Dictionary) -> Color:
	var base: Color = ctx["visual_color"]
	if ctx["branch"] == "focus":
		return base.lerp(Color("#ff654a"), 0.82)
	if ctx["branch"] == "utility":
		if ctx["slot"] == "w":
			return Color("#4ddf85")
		return base.lerp(Color("#50efc5"), 0.72)
	return base.lerp(ctx["color"], 0.22)


func _reina_dash(ctx: Dictionary, direction: Vector3) -> void:
	var player := manager.player as Node3D
	var heading := (player.global_basis.inverse() * direction).slide(Vector3.UP).normalized()
	REINA.attached(player, Vector3.UP * 0.26 - heading * 1.15, REINA.Shape.DASH,
		Vector2(1.35, 2.5), _reina_color(ctx), 0.34, 1.68, heading)


func _follow_pack(distance: float, duration: float) -> void:
	var origin: Vector3 = manager.player.global_position
	var target := manager.get_augment_dense_target(origin, distance + 3.0, 2.4) as Node3D
	if target == null:
		return
	var offset := _flat(target.global_position - origin)
	manager.player.start_skill_dash(offset, minf(distance, maxf(0.0, offset.length() - 1.0)), duration, true)


func finish_cast(ctx: Dictionary) -> void:
	if ctx.get("reina_branching", false):
		reina.finish(ctx)
		return
	var fx: Dictionary = ctx["fx"]
	if fx.has("post_immune_time") and fx.has("immune"):
		manager.player.grant_augment_buff("immune", 1.0, fx["post_immune_time"])
		if ctx["visual_style"] in REINA_STYLES:
			MARIA.protection(manager.player, "Reina")
	if fx.has("charge_refund"):
		var before: float = manager.get_ultimate_charge()
		manager.add_augment_ultimate_charge(float(fx["charge_refund"]))
		if ctx["visual_style"] in REINA_STYLES and manager.get_ultimate_charge() > before:
			REINA.charge(manager.player)


static func maria_target_reach(definition: Dictionary, base_reach: float) -> float:
	var fx: Dictionary = definition["run_augment"]
	var slot_scale := SKILL_EFFECT_BASE.slot_hitbox_scale(definition)
	var reach := base_reach * float(fx.get("last_size", 1.0)) * HITBOX_VISUAL_SCALE * slot_scale
	if fx.has("quake_distance"):
		return reach * MARIA_QUAKE_RADIUS_SCALE * (2.65 * float(fx["quake_distance"]) + 0.88 * float(fx.get("quake_final_size", 1.0)))
	return reach + float(definition.get("dash_distance", 0.0))


func impact(definition: Dictionary, ctx: Dictionary, intended: Node3D, direction: Vector3, beat: int, final: bool) -> void:
	if definition.get("reina_branching", false):
		reina.impact(definition, ctx, intended, direction, beat, final)
		return
	var fx: Dictionary = ctx["fx"]
	var origin: Vector3 = manager.player.global_position
	var damage := float(definition["resolved_damage"])
	var reach := float(definition["effect_range"])
	var shape := str(definition["augment_shape"])
	var maria_branching := bool(definition.get("maria_branching", false))
	var slot_scale := SKILL_EFFECT_BASE.slot_hitbox_scale(definition)
	var width_scale := SKILL_EFFECT_BASE.slot_width_scale(definition)
	reach *= slot_scale
	if maria_branching:
		reach *= HITBOX_VISUAL_SCALE
	var route: PackedVector3Array = ctx.get("dash_route", PackedVector3Array())
	if route.size() > 1:
		origin = route[-1]
	if fx.has("quake_distance"):
		if final:
			_forward_quakes(origin, direction, reach * MARIA_QUAKE_RADIUS_SCALE, ctx)
		return
	if final:
		reach *= float(fx.get("last_size", 1.0))
	var radius := reach if maria_branching else reach * HITBOX_RANGE_SCALE
	var width := float(definition.get("maria_half_width", 0.0)) if maria_branching else float(definition.get("hitbox_width_multiplier", 1.0)) * 0.85
	width *= HITBOX_WIDTH_SCALE * width_scale
	if shape == "line" and not maria_branching:
		reach *= HITBOX_RANGE_SCALE * float(definition.get("hitbox_range_multiplier", 1.0))
	var focus: bool = ctx["branch"] == "focus" and (not maria_branching or ctx["slot"] == "q")
	if focus and not maria_branching:
		width *= 0.65
	if ctx["slot"] == "q" and float(definition.get("dash_distance", 0.0)) > 0.0:
		# The contact volume overlaps the foot at the end of the leap.
		origin -= direction * 0.8
	var angle := float(fx.get("last_angle", fx.get("angle", 1.0)) if final else fx.get("angle", 1.0))
	var half_angle := minf(PI * 0.5, 1.04 * angle) if maria_branching else 1.04 * angle
	if maria_branching:
		half_angle *= width_scale
	var victims := _targets(origin, direction, shape, radius if shape == "circle" else reach, width, half_angle)
	var target := ctx.get("primary") as BaseMonster
	if not ctx.has("primary"):
		target = _primary(victims, intended, origin, focus)
		if target != null:
			ctx["primary"] = target
			ctx["primary_point"] = target.global_position
	if fx.has("rapid") and beat > 0:
		if final and ctx["visual_style"] == "knee_punch":
			_reina_impact(origin, direction, reach, width, target, victims, ctx, true)
		if beat == 1 and _live(target):
			var punches := int(fx["rapid"])
			for index in range(punches):
				var last := index == punches - 1
				_later(0.055 * (index + 1), _rapid_hit.bind(target, _extra_damage(ctx, "rapid_final" if last else "rapid"), ctx, last))
		return
	if ctx["visual_style"] in REINA_STYLES:
		_reina_impact(origin, direction, reach, width, target, victims, ctx, final)
	elif maria_branching:
		if focus:
			# The cone only selects a victim. Aim the fracture at that one contact.
			if _live(target):
				var offset := _flat(target.global_position - origin)
				MARIA.focus_slash(_world(), origin, target.global_position, false, true)
				MARIA.contact(_world(), manager.player, origin, offset.normalized(), MARIA.KICK, _maria_color(ctx), 1.3)
		else:
			MARIA.impact(_world(), manager.player, origin, direction, ctx["maria_visual"],
				reach, width, half_angle, _maria_color(ctx), beat, final, ctx["playback_rate"], ctx["visual_tier"], fx)
	else:
		var color: Color = ctx["color"]
		if shape == "circle":
			VFX.augment_ring(_world(), origin, radius, color, 0.30)
			if fx.has("pull"):
				VFX.augment_vortex(_world(), origin, origin, radius, color, 0.38)
		else:
			VFX.augment_blade(_world(), origin, origin + direction * reach, width, color, 0.26)
	var primary_point: Vector3 = ctx.get("primary_point", origin + direction * minf(2.0, reach))
	if _live(target):
		primary_point = target.global_position
		ctx["primary_point"] = primary_point
	for enemy in victims:
		if not _playing():
			return
		if focus and enemy != target and shape != "circle":
			continue
		var flags := {"primary": enemy == target, "first": beat == 0, "final": final and not fx.has("repeat") and not fx.has("extra_final")}
		var was_alive := _live(enemy)
		_damage(enemy, damage * (1.0 + float(fx.get("quake_damage", 0.0))), ctx, flags)
		if was_alive and fx.has("move_per_hit"):
			ctx["kick_hits"] = int(ctx.get("kick_hits", 0)) + 1
			ctx["kick_kill"] = bool(ctx.get("kick_kill", false)) or enemy.is_dead
		if _live(enemy) and not _large(enemy):
			if fx.has("pull"):
				enemy.apply_knockback(origin - enemy.global_position, minf(float(fx["pull"]), _flat(enemy.global_position - origin).length()), 0.20)
			elif not fx.has("domino") and not (ctx["maria_visual"] == MARIA.DASH and fx.has("follow_dash") and enemy == target):
				var maria_push: bool = ctx["maria_visual"] == MARIA.KICK and fx.has("push")
				enemy.apply_knockback(direction, float(fx.get("push", ctx["push"])), float(ctx["push_time"]), maria_push)
				if maria_push and int(ctx.get("push_trails", 0)) < 6:
					ctx["push_trails"] = int(ctx.get("push_trails", 0)) + 1
					MARIA.push_streak(enemy, direction, float(ctx["push_time"]))
			if beat == 0 and fx.has("lift"):
				enemy.augment_launch_speed = sqrt(2.0 * 19.6 * float(fx["lift"]))
	if not _playing():
		return
	if fx.has("echo"):
		_later(0.16, _echo.bind(origin, direction, reach, width, damage * float(fx["echo"]), ctx))
	if fx.has("pursuit") and not final:
		_follow_pack(float(fx["pursuit"]) * 0.35, 0.24)
	if not final:
		return
	if ctx["maria_visual"] == MARIA.SLAM and fx.has("immune") and not fx.has("immune_to_finish") and manager.is_augment_cast_current(ctx["cast_id"]):
		# The leap's invulnerability hands off to landing protection at contact.
		manager.player.augment_cast_protection.erase("immune")
	_end_hit_effects(origin, direction, reach, target, primary_point, ctx)
	if fx.has("aftershock"):
		_later(0.4, _burst.bind(origin, radius, float(ctx["full_damage"]) * float(fx["aftershock"]), ctx))


func _forward_quakes(origin: Vector3, direction: Vector3, radius: float, ctx: Dictionary) -> void:
	var fx: Dictionary = ctx["fx"]
	MARIA.contact(_world(), manager.player, origin, direction, MARIA.SLAM, _maria_color(ctx), 1.2)
	for index in range(3):
		var distance: float = [0.5, 1.45, 2.65][index] * radius * float(fx["quake_distance"])
		var extent: float = [0.46, 0.68, 0.88][index] * radius
		var damage: float = [0.6, 0.8, 1.0][index] * float(ctx["full_damage"])
		if index == 2:
			extent *= float(fx.get("quake_final_size", 1.0))
			damage *= float(fx.get("quake_final_power", 1.0))
		var point := origin + direction * distance
		if index == 0:
			_quake_pulse(point, extent, damage, ctx, false)
		else:
			_later(0.2 * index, _quake_pulse.bind(point, extent, damage, ctx, index == 2))


func _quake_pulse(point: Vector3, radius: float, damage: float, ctx: Dictionary, last: bool) -> void:
	var tier := int(ctx["visual_tier"])
	var force := float(ctx["fx"].get("quake_final_power", 1.0)) - 1.0 if last else 0.0
	MARIA.ground_pulse(_world(), point, radius, 0.0, _maria_color(ctx), 1.58 + tier * 0.09 + (0.32 if last else 0.0), force)
	for enemy in _near(point, radius):
		_damage(enemy, damage, ctx, {"quake_finish": last, "visual_bonus": force})


func _maria_color(ctx: Dictionary) -> Color:
	var base: Color = MARIA.COLORS[ctx["maria_visual"]]
	var fx: Dictionary = ctx["fx"]
	if fx.has("quake_distance"):
		return Color("#ffc36a")
	if fx.has("lifesteal"):
		return Color("#ff8660").lerp(Color("#ec214a"), minf(1.0, float(fx["lifesteal"]) * 8.0))
	if fx.has("speed"):
		return Color("#83caff").lerp(Color("#f0faff"), clampf((float(fx["speed"]) - 1.0) * 1.5, 0.0, 1.0))
	if fx.has("dash_immune") or fx.has("immune"):
		return Color("#ffe29b")
	if fx.has("move_per_hit"):
		return Color("#8deaff")
	if fx.has("trail"):
		return base.lerp(Color("#865aff"), float(fx["trail"]))
	if fx.has("domino"):
		return Color("#ffa43b")
	if ctx["branch"] == "focus":
		return base.lerp(MARIA.FOCUS_COLOR, 0.60)
	if ctx["branch"] == "utility":
		return base.lerp(MARIA.GUARD_COLOR, 0.36)
	return base


func _reina_impact(origin: Vector3, direction: Vector3, reach: float, width: float,
		target: BaseMonster, victims: Array[BaseMonster], ctx: Dictionary, final: bool) -> void:
	var point := origin + Vector3.UP * 0.09
	var color := _reina_color(ctx)
	var strength := 1.44 + 0.15 * float(ctx["visual_tier"])
	match str(ctx["visual_style"]):
		"flying_kick":
			var shown_reach := reach
			if ctx["branch"] == "focus":
				shown_reach = 1.5
				if _live(target) and victims.has(target):
					shown_reach = clampf((target.global_position - origin).dot(direction), 1.0, reach)
			REINA.play(_world(), point + Vector3.UP * 0.42 + direction * shown_reach * 0.5,
				direction, REINA.Shape.DASH, Vector2(width * 1.22, shown_reach * 0.54),
				color, 0.39, 1.04, strength)
		"hurricane":
			var duration := (0.70 if final else 0.58) / float(ctx["playback_rate"])
			# Pull reverses the wind flow. The outer ring still represents the full hit radius.
			REINA.play(_world(), point, direction, REINA.Shape.SPIN, Vector2.ONE * reach * 0.5,
				color, duration, 1.04, strength, ctx["fx"].has("pull"))
		"crescent":
			var angle := 1.04 * float(ctx["fx"].get("angle", 1.0))
			REINA.play(_world(), point + Vector3.UP * 0.38, direction, REINA.Shape.CRESCENT,
				Vector2.ONE * reach, color, 0.44, angle, strength)
		"knee_punch", "crescent_finisher":
			if ctx["branch"] == "focus":
				# This branch deals its damage to the locked opponent, including the rapid punches.
				return
			if final:
				# Blast cards use the same landing cue at their actual damage center.
				if not ctx["fx"].has("combo_blast"):
					REINA.slam(_world(), manager.player, direction, 2.8, color, 0.67, strength)
			elif _live(target) and victims.has(target):
				var contact := target.global_position + Vector3.UP * 0.58
				var size := 1.10
				REINA.play(_world(), contact, direction, REINA.Shape.DASH,
					Vector2(size * 0.72, size), color, 0.27, 1.04, strength)


func _targets(origin: Vector3, direction: Vector3, shape: String, reach: float, width: float, half_angle: float) -> Array[BaseMonster]:
	if shape == "circle":
		return _near(origin, reach)
	var result: Array[BaseMonster] = []
	for enemy in _near(origin, reach + width):
		var offset := _flat(enemy.global_position - origin)
		var forward := offset.dot(direction)
		if shape == "arc":
			if offset.length() <= reach and (offset.is_zero_approx() or forward >= offset.length() * cos(half_angle)):
				result.append(enemy)
		elif forward >= -0.25 and forward <= reach and offset.slide(direction).length() <= width:
			result.append(enemy)
	return result


func _primary(victims: Array[BaseMonster], intended: Node3D, origin: Vector3, focus: bool) -> BaseMonster:
	if intended is BaseMonster and victims.has(intended) and (not focus or _large(intended)):
		return intended
	var best: BaseMonster
	var best_score := INF
	for enemy in victims:
		var score := enemy.global_position.distance_squared_to(origin)
		if focus:
			score -= 10000.0 if manager._is_enemy_boss(enemy) else (5000.0 if manager._is_enemy_elite(enemy) else 0.0)
		if score < best_score:
			best_score = score
			best = enemy
	return best


func _damage(enemy: BaseMonster, amount: float, ctx: Dictionary, flags: Dictionary = {}) -> void:
	if not _playing() or not _live(enemy):
		return
	var fx: Dictionary = ctx["fx"]
	var primary := bool(flags.get("primary", false))
	var first := bool(flags.get("first", false))
	var final := bool(flags.get("final", false))
	var skill_id := str(ctx["skill_id"])
	var maria: bool = MARIA.COLORS.has(ctx["maria_visual"])
	if primary:
		enemy.grant_augment_debuff("armor", skill_id, float(fx.get("armor", 0.0)), float(fx.get("armor_time", 0.0)))
		enemy.grant_augment_debuff("vulnerable", skill_id, float(fx.get("vulnerable", 0.0)), float(fx.get("vulnerable_time", 0.0)))
	if not _large(enemy):
		enemy.grant_augment_debuff("stun", skill_id, 1.0, float(fx.get("stun", 0.0)))
		enemy.grant_augment_debuff("attack_slow", skill_id, float(fx.get("attack_slow", 0.0)), float(fx.get("attack_slow_time", 0.0)))
	enemy.grant_augment_debuff("slow", skill_id, float(fx.get("slow", 0.0)) * (0.35 if _large(enemy) else 1.0), float(fx.get("slow_time", 0.0)))
	var bonus := float(fx.get("overflow_damage", 0.0)) if ctx["branch"] != "focus" or primary else 0.0
	var stacks := 0
	if primary:
		bonus += float(fx.get("primary", 0.0))
		bonus += float(fx.get("first_bonus", 0.0)) if first else 0.0
		bonus += float(fx.get("finisher", 0.0)) if final else 0.0
		if fx.has("stacks"):
			var stack_kind := "combo_" + skill_id
			var cap := int(fx["stack_cap"])
			var prior := mini(cap, int(enemy.get_augment_debuff(stack_kind)))
			bonus += prior * float(fx["stacks"])
			stacks = mini(cap, prior + 1)
			enemy.grant_augment_debuff(stack_kind, skill_id, stacks, float(ctx["cooldown"]) * 1.5)
	if _large(enemy):
		bonus += float(fx.get("boss_bonus", 0.0))
	var crit := randf() * 100.0 < minf(100.0, manager.player.stat_manager.crit_rate() + (float(fx.get("crit", 0.0)) if primary else 0.0))
	amount *= (1.0 + bonus) * (1.5 if crit else 1.0)
	if final and fx.has("armor_ignore"):
		var armor := enemy.augment_armor()
		amount *= (100.0 + armor) / (100.0 + armor * (1.0 - float(fx["armor_ignore"])))
	var execute := float(fx.get("execute", 0.0))
	var executed := primary and execute > 0.0 and not _large(enemy) and enemy.current_hp / enemy.max_hp <= execute
	if executed:
		amount = maxf(amount, enemy.current_hp)
	if maria and fx.has("stun") and not _large(enemy) and ctx["sparks"] < 14:
		MARIA.target_status(enemy, "stun")
	if maria and primary and ctx["branch"] == "focus":
		if fx.has("armor"):
			MARIA.target_status(enemy, "armor")
		if fx.has("vulnerable"):
			MARIA.target_status(enemy, "vulnerable")
		if executed:
			MARIA.focus_hit(_world(), enemy.global_position, ctx["direction"], true, stacks)
	if ctx["visual_style"] in REINA_STYLES:
		if primary and ctx["branch"] == "focus":
			var index := int(ctx.get("focus_hit_index", 0))
			ctx["focus_hit_index"] = index + 1
			REINA.focus_contact(_world(), enemy.global_position, ctx["direction"], ctx["slot"], index, final, stacks)
			for kind in ["armor", "vulnerable"]:
				if fx.has(kind):
					MARIA.target_status(enemy, kind, "Reina")
		elif ctx["branch"] == "utility":
			for kind in ["stun", "slow", "attack_slow"]:
				if fx.has(kind) and enemy.get_augment_debuff(kind) > 0.0:
					MARIA.target_status(enemy, kind, "Reina")
	var before_hp := enemy.current_hp
	var hit_point := enemy.global_position
	enemy.take_damage(amount, crit, skill_id)
	if enemy.current_hp < before_hp:
		var heavy := final or bool(flags.get("quake_finish", false))
		if maria and heavy and not ctx.get("impact_shake", false):
			ctx["impact_shake"] = true
			MARIA.shake(manager.player, 0.16 if ctx["slot"] == "r" else 0.065)
		if ctx["sparks"] < 14 or (heavy and not ctx.get("final_spark", false)):
			ctx["sparks"] += 1
			if heavy:
				ctx["final_spark"] = true
			var tint: Color = _maria_color(ctx) if maria else ctx["color"]
			if ctx["visual_style"] in REINA_STYLES:
				tint = _reina_color(ctx)
			if maria:
				var force := bonus + float(flags.get("visual_bonus", 0.0)) + float(fx.get("quake_damage", 0.0))
				if primary:
					force += float(fx.get("armor", 0.0))
				var shatter: bool = primary and ctx["slot"] == "q" and ctx["branch"] == "focus"
				MARIA.STROKE.hit(_world(), hit_point + Vector3.UP * 0.76, tint, heavy, true, force,
					MARIA.STROKE.Form.SHATTER if shatter else -1)
			else:
				VFX.colored_spark(_world(), hit_point + Vector3.UP * 0.65, tint,
					1.56 if heavy else (0.93 if primary else 0.69), 5 if heavy else 2)
	if not _playing():
		return
	if fx.has("lifesteal"):
		var actual := maxf(0.0, before_hp - maxf(0.0, enemy.current_hp))
		var rate := float(fx["lifesteal"])
		if manager.player.current_hp <= manager.player.max_hp * 0.30:
			rate += float(fx.get("low_hp_leech", 0.0))
		var cap: float = float(fx["heal_cap"]) * manager.player.max_hp
		var restored: float = manager.player.heal(minf(actual * rate, maxf(0.0, cap - float(ctx["healed"]))), false)
		ctx["healed"] += restored
		if restored > 0.0 and int(ctx.get("leech_frame", -1)) != Engine.get_physics_frames():
			ctx["leech_frame"] = Engine.get_physics_frames()
			MARIA.life_return(_world(), hit_point, manager.player, rate, float(ctx["healed"]) / manager.player.max_hp)
	if enemy.is_dead and fx.has("refund") and not bool(ctx.get("refunded", false)):
		ctx["refunded"] = true
		var refunded: bool = manager.refund_augment_cooldown(ctx["slot"], fx["refund"], ctx["cast_id"])
		if refunded and maria:
			MARIA.cooldown_refund(manager.player)
	if fx.has("heal") and (primary or not bool(fx.get("heal_primary", false))):
		var max_hp: float = manager.player.max_hp
		var used: float = ctx["healed"]
		var heal := minf(float(fx["heal"]), maxf(0.0, float(fx["heal_cap"]) - used))
		if heal > 0.0:
			ctx["healed"] = used + heal
			var restored: float = manager.player.heal(max_hp * heal, false)
			if restored > 0.0 and maria:
				MARIA.healing(manager.player)
			elif restored > 0.0 and ctx["visual_style"] in REINA_STYLES:
				# One pulse per impact even when a sweep restores HP from several enemies.
				var frame := Engine.get_process_frames()
				if int(ctx.get("last_heal_frame", -1)) != frame:
					ctx["last_heal_frame"] = frame
					REINA.healing(manager.player)
			elif restored > 0.0 and not bool(ctx.get("heal_vfx", false)):
				ctx["heal_vfx"] = true
				VFX.augment_ring(_world(), manager.player.global_position, 1.4, Color("#8affa5"), 0.33)


func _rapid_hit(target: BaseMonster, damage: float, ctx: Dictionary, final: bool) -> void:
	if _live(target) and target.global_position.distance_to(manager.player.global_position) <= float(ctx["reach"]) + 0.5:
		if final and ctx["visual_style"] in REINA_STYLES and ctx["branch"] != "focus":
			var point := target.global_position + Vector3.UP * 1.1
			REINA.play(_world(), point, ctx["direction"], REINA.Shape.DASH, Vector2(1.28, 1.7),
				_reina_color(ctx).lightened(0.18), 0.30, 1.04, 2.05)
		_damage(target, damage, ctx, {"primary": true, "final": final})


func _end_hit_effects(origin: Vector3, direction: Vector3, reach: float, target: BaseMonster, point: Vector3, ctx: Dictionary) -> void:
	var fx: Dictionary = ctx["fx"]
	var maria: bool = MARIA.COLORS.has(ctx["maria_visual"])
	var full := float(ctx["full_damage"])
	if fx.has("domino") and _live(target) and not _large(target):
		_domino(target, direction, int(fx["domino"]), {}, ctx)
	# Maria's dash checks route damage during movement and draws its ribbon at the front.
	if fx.has("trail") and not ctx.has("dash_route"):
		_trail(ctx["origin"], origin, ctx)
	if fx.has("leaps"):
		var visited := {}
		if is_instance_valid(target):
			visited[target.get_instance_id()] = true
		_burst(point, float(fx.get("leap_ring", 0.0)), _extra_damage(ctx, "leap_ring"), ctx)
		_chain_leap(point, int(fx["leaps"]) - 1, visited, ctx, false)
	if fx.has("repeat") and _live(target):
		_repeat_strike(target, int(fx["repeat"]) - 1, ctx)
	if fx.has("extra_final") and _live(target):
		_later(0.14, _rapid_hit.bind(target, full * float(fx["extra_final"]), ctx, true))
	if fx.has("zone_duration"):
		_zone(origin, reach * 0.5, ctx)
	if fx.has("blades"):
		_blades(origin, direction, reach, int(fx["blades"]), _extra_damage(ctx, "blades"), ctx, bool(fx.get("blade_return", false)), true)
	if fx.has("tornadoes"):
		_tornadoes(origin, direction, ctx)
	if fx.has("combo_blast"):
		_burst(point, fx["combo_blast"], _extra_damage(ctx, "combo_blast"), ctx)
		if fx.has("kill_dash") and is_instance_valid(target) and target.is_dead:
			_chain_leap(point, fx["kill_dash"], {target.get_instance_id(): true}, ctx, true)
	if fx.has("shield"):
		var amount: float = manager.player.max_hp * minf(0.25, fx["shield"])
		manager.player.grant_skill_shield(amount, fx["shield_time"])
		if not maria:
			VFX.augment_ring(_world(), manager.player.global_position, 1.75, Color("#91ffc9"), 0.70)
	manager.player.grant_augment_buff("guard", float(fx.get("post_guard", 0.0)), float(fx.get("post_guard_time", 0.0)))
	manager.player.grant_augment_buff("move", float(fx.get("move", 0.0)), float(fx.get("move_time", 0.0)))
	if fx.has("move_per_hit") and int(ctx.get("kick_hits", 0)) > 0:
		var stacks := mini(int(ctx["kick_hits"]), int(fx["move_cap"]))
		var duration := float(fx["move_time"])
		if bool(ctx.get("kick_kill", false)):
			duration += float(fx.get("move_extend", 0.0))
		manager.player.grant_augment_buff("move", stacks * float(fx["move_per_hit"]), duration)
		REINA.haste(manager.player, stacks, bool(ctx.get("kick_kill", false)) and fx.has("move_extend"))
	elif maria and fx.has("move"):
		REINA.haste(manager.player)
	if ctx["visual_style"] == "flying_kick" and fx.has("move"):
		REINA.haste(manager.player)
	if fx.has("post_immune_time") and not fx.has("immune"):
		manager.player.grant_augment_buff("immune", 1.0, fx["post_immune_time"])
		if ctx["visual_style"] in REINA_STYLES:
			MARIA.protection(manager.player, "Reina")
		elif not maria:
			VFX.augment_ring(_world(), manager.player.global_position, 1.4, ctx["color"], 0.35)
	if maria and (fx.has("shield") or fx.has("post_guard") or fx.has("post_immune_time")):
		MARIA.protection(manager.player)


func _burst(point: Vector3, radius: float, damage: float, ctx: Dictionary, inner := 0.0) -> void:
	if radius <= 0.0 or not _playing():
		return
	var effective_radius := radius * HITBOX_VISUAL_SCALE
	var effective_inner := inner * HITBOX_VISUAL_SCALE
	match str(ctx["visual_style"]):
		"knee_punch":
			if not bool(ctx.get("seen_combo_blast", false)):
				ctx["seen_combo_blast"] = true
				REINA.slam(_world(), manager.player, ctx["direction"], effective_radius,
					_reina_color(ctx).lightened(0.12), 0.72, 2.10, true, point)
			else:
				REINA.play(_world(), point + Vector3.UP * 0.10, Vector3.ZERO, REINA.Shape.SHOCK,
					Vector2.ONE * effective_radius, _reina_color(ctx), 0.60, 1.04, 1.92)
		"flying_kick":
			REINA.play(_world(), point + Vector3.UP * 0.08, Vector3.ZERO, REINA.Shape.SHOCK,
				Vector2.ONE * effective_radius, _reina_color(ctx).lightened(0.12), 0.68, 1.04, 2.04)
		"hurricane":
			REINA.play(_world(), point + Vector3.UP * 0.08, Vector3.ZERO, REINA.Shape.SPIN,
				Vector2.ONE * effective_radius, _reina_color(ctx), 0.25, 1.04, 1.48)
		_:
			if ctx["maria_visual"] in [MARIA.KICK, MARIA.SLAM]:
				var echo: bool = ctx["fx"].has("aftershock")
				MARIA.ground_pulse(_world(), point, effective_radius, effective_inner,
					Color("#ffcf75") if echo else _maria_color(ctx),
					1.94 + (float(ctx["fx"].get("aftershock", 0.0)) if echo else 0.0), 0.0, echo)
			else:
				VFX.augment_ring(_world(), point, effective_radius, ctx["color"], 0.36)
	for enemy in _near(point, effective_radius):
		if _flat(enemy.global_position - point).length() >= effective_inner:
			_damage(enemy, damage, ctx)


func _domino(enemy: BaseMonster, direction: Vector3, remaining: int, visited: Dictionary, ctx: Dictionary) -> void:
	if not _live(enemy) or _large(enemy):
		return
	var start := enemy.global_position
	visited[enemy.get_instance_id()] = true
	var distance := float(ctx["push"])
	if visited.size() > 1:
		distance *= float(ctx["fx"].get("domino_transfer", 1.0))
	enemy.apply_knockback(direction, distance, 0.22)
	if ctx["maria_visual"] == MARIA.KICK:
		MARIA.push_streak(enemy, direction, 0.22)
	_later(0.22, _domino_contact.bind(enemy, start, direction, remaining, visited, ctx))


func _domino_contact(enemy: BaseMonster, start: Vector3, direction: Vector3, remaining: int, visited: Dictionary, ctx: Dictionary) -> void:
	var end := enemy.global_position if is_instance_valid(enemy) else start
	var travel := _flat(end - start)
	var collision: BaseMonster
	var shortest := INF
	if travel.length() > 0.1:
		var contact_width_scale := SKILL_EFFECT_BASE.slot_width_scale({"skill_slot": str(ctx.get("slot", ""))})
		var contact_width := 0.90 * HITBOX_WIDTH_SCALE * contact_width_scale
		for candidate in _near(start, travel.length() + contact_width):
			if visited.has(candidate.get_instance_id()):
				continue
			var offset := _flat(candidate.global_position - start)
			if Geometry3D.get_closest_point_to_segment(offset, Vector3.ZERO, travel).distance_to(offset) <= contact_width and offset.length_squared() < shortest:
				collision = candidate
				shortest = offset.length_squared()
	if collision == null:
		if visited.size() > 1:
			_domino_finish(start, ctx)
		return
	var point := collision.global_position
	if ctx["maria_visual"] == MARIA.KICK:
		var force := float(ctx["fx"].get("domino_power", 1.0)) - 1.0
		MARIA.ground_pulse(_world(), point, 0.9, 0.0, _maria_color(ctx), 1.45, force)
	else:
		var visual_contact_width_scale := SKILL_EFFECT_BASE.slot_width_scale({"skill_slot": str(ctx.get("slot", ""))})
		VFX.augment_blade(_world(), start, point, 0.9 * visual_contact_width_scale, ctx["color"], 0.25)
	_damage(collision, _extra_damage(ctx, "domino") * float(ctx["fx"].get("domino_power", 1.0)), ctx, {"visual_bonus": float(ctx["fx"].get("domino_power", 1.0)) - 1.0})
	if remaining > 1 and _live(collision) and not _large(collision):
		_domino(collision, direction, remaining - 1, visited, ctx)
	else:
		_domino_finish(point, ctx)


func _domino_finish(point: Vector3, ctx: Dictionary) -> void:
	_burst(point, float(ctx["fx"].get("domino_blast", 0.0)), _extra_damage(ctx, "domino_blast"), ctx)
	_burst(point, float(ctx["fx"].get("domino_ring", 0.0)), _extra_damage(ctx, "domino_ring"), ctx)


func _echo(origin: Vector3, direction: Vector3, reach: float, width: float, damage: float, ctx: Dictionary) -> void:
	var fx: Dictionary = ctx["fx"]
	var scale := float(fx.get("echo_scale", 1.0))
	if fx.has("echo_waves"):
		_blades(origin, direction, reach * scale, int(fx["echo_waves"]), damage, ctx)
		return
	if ctx["maria_visual"] == MARIA.COMBO:
		MARIA.sweep(_world(), origin, direction, reach * scale, MARIA.RIFT_COLOR, 1.04)
	else:
		VFX.augment_blade(_world(), origin, origin + direction * reach * scale, width * scale, ctx["color"], 0.29)
	for enemy in _targets(origin, direction, "arc", reach * scale, width * scale, 1.04):
		_damage(enemy, damage, ctx)


func _blades(origin: Vector3, direction: Vector3, reach: float, count: int, damage: float, ctx: Dictionary, returns := false, cardinal := false) -> void:
	for i in range(count):
		var angle := TAU * i / count if cardinal else (float(i) - float(count - 1) * 0.5) * 0.44
		var end := origin + direction.rotated(Vector3.UP, angle) * reach
		_projectile(origin, end, damage, ctx)
		if returns:
			_later(0.30, _projectile.bind(end, origin, damage, ctx, true))


func _projectile(origin: Vector3, end: Vector3, damage: float, ctx: Dictionary, returning := false) -> void:
	var crescent: bool = ctx["visual_style"] == "crescent"
	var color: Color = ctx["color"]
	if crescent:
		color = _reina_color(ctx)
		if returning:
			color = color.lerp(Color("#a7e7ff"), 0.68)
	var maria_combo: bool = ctx["maria_visual"] == MARIA.COMBO
	if maria_combo:
		color = MARIA.RIFT_COLOR
	var projectile_width_scale := SKILL_EFFECT_BASE.slot_width_scale({"skill_slot": str(ctx.get("slot", ""))})
	_travel_blade(origin, end, 1.1 * projectile_width_scale, color, 0.30, crescent, maria_combo)
	var hit: Dictionary = {}
	for i in range(5):
		var start := origin.lerp(end, float(i) / 5.0)
		var stop := origin.lerp(end, float(i + 1) / 5.0)
		_later(0.06 * (i + 1), _projectile_segment.bind(start, stop, damage, ctx, hit))


func _projectile_segment(start: Vector3, end: Vector3, damage: float, ctx: Dictionary, hit: Dictionary, width := 1.1) -> void:
	var travel := _flat(end - start)
	var projectile_width_scale := SKILL_EFFECT_BASE.slot_width_scale({"skill_slot": str(ctx.get("slot", ""))})
	var effective_width := width * HITBOX_WIDTH_SCALE * projectile_width_scale
	for enemy in _near((start + end) * 0.5, travel.length() * 0.5 + effective_width):
		var id := enemy.get_instance_id()
		var offset := _flat(enemy.global_position - start)
		if not hit.has(id) and Geometry3D.get_closest_point_to_segment(offset, Vector3.ZERO, travel).distance_to(offset) <= effective_width:
			hit[id] = true
			_damage(enemy, damage, ctx, {"visual_bonus": float(ctx["fx"].get("trail", 0.0))})


func _trail(start: Vector3, end: Vector3, ctx: Dictionary) -> void:
	var travel := _flat(end - start)
	if travel.length() < 0.1:
		return
	var fx: Dictionary = ctx["fx"]
	var full := float(ctx["full_damage"])
	var maria: bool = ctx["maria_visual"] == MARIA.DASH
	var width := float(fx.get("trail_width", 1.1))
	var trail_width_scale := SKILL_EFFECT_BASE.slot_width_scale({"skill_slot": str(ctx.get("slot", ""))})
	var visual_width := width * trail_width_scale * HITBOX_VISUAL_SCALE
	if not maria:
		VFX.augment_blade(_world(), start, end, visual_width, ctx["color"], 0.35)
	if not ctx.has("dash_hits"):
		_projectile_segment(start, end, full * float(fx["trail"]), ctx, {}, width)
	if not fx.has("rift"):
		return
	var side := travel.normalized().cross(Vector3.UP)
	var lanes := int(fx.get("rift_lanes", 1))
	var radius := float(fx["rift"])
	var visual_radius := radius * trail_width_scale * HITBOX_VISUAL_SCALE
	for lane in range(lanes):
		var offset := side * (float(lane) - float(lanes - 1) * 0.5) * 1.6
		_later(fx["rift_delay"], _projectile_segment.bind(start + offset, end + offset, _extra_damage(ctx, "rift"), ctx, {}, radius))
		if maria:
			MARIA.line(_world(), start + offset, end + offset, visual_radius, MARIA.RIFT_COLOR, fx["rift_delay"], 1.10, true)
			_later(fx["rift_delay"], _maria_rift_burst.bind(start + offset, end + offset, visual_radius))
			continue
		VFX.augment_blade(_world(), start + offset, end + offset, visual_radius, Color("#cc9eff"), fx["rift_delay"])
		for i in range(3):
			var point := start.lerp(end, (float(i) + 0.5) / 3.0) + offset
			_later(fx["rift_delay"], _rift_flash.bind(point, visual_radius, ctx))


func _maria_rift_burst(start: Vector3, end: Vector3, radius: float) -> void:
	MARIA.line(_world(), start, end, radius, Color("#d094ff"), 0.48, 1.96, true)
	VFX.colored_spark(_world(), (start + end) * 0.5 + Vector3.UP * 0.44, MARIA.RIFT_COLOR, 1.52, 5)


func _rift_flash(point: Vector3, radius: float, ctx: Dictionary) -> void:
	VFX.augment_ring(_world(), point, radius, ctx["color"], 0.31)


func _zone(point: Vector3, radius: float, ctx: Dictionary) -> void:
	if _zones >= MAX_ZONES:
		return
	_zones += 1
	var fx: Dictionary = ctx["fx"]
	var ticks := int(fx["zone_duration"])
	var visual_radius := radius * HITBOX_VISUAL_SCALE
	if ctx["maria_visual"] == MARIA.SLAM:
		MARIA.ground_zone(_world(), point, visual_radius, float(ticks))
	else:
		VFX.augment_ring(_world(), point, visual_radius, Color("#de8f4c"), float(ticks))
	for tick in range(ticks):
		_later(float(tick + 1), _burst.bind(point, radius, _extra_damage(ctx, "zone"), ctx, 0.0))
	_later(float(ticks) + 0.01, func(): _zones = maxi(0, _zones - 1))
	var waves := int(fx.get("shockwaves", 0))
	for wave in range(waves):
		var inner := radius * (1.0 + wave * 0.25) if wave > 0 else radius * 0.55
		var outer := radius * (1.25 + wave * 0.25)
		_later(0.22 * (wave + 1), _burst.bind(point, outer, _extra_damage(ctx, "shockwave"), ctx, inner))
	if bool(fx.get("outer_blast", false)):
		_later(0.90, _rift_explode.bind(point, radius * 1.75, ctx))


func _rift_explode(point: Vector3, radius: float, ctx: Dictionary) -> void:
	var visual_radius := radius * HITBOX_VISUAL_SCALE
	if ctx["maria_visual"] != MARIA.SLAM:
		VFX.ground(_world(), point, visual_radius)
	_burst(point, radius, _extra_damage(ctx, "outer_blast"), ctx)


func _tornadoes(origin: Vector3, direction: Vector3, ctx: Dictionary) -> void:
	for angle in [-0.65, 0.65]:
		var end := origin + direction.rotated(Vector3.UP, angle) * 5.0
		var vortex := REINA.play(_world(), origin + Vector3.UP * 0.16, direction, REINA.Shape.SPIN,
			Vector2.ONE * 1.6, _reina_color(ctx).lightened(0.14), 1.2, 1.04, 1.92)
		vortex.create_tween().tween_property(vortex, "global_position", end + Vector3.UP * 0.16, 1.2)
		for tick in range(1, 5):
			_later(0.30 * tick, _burst.bind(origin.lerp(end, tick / 4.0), 1.6, _extra_damage(ctx, "tornado"), ctx, 0.0))


func _repeat_strike(target: BaseMonster, remaining: int, ctx: Dictionary) -> void:
	if remaining <= 0 or not _live(target):
		return
	if ctx["maria_visual"] == MARIA.DASH and ctx["fx"].get("follow_dash", false):
		_maria_repeat_dash(target, remaining, ctx)
		return
	if bool(ctx["fx"].get("follow_dash", false)):
		_dash_echo(target.global_position, ctx)
	_later(0.18, _repeat_contact.bind(target, remaining, ctx))


func _repeat_contact(target: BaseMonster, remaining: int, ctx: Dictionary) -> void:
	if not _live(target) or target.global_position.distance_to(manager.player.global_position) > float(ctx["reach"]) + 0.8:
		return
	_rapid_hit(target, float(ctx["full_damage"]) * float(ctx["fx"]["repeat_ratio"]), ctx, remaining == 1)
	_repeat_strike(target, remaining - 1, ctx)


func _maria_repeat_dash(target: BaseMonster, remaining: int, ctx: Dictionary) -> void:
	if not manager.is_augment_cast_current(ctx["cast_id"]):
		return
	var player := manager.player as PlayerCharacter
	var start := player.global_position
	var offset := _flat(target.global_position - start)
	var forward := offset.normalized() if offset.length_squared() > 0.01 else Vector3(ctx["direction"])
	var travel := offset - forward * 0.86
	# At contact range, sidestep around the locked target to make the follow-up readable.
	if offset.length() <= 1.65:
		travel += forward.cross(Vector3.UP) * (1.12 if remaining % 2 == 1 else -1.12)
	if player.start_skill_dash(travel, minf(travel.length(), 6.0), 0.14, true):
		MARIA.dash_wake(player, travel, 0.24)
	_later(0.18, _maria_repeat_contact.bind(target, remaining, ctx, start))


func _maria_repeat_contact(target: BaseMonster, remaining: int, ctx: Dictionary, start: Vector3) -> void:
	if not _live(target) or not manager.is_augment_cast_current(ctx["cast_id"]):
		return
	var position: Vector3 = manager.player.global_position
	if target.global_position.distance_to(position) > 2.25:
		return
	MARIA.line(_world(), start, position, 0.85, MARIA.FOCUS_COLOR, 0.34, 1.72)
	MARIA.focus_slash(_world(), position, target.global_position, remaining % 2 == 1, remaining == 1)
	_damage(target, float(ctx["full_damage"]) * float(ctx["fx"]["repeat_ratio"]), ctx,
		{"primary": true, "final": remaining == 1})
	if remaining == 1 and _live(target) and not _large(target):
		target.apply_knockback(target.global_position - position, float(ctx["push"]), float(ctx["push_time"]))
	_repeat_strike(target, remaining - 1, ctx)


func _dash_echo(point: Vector3, ctx: Dictionary) -> void:
	var start: Vector3 = manager.player.global_position
	var offset := _flat(point - start)
	var reina: bool = ctx["visual_style"] in REINA_STYLES
	var maria: bool = ctx["maria_visual"] == MARIA.DASH
	if not reina and not maria:
		_travel_blade(start, point, 1.3, ctx["color"], 0.16)
	if manager.is_augment_cast_current(ctx["cast_id"]):
		var started: bool = manager.player.start_skill_dash(offset, clampf(offset.length() - 0.85, 0.0, 6.0), 0.14, true)
		if started and reina:
			_reina_dash(ctx, offset)
		elif started and maria:
			MARIA.dash_front(manager.player, offset, 0.14)


func _chain_leap(point: Vector3, remaining: int, visited: Dictionary, ctx: Dictionary, on_kill: bool) -> void:
	if remaining <= 0 or not _playing():
		return
	var target := _closest(point, 5.0, visited)
	if target == null:
		return
	visited[target.get_instance_id()] = true
	_dash_echo(target.global_position, ctx)
	_later(0.18, _chain_contact.bind(target, remaining, visited, ctx, on_kill))


func _chain_contact(target: BaseMonster, remaining: int, visited: Dictionary, ctx: Dictionary, on_kill: bool) -> void:
	if not _live(target):
		return
	var point := target.global_position
	if point.distance_to(manager.player.global_position) > 2.8:
		return
	if on_kill:
		_combo_followup(target, point, remaining, visited, ctx, 0)
	else:
		_damage(target, _extra_damage(ctx, "leap"), ctx)
		_burst(point, float(ctx["fx"].get("leap_ring", 0.0)), _extra_damage(ctx, "leap_ring"), ctx)
		_chain_leap(point, remaining - 1, visited, ctx, false)


func _combo_followup(target: BaseMonster, point: Vector3, remaining: int, visited: Dictionary, ctx: Dictionary, beat: int) -> void:
	if _live(target):
		_damage(target, _extra_damage(ctx, "combo_hit"), ctx)
	if beat < 2 and _live(target):
		_later(0.08, _combo_followup.bind(target, point, remaining, visited, ctx, beat + 1))
		return
	if bool(ctx["fx"].get("repeat_blast", false)):
		_burst(point, ctx["fx"]["combo_blast"], _extra_damage(ctx, "combo_echo"), ctx)
	if is_instance_valid(target) and target.is_dead:
		_chain_leap(point, remaining - 1, visited, ctx, true)
