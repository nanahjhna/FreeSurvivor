extends Camera3D

@export var follow_target: Node3D
@export_range(1.0, 20.0, 0.1) var follow_smoothness: float = 8.0
@export var camera_offset: Vector3 = Vector3(0.0, 12.0, 10.0)
@export var look_ahead_offset: Vector3 = Vector3(0.0, 0.8, -1.0)

# Fixed angled top-view mode. The legacy name is retained for scene compatibility.
@export var quarter_view_enabled: bool = false
@export_range(4.0, 30.0, 0.5) var quarter_distance: float = 24.0
@export_range(20.0, 90.0, 1.0) var quarter_elevation_degrees: float = 40.0
@export_range(-180.0, 180.0, 1.0) var quarter_azimuth_degrees: float = -5.0
@export_range(0.5, 2.0, 0.05) var quarter_look_height: float = 1.2
@export_range(40.0, 80.0, 1.0) var quarter_view_fov: float = 60.0

# Perspective 3D quarter-back view.
@export var back_view_enabled: bool = false
@export_range(3.0, 10.0, 0.1) var back_distance: float = 5.5
@export_range(25.0, 55.0, 0.5) var back_elevation_degrees: float = 40.0
@export_range(-180.0, 180.0, 0.5) var back_yaw_offset_degrees: float = 0.0
@export_range(0.8, 2.2, 0.05) var back_look_height: float = 1.6
@export_range(0.0, 1.0, 0.05) var back_look_ahead: float = 0.3
@export_range(0.0, 2.0, 0.05) var back_view_recenter_delay: float = 0.5
@export_range(0.2, 8.0, 0.1) var back_view_recenter_speed: float = 5.0
@export_range(0.001, 0.02, 0.001) var orbit_sensitivity: float = 0.006
@export_range(0.001, 0.02, 0.001) var orbit_pitch_sensitivity: float = 0.004
@export_range(0.0, 10.0, 0.5) var manual_orbit_hold_seconds: float = 5.0
@export_range(2.0, 8.0, 0.1) var min_back_distance: float = 2.5
@export_range(4.0, 12.0, 0.1) var max_back_distance: float = 8.0
@export_range(50.0, 80.0, 1.0) var back_view_fov: float = 60.0

@export_flags_3d_physics var camera_collision_mask: int = 32
@export_range(0.05, 1.0, 0.05) var collision_margin: float = 0.3
@export_range(0.5, 4.0, 0.1) var zoom_step: float = 1.0

const CAMERA_ROTATION_EPSILON := deg_to_rad(1.25)
const MOBILE_SHOULDER_FOLLOW_SPEED := 8.0
const ULTIMATE_CAMERA_PEAK_DISTANCE := 50.0
const ULTIMATE_CAMERA_ZOOM_OUT_DURATION := 0.5
const ULTIMATE_CAMERA_RETURN_DURATION := 1.5
const ULTIMATE_ZOOM_SMOOTHNESS := 8.0

@onready var _camera_pivot: Node3D = get_node("../..") as Node3D
@onready var _spring_arm: SpringArm3D = get_parent() as SpringArm3D

var _smoothed_focus: Vector3 = Vector3.ZERO
var _target_quarter_distance: float = 24.0
var _target_back_distance: float = 5.5
var _camera_yaw: float = 0.0
var _back_idle_time: float = 0.0
var _rig_mode: String = ""
var _manual_orbit_timer: float = 0.0
var _movement_input_locked: bool = false
var _orbit_touch_id: int = -1
var _orbit_mouse_active: bool = false
var _follow_visual: Node3D
var _shake_time: float = 0.0
var _shake_duration: float = 0.0
var _shake_strength: float = 0.0
var _ultimate_zoom_active := false
var _ultimate_zoom_elapsed: float = 0.0
var _ultimate_zoom_running := false
var _ultimate_return_quarter_distance: float = 24.0
var _ultimate_return_back_distance: float = 5.5
const VIEW_TRANSITION_DURATION := 0.32
var _view_transition_elapsed: float = VIEW_TRANSITION_DURATION
var _view_transition_from_pivot_position := Vector3.ZERO
var _view_transition_from_pivot_basis := Basis.IDENTITY
var _view_transition_from_spring_basis := Basis.IDENTITY
var _view_transition_from_camera_basis := Basis.IDENTITY
var _view_transition_from_spring_length: float = 0.0
var _view_transition_from_fov: float = 60.0


