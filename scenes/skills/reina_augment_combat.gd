extends RefCounted

const STROKE := preload("res://scenes/skills/impact_stroke.gd")
const VISUAL := preload("res://scenes/skills/reina_skill_visual.gd")
const SPARK := preload("res://scenes/skills/sword_skill_visual.gd")
const SCALE := preload("res://scenes/skills/skill_effect_base.gd")
const INNER_RATIO := 0.42
const ICE := Color("#87dcff")
const VIOLET := Color("#b288ff")
const MINT := Color("#70ffe7")
const MAX_BLADES := 24
const KICK_CUE := 0.46
const KICK_SECTION := 0.54
const FINISHER_CHARGE_LEAD := 0.23
var combat: Node
var protected_cast: Dictionary = {}
var blades: Array[Dictionary] = []
var followup_pending := false
var _finisher_charge: Node3D


static func configure_animation(player: Node3D, definition: Dictionary, rate: float) -> float:
	var fx: Dictionary = definition["run_augment"]
	var times: PackedFloat32Array = definition.get("effect_sequence_delays", PackedFloat32Array())
	var weights: PackedFloat32Array = definition.get("effect_sequence_damage_ratios", PackedFloat32Array())
	var base := float(definition["base_dmg_ratio"])
	if fx.has("leaps") or fx.has("repeat"):
		definition["animation_duration"] = KICK_SECTION
	if fx.has("spin_hits") and times.size() == 4:
		var key := str(definition["animation_key"])
		var animation := player.get("model_animation_player") as AnimationPlayer
		var clips: Dictionary = player.get("model_clips")
		var clip := animation.get_animation(clips[key]) if animation != null and clips.has(key) else null
		var count := clampi(int(fx["spin_hits"]), 5, 8)
		var expanded := times.duplicate()
		if clip != null:
			var second_length := minf(clip.length, times[count - 5] + 0.10)
			for index in count - 4:
				expanded.append(clip.length + times[index])
			definition["animation_sequence"] = PackedStringArray([key, key])
			definition["animation_sections"] = PackedFloat32Array([clip.length, second_length])
			rate *= (clip.length + second_length) / clip.length
			rate *= 1.0 + (float(fx["spin_speed"]) - 1.0) * 0.24
		else:
			for index in count - 4:
				expanded.append(times[-1] + 0.14 * (index + 1))
		weights.resize(count)
		weights.fill(base * 0.25)
		definition["effect_sequence_delays"] = expanded
		definition["effect_sequence_damage_ratios"] = weights
	elif fx.has("rapid") and times.size() == 3:
		var count := clampi(int(fx["rapid"]), 1, 7)
		var added_punch := base * float(definition["augment_damage_ratios"]["rapid"])
		var expanded := PackedFloat32Array([times[0], times[1]])
		var ratios := PackedFloat32Array([weights[0], weights[1]])
		for index in count:
			expanded.append(lerpf(times[1], times[2], float(index + 1) / float(count + 1)))
			ratios.append(added_punch)
		expanded.append(times[2])
		ratios.append(weights[2])
		definition["effect_sequence_delays"] = expanded
		definition["effect_sequence_damage_ratios"] = ratios
	return rate


static func reach_for(definition: Dictionary, reach: float) -> float:
	var fx: Dictionary = definition.get("run_augment", {})
	var scale := SCALE.slot_hitbox_scale(definition)
	if fx.has("blades"):
		return float(fx["blade_reach"]) * scale + 0.9
	var impact_reach := maxf(reach * scale * float(fx.get("last_size", 1.0)), float(fx.get("combo_blast", 0.0)))
	return impact_reach + float(definition.get("dash_distance", 0.0))


func begin(ctx: Dictionary) -> void:
	var player := combat.manager.player as PlayerCharacter
	if player.is_skill_dashing():
		wake(player, ctx["direction"], 0.29, false)
	if ctx["fx"].has("immune"):
		protected_cast = ctx
		VISUAL.tracked(player, "ReinaFocusAura", Vector3.UP * 0.78, VISUAL.Shape.GUARD,
			Vector2.ONE * 0.96, ICE, 1.35, func() -> bool:
				return bool(player.augment_cast_protection.get("immune", false)) and not player.is_dead)


func blocked() -> void:
	if protected_cast.is_empty() or not combat._playing():
		return
	var ctx := protected_cast
	var fx: Dictionary = ctx["fx"]
	var player := combat.manager.player as PlayerCharacter
	if not player.augment_cast_protection.get("immune", false):
		return
	ctx["blocked"] = mini(int(fx.get("counter_cap", 4)), int(ctx.get("blocked", 0)) + 1)
	ctx["charge_return"] = minf(float(fx.get("evade_cap", 0.0)),
		float(ctx.get("charge_return", 0.0)) + float(fx.get("evade_charge", 0.0)))
	if not player.has_node("ReinaEvadeFlash"):
		var energy := float(ctx["blocked"]) * float(fx.get("counter_power", 0.0))
		var tint := ICE.lerp(Color("#ff7a48"), energy) if energy > 0.0 else Color("#ffdb6c") if fx.has("evade_charge") else ICE
		var flash := VISUAL.attached(player, Vector3.UP * 0.9, VISUAL.Shape.CHARGE,
			Vector2.ONE * (1.05 + energy), tint, 0.21, 1.7)
		flash.name = "ReinaEvadeFlash"


