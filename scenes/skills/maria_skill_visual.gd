extends RefCounted
## Presentation for Maria's four SkillData profiles. Shapes never apply damage.

const STROKE := preload("res://scenes/skills/impact_stroke.gd")
const DEBRIS := preload("res://scenes/skills/skill_impact_debris.gd")
const SHAPES := preload("res://scenes/skills/reina_skill_visual.gd")
const SWORD := preload("res://scenes/skills/sword_skill_visual.gd")
const KICK := "maria_kick"
const COMBO := "maria_combo"
const DASH := "maria_dash"
const SLAM := "maria_slam"
const COLORS := {
	KICK: Color("#ffc16b"), COMBO: Color("#ffbd51"),
	DASH: Color("#50caff"), SLAM: Color("#ff812d")
}
const FOOTPRINTS := {KICK: "sword_impact", COMBO: "sword_combo", DASH: "sword_cut", SLAM: "ground_impact"}
const RIFT_COLOR := Color("#c69aff")
const FOCUS_COLOR := Color("#66c9ff")
const GUARD_COLOR := Color("#68f0a8")
const IMMUNE_COLOR := Color("#d0faff")
const FOOTPRINT_SHADER := preload("res://scenes/skills/maria_footprint.gdshader")
enum Footprint { LINE, ARC, CIRCLE }
static var _footprint_quad: QuadMesh


static func projectile(host: Node3D, profile: String, beat: int, width: float, duration: float) -> void:
	match profile:
		KICK:
			SHAPES.attached(host, Vector3(0.0, 0.10, -0.16), SHAPES.Shape.DASH,
				Vector2(maxf(width, 1.05), 1.82), COLORS[KICK], duration, 1.84)
		COMBO:
			SWORD.wave(host, "sword_combo", beat, Vector3(maxf(width * 0.72, 0.90), 0.85, 1.0), duration, true)
		DASH:
			SWORD.wave(host, "sword_cut", beat, Vector3(maxf(width * 0.72, 0.72), 0.78, 1.0), duration, true)


static func impact(host: Node3D, caster: Node3D, origin: Vector3, direction: Vector3,
		style: String, reach: float, width: float, angle: float, tint: Color,
		beat: int, final: bool, speed: float, tier: int, fx := {}) -> void:
	contact(host, caster, origin, direction, style, tint, 1.0 + 0.12 * tier)
	match style:
		KICK, DASH:
			var form := STROKE.Form.RAM if style == KICK else STROKE.Form.THRUST
			var height := 0.68 if style == KICK else 0.48
			var stroke_tint := COLORS[DASH] if style == DASH else tint
			STROKE.play(host, origin + Vector3.UP * height, direction, form, reach, width,
				angle, stroke_tint, 0.29, beat, true, tier, 0.0, float(fx.get("finisher", 0.0)))
		COMBO:
			sweep(host, origin, direction, reach, tint, angle, beat, final, speed, tier, fx)
		SLAM:
			ground_pulse(host, origin, reach, 0.0, tint, 1.8 + tier * 0.14, float(fx.get("quake_damage", 0.0)))


static func sweep(host: Node3D, point: Vector3, direction: Vector3, reach: float,
		tint: Color, angle: float, beat := 0, final := false, speed := 1.0, tier := 0, fx := {}) -> void:
	var duration := (0.38 if final else 0.26) / maxf(1.0, speed)
	STROKE.play(host, point + Vector3.UP * 0.73, direction, STROKE.Form.CUT,
		reach, 0.0, angle, tint, duration, beat, final, tier, 0.0,
		float(fx.get("finisher", 0.0)) if final else 0.0, -float(fx.get("lifesteal", 0.0)) * 8.0)


static func _footprint(host: Node3D, point: Vector3, direction: Vector3, extent: Vector2,
		shape: Footprint, tint: Color, duration: float, shape_param := 0.0, beat := 0) -> void:
	if _footprint_quad == null:
		_footprint_quad = QuadMesh.new()
		_footprint_quad.size = Vector2(2, 2)
	var patch := MeshInstance3D.new()
	patch.top_level = true
	patch.mesh = _footprint_quad
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = FOOTPRINT_SHADER
	material.render_priority = 1
	material.set_shader_parameter("tint", tint)
	material.set_shader_parameter("shape", int(shape))
	material.set_shader_parameter("shape_param", shape_param)
	material.set_shader_parameter("beat", float(beat))
	patch.material_override = material
	host.add_child(patch)
	patch.global_position = point + Vector3.UP * 0.10
	patch.rotation = Vector3(-PI * 0.5, atan2(-direction.x, -direction.z), 0.0)
	patch.scale = Vector3(extent.x, extent.y, 1.0)
	var tween := patch.create_tween()
	tween.tween_method(func(phase: float): material.set_shader_parameter("phase", phase), 0.0, 1.0, duration)
	tween.tween_callback(patch.queue_free)


