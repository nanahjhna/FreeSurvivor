extends CanvasLayer
## One-touch analog stick. Diagonal input is represented directly by the drag angle.

var _root: Control
var _base: Panel
var _knob: Panel
var _base_style: StyleBoxFlat
var _knob_idle_style: StyleBoxFlat
var _knob_active_style: StyleBoxFlat
var _stick_radius: float = 1.0
const TOUCH_DEADZONE := 0.08
const LANDSCAPE_TOUCH_WIDTH := 0.31
const LANDSCAPE_TOUCH_TOP := 0.43
const LANDSCAPE_STICK_RADIUS_RATIO := 0.34
const LANDSCAPE_INPUT_RESPONSE := 1.35
const LANDSCAPE_INPUT_MAX := 0.82
var _floating_mode: bool = false
var _touch_bounds: Rect2 = Rect2()
var _movement_bounds: Rect2 = Rect2()
var reserved_bottom := 108.0
var use_combat_layout := true
var _landscape_layout := false
var _landscape_center := Vector2.ZERO
var _landscape_side := 160.0
var _rest_position := Vector2.ZERO
var _touch_exclusion_controls: Array[Control] = []
var _input_suppressed := false
var _active_touch_id: int = -1
var _touch_origin := Vector2.ZERO
var _mouse_pressed: bool = false
var _move_vector: Vector2 = Vector2.ZERO
var _last_sent_move_vector: Vector2 = Vector2.ZERO
var _player: PlayerCharacter


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	_base_style = _make_round_style(Color(UiStyle.ASPHALT, 0.54), Color(UiStyle.STEEL, 0.82), 2)
	_knob_idle_style = _make_round_style(Color(UiStyle.INK_SOFT, 0.82), UiStyle.STEEL, 2)
	_knob_active_style = _make_round_style(Color(UiStyle.SELECTED, 0.94), UiStyle.AMBER, 3)
	_build()
	get_viewport().size_changed.connect(_relayout)
	_floating_mode = GameActions.is_mobile()
	_relayout()