func finish(ctx: Dictionary) -> void:
	if ctx.has("followup_launch"):
		var launch: Dictionary = ctx["followup_launch"]
		ctx.erase("followup_launch")
		if launch.has("visited"):
			queue_kick(chain.bind(launch["point"], launch["count"], launch["visited"], ctx, false))
		else:
			queue_kick(repeat_kick.bind(launch["target"].get_ref(), launch["count"], ctx))
	if ctx["fx"].has("immune"):
		protected_cast = {}
	var charge := float(ctx.get("charge_return", 0.0))
	if charge > 0.0 and combat._playing():
		var before: float = combat.manager.get_ultimate_charge()
		combat.manager.add_augment_ultimate_charge(charge)
		var gained: float = combat.manager.get_ultimate_charge() - before
		if gained > 0.0:
			var pulse := VISUAL.attached(combat.manager.player, Vector3.UP * 0.42, VISUAL.Shape.CHARGE,
				Vector2.ONE * (1.0 + gained * 0.045), Color("#ffda64"), 0.45, 1.6)
			pulse.create_tween().tween_property(pulse, "position:y", 2.1, 0.39)


func impact(definition: Dictionary, ctx: Dictionary, intended: Node3D, direction: Vector3, beat: int, final: bool) -> void:
	var player := combat.manager.player as PlayerCharacter
	var origin := player.global_position
	var fx: Dictionary = ctx["fx"]
	var slot := str(ctx["slot"])
	var reach := float(definition["effect_range"]) * SCALE.slot_hitbox_scale(definition)
	var width := float(definition.get("reina_half_width", 1.0)) * SCALE.HITBOX_WIDTH_SCALE * SCALE.slot_width_scale(definition)
	var angle := (0.625 if slot == "q" else 1.04) * SCALE.slot_width_scale(definition)
	var amount := float(definition["resolved_damage"])
	var anchor := limb_anchor(player, slot, beat, final, direction,
		str(definition.get("motion_vfx", "")))
	var contact: Vector3 = anchor.call()
	if slot == "e" and fx.has("blades"):
		launch_blades(origin, contact, direction, anchor, ctx)
		return
	if final:
		reach *= float(fx.get("last_size", 1.0))
		amount *= 1.0 + float(fx.get("last_all", 0.0))
	var shape := str(definition["augment_shape"])
	if slot == "q" and final and fx.has("combo_blast"):
		ctx["finisher_impact"] = true
		_clear_finisher_charge()
		origin = Vector3(contact.x, player.global_position.y, contact.z)
		reach = float(fx["combo_blast"])
		shape = "circle"
		amount = float(ctx["full_damage"]) * float(fx["blast_power"])
	var victims: Array[BaseMonster] = combat._targets(origin, direction, shape, reach, width, angle)
	var focused := (slot == "r" and fx.has("repeat")) or (slot == "q" and fx.has("rapid"))
	var single_leap := slot == "r" and fx.has("leaps")
	var primary: BaseMonster = combat._primary(victims, intended, origin, focused or fx.has("armor"))
	var primary_landed := false
	if focused and slot == "q":
		var locked := ctx.get("locked") as BaseMonster
		if combat._live(locked) and victims.has(locked):
			primary = locked
		elif not combat._live(primary) and beat > 0:
			primary = combat._primary(combat._near(origin, minf(reach, 3.1)), null, origin, true)
		ctx["locked"] = primary
	var preceding := amount
	if slot == "q" and (beat == 0 or final):
		amount *= 1.0 + (float(fx.get("first_bonus", 0.0)) if beat == 0 else
			float(fx.get("finisher", 0.0)) + float(ctx.get("blocked", 0)) * float(fx.get("counter_power", 0.0))
			+ float(ctx.get("rapid_landed", 0)) * float(fx.get("rapid_finish", 0.0)))
	var force := maxf(0.0, amount / maxf(0.001, preceding) - 1.0)
	if final:
		force += float(fx.get("last_all", 0.0))
		if fx.has("combo_blast"):
			force += float(fx["blast_power"]) * 0.8
	if focused or single_leap:
		victims.clear()
		if combat._live(primary):
			victims.append(primary)
			VISUAL.limb_streak(combat._world(), anchor, primary.global_position + Vector3.UP * 0.74,
				(0.48 if final else 0.24) * (1.0 + force), VIOLET if final else ICE,
				0.18 if final else 0.075, 1.65 + force)
	else:
		draw_impact(combat._world(), slot, origin, contact, anchor, direction, reach, width, angle, ctx, beat, final, shape)
	for enemy in victims:
		if not combat._playing():
			break
		var main := enemy == primary
		var hit_amount := amount
		if final and slot == "q" and fx.has("inner_power") and combat._flat(enemy.global_position - origin).length() <= reach * INNER_RATIO:
			hit_amount += float(ctx["full_damage"]) * float(fx["inner_power"])
		if slot == "q" and final and main and combat._large(enemy):
			hit_amount *= 1.0 + float(fx.get("last_boss", 0.0))
		if main and fx.has("armor"):
			apply_weakness(enemy, ctx)
		var bonus := force + maxf(0.0, hit_amount / maxf(amount, 0.001) - 1.0)
		if strike(enemy, hit_amount, ctx, final, bonus):
			primary_landed = primary_landed or main
			if slot == "q" and beat >= 2 and not final:
				ctx["rapid_landed"] = int(ctx.get("rapid_landed", 0)) + 1
			if not combat._large(enemy) and combat._live(enemy):
				if final and fx.has("radial_push"):
					enemy.apply_knockback(enemy.global_position - origin, float(fx["radial_push"]), 0.20)
				elif slot == "r" and not fx.has("repeat") and not fx.has("leaps"):
					enemy.apply_knockback(direction, 0.85, 0.14)
	if slot == "q" and final and primary_landed and fx.has("rapid"):
		player.hold_reina_finisher_pose()
	if slot == "q" and beat == 1 and fx.has("combo_blast"):
		var impact_times: PackedFloat32Array = definition.get("effect_sequence_delays", PackedFloat32Array())
		if impact_times.size() > beat + 1:
			var gap := impact_times[-1] - impact_times[beat]
			var lead := minf(FINISHER_CHARGE_LEAD, gap)
			var rate := float(ctx["playback_rate"])
			if lead > 0.0:
				combat._later((gap - lead) / rate, charge_finisher.bind(ctx, lead / rate))
	if slot != "r" or not primary_landed or not is_instance_valid(primary):
		return
	if fx.has("leaps"):
		ctx["followup_launch"] = {"point": primary.global_position, "count": int(fx["leaps"]), "visited": {primary.get_instance_id(): true}}
		followup_pending = true
	elif fx.has("repeat"):
		ctx["followup_launch"] = {"target": weakref(primary), "count": int(fx["repeat"]) - 1}
		followup_pending = true
	elif fx.has("rebound"):
		rebound(player, direction, ctx)