func _ready() -> void:
	if follow_target == null:
		follow_target = get_node_or_null("../../..") as Node3D
	if follow_target:
		_follow_visual = follow_target.get_node_or_null("VisualRoot") as Node3D
	_target_quarter_distance = quarter_distance
	_target_back_distance = back_distance
	_configure_rig()
	if follow_target:
		snap_to_target()


func _configure_rig() -> void:
	_rig_mode = _current_rig_mode()
	if back_view_enabled:
		top_level = false
		_camera_pivot.top_level = true
		transform = Transform3D.IDENTITY
		# SpringArm3D extends along local +Z; turn it around so the camera sits behind.
		_spring_arm.rotation = Vector3(0.0, PI, 0.0)
		_spring_arm.collision_mask = camera_collision_mask
		_spring_arm.margin = collision_margin
		_spring_arm.spring_length = back_distance
		fov = back_view_fov
	elif quarter_view_enabled:
		top_level = false
		_camera_pivot.top_level = true
		transform = Transform3D.IDENTITY
		_spring_arm.rotation = Vector3(-deg_to_rad(quarter_elevation_degrees), deg_to_rad(quarter_azimuth_degrees), 0.0)
		_spring_arm.collision_mask = camera_collision_mask
		_spring_arm.margin = collision_margin
		_spring_arm.spring_length = quarter_distance
		projection = Camera3D.PROJECTION_PERSPECTIVE
		fov = quarter_view_fov
	else:
		_camera_pivot.top_level = false
		top_level = true
		_spring_arm.spring_length = 0.0


func _current_rig_mode() -> String:
	if back_view_enabled:
		return "back_view"
	if quarter_view_enabled:
		return "quarter_view"
	return "legacy"


func snap_to_target() -> void:
	if follow_target == null or not is_instance_valid(follow_target):
		return
	if _rig_mode != _current_rig_mode():
		_configure_rig()
	_smoothed_focus = follow_target.global_position
	_target_quarter_distance = quarter_distance
	_target_back_distance = back_distance
	if back_view_enabled:
		var back_target_distance := _ultimate_camera_distance(
			back_distance, _ultimate_return_back_distance
		)
		_camera_yaw = _player_yaw() + deg_to_rad(back_yaw_offset_degrees)
		_back_idle_time = 0.0
		_apply_back_rotation()
		_camera_pivot.global_position = _pivot_target_position(
			_smoothed_focus, back_target_distance
		)
		_spring_arm.spring_length = back_target_distance
	elif quarter_view_enabled:
		_camera_pivot.rotation = Vector3.ZERO
		_camera_pivot.global_position = _smoothed_focus + Vector3.UP * quarter_look_height
		_spring_arm.rotation = Vector3(-deg_to_rad(quarter_elevation_degrees), deg_to_rad(quarter_azimuth_degrees), 0.0)
		_spring_arm.spring_length = _ultimate_camera_distance(
			quarter_distance, _ultimate_return_quarter_distance
		)
		rotation = Vector3.ZERO
		projection = Camera3D.PROJECTION_PERSPECTIVE
		fov = quarter_view_fov
	else:
		global_position = _smoothed_focus + _legacy_view_offset()
		look_at(_smoothed_focus + look_ahead_offset, Vector3.UP)
	h_offset = 0.0
	v_offset = 0.0
	_view_transition_elapsed = VIEW_TRANSITION_DURATION