static func contact(host: Node3D, caster: Node3D, origin: Vector3, direction: Vector3,
		style: String, tint: Color, strength: float) -> void:
	var point := origin + direction * 0.60 + Vector3.UP * 0.62
	var model := caster.get("character_model") as Node3D
	if is_instance_valid(model):
		if style == KICK:
			var rigs := model.find_children("*", "Skeleton3D", true, false)
			if not rigs.is_empty():
				var rig := rigs[0] as Skeleton3D
				var best := -INF
				for name in ["mixamorigLeftFoot", "mixamorigRightFoot", "foot_l", "foot_r"]:
					var bone := rig.find_bone(name)
					if bone < 0:
						continue
					var foot := rig.to_global(rig.get_bone_global_pose(bone).origin)
					var ahead := (foot - origin).dot(direction)
					if ahead > best and foot.distance_squared_to(origin) < 4.0:
						best = ahead
						point = foot
		else:
			var anchor := _weapon_front_anchor(caster, origin, direction)
			if not anchor.is_empty():
				var sword_point: Vector3 = anchor["position"]
				point = sword_point if style != SLAM else Vector3(sword_point.x, origin.y + 0.16, sword_point.z)
	if style == DASH:
		# A windup pose can briefly carry the blade behind Maria.
		point += direction * maxf(0.0, 0.32 - (point - origin).dot(direction))
	SWORD.colored_spark(host, point, tint.lightened(0.2), strength * 0.70, 4)


static func line(host: Node3D, start: Vector3, end: Vector3, width: float, tint: Color,
		duration: float, strength: float, fissure := false) -> void:
	var travel := (end - start).slide(Vector3.UP)
	if travel.length_squared() < 0.01:
		return
	var shape := SHAPES.Shape.RIFT if fissure else SHAPES.Shape.DASH
	var height := 0.09 if fissure else 0.42
	SHAPES.play(host, start + travel * 0.5 + Vector3.UP * height, travel, shape,
		Vector2(width, travel.length() * 0.55), tint, duration, 1.04, strength)


static func dash_front(player: Node3D, direction: Vector3, duration: float, half_width := 1.05) -> void:
	var heading := direction.slide(Vector3.UP).normalized()
	var half_length := 1.45
	# DASH is centered on its origin. Place its near edge ahead of the body.
	var offset := heading * (half_length + 0.32) + Vector3.UP * 0.44
	var anchor := func() -> Vector3: return player.global_position + offset
	SHAPES.on_limb(player, anchor, heading, SHAPES.Shape.DASH,
		Vector2(half_width, half_length), COLORS[DASH], duration, 1.50)


static func dash_wake(player: Node3D, direction: Vector3, duration: float) -> void:
	var heading := direction.slide(Vector3.UP).normalized()
	var anchor := _weapon_front_anchor(player, player.global_position, heading)
	if not anchor.is_empty():
		var sword := anchor["host"] as Node3D
		var effect := SHAPES.attached(sword, sword.to_local(anchor["position"]), SHAPES.Shape.DASH,
			Vector2(1.05, 2.7), COLORS[DASH], duration, 1.50)
		effect.global_rotation = Vector3(0.0, atan2(-heading.x, -heading.z), 0.0)
		return
	var local_heading := (player.global_basis.inverse() * heading).slide(Vector3.UP).normalized()
	SHAPES.attached(player, Vector3.UP * 0.27 - local_heading * 1.2, SHAPES.Shape.DASH,
		Vector2(1.05, 2.7), COLORS[DASH], duration, 1.50, local_heading)


static func _weapon_front_anchor(caster: Node3D, origin: Vector3, direction: Vector3) -> Dictionary:
	var model := caster.get("character_model") as Node3D
	if not is_instance_valid(model):
		return {}
	var sword := model.find_child("EquippedWeapon", true, false) as Node3D
	if not is_instance_valid(sword):
		return {}
	var heading := direction.slide(Vector3.UP).normalized()
	if heading.is_zero_approx():
		heading = -caster.global_basis.z.slide(Vector3.UP).normalized()
	var best_point := sword.global_position + heading * 1.20 + Vector3.UP * 0.62
	var best_ahead := -INF
	var found := false
	var mesh_nodes := sword.find_children("*", "MeshInstance3D", true, false)
	if sword is MeshInstance3D:
		mesh_nodes.push_front(sword)
	for mesh_node in mesh_nodes:
		var mesh_instance := mesh_node as MeshInstance3D
		if not is_instance_valid(mesh_instance) or mesh_instance.mesh == null:
			continue
		var bounds := mesh_instance.mesh.get_aabb()
		for x in [bounds.position.x, bounds.end.x]:
			for y in [bounds.position.y, bounds.end.y]:
				for z in [bounds.position.z, bounds.end.z]:
					var candidate := mesh_instance.to_global(Vector3(float(x), float(y), float(z)))
					var flat_offset := (candidate - origin).slide(Vector3.UP)
					var ahead := flat_offset.dot(heading)
					if flat_offset.length() > 8.0 or ahead <= best_ahead:
						continue
					best_ahead = ahead
					best_point = candidate + Vector3.UP * 0.16
					found = true
	if not found:
		best_point = sword.global_position + heading * 1.20 + Vector3.UP * 0.62
	return {"host": sword, "position": best_point}