func strike(enemy: BaseMonster, amount: float, ctx: Dictionary, final: bool, bonus := 0.0) -> bool:
	if not combat._playing() or not combat._live(enemy) or amount <= 0.0:
		return false
	var fx: Dictionary = ctx["fx"]
	var stacks: Dictionary = ctx.get_or_add("target_stacks", {})
	var id := enemy.get_instance_id()
	var count := int(stacks.get(id, 0))
	var cap := int(fx.get("stack_cap", 0))
	var chain_bonus := count * float(fx.get("stacks", 0.0)) + (float(fx.get("stack_final", 0.0)) if final and count >= 4 else 0.0)
	amount *= 1.0 + chain_bonus
	var slot := str(ctx["slot"])
	var armor_mark := enemy.get_augment_debuff("reina_mark")
	var marked_bonus := enemy.get_augment_debuff("reina_mark_qw") if slot in ["q", "w"] and armor_mark > 0.0 else 0.0
	var combo_mark := enemy.get_augment_debuff("reina_mark_combo") if armor_mark > 0.0 else 0.0
	if combo_mark > 0.0 and slot != "e":
		var count_status := enemy.get_augment_debuff("reina_mark_hits")
		if int(count_status) == 1:
			marked_bonus += combo_mark
		enemy.grant_augment_debuff("reina_mark_hits", "reina", minf(2, count_status + 1), 4.8)
	var player := combat.manager.player as PlayerCharacter
	var crit := randf() * 100.0 < player.stat_manager.crit_rate()
	var before := enemy.current_hp
	enemy.take_damage(amount * (1.0 + marked_bonus) * (1.5 if crit else 1.0), crit, ctx["skill_id"])
	if enemy.current_hp >= before:
		return false
	stacks[id] = mini(cap, count + 1)
	if final and not (slot == "r" and (fx.has("repeat") or fx.has("leaps"))) and not ctx.get("impact_shake", false):
		ctx["impact_shake"] = true
		var camera := player.get_viewport().get_camera_3d()
		if camera != null and camera.has_method("shake"):
			camera.call("shake", 0.14 if slot == "q" else 0.045, 0.11)
	var beat_frame := Engine.get_physics_frames()
	var first_contact := int(ctx.get("spark_frame", -1)) != beat_frame
	if int(ctx["sparks"]) < 16 or (first_contact and (final or chain_bonus > 0.0 or marked_bonus > 0.0)):
		ctx["spark_frame"] = beat_frame
		ctx["sparks"] += 1
		var tint := Color("#ffdf66") if marked_bonus > 0.0 else (VIOLET if final else ICE)
		var accent := -1
		if fx.has("rapid") and not final:
			accent = STROKE.Form.PUNCH
		elif fx.has("repeat") or fx.has("leaps"):
			accent = STROKE.Form.KICK
		STROKE.hit(combat._world(), enemy.global_position + Vector3.UP * 0.80,
			tint, final, false, bonus + chain_bonus + marked_bonus, accent, int(ctx["sparks"]))
	if fx.has("heal") and combat._playing():
		var rate := float(fx["heal"]) + (float(fx.get("low_hp_heal", 0.0)) if player.current_hp < player.max_hp * 0.3 else 0.0)
		var cap_hp := player.max_hp * float(fx["heal_cap"])
		var restored := player.heal(minf(player.max_hp * rate, maxf(0.0, cap_hp - float(ctx["healed"]))), false)
		ctx["healed"] += restored
		if restored > 0.0 and int(ctx.get("heal_frame", -1)) != beat_frame:
			ctx["heal_frame"] = beat_frame
			var mote := VISUAL.play(combat._world(), enemy.global_position + Vector3.UP * 0.6, Vector3.ZERO,
				VISUAL.Shape.MARK, Vector2.ONE * (0.18 + rate * 25.0), Color("#ff537e"), 0.27, 1.04, 1.35)
			mote.create_tween().tween_property(mote, "global_position", player.global_position + Vector3.UP * 0.9, 0.22)
			VISUAL.healing(player, 0.72 + 38.0 * rate + 3.0 * float(ctx["healed"]) / player.max_hp)
	return true