func set_view_mode(mode: String, smooth: bool = true) -> void:
	var shoulder_view := mode == "shoulder"
	if shoulder_view == back_view_enabled and (shoulder_view or quarter_view_enabled):
		return
	_view_transition_from_pivot_position = _camera_pivot.global_position
	_view_transition_from_pivot_basis = _camera_pivot.global_basis
	_view_transition_from_spring_basis = _spring_arm.basis
	_view_transition_from_camera_basis = global_basis
	_view_transition_from_spring_length = _spring_arm.spring_length
	_view_transition_from_fov = fov
	quarter_view_enabled = not shoulder_view
	back_view_enabled = shoulder_view
	if shoulder_view:
		_camera_yaw = _player_yaw() + deg_to_rad(back_yaw_offset_degrees)
		_back_idle_time = 0.0
	_configure_rig()
	_camera_pivot.global_position = _view_transition_from_pivot_position
	_camera_pivot.global_basis = _view_transition_from_pivot_basis
	_spring_arm.basis = _view_transition_from_spring_basis
	_spring_arm.spring_length = _view_transition_from_spring_length
	basis = _view_transition_from_camera_basis
	fov = _view_transition_from_fov
	if smooth:
		_view_transition_elapsed = 0.0
	else:
		snap_to_target()


func get_view_mode() -> String:
	return "shoulder" if back_view_enabled else "quarter"


func set_ultimate_zoom(active: bool) -> void:
	if active:
		if _ultimate_zoom_active:
			return
		_ultimate_zoom_active = true
		var total_duration := ULTIMATE_CAMERA_ZOOM_OUT_DURATION + ULTIMATE_CAMERA_RETURN_DURATION
		if not _ultimate_zoom_running or _ultimate_zoom_elapsed >= total_duration:
			_ultimate_zoom_elapsed = 0.0
			_ultimate_zoom_running = true
			_ultimate_return_quarter_distance = _target_quarter_distance
			_ultimate_return_back_distance = _target_back_distance
	else:
		_ultimate_zoom_active = false


func _ultimate_camera_weight() -> float:
	if not _ultimate_zoom_running:
		return 0.0
	if _ultimate_zoom_elapsed <= ULTIMATE_CAMERA_ZOOM_OUT_DURATION:
		return smoothstep(0.0, 1.0, _ultimate_zoom_elapsed / ULTIMATE_CAMERA_ZOOM_OUT_DURATION)
	var return_t := clampf(
		(_ultimate_zoom_elapsed - ULTIMATE_CAMERA_ZOOM_OUT_DURATION) / ULTIMATE_CAMERA_RETURN_DURATION,
		0.0,
		1.0
	)
	return 1.0 - smoothstep(0.0, 1.0, return_t)


func _ultimate_camera_distance(current_distance: float, return_distance: float) -> float:
	if not _ultimate_zoom_running:
		return current_distance
	return lerpf(return_distance, ULTIMATE_CAMERA_PEAK_DISTANCE, _ultimate_camera_weight())


