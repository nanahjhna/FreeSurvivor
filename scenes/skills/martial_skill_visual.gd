class_name MartialSkillVisual
extends MeshInstance3D
## Samples the posed rig at the animation clock. Cue times only drive visuals.

const IMPACT_VISUAL := preload("res://scenes/skills/sword_skill_visual.gd")
const GLOW_SHADER := preload("res://scenes/skills/martial_glow.gdshader")
const LIMBS := {
	"flying_kick": [&"foot_r"],
	"hurricane": [&"foot_l", &"foot_l", &"foot_l", &"foot_l"],
	"crescent": [&"foot_r"],
	"knee_punch": [&"calf_r", &"hand_r", &"hand_l"],
	"crescent_finisher": [&"foot_r", &"foot_r", &"foot_r"],
	"punch_combo": [&"hand_l", &"hand_r", &"hand_l", &"hand_r"],
	"punch_elbow": [&"hand_l", &"hand_l", &"hand_r", &"hand_r", &"hand_l",
		&"hand_r", &"lowerarm_l", &"hand_l", &"hand_r"],
}
const TIP_BONES := {&"foot_l": &"ball_l", &"foot_r": &"ball_r",
	&"hand_l": &"middle_01_l", &"hand_r": &"middle_01_r"}
const REINA_STYLES := ["flying_kick", "hurricane", "crescent", "knee_punch", "crescent_finisher"]
const TRAIL_LENGTH := 0.21
const MAX_SAMPLES := 15

var _caster: Node3D
var _animation: AnimationPlayer
var _clip: StringName
var _rig: Skeleton3D
var _tier := 0
var _cast_direction := Vector3.ZERO
var _first_accent_on_effect := false
var _style: String
var _color: Color
var _times: PackedFloat32Array
var _impact_times: PackedFloat32Array
var _bones := PackedInt32Array()
var _tips := PackedInt32Array()
var _next_cue := 0
var _current_bone := -1
var _points := PackedVector3Array()
var _sample_times := PackedFloat32Array()
var _last_time := -1.0
var _trail := ImmediateMesh.new()


static func start(caster: Node3D, model: Node3D, animation: AnimationPlayer,
		style: String, times: PackedFloat32Array, color: Color, tier := 0, cast_direction := Vector3.ZERO, first_accent_on_effect := false,
		impact_times := PackedFloat32Array()) -> void:
	if not LIMBS.has(style) or times.is_empty() or not is_instance_valid(model):
		return
	if not is_instance_valid(animation) or not animation.is_playing():
		return
	var rigs := model.find_children("*", "Skeleton3D", true, false)
	if rigs.is_empty():
		return
	var old := caster.get_node_or_null("MartialSkillVisual")
	if old != null:
		caster.remove_child(old)
		old.queue_free()
	var effect := MartialSkillVisual.new()
	effect.name = "MartialSkillVisual"
	effect._caster = caster
	effect._animation = animation
	effect._clip = animation.current_animation
	effect._rig = rigs[0] as Skeleton3D
	effect._style = style
	effect._tier = tier
	effect._cast_direction = cast_direction
	effect._first_accent_on_effect = first_accent_on_effect
	effect._color = color
	effect._times = times
	effect._impact_times = impact_times
	var limbs: Array = LIMBS[style]
	for index in times.size():
		var limb: StringName = limbs[mini(index, limbs.size() - 1)]
		effect._bones.append(effect._rig.find_bone(limb))
		effect._tips.append(effect._rig.find_bone(TIP_BONES.get(limb, &"")))
	caster.add_child(effect)


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	process_priority = 5
	mesh = _trail
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = GLOW_SHADER
	material.set_shader_parameter("tint", _color)
	material_override = material
	# The surface is rebuilt in world coordinates. Use a modest local margin
	# so that the most recent trail segment does not pop at the camera edge.
	extra_cull_margin = 0.4