func apply_weakness(enemy: BaseMonster, ctx: Dictionary) -> void:
	var fx: Dictionary = ctx["fx"]
	var duration := float(fx["armor_time"])
	var source := str(ctx["skill_id"])
	enemy.grant_augment_debuff("armor", source, float(fx["armor"]), duration)
	enemy.grant_augment_debuff("reina_mark", source, 1.0, duration)
	enemy.grant_augment_debuff("reina_mark_combo", source, float(fx.get("mark_combo", 0.0)), duration)
	enemy.grant_augment_debuff("reina_mark_qw", source, float(fx.get("mark_qw", 0.0)), duration)
	if fx.has("mark_combo"):
		enemy.augment_debuffs.erase("reina_mark_hits")
	if fx.has("slow"):
		enemy.grant_augment_debuff("slow", source, float(fx["slow"]) * (0.35 if combat._large(enemy) else 1.0), float(fx["slow_time"]))
	if not combat._large(enemy):
		enemy.grant_augment_debuff("stun", source, 1.0, float(fx.get("stun", 0.0)))
	var tint := Color("#ffda68") if fx.has("mark_qw") else (Color("#ff789b") if fx.has("mark_combo") else VIOLET)
	VISUAL.tracked(enemy, "ReinaWeakPoint", Vector3.UP * 0.40, VISUAL.Shape.MARK, Vector2.ONE * 0.88,
		tint, 1.4, func() -> bool: return not enemy.is_dead and enemy.get_augment_debuff("reina_mark") > 0.0)
	var slow := enemy.get_augment_debuff("slow")
	if slow > 0.0:
		VISUAL.tracked(enemy, "ReinaSlow", Vector3.UP * 0.11, VISUAL.Shape.BIND,
			Vector2.ONE * (0.75 + slow), ICE, 1.4,
			func() -> bool: return not enemy.is_dead and enemy.get_augment_debuff("slow") > 0.0)
	if enemy.get_augment_debuff("stun") > 0.0:
		VISUAL.tracked(enemy, "ReinaStun", Vector3.UP * 1.92, VISUAL.Shape.STUN,
			Vector2.ONE * 0.61, Color("#ffd257"), 1.5,
			func() -> bool: return not enemy.is_dead and enemy.get_augment_debuff("stun") > 0.0)


func queue_kick(action: Callable) -> void:
	# Advance after the old clip's finish handler has cleared its action state.
	var player := combat.manager.player as PlayerCharacter
	player.set_skill_movement_locked(true)
	if player.camera_node != null and player.camera_node.has_method("set_ultimate_zoom"):
		player.camera_node.set_ultimate_zoom(true)
	followup_pending = combat._later(0.0, func() -> void:
		followup_pending = false
		action.call()
		if not player.is_skill_animation_busy():
			player.set_skill_movement_locked(false)
			if player.camera_node != null and player.camera_node.has_method("set_ultimate_zoom"):
				player.camera_node.set_ultimate_zoom(false))


func chain(point: Vector3, remaining: int, visited: Dictionary, ctx: Dictionary, extended: bool) -> void:
	if remaining <= 0 or not current(ctx):
		return
	var fx: Dictionary = ctx["fx"]
	var player := combat.manager.player as PlayerCharacter
	var target: BaseMonster
	var score := INF
	var search := float(fx.get("hunt_range", 4.6))
	var space := player.get_world_3d().direct_space_state
	var start := player.global_position + Vector3.UP * 0.64
	var path := PhysicsRayQueryParameters3D.create(start, start, 32)
	for enemy: BaseMonster in combat._near(point, search):
		if visited.has(enemy.get_instance_id()) or combat._flat(enemy.global_position - player.global_position).length() > search:
			continue
		path.to = start + combat._flat(enemy.global_position - player.global_position)
		if start.distance_squared_to(path.to) > 0.06 and not space.intersect_ray(path).is_empty():
			continue
		var cost := enemy.global_position.distance_squared_to(point)
		if fx.has("hunt_range"):
			cost = enemy.current_hp / maxf(1.0, enemy.max_hp) * 100.0 + cost * 0.02
		if cost < score:
			target = enemy
			score = cost
	if target == null:
		return
	visited[target.get_instance_id()] = true
	var travel: Vector3 = combat._flat(target.global_position - player.global_position)
	# Leave enough horizontal motion for nearby targets in a crowded pack.
	var direction := travel.normalized() if not travel.is_zero_approx() else Vector3(ctx["direction"])
	var distance := maxf(0.55, travel.length() - 0.76)
	var duration := float(fx.get("leap_time", 0.19)) + 0.12
	ctx["chain_extra"] = false
	play_followup_kick(direction, distance, duration, ctx,
		chain_contact.bind(target, remaining, ctx, extended),
		func() -> void:
			var extra := bool(ctx.get("chain_extra", false))
			var next_point := player.global_position
			if combat._live(target) and player.global_position.distance_to(target.global_position) <= 2.65:
				next_point = target.global_position
			queue_kick(chain.bind(next_point, remaining - 1 + int(extra), visited, ctx, extended or extra)))