static func protection(player: Node3D, prefix := "Maria") -> void:
	var guard := float(player.call("get_augment_buff", "guard"))
	SHAPES.tracked(player, prefix + "Guard", Vector3.UP * 0.11, SHAPES.Shape.GUARD,
		Vector2.ONE * 2.05, GUARD_COLOR, 1.62 + guard * 0.7, func() -> bool:
			var cast: Dictionary = player.get("augment_cast_protection")
			var guarding: bool = cast.has("guard") or (cast.has("steady") and not cast.has("dash_guard"))
			var dash_guarding: bool = cast.has("dash_guard") and player.call("is_skill_dashing")
			return guarding or dash_guarding or float(player.call("get_augment_buff", "guard")) > 0.0)
	SHAPES.tracked(player, prefix + "Steady", Vector3.UP * 0.62, SHAPES.Shape.GUARD,
		Vector2.ONE * 1.60, Color("#b5ffd0"), 1.56, func() -> bool:
			var cast: Dictionary = player.get("augment_cast_protection")
			return bool(cast.get("steady", false)))
	SHAPES.tracked(player, prefix + "Immune", Vector3.UP * 0.76, SHAPES.Shape.SHIELD,
		Vector2.ONE * 2.16, Color("#ffe09b") if prefix == "Maria" else IMMUNE_COLOR, 1.72, func() -> bool:
			var cast: Dictionary = player.get("augment_cast_protection")
			var dash_immune: bool = cast.has("dash_immune") and player.call("is_skill_dashing")
			return cast.has("immune") or dash_immune or float(player.call("get_augment_buff", "immune")) > 0.0)
	SHAPES.tracked(player, prefix + "Shield", Vector3.UP * 0.19, SHAPES.Shape.SHIELD,
		Vector2.ONE * (1.9 + minf(0.95, 4.0 * float(player.get("skill_shield")) / maxf(1.0, float(player.get("max_hp"))))), Color("#7bcfff") if prefix == "Maria" else Color("#ffd078"), 1.56, func() -> bool:
			return float(player.get("skill_shield")) > 0.0)


static func healing(player: Node3D, size := 1.0) -> void:
	SHAPES.attached(player, Vector3.UP * 1.22, SHAPES.Shape.HEAL, Vector2.ONE * 1.13 * size,
		Color("#8cff86"), 0.42, 1.83)


static func life_return(world: Node3D, point: Vector3, player: Node3D, rate: float, recovered: float) -> void:
	var offset := Vector3.UP * 0.70
	var mote := SHAPES.play(world, point + offset, Vector3.ZERO, SHAPES.Shape.MARK,
		Vector2.ONE * (0.19 + 2.0 * rate), Color("#ff566b"), 0.25, 1.04, 1.35)
	mote.create_tween().tween_property(mote, "global_position", player.global_position + offset, 0.20)
	healing(player, 0.78 + minf(recovered * 7.0, 0.64))


static func awakening(player: Node3D) -> void:
	SHAPES.attached(player, Vector3.UP * 0.10, SHAPES.Shape.SHOCK,
		Vector2.ONE * 2.35, Color("#ffd378"), 0.65, 1.04)


static func ready_glint(player: Node3D, style: String) -> void:
	var direction: Vector3 = player.call("get_facing_direction")
	var tip := _weapon_front_anchor(player, player.global_position, direction)
	var point: Vector3 = tip.get("position", player.global_position + Vector3.UP)
	var flash := SHAPES.play(player, point, direction, SHAPES.Shape.CONTACT, Vector2.ONE * 0.65,
		Color("#e8faff") if style == COMBO else FOCUS_COLOR, 0.24, 1.0, 1.5)
	flash.name = "SwordReady"


static func cooldown_refund(player: Node3D, fraction := 0.25) -> void:
	SHAPES.attached(player, Vector3.UP * 0.56, SHAPES.Shape.CHARGE, Vector2.ONE * (0.82 + fraction * 2.4),
		FOCUS_COLOR, 0.29, 1.67)