func _update_view_transition(delta: float) -> bool:
	if _view_transition_elapsed >= VIEW_TRANSITION_DURATION:
		return false
	_view_transition_elapsed = minf(VIEW_TRANSITION_DURATION, _view_transition_elapsed + delta)
	var linear_t := clampf(_view_transition_elapsed / VIEW_TRANSITION_DURATION, 0.0, 1.0)
	var blend_t := linear_t * linear_t * (3.0 - 2.0 * linear_t)
	var target_pivot_position: Vector3
	var target_pivot_basis: Basis
	var target_spring_basis: Basis
	var target_camera_basis: Basis
	var target_length: float
	var target_fov: float
	if back_view_enabled:
		var back_target_distance := _ultimate_camera_distance(
			back_distance, _ultimate_return_back_distance
		)
		target_pivot_position = _pivot_target_position(
			_smoothed_focus, back_target_distance
		)
		target_pivot_basis = Basis.from_euler(Vector3(0.0, _camera_yaw, 0.0))
		target_spring_basis = Basis.from_euler(Vector3(0.0, PI, 0.0))
		target_camera_basis = Basis.from_euler(
			Vector3(-deg_to_rad(back_elevation_degrees), 0.0, 0.0)
		)
		target_length = back_target_distance
		target_fov = back_view_fov
	else:
		target_pivot_position = _smoothed_focus + Vector3.UP * quarter_look_height
		target_pivot_basis = Basis.IDENTITY
		target_spring_basis = Basis.from_euler(
			Vector3(-deg_to_rad(quarter_elevation_degrees), deg_to_rad(quarter_azimuth_degrees), 0.0)
		)
		target_camera_basis = Basis.IDENTITY
		target_length = _ultimate_camera_distance(
			quarter_distance, _ultimate_return_quarter_distance
		)
		target_fov = quarter_view_fov
	_camera_pivot.global_position = _view_transition_from_pivot_position.lerp(target_pivot_position, blend_t)
	_camera_pivot.global_basis = Basis(Quaternion(_view_transition_from_pivot_basis).slerp(Quaternion(target_pivot_basis), blend_t))
	_spring_arm.basis = Basis(Quaternion(_view_transition_from_spring_basis).slerp(Quaternion(target_spring_basis), blend_t))
	basis = Basis(Quaternion(_view_transition_from_camera_basis).slerp(Quaternion(target_camera_basis), blend_t))
	_spring_arm.spring_length = lerpf(_view_transition_from_spring_length, target_length, blend_t)
	fov = lerpf(_view_transition_from_fov, target_fov, blend_t)
	if linear_t >= 1.0:
		snap_to_target()
	return true

func shake(strength: float = 0.1, duration: float = 0.14) -> void:
	# Camera shake is deliberately small and coalesced so rapid enemy hits do
	# not make the mobile view nauseating.
	_shake_strength = maxf(_shake_strength, clampf(strength, 0.0, 0.35))
	_shake_duration = maxf(_shake_duration, clampf(duration, 0.04, 0.35))
	_shake_time = maxf(_shake_time, _shake_duration)

func _apply_shake(delta: float) -> void:
	if _shake_time <= 0.0:
		h_offset = 0.0
		v_offset = 0.0
		return
	_shake_time = maxf(0.0, _shake_time - delta)
	var falloff := clampf(_shake_time / maxf(0.001, _shake_duration), 0.0, 1.0)
	h_offset = randf_range(-_shake_strength, _shake_strength) * falloff
	v_offset = randf_range(-_shake_strength, _shake_strength) * falloff
	if _shake_time <= 0.0:
		_shake_strength = 0.0


func _player_forward() -> Vector3:
	var forward: Vector3 = _follow_visual.global_basis.z if is_instance_valid(_follow_visual) else follow_target.global_basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.001:
		return Vector3.FORWARD
	return forward.normalized()

func get_movement_right() -> Vector3:
	# Use the rendered camera's horizontal screen-right vector. The old follow
	# view rebuilt this axis from a yaw offset, which inverted left/right when
	# the spring arm was turned behind the character.
	var right := global_basis.x
	right.y = 0.0
	return right.normalized() if right.length_squared() > 0.001 else Vector3.RIGHT


func is_movement_input_locked() -> bool:
	if not back_view_enabled or GameActions.is_mobile():
		return false
	return _orbit_mouse_active or _orbit_touch_id >= 0


func _player_yaw() -> float:
	var forward: Vector3 = _player_forward()
	return atan2(forward.x, forward.z)


func _pivot_target_position(focus: Vector3, arm_distance: float) -> Vector3:
	var elevation: float = deg_to_rad(back_elevation_degrees)
	var camera_height: float = back_look_height + arm_distance * tan(elevation)
	return focus + Vector3.UP * camera_height + _player_forward() * back_look_ahead