func chain_contact(_beat: int, enemy: BaseMonster, remaining: int, ctx: Dictionary, extended: bool) -> void:
	ctx["chain_extra"] = false
	if not current(ctx) or not combat._live(enemy):
		return
	var player := combat.manager.player as PlayerCharacter
	var point := enemy.global_position
	if player.global_position.distance_to(point) > 2.65:
		return
	var applied := strike(enemy, combat._extra_damage(ctx, "leap"), ctx, remaining == 1)
	var extra: bool = applied and enemy.is_dead and ctx["fx"].has("hunt_extend") and not extended
	ctx["chain_extra"] = extra
	var heading := (point - player.global_position).slide(Vector3.UP).normalized()
	if applied:
		_kick_jet(ctx, point, heading, remaining == 1 and not extra)
		combat.manager.play_reina_followup_sound("r", int(ctx.get("followup_hits", 0)))
		ctx["followup_hits"] = int(ctx.get("followup_hits", 0)) + 1


func repeat_kick(enemy: BaseMonster, remaining: int, ctx: Dictionary) -> void:
	if remaining < 1 or not current(ctx) or not combat._live(enemy):
		return
	var player := combat.manager.player as PlayerCharacter
	var offset: Vector3 = combat._flat(enemy.global_position - player.global_position)
	if offset.length() > 4.25:
		return
	var heading := offset.normalized() if not offset.is_zero_approx() else Vector3(ctx["direction"])
	play_followup_kick(heading, minf(1.5, maxf(0.0, offset.length() - 0.92)), 0.26, ctx,
		repeat_contact.bind(enemy, remaining, ctx),
		func() -> void: queue_kick(repeat_kick.bind(enemy, remaining - 1, ctx)))


func play_followup_kick(direction: Vector3, distance: float, duration: float, ctx: Dictionary,
		on_impact: Callable, on_finished: Callable) -> void:
	var player := combat.manager.player as PlayerCharacter
	var rate := KICK_SECTION / duration
	var setup := {"animation_key": "FlyingKick", "animation_duration": KICK_SECTION}
	if not player.play_skill_animation("r", ctx["skill_id"], PackedFloat32Array([KICK_CUE]),
			on_impact, rate, direction, setup, true, on_finished):
		return
	# The preceding R clip clears zoom when its movement lock ends.
	if player.camera_node != null and player.camera_node.has_method("set_ultimate_zoom"):
		player.camera_node.set_ultimate_zoom(true)
	followup_pending = true
	ctx["kick_start"] = player.global_position
	var travel_time := KICK_CUE / rate
	if distance > 0.0 and player.start_skill_dash(direction, distance, travel_time, true, 0.18, false, ctx["fx"].has("leaps")):
		wake(player, direction, duration, false)


func repeat_contact(_beat: int, enemy: BaseMonster, remaining: int, ctx: Dictionary) -> void:
	if not current(ctx) or not combat._live(enemy):
		return
	var player := combat.manager.player as PlayerCharacter
	var offset := (enemy.global_position - player.global_position).slide(Vector3.UP)
	if offset.length() > 4.25:
		return
	var fx: Dictionary = ctx["fx"]
	var final := remaining == 1
	var bonus := float(fx.get("finisher", 0.0)) if final else 0.0
	if final and combat._large(enemy):
		bonus += float(fx.get("last_boss", 0.0))
	var point := enemy.global_position
	var applied := strike(enemy, float(ctx["full_damage"]) * float(fx["repeat_ratio"]) * (1.0 + bonus), ctx, final, bonus + float(fx["repeat_ratio"]) * 0.5)
	if applied:
		_kick_jet(ctx, point, offset.normalized(), final)
		combat.manager.play_reina_followup_sound("r", int(fx["repeat"]) - remaining - 1)
	if applied and final and not combat._large(enemy) and combat._live(enemy) and fx.has("last_lift"):
		enemy.augment_launch_speed = sqrt(2.0 * 19.6 * float(fx["last_lift"]))