func _process(_delta: float) -> void:
	if not is_instance_valid(_animation) or not is_instance_valid(_rig):
		queue_free()
		return
	if not _animation.is_playing() or _animation.current_animation != _clip:
		queue_free()
		return
	var time := _animation.current_animation_position
	if time < _last_time:
		queue_free()
		return
	if is_equal_approx(time, _last_time):
		return
	_last_time = time
	while _next_cue < _times.size() and time >= _times[_next_cue]:
		_flash_cue(_next_cue)
		_next_cue += 1
	if _next_cue == _times.size() and time > _times[-1] + 0.24:
		queue_free()
		return
	var cue := mini(_next_cue, _times.size() - 1)
	var windup := 0.26 if _style in ["flying_kick", "crescent"] else 0.12
	var tracing := time >= _times[cue] - windup and time <= _times[cue] + 0.05
	if _style == "hurricane":
		tracing = time <= _times[-1] + 0.12
	if tracing and _bones[cue] >= 0:
		_sample_limb(cue, time)
	while not _sample_times.is_empty() and (time - _sample_times[0] > TRAIL_LENGTH or _points.size() > MAX_SAMPLES):
		_sample_times.remove_at(0)
		_points.remove_at(0)
	_draw_trail(time)


func _limb_point(cue: int) -> Vector3:
	var bone := _bones[cue]
	if bone < 0:
		return _caster.global_position + Vector3.UP
	var spot := _rig.get_bone_global_pose(bone).origin
	if _tips[cue] >= 0:
		spot = spot.lerp(_rig.get_bone_global_pose(_tips[cue]).origin, 0.8)
	return _rig.to_global(spot)


func slam_contact() -> Vector3:
	return _limb_point(_bones.size() - 1)


func _flash_cue(cue: int) -> void:
	var heavy := false
	for impact_time in _impact_times:
		if absf(_times[cue] - impact_time) <= 0.035:
			heavy = true
			break
	if not heavy and not _impact_times.is_empty():
		return
	var strength := 1.34 if heavy else 0.66
	var reina := _style in REINA_STYLES
	var color := Color("#ff9b58") if heavy and _style != "punch_combo" else _color
	var host := _caster.get_parent() as Node3D
	if host == null:
		host = _caster
	var point := _limb_point(cue)
	if reina:
		# The ground effect is drawn by the hit itself. This flash stays on the limb.
		IMPACT_VISUAL.colored_spark(host, point, _color, strength * (1.22 if _style == "knee_punch" else 1.11), 8)
		return
	var origin := _caster.global_position if _style == "hurricane" else point
	var facing := _cast_direction
	var finishing := cue == _times.size() - 1
	if _style == "punch_elbow":
		finishing = LIMBS[_style][cue] == &"lowerarm_l"
	var duration := 0.48 / maxf(0.1, _animation.get_playing_speed())
	if cue != 0 or not _first_accent_on_effect:
		preload("res://scenes/skills/skill_accent.gd").play(host, origin, facing, _style, _tier, duration, finishing)
	IMPACT_VISUAL.colored_spark(host, point, color, strength, 9 if heavy else 5)


func _sample_limb(cue: int, time: float) -> void:
	if _current_bone != _bones[cue]:
		_current_bone = _bones[cue]
		_points.clear()
		_sample_times.clear()
	var point := _limb_point(cue)
	if not _points.is_empty() and _points[-1].distance_squared_to(point) < 0.0009:
		return
	_points.append(point)
	_sample_times.append(time)


func _draw_trail(time: float) -> void:
	_trail.clear_surfaces()
	if _points.size() < 2:
		return
	var camera := get_viewport().get_camera_3d()
	var toward_camera := camera.global_basis.z if camera != null else Vector3.UP
	var width := 0.23 if _style in ["punch_combo", "punch_elbow", "knee_punch"] else 0.38
	if _style in REINA_STYLES:
		width *= 1.35
	_trail.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for index in _points.size():
		var tangent := _points[mini(index + 1, _points.size() - 1)] - _points[maxi(0, index - 1)]
		var edge := tangent.cross(toward_camera).normalized()
		var life := clampf(1.0 - (time - _sample_times[index]) / TRAIL_LENGTH, 0.0, 1.0)
		var tint := Color(1.0, 1.0, 1.0, life)
		_trail.surface_set_uv(Vector2(0.0, 0.0))
		_trail.surface_set_color(tint)
		_trail.surface_add_vertex(_points[index] - edge * width * life)
		_trail.surface_set_uv(Vector2(0.0, 1.0))
		_trail.surface_set_color(tint)
		_trail.surface_add_vertex(_points[index] + edge * width * life)
	_trail.surface_end()