func _apply_back_rotation() -> void:
	var pitch: float = deg_to_rad(back_elevation_degrees)
	# Keep the arm horizontal behind the player and aim the lens down toward the target.
	_camera_pivot.rotation = Vector3(0.0, _camera_yaw, 0.0)
	_spring_arm.rotation = Vector3(0.0, PI, 0.0)
	rotation = Vector3(-pitch, 0.0, 0.0)


func _legacy_view_offset() -> Vector3:
	return camera_offset


func _physics_process(delta: float) -> void:
	if follow_target == null or not is_instance_valid(follow_target):
		return
	if _ultimate_zoom_running:
		_ultimate_zoom_elapsed = minf(
			_ultimate_zoom_elapsed + delta,
			ULTIMATE_CAMERA_ZOOM_OUT_DURATION + ULTIMATE_CAMERA_RETURN_DURATION
		)
		var total_duration := ULTIMATE_CAMERA_ZOOM_OUT_DURATION + ULTIMATE_CAMERA_RETURN_DURATION
		if _ultimate_zoom_elapsed >= total_duration:
			_ultimate_zoom_running = false
	if _rig_mode != _current_rig_mode():
		_configure_rig()
	var position_weight: float = 1.0 - exp(-follow_smoothness * delta)
	_smoothed_focus = _smoothed_focus.lerp(follow_target.global_position, position_weight)
	if _update_view_transition(delta):
		_apply_shake(delta)
		return
	if back_view_enabled:
		_update_back_yaw(delta, back_yaw_offset_degrees)
		_apply_back_rotation()
		_target_back_distance = clampf(_target_back_distance, min_back_distance, max_back_distance)
		back_distance = lerpf(
			back_distance, _target_back_distance, 1.0 - exp(-6.0 * delta)
		)
		var back_target_distance := _ultimate_camera_distance(
			back_distance, _ultimate_return_back_distance
		)
		_spring_arm.spring_length = back_target_distance
		_camera_pivot.global_position = _pivot_target_position(_smoothed_focus, back_target_distance)
		fov = lerpf(fov, back_view_fov, 1.0 - exp(-ULTIMATE_ZOOM_SMOOTHNESS * delta))
		_apply_shake(delta)
		return
	if quarter_view_enabled:
		quarter_distance = lerpf(quarter_distance, _target_quarter_distance, 1.0 - exp(-6.0 * delta))
		# Lock the camera to world axes: only its position follows the player.
		_camera_pivot.rotation = Vector3.ZERO
		_spring_arm.rotation = Vector3(
			-deg_to_rad(quarter_elevation_degrees), deg_to_rad(quarter_azimuth_degrees), 0.0
		)
		_spring_arm.spring_length = _ultimate_camera_distance(
			quarter_distance, _ultimate_return_quarter_distance
		)
		_camera_pivot.global_position = _smoothed_focus + Vector3.UP * quarter_look_height
		rotation = Vector3.ZERO
		projection = Camera3D.PROJECTION_PERSPECTIVE
		fov = lerpf(fov, quarter_view_fov, 1.0 - exp(-ULTIMATE_ZOOM_SMOOTHNESS * delta))
		_apply_shake(delta)
		return
	var desired_position: Vector3 = _smoothed_focus + _legacy_view_offset()
	var aim_position: Vector3 = _smoothed_focus + look_ahead_offset
	global_position = global_position.lerp(desired_position, position_weight)
	look_at(aim_position, Vector3.UP)
	_apply_shake(delta)