func rebound(player: PlayerCharacter, direction: Vector3, ctx: Dictionary) -> void:
	var length := float(ctx["fx"]["rebound"])
	var destination := player.global_position - direction * length
	var close: Array[BaseMonster] = combat._near(destination, 1.45)
	var stage := combat._world() as Node3D
	if not close.is_empty() or player.test_move(player.global_transform, -direction * length):
		return
	if stage.has_method("constrain_boss_arena_position") and not Vector3(stage.call("constrain_boss_arena_position", destination)).is_equal_approx(destination):
		return
	if player.start_skill_dash(-direction, length, 0.19, true, 0.16, true):
		if ctx["fx"].has("rebound_immune"):
			player.grant_augment_buff("immune", 1.0, 0.19)
			VISUAL.tracked(player, "ReinaReboundGuard", Vector3.UP * 0.22, VISUAL.Shape.SHIELD,
				Vector2.ONE * 1.23, ICE, 1.35, func() -> bool: return player.get_augment_buff("immune") > 0.0)
		wake(player, -direction, 0.24, true)
		followup_pending = combat._later(0.20, func() -> void: followup_pending = false)


func current(ctx: Dictionary) -> bool:
	return combat._playing() and combat.manager.is_augment_cast_current(ctx["cast_id"])


func wake(player: PlayerCharacter, direction: Vector3, duration: float, reverse: bool) -> void:
	# Do not leave a directional footprint behind the kick. Keep the feedback
	# attached under Reina's feet as a short, sky-blue circular contact ring.
	var ring_color := Color("#8deaff") if not reverse else Color("#a8eaff")
	VISUAL.attached(player, Vector3.UP * 0.07, VISUAL.Shape.CONTACT,
		Vector2.ONE * 0.82, ring_color, duration, 1.45)


func _kick_jet(ctx: Dictionary, point: Vector3, heading: Vector3, final: bool) -> void:
	if final:
		var camera: Camera3D = combat._world().get_viewport().get_camera_3d()
		if camera != null and camera.has_method("shake"):
			camera.call("shake", 0.07, 0.11)
	var start: Vector3 = ctx["kick_start"]
	var path := (point - start).slide(Vector3.UP)
	if path.length() < 0.65:
		path = heading * 0.65
	var fx: Dictionary = ctx["fx"]
	var tint := VIOLET if final else ICE
	if fx.has("hunt_range"):
		tint = Color("#ffca69") if ctx.get("chain_extra", false) else MINT
	if final and fx.has("last_lift"):
		tint = Color("#ff86af")
	var duration := float(fx.get("leap_time", 0.19)) + 0.035
	STROKE.play(combat._world(), point - path + Vector3.UP * 0.81, path, STROKE.Form.JET,
		path.length(), 0.76, 0.0, tint, duration, 0, final, ctx["visual_tier"], 0.0, float(fx.get("repeat_ratio", 0.0)))


func charge_finisher(ctx: Dictionary, duration: float) -> void:
	if not current(ctx) or ctx.get("finisher_impact", false):
		return
	var player := combat.manager.player as PlayerCharacter
	var anchor := limb_anchor(player, "q", 2, true, ctx["direction"], str(ctx["visual_style"]))
	# The impact callback retires the effect. Extra lifetime covers a frame
	# boundary between the combat scheduler and the animation player.
	_finisher_charge = VISUAL.on_limb(combat._world(), anchor, ctx["direction"], VISUAL.Shape.CHARGE,
		Vector2.ONE * (0.55 + float(ctx["fx"]["blast_power"])), ICE, duration + 0.08, 1.8)
	_finisher_charge.name = "ReinaFinisherCharge"
	_finisher_charge.create_tween().tween_property(_finisher_charge, "scale", Vector3.ONE * 0.4, duration)


func _clear_finisher_charge() -> void:
	if is_instance_valid(_finisher_charge):
		_finisher_charge.hide()
		_finisher_charge.queue_free()
	_finisher_charge = null


static func limb_anchor(player: PlayerCharacter, slot: String, beat: int, final: bool, direction: Vector3,
		motion_style := "") -> Callable:
	var model := player.character_model
	var rigs := model.find_children("*", "Skeleton3D", true, false) if is_instance_valid(model) else []
	var rig := rigs[0] as Skeleton3D if not rigs.is_empty() else null
	var fallback := player.global_position + direction * 0.68 + Vector3.UP * 0.85
	if rig == null:
		return func() -> Vector3: return fallback
	var bone_name := "ball_r"
	var tip := -1
	# The inside crescent finisher mixes calf and fists; the flying kick always
	# reads from the kicking foot so its card VFX and charge orb follow the limb.
	var hand_mix := motion_style == "knee_punch" \
		or (motion_style == "crescent_finisher" and beat >= 2 and not final)
	if slot == "w":
		bone_name = "ball_l"
	elif hand_mix:
		bone_name = "calf_r" if beat == 0 else ("hand_l" if final or beat % 2 == 0 else "hand_r")
		if beat != 0:
			tip = rig.find_bone("middle_01_l" if bone_name == "hand_l" else "middle_01_r")
	var bone := rig.find_bone(bone_name)
	if bone < 0:
		bone = rig.find_bone("foot_l" if slot == "w" else "foot_r") if not hand_mix else -1
	return func() -> Vector3:
		if not is_instance_valid(rig) or bone < 0:
			return fallback
		var point := rig.get_bone_global_pose(bone).origin
		if tip >= 0:
			point = point.lerp(rig.get_bone_global_pose(tip).origin, 0.72)
		return rig.to_global(point)