func _make_round_style(bg: Color, border: Color, border_width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(999)
	return style


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_base = Panel.new()
	_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_base.add_theme_stylebox_override("panel", _base_style)
	_root.add_child(_base)
	_knob = Panel.new()
	_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_knob.add_theme_stylebox_override("panel", _knob_idle_style)
	_base.add_child(_knob)


func _relayout() -> void:
	var visible_rect := get_viewport().get_visible_rect()
	var viewport_size := visible_rect.size
	var safe := UiStyle.safe_insets(get_viewport())
	var side := _landscape_side if _landscape_layout else clampf(viewport_size.x * 0.27, 150.0, 196.0)
	_touch_bounds = Rect2(
		visible_rect.position + Vector2(safe.x, safe.y),
		viewport_size - Vector2(safe.x + safe.z, safe.y + safe.w)
	)
	_movement_bounds = _touch_bounds
	if _landscape_layout:
		_movement_bounds.position.y += _touch_bounds.size.y * LANDSCAPE_TOUCH_TOP
		_movement_bounds.size *= Vector2(LANDSCAPE_TOUCH_WIDTH, 1.0 - LANDSCAPE_TOUCH_TOP)
		_rest_position = visible_rect.position + _landscape_center - Vector2.ONE * side * 0.5
	else:
		var left_margin := maxf(16.0, viewport_size.x * 0.035)
		var bottom_margin := clampf(viewport_size.y * 0.12, 100.0, 175.0)
		if use_combat_layout:
			bottom_margin = maxf(bottom_margin, reserved_bottom)
		_rest_position = Vector2(
			_touch_bounds.position.x + left_margin,
			maxf(_touch_bounds.position.y + 16.0, _touch_bounds.end.y - bottom_margin - side)
		)
	_base.size = Vector2.ONE * side
	_stick_radius = side * (LANDSCAPE_STICK_RADIUS_RATIO if _landscape_layout else 0.27)
	_knob.size = Vector2.ONE * side * 0.40
	_cancel_input()
	_base.visible = _gameplay_input_enabled()


func set_reserved_bottom(value: float) -> void:
	var new_bottom := maxf(0.0, value)
	if is_equal_approx(new_bottom, reserved_bottom):
		return
	reserved_bottom = new_bottom
	if is_inside_tree() and not _landscape_layout:
		_relayout()


func set_landscape_layout(enabled: bool, center: Vector2 = Vector2.ZERO, side: float = 160.0) -> void:
	if enabled == _landscape_layout and (not enabled or (center == _landscape_center and is_equal_approx(side, _landscape_side))):
		return
	_landscape_layout = enabled
	_landscape_center = center
	_landscape_side = side
	if is_inside_tree():
		_relayout()


func set_touch_exclusion_controls(controls: Array[Control]) -> void:
	_touch_exclusion_controls.assign(controls)


func set_input_suppressed(suppressed: bool) -> void:
	_input_suppressed = suppressed
	if suppressed:
		_cancel_input()
	if is_instance_valid(_base):
		_base.visible = _gameplay_input_enabled()


func _can_start_touch(viewport_position: Vector2) -> bool:
	if not _gameplay_input_enabled() or not _movement_bounds.has_point(viewport_position):
		return false
	for control in _touch_exclusion_controls:
		if is_instance_valid(control) and control.is_visible_in_tree() and control.get_global_rect().has_point(viewport_position):
			return false
	return _floating_mode or _base.get_global_rect().has_point(viewport_position)


func _gameplay_input_enabled() -> bool:
	return not _input_suppressed and not get_tree().paused and GameManager.current_state == GameManager.GameState.PLAYING


func _update_from_position(viewport_position: Vector2) -> void:
	# The finger keeps its own origin when the drawn base is clamped near an edge.
	var origin := _touch_origin if _active_touch_id >= 0 else _base.get_global_rect().get_center()
	var displacement := viewport_position - origin
	var distance := displacement.length()
	if distance <= _stick_radius * TOUCH_DEADZONE:
		_move_vector = Vector2.ZERO
	else:
		var strength := inverse_lerp(TOUCH_DEADZONE, 1.0, minf(distance / _stick_radius, 1.0))
		if _landscape_layout:
			# Landscape uses a smaller thumb area, so soften short drags and keep
			# the maximum movement speed controllable on a wide screen.
			strength = minf(LANDSCAPE_INPUT_MAX, pow(strength, LANDSCAPE_INPUT_RESPONSE))
		_move_vector = displacement / distance * strength
	_update_visual()
	_send_move()


func _update_visual() -> void:
	var max_offset := maxf(0.0, (_base.size.x - _knob.size.x) * 0.5 - 3.0)
	var knob_center := _base.size * 0.5 + _move_vector * max_offset
	_knob.position = knob_center - _knob.size * 0.5
	_knob.add_theme_stylebox_override("panel", _knob_active_style if _move_vector != Vector2.ZERO else _knob_idle_style)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed and not event.canceled:
		if _active_touch_id >= 0 or not _can_start_touch(event.position):
			return
		_active_touch_id = event.index
		_touch_origin = _base.get_global_rect().get_center()
		if _floating_mode:
			_touch_origin = event.position
			var max_position := (_movement_bounds.end - _base.size).max(_movement_bounds.position)
			if not _landscape_layout and use_combat_layout:
				max_position.y = minf(max_position.y, _rest_position.y)
			_base.position = (event.position - _base.size * 0.5).clamp(_movement_bounds.position, max_position)
			_base.modulate.a = 1.0
		_update_from_position(event.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and not GameActions.is_mobile():
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed and _can_start_touch(event.position):
			_mouse_pressed = true
			_update_from_position(event.position)
			get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	# Once acquired, a drag or lift over a skill button still belongs to the stick.
	if _active_touch_id >= 0:
		if event is InputEventScreenTouch and event.index == _active_touch_id and (not event.pressed or event.canceled):
			_cancel_input()
			get_viewport().set_input_as_handled()
		elif event is InputEventScreenDrag and event.index == _active_touch_id:
			if _gameplay_input_enabled():
				_update_from_position(event.position)
			else:
				_cancel_input()
			get_viewport().set_input_as_handled()
	elif _mouse_pressed:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			_cancel_input()
			get_viewport().set_input_as_handled()
		elif event is InputEventMouseMotion:
			_update_from_position(event.position)
			get_viewport().set_input_as_handled()


func _cancel_input() -> void:
	_active_touch_id = -1
	_mouse_pressed = false
	_move_vector = Vector2.ZERO
	if is_instance_valid(_base):
		_base.position = _rest_position
		_base.modulate.a = 0.55 if _floating_mode and use_combat_layout else 1.0
		_update_visual()
	_send_move()


func _send_move() -> void:
	if not is_inside_tree():
		return
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as PlayerCharacter
		if _player == null:
			return
	elif _move_vector == _last_sent_move_vector:
		return
	_player.set_touch_move(_move_vector)
	_last_sent_move_vector = _move_vector


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		_cancel_input()


func _exit_tree() -> void:
	if is_instance_valid(_player):
		_player.set_touch_move(Vector2.ZERO)