static func push_streak(enemy: Node3D, direction: Vector3, duration: float) -> void:
	var facing := (enemy.global_basis.inverse() * direction).slide(Vector3.UP).normalized()
	SHAPES.attached(enemy, Vector3.UP * 0.22 - facing * 0.67, SHAPES.Shape.DASH,
		Vector2(0.81, 1.62), COLORS[KICK], duration + 0.13, 1.74, facing)


static func target_status(enemy: Node3D, kind: String, prefix := "Maria") -> void:
	var shape := SHAPES.Shape.STUN if kind == "stun" else SHAPES.Shape.MARK
	var color := Color("#ffe17d") if kind == "stun" else (Color("#c09aff") if kind == "armor" else FOCUS_COLOR)
	var height := 0.78 if kind == "stun" else (0.12 if kind == "armor" else 0.22)
	var radius := 1.16 if kind == "vulnerable" else 0.96
	if kind in ["slow", "attack_slow"]:
		shape = SHAPES.Shape.BIND
		color = Color("#62bdff") if kind == "slow" else Color("#ce8bff")
		height = 0.19 if kind == "slow" else 1.05
		radius = 1.38 if kind == "slow" else 1.09
	SHAPES.tracked(enemy, prefix + "Status_" + kind, Vector3.UP * height, shape,
		Vector2.ONE * radius, color, 1.64, func() -> bool:
			return not enemy.get("is_dead") and float(enemy.call("get_augment_debuff", kind)) > 0.0)


static func focus_hit(host: Node3D, point: Vector3, direction: Vector3, final: bool, stacks: int) -> void:
	var strength := 1.52 + minf(stacks, 4.0) * 0.12
	var size := 1.38 if final else 0.95 + minf(stacks, 4.0) * 0.10
	SHAPES.play(host, point + Vector3.UP * 0.56, direction, SHAPES.Shape.MARK,
		Vector2.ONE * size, Color("#ebfaff") if final else FOCUS_COLOR, 0.34, 1.04, strength)


static func focus_slash(host: Node3D, start: Vector3, target: Vector3, alternate: bool, final: bool) -> void:
	var travel := (target - start).slide(Vector3.UP)
	var facing := travel.normalized() if not travel.is_zero_approx() else Vector3.FORWARD
	var angle := -0.57 if alternate else 0.57
	var tint := Color("#f1fcff") if final else FOCUS_COLOR
	var pivot := target - facing * 0.92
	SHAPES.play(host, pivot + Vector3.UP * 0.72, facing.rotated(Vector3.UP, angle), SHAPES.Shape.CRESCENT,
		Vector2.ONE * (2.15 if final else 1.68), tint, 0.36, 0.95, 2.10 if final else 1.74)


static func landing(host: Node3D, caster: Node3D, direction: Vector3, radius: float,
		tint: Color, duration: float, strength: float, shake: bool) -> void:
	var origin := caster.global_position
	_footprint(host, origin, direction, Vector2.ONE * radius, Footprint.CIRCLE, tint, duration)
	SHAPES.slam(host, caster, direction, radius, tint, duration, strength, shake)
	contact(host, caster, origin, direction, SLAM, tint, strength)


static func shake(caster: Node3D, amount: float) -> void:
	var camera := caster.get_viewport().get_camera_3d()
	if camera != null and camera.has_method("shake"):
		camera.call("shake", amount, 0.18)


static func ground_pulse(host: Node3D, point: Vector3, outer: float, inner: float,
		tint: Color, strength: float, force := 0.0, echo := false) -> void:
	STROKE.play(host, point + Vector3.UP * 0.10, Vector3.FORWARD, STROKE.Form.FAULT,
		outer, 0.0, PI, tint, 0.36 if echo else 0.54, 0, strength >= 1.8, 0, inner, force, 1.0 if echo else 0.0)
	if echo or inner > 0.0 or outer < 1.2:
		return
	# Keep chips close to the source so nearby enemies and cracks stay visible.
	var debris := DEBRIS.add_to(host, Vector2.ONE * minf(outer * 0.46, 2.3), minf(strength * 0.56, 1.4), tint)
	debris.top_level = true
	debris.global_position = point
	var material := debris.material_override as ShaderMaterial
	var tween := debris.create_tween()
	tween.tween_method(func(t: float): material.set_shader_parameter("phase", t), 0.0, 1.0, 0.45)
	tween.tween_callback(debris.queue_free)


static func ground_zone(host: Node3D, point: Vector3, radius: float, duration: float) -> void:
	SHAPES.play(host, point + Vector3.UP * 0.075, Vector3.ZERO, SHAPES.Shape.ZONE,
		Vector2.ONE * radius, Color("#ef8c43"), duration, 1.04, 1.60)