static func draw_impact(world: Node3D, slot: String, origin: Vector3, contact: Vector3, anchor: Callable,
		facing: Vector3, reach: float, width: float, angle: float, ctx: Dictionary,
		beat: int, final: bool, shape: String) -> void:
	var tier := int(ctx["visual_tier"])
	var fx: Dictionary = ctx["fx"]
	var center := Vector3(origin.x, maxf(origin.y + 0.68, contact.y), origin.z)
	match slot:
		"q":
			limb_flash(world, anchor, facing, ICE, 0.54 if final else 0.34, 0.12, "ReinaPunchFlash")
			var form := STROKE.Form.BLAST if shape == "circle" else STROKE.Form.BURST
			var force := float(ctx.get("blocked", 0)) * float(fx.get("counter_power", 0.0)) if final else 0.0
			if shape == "circle":
				force += float(fx.get("blast_power", 0.0)) + float(fx.get("inner_power", 0.0)) * 0.4
			var tint := VIOLET if final else ICE
			if fx.has("immune"):
				tint = Color("#89edff").lerp(Color("#ff964a"), minf(1.0, force))
			STROKE.play(world, center, facing, form, reach, width, angle,
				tint, 0.41 if final else 0.15, beat, final, tier, 0.0, force,
				1.0 if final and fx.has("radial_push") else 0.0,
				INNER_RATIO if final and fx.has("inner_power") else 0.0)
		"w":
			var tint := VIOLET if final and tier > 0 else ICE
			if fx.has("heal"):
				tint = Color("#ff9ecb").lerp(Color("#e6194d"), float(fx["heal"]) * 85.0)
			elif fx.has("rooted"):
				tint = Color("#36ffda") if not final else Color("#91fafa")
			var force := float(fx.get("spin_speed", 1.0)) - 1.0
			if final:
				force += float(fx.get("last_all", 0.0))
			var flow := 1.0 if final and fx.has("radial_push") else -float(fx.get("heal", 0.0)) * 90.0
			var duration := 0.32 / maxf(1.0, float(ctx["playback_rate"]))
			STROKE.play(world, center, facing, STROKE.Form.CYCLONE, reach, width, angle,
				tint, duration, beat, final, tier, 0.0, force, flow)
		"e":
			var tint := VIOLET if fx.has("armor") else MINT
			center.y = lerpf(origin.y + 0.91, center.y, 0.34)
			STROKE.play(world, center, facing, STROKE.Form.SICKLE, reach, width, angle, tint, 0.32, beat, final, tier)
			limb_flash(world, anchor, facing, tint, 0.52, 0.14, "ReinaFootFlash")
		"r":
			var speed := float(fx.get("dash_time_scale", 1.0))
			STROKE.play(world, center, facing, STROKE.Form.JET, reach, width, angle,
				MINT if fx.has("dash_scale") else ICE, 0.24 * speed, beat, final, tier, 0.0,
				float(fx.get("dash_scale", 1.0)) - 1.0)


static func limb_flash(host: Node3D, anchor: Callable, facing: Vector3, color: Color, size: float,
		duration: float, node_name: String) -> void:
	var flash := VISUAL.on_limb(host, anchor, facing, VISUAL.Shape.CONTACT, Vector2.ONE * size, color, duration, 1.85)
	flash.name = node_name


func launch_blades(origin: Vector3, point: Vector3, direction: Vector3, anchor: Callable, ctx: Dictionary) -> void:
	var fx: Dictionary = ctx["fx"]
	var count := int(fx["blades"])
	var width := 0.74 * SCALE.HITBOX_WIDTH_SCALE * SCALE.Q_E_WIDTH_SCALE
	var distance := float(fx["blade_reach"]) * SCALE.NON_W_HITBOX_SCALE
	var spread := float(fx.get("fan_angle", 0.0))
	var world: Node3D = combat._world()
	var hits := {}
	while blades.size() + count > MAX_BLADES:
		remove_blade(0)
	# Inside Crescent crosses the body high and off-center. Bend the first
	# part of the wind into the aimed lane so it can reach close targets too.
	var lead := clampf((point - origin).dot(direction), 0.0, 0.85)
	var lane_origin := origin + direction * lead + Vector3.UP * 1.08
	limb_flash(world, anchor, direction, MINT, 0.62, 0.15, "ReinaFootFlash")
	SPARK.colored_spark(world, point, MINT, 1.4, 5)
	for index in count:
		var ratio := 0.0 if count == 1 else float(index) / float(count - 1) * 2.0 - 1.0
		var aim := direction.rotated(Vector3.UP, ratio * spread)
		var mesh := MeshInstance3D.new()
		mesh.name = "ReinaWindBlade"
		mesh.mesh = SPARK.augment_crescent_mesh()
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.top_level = true
		var material := ShaderMaterial.new()
		material.shader = SPARK.RIBBON_SHADER
		material.set_shader_parameter("flow_map", SPARK.FLOW_MAP)
		material.set_shader_parameter("core_color", Color("#f2fcff"))
		var central := ratio == 0.0 and fx.has("central_power")
		var tint := Color("#ffce6a") if central else (VIOLET if fx.has("converge") else MINT)
		material.set_shader_parameter("edge_color", tint)
		material.set_shader_parameter("clear_edge", 1.0)
		material.set_shader_parameter("intensity", 0.56 + float(fx["blade_power"]) * (0.44 if central else 0.37))
		mesh.material_override = material
		world.add_child(mesh, true)
		mesh.global_position = point
		mesh.rotation.y = atan2(-aim.x, -aim.z)
		mesh.scale = Vector3(width * 0.44, 0.46, 0.38)
		blades.append({
			"mesh": mesh, "origin": point, "lane_origin": lane_origin, "facing": direction, "heading": aim, "length": distance,
			"age": 0.0, "duration": distance / float(fx["blade_speed"]), "position": point, "width": width,
			"damage": float(ctx["full_damage"]) * float(fx["blade_power"]) * (float(fx.get("central_power", 1.0)) if ratio == 0.0 else 1.0),
			"returning": false, "hits": {}, "shared_hits": hits, "ctx": ctx, "release_anchor": anchor
		})


