extends CanvasLayer
## One-touch analog stick. Diagonal input is represented directly by the drag angle.

var _root: Control
var _base: Panel
var _knob: Panel
var _base_style: StyleBoxFlat
var _knob_idle_style: StyleBoxFlat
var _knob_active_style: StyleBoxFlat
var _stick_center: Vector2 = Vector2.ZERO
var _stick_radius: float = 1.0
var _deadzone: float = 0.14
var _floating_mode: bool = false
var _touch_bounds: Rect2 = Rect2()
const TOUCH_UI_PADDING := 6.0
var reserved_bottom := 108.0
var use_combat_layout := false
var _landscape_layout := false
var _landscape_center := Vector2.ZERO
var _rest_position := Vector2.ZERO
var _touch_exclusion_controls: Array[Control] = []
var _input_suppressed := false
var _active_touch_id: int = -1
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
	var visible_rect: Rect2 = get_viewport().get_visible_rect()
	var viewport_size: Vector2 = visible_rect.size
	var side: float = 160.0 if _landscape_layout else clampf(viewport_size.x * 0.31, 170.0, 220.0)
	var safe := UiStyle.safe_insets(get_viewport())
	var left_margin: float = maxf(16.0, viewport_size.x * 0.035)
	var bottom_margin: float = clampf(viewport_size.y * 0.12, 100.0, 175.0)
	if use_combat_layout:
		bottom_margin = maxf(bottom_margin, reserved_bottom)
	_touch_bounds = Rect2(
		visible_rect.position + Vector2(safe.x, safe.y),
		viewport_size - Vector2(safe.x + safe.z, safe.y + safe.w)
	)
	if _landscape_layout:
		_rest_position = visible_rect.position + _landscape_center - Vector2.ONE * side * 0.5
	else:
		_rest_position = Vector2(
			visible_rect.position.x + safe.x + left_margin,
			maxf(visible_rect.position.y + safe.y + 16.0, visible_rect.end.y - safe.w - bottom_margin - side)
		)
	_base.size = Vector2.ONE * side
	_stick_radius = side * 0.32
	var knob_side: float = 64.0 if _landscape_layout else side * 0.36
	_knob.size = Vector2.ONE * knob_side
	_reset_visual()


func set_reserved_bottom(value: float) -> void:
	reserved_bottom = maxf(0.0, value)
	if is_inside_tree():
		_relayout()

func set_landscape_layout(enabled: bool, center: Vector2 = Vector2.ZERO) -> void:
	_landscape_layout = enabled
	if center != Vector2.ZERO:
		_landscape_center = center
	_floating_mode = GameActions.is_mobile() and not _landscape_layout
	if is_inside_tree():
		_relayout()

func set_touch_exclusion_controls(controls: Array[Control]) -> void:
	_touch_exclusion_controls.clear()
	for control in controls:
		if is_instance_valid(control):
			_touch_exclusion_controls.append(control)

func set_input_suppressed(suppressed: bool) -> void:
	_input_suppressed = suppressed
	if suppressed:
		_active_touch_id = -1
		_mouse_pressed = false
		_move_vector = Vector2.ZERO
		_reset_visual()
	if is_inside_tree():
		_base.visible = not suppressed and _gameplay_input_enabled()


func _reset_visual() -> void:
	_base.position = _rest_position
	_base.modulate.a = 0.55 if _floating_mode and use_combat_layout else 1.0
	_stick_center = _base.size * 0.5
	_update_visual()


func _base_contains(viewport_position: Vector2) -> bool:
	return _base.get_global_rect().has_point(viewport_position)

func _can_start_touch(viewport_position: Vector2) -> bool:
	if _input_suppressed or not _gameplay_input_enabled():
		return false
	if not _touch_bounds.has_point(viewport_position):
		return false
	if _touch_is_over_exclusion(viewport_position):
		return false
	if not _floating_mode:
		if _landscape_layout:
			var screen := get_viewport().get_visible_rect().size
			if viewport_position.x >= screen.x * 0.45 or viewport_position.y < screen.y * 0.45:
				return false
		return _base_contains(viewport_position)
	if not use_combat_layout:
		# In the village the whole safe screen is a movement surface. The stick
		# follows the initial touch, so it can also be created on the right side.
		return _touch_bounds.has_point(viewport_position)
	return _combat_touch_footprint_is_clear(viewport_position)

func _gameplay_input_enabled() -> bool:
	if _input_suppressed or get_tree().paused:
		return false
	# A movement control is valid only during active combat. This guard also
	# protects any future scene that instantiates the D-pad outside hud.gd.
	return GameManager.current_state == GameManager.GameState.PLAYING

func _touch_is_over_exclusion(viewport_position: Vector2) -> bool:
	for control in _touch_exclusion_controls:
		if not is_instance_valid(control) or not control.is_visible_in_tree():
			continue
		var rect := control.get_global_rect()
		if rect.size.x > 0.0 and rect.size.y > 0.0 and rect.has_point(viewport_position):
			return true
	return false