func _update_back_yaw(delta: float, yaw_offset_degrees: float) -> void:
	# Mobile shoulder view is deliberately single-stick. The camera follows the
	# player's movement and skill-facing direction instead of requiring a second
	# finger to orbit it. Auto-cast skills remain readable while steering.
	if GameActions.is_mobile():
		_manual_orbit_timer = 0.0
		_back_idle_time = 0.0
		_movement_input_locked = _rotate_back_yaw(delta, yaw_offset_degrees, MOBILE_SHOULDER_FOLLOW_SPEED)
		return
	if _manual_orbit_timer > 0.0:
		_manual_orbit_timer = maxf(0.0, _manual_orbit_timer - delta)
		_back_idle_time = 0.0
		_movement_input_locked = false
		return
	if _movement_input_locked:
		_movement_input_locked = _rotate_back_yaw(delta, yaw_offset_degrees)
		return
	var has_move_input := false
	if follow_target.has_method("has_camera_move_input"):
		has_move_input = (not not (follow_target.call("has_camera_move_input")))
	if has_move_input:
		_back_idle_time = 0.0
		_movement_input_locked = _rotate_back_yaw(delta, yaw_offset_degrees)
		return
	_back_idle_time += delta
	if _back_idle_time < back_view_recenter_delay:
		return
	_movement_input_locked = _rotate_back_yaw(delta, yaw_offset_degrees)


func _rotate_back_yaw(delta: float, yaw_offset_degrees: float, follow_speed: float = -1.0) -> bool:
	var desired_yaw: float = _player_yaw() + deg_to_rad(yaw_offset_degrees)
	var yaw_error: float = wrapf(desired_yaw - _camera_yaw, -PI, PI)
	if absf(yaw_error) <= CAMERA_ROTATION_EPSILON:
		_camera_yaw = desired_yaw
		return false
	var speed := back_view_recenter_speed if follow_speed <= 0.0 else follow_speed
	var recenter_weight: float = 1.0 - exp(-speed * delta)
	_camera_yaw += yaw_error * recenter_weight
	return true


func adjust_zoom(steps: int) -> void:
	if steps == 0:
		return
	if back_view_enabled:
		_target_back_distance = clampf(
			_target_back_distance - float(steps) * zoom_step,
			min_back_distance,
			max_back_distance
		)
	elif quarter_view_enabled:
		_target_quarter_distance = clampf(
			_target_quarter_distance - float(steps) * zoom_step,
			4.0,
			24.0
		)


func reset_zoom() -> void:
	_target_quarter_distance = GameData.camera_distance
	_target_back_distance = GameData.camera_shoulder_distance


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and back_view_enabled and not GameActions.is_mobile():
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			var view_size: Vector2 = get_viewport().get_visible_rect().size
			if not get_tree().paused and _orbit_touch_id < 0 and touch.position.x >= view_size.x * 0.45:
				_orbit_touch_id = touch.index
				get_viewport().set_input_as_handled()
		elif touch.index == _orbit_touch_id:
			_orbit_touch_id = -1
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and back_view_enabled and not GameActions.is_mobile():
		var drag := event as InputEventScreenDrag
		if drag.index == _orbit_touch_id:
			_apply_orbit_drag(drag.relative)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if back_view_enabled and mouse_event.button_index == MOUSE_BUTTON_RIGHT:
			_orbit_mouse_active = mouse_event.pressed
			get_viewport().set_input_as_handled()
		elif (quarter_view_enabled or back_view_enabled) and mouse_event.pressed:
			if mouse_event.button_index == MOUSE_BUTTON_WHEEL_UP:
				adjust_zoom(1)
				get_viewport().set_input_as_handled()
			elif mouse_event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				adjust_zoom(-1)
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _orbit_mouse_active:
		_apply_orbit_drag((event as InputEventMouseMotion).relative)
		get_viewport().set_input_as_handled()


func _apply_orbit_drag(relative: Vector2) -> void:
	_camera_yaw -= relative.x * orbit_sensitivity
	back_elevation_degrees = clampf(
		back_elevation_degrees + relative.y * orbit_pitch_sensitivity,
		25.0,
		55.0
	)
	_manual_orbit_timer = manual_orbit_hold_seconds
	_back_idle_time = 0.0