func advance(delta: float) -> void:
	for index in range(blades.size() - 1, -1, -1):
		var blade := blades[index]
		var mesh := blade["mesh"] as MeshInstance3D
		if not combat._playing() or not is_instance_valid(mesh):
			remove_blade(index)
			continue
		var ctx: Dictionary = blade["ctx"]
		var fx: Dictionary = ctx["fx"]
		blade["age"] += delta
		var progress := minf(1.0, float(blade["age"]) / float(blade["duration"]))
		var returning := bool(blade["returning"])
		var ratio := 1.0 - progress if returning else progress
		var heading: Vector3 = blade["heading"]
		var facing: Vector3 = blade["facing"]
		var travel_distance := float(blade["length"]) * ratio
		var settle := 1.0 - pow(1.0 - minf(1.0, travel_distance / 2.1), 2.0)
		var lane: Vector3 = Vector3(blade["origin"]).lerp(blade["lane_origin"], settle)
		var position := lane + heading * travel_distance
		var open := 1.0
		if not returning and float(blade["age"]) < 0.10:
			open = smoothstep(0.0, 0.10, float(blade["age"]))
			var foot: Vector3 = blade["release_anchor"].call()
			position += (foot - Vector3(blade["origin"])) * (1.0 - open)
		if fx.has("converge"):
			var gain := smoothstep(0.42, 0.96, ratio)
			position = position.lerp(lane + facing * travel_distance, gain)
		var start: Vector3 = blade["position"]
		var travel := (position - start).slide(Vector3.UP)
		var width := float(blade["width"]) * lerpf(0.44, 1.0, open)
		mesh.scale = Vector3(width, lerpf(0.46, 0.82, open), lerpf(0.38, 0.82, open))
		var contacts: Array[BaseMonster] = []
		var piercing := not fx.has("fan_angle")
		var nearest: BaseMonster
		var nearest_fraction := INF
		if not travel.is_zero_approx():
			var midpoint := start.lerp(position, 0.5) - Vector3.UP * 0.75
			for enemy: BaseMonster in combat._near(midpoint, travel.length() * 0.5 + width):
				if blade["hits"].has(enemy.get_instance_id()):
					continue
				var offset: Vector3 = combat._flat(enemy.global_position - start)
				if Geometry3D.get_closest_point_to_segment(offset, Vector3.ZERO, travel).distance_to(offset) > width:
					continue
				if piercing:
					contacts.append(enemy)
				else:
					var along := offset.dot(travel.normalized())
					if along < nearest_fraction:
						nearest = enemy
						nearest_fraction = along
			if nearest != null:
				contacts.append(nearest)
		for enemy in contacts:
			var id := enemy.get_instance_id()
			blade["hits"][id] = true
			var previous := int(blade["shared_hits"].get(id, 0))
			if piercing or previous == 0 or (fx.has("converge") and previous < 3):
				blade["shared_hits"][id] = previous + 1
				var damage := float(blade["damage"])
				if returning:
					damage *= float(fx["return_power"])
				elif not piercing and previous > 0:
					damage *= 0.35
				var weight := damage / maxf(0.01, float(ctx["full_damage"]))
				strike(enemy, damage, ctx, false, weight * 0.53)
		if nearest != null:
			remove_blade(index)
			continue
		blade["position"] = position
		mesh.global_position = position
		if not travel.is_zero_approx():
			mesh.rotation.y = atan2(-travel.x, -travel.z)
		mesh.material_override.set_shader_parameter("phase", progress * 0.55)
		if progress < 1.0:
			continue
		if fx.has("blade_return") and not returning:
			blade["returning"] = true
			blade["age"] = 0.0
			blade["hits"] = {}
			blade["width"] = width * float(fx.get("return_width", 1.0))
			mesh.scale.x = blade["width"]
			mesh.material_override.set_shader_parameter("edge_color", VIOLET)
			mesh.material_override.set_shader_parameter("intensity", minf(1.0, 0.4 + float(fx["return_power"]) * 0.7))
		else:
			remove_blade(index)


func remove_blade(index: int) -> void:
	var mesh := blades[index]["mesh"] as MeshInstance3D
	if is_instance_valid(mesh):
		mesh.queue_free()
	blades.remove_at(index)


func clear() -> void:
	_clear_finisher_charge()
	protected_cast = {}
	followup_pending = false
	for index in range(blades.size() - 1, -1, -1):
		remove_blade(index)