func _combat_touch_footprint_is_clear(viewport_position: Vector2) -> bool:
	if not _touch_bounds.has_point(viewport_position):
		return false
	var base_rect := _floating_base_rect(viewport_position)
	var knob_extent := maxf(0.0, _stick_radius - _knob.size.x * 0.5 - 3.0) + _knob.size.x * 0.5
	var knob_motion_rect := Rect2(
		viewport_position - Vector2.ONE * knob_extent,
		Vector2.ONE * knob_extent * 2.0
	)
	if not _touch_bounds.encloses(base_rect) or not _touch_bounds.encloses(knob_motion_rect):
		return false
	for control in _touch_exclusion_controls:
		if not is_instance_valid(control) or not control.is_visible_in_tree():
			continue
		var exclusion_rect := control.get_global_rect()
		if exclusion_rect.size.x <= 0.0 or exclusion_rect.size.y <= 0.0:
			continue
		exclusion_rect = exclusion_rect.grow(TOUCH_UI_PADDING)
		if base_rect.intersects(exclusion_rect) or knob_motion_rect.intersects(exclusion_rect):
			return false
	return true

func _floating_base_rect(viewport_position: Vector2) -> Rect2:
	var max_position := _touch_bounds.end - _base.size
	var base_position := Vector2(
		clampf(viewport_position.x - _base.size.x * 0.5, _touch_bounds.position.x, max_position.x),
		clampf(viewport_position.y - _base.size.y * 0.5, _touch_bounds.position.y, max_position.y)
	)
	return Rect2(base_position, _base.size)

func _place_floating_base(viewport_position: Vector2) -> void:
	var max_position := _touch_bounds.end - _base.size
	_base.position = Vector2(
		clampf(viewport_position.x - _base.size.x * 0.5, _touch_bounds.position.x, max_position.x),
		clampf(viewport_position.y - _base.size.y * 0.5, _touch_bounds.position.y, max_position.y)
	)
	# Anchor the stick at the finger-down point, even if the visual base was
	# clamped near a screen edge.
	_stick_center = _base.make_canvas_position_local(viewport_position)
	_base.modulate.a = 1.0


func _update_from_position(viewport_position: Vector2) -> void:
	var local_position: Vector2 = _base.make_canvas_position_local(viewport_position)
	var displacement: Vector2 = local_position - _stick_center
	var distance: float = displacement.length()
	if distance <= _stick_radius * _deadzone:
		_move_vector = Vector2.ZERO
	else:
		var clamped_distance: float = minf(distance, _stick_radius)
		var strength: float = (clamped_distance / _stick_radius - _deadzone) / (1.0 - _deadzone)
		_move_vector = displacement.normalized() * clampf(strength, 0.0, 1.0)
	_update_visual()


func _update_visual() -> void:
	if _knob == null or not is_instance_valid(_knob):
		return
	var max_offset: float = maxf(0.0, _stick_radius - _knob.size.x * 0.5 - 3.0)
	var knob_center: Vector2 = _stick_center + _move_vector * max_offset
	_knob.position = knob_center - _knob.size * 0.5
	_knob.add_theme_stylebox_override("panel", _knob_active_style if _move_vector.length_squared() > 0.0 else _knob_idle_style)


func _unhandled_input(event: InputEvent) -> void:
	if _input_suppressed:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if not get_tree().paused and _active_touch_id < 0 and _can_start_touch(touch.position):
				_active_touch_id = touch.index
				if _floating_mode:
					_place_floating_base(touch.position)
				_update_from_position(touch.position)
				get_viewport().set_input_as_handled()
		elif touch.index == _active_touch_id:
			_active_touch_id = -1
			_move_vector = Vector2.ZERO
			_reset_visual()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _active_touch_id:
			_update_from_position(drag.position)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and not GameActions.is_mobile():
		var mouse_event := event as InputEventMouseButton
		if mouse_event.button_index != MOUSE_BUTTON_LEFT:
			return
		if mouse_event.pressed and not get_tree().paused and not _mouse_pressed and _can_start_touch(mouse_event.position):
			_mouse_pressed = true
			_update_from_position(mouse_event.position)
			get_viewport().set_input_as_handled()
		elif not mouse_event.pressed and _mouse_pressed:
			_mouse_pressed = false
			_move_vector = Vector2.ZERO
			_reset_visual()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _mouse_pressed:
		_update_from_position((event as InputEventMouseMotion).position)
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	var input_enabled := _gameplay_input_enabled()
	if not input_enabled and (_active_touch_id >= 0 or _mouse_pressed):
		_active_touch_id = -1
		_mouse_pressed = false
		_move_vector = Vector2.ZERO
		_reset_visual()
	# Keep the mobile stick visible as a visual affordance even before the first
	# touch. On touch, floating mode still moves it to the finger position.
	_base.visible = input_enabled
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as PlayerCharacter
		if _player == null:
			return
	elif _move_vector == _last_sent_move_vector:
		return
	_player.set_touch_move(_move_vector)
	_last_sent_move_vector = _move_vector


func _exit_tree() -> void:
	if is_instance_valid(_player):
		_player.set_touch_move(Vector2.ZERO)
