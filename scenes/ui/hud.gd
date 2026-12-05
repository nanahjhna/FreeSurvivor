extends CanvasLayer

@onready var hp_bar: ProgressBar = $TopLeft/Bars/HPBar
@onready var hp_label: Label = $TopLeft/Bars/HPBar/Label
@onready var exp_bar: ProgressBar = $TopLeft/Bars/EXPBar
@onready var level_label: Label = $TopLeft/PortraitPanel/LevelLabel
@onready var time_label: Label = $TopCenter/TimeLabel
@onready var stage_label: Label = $TopCenter/StageLabel
@onready var kill_label: Label = $TopRight/KillContainer/KillLabel

# Offscreen warning overlay
@onready var indicator_overlay: Control = $IndicatorOverlay
@onready var pause_button: Button = $TopRight/PauseButton

var player_node: Node3D = null
var skill_manager: Node = null
var _skill_manager_signal_connected := false
var dpad: CanvasLayer = null

var auto_battle_button: Button
var dungeon_gold_label: Label
var top_status_panel: PanelContainer
var action_dock: PanelContainer
var bottom_stats_panel: PanelContainer
var hp_level_row: HBoxContainer
var _action_scrim: TextureRect
var exp_row: HBoxContainer
var camera_zoom_control: HBoxContainer
var camera_view_button: Button
var encounter_strip: VBoxContainer
var battle_title_label: Label
var encounter_label: Label
var boss_health: ProgressBar
var boss_target: Node3D
var _boss_scan_timer := 0.0
var _indicator_update_timer: float = 0.0
var _hud_editor: PanelContainer
var _hud_target: Control
var _hud_controls: Dictionary = {}
var _hud_defaults: Dictionary = {}
var _hud_before_edit: Dictionary = {}
var _hud_dragging := false
var _hud_drag_offset := Vector2.ZERO
var _hud_old_layer := 0
var _hud_preset := 0
var _hud_size_slider: HSlider
var _hud_alpha_slider: HSlider
var _hud_visible_check: CheckButton
var _hud_overlap_label: Label
const HUD_CONFIG_PATH := "user://hud_layout.cfg"

var _skill_panels: Dictionary = {}
var _skill_manager_resolve_timer := 0.0
const SKILL_MANAGER_RESOLVE_INTERVAL := 0.25
var _ultimate_status_timer: float = 0.0
var _ultimate_flash_until: int = 0
var _ultimate_style_normal: StyleBox
var _ultimate_style_ready: StyleBoxFlat
var _ultimate_style_queued_on: StyleBoxFlat
var _ultimate_style_queued_off: StyleBoxFlat
var _hud_skill_normal_style: StyleBox
var _hud_skill_selected_style: StyleBox
var _hud_skill_disabled_style: StyleBox
var speed_button: Button
var settings_button: Button
var shield_overlay: ColorRect
var _shield_value: float = 0.0
var _hp_maximum_value: float = 0.0

# HTML v6의 presentation-only HUD 이벤트 상태입니다. 실제 전투·저장 데이터는
# 읽기만 하고, 숫자 보간·펄스·상태 전환 연출만 여기서 관리합니다.
var _hud_pulse_tweens: Dictionary = {}
var _hud_progress_tweens: Dictionary = {}
var _last_hp_value: float = -1.0
var _last_exp_value: float = -1.0
var _last_kill_value: int = -1
var _last_dungeon_gold_value: int = -1
var _last_cooldowns: Dictionary = {}
var _last_ultimate_ready := false
var _damage_edge_controls: Array[ColorRect] = []
var _damage_feedback_tween: Tween
var _damage_feedback_base_alpha: float = 0.0

const VIRTUAL_DPAD: PackedScene = preload("res://scenes/ui/virtual_dpad.tscn")
const HUD_SURFACE := Color("#151a20")
const HUD_SKILL_SURFACE := Color("#20262d")
const HUD_BORDER := Color("#52606b")
const HUD_ACCENT := Color("#b9f3ff")

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_shield_overlay()
	_connect_signals()
	_style_action_panels()
	_build_infinite_dungeon_controls()
	_build_encounter_strip()
	_build_battle_action_bar()
	_build_mobile_dpad()
	_style_native_hud()
	_layout_battle_hud()
	_build_damage_feedback_overlay()
	_register_hud_controls()
	_load_active_hud_layout()
	get_viewport().size_changed.connect(_on_viewport_resized)
	GameActions.action_requested.connect(_on_action_requested)
	GameActions.input_mode_changed.connect(_build_mobile_dpad)
	GameManager.boss_defeated.connect(_on_boss_defeated)
	var state_playing_cb: Callable = func(state):
		if not is_instance_valid(self):
			return
		if state == GameManager.GameState.PLAYING:
			_update_skill_slot_labels()
	GameManager.state_changed.connect(state_playing_cb)
	tree_exiting.connect(func():
		if GameManager.state_changed.is_connected(state_playing_cb):
			GameManager.state_changed.disconnect(state_playing_cb)
	)
	_update_skill_slot_labels()
	_on_time_updated(GameManager.battle_time)
	_on_leveled_up(GameData.player_level)
	tree_exiting.connect(func():
		if is_equal_approx(Engine.time_scale, 2.0):
			Engine.time_scale = 1.0
	)

func _connect_signals():
	GameManager.time_updated.connect(_on_time_updated)
	GameManager.kill_count_changed.connect(_on_kill_count_changed)
	GameData.data_updated.connect(_update_skill_slot_labels)

	player_node = get_tree().get_first_node_in_group("player")
	if player_node:
		_setup_player(player_node)

func _setup_player(p: Node3D):
	if p.has_signal("hp_changed"):
		p.hp_changed.connect(_on_hp_changed)
		_on_hp_changed(float(p.get("current_hp")), float(p.get("max_hp")))
	if p.has_signal("shield_changed"):
		p.shield_changed.connect(_on_shield_changed)
		if p.has_method("get_total_shield"):
			_on_shield_changed(float(p.call("get_total_shield")), 0.0)
	if p.has_signal("exp_changed"):
		p.exp_changed.connect(_on_exp_changed)
	if p.has_signal("leveled_up"):
		p.leveled_up.connect(_on_leveled_up)
	skill_manager = p.get_node_or_null("SkillManager")
	_resolve_skill_manager()

func _build_shield_overlay() -> void:
	if shield_overlay != null or hp_bar == null:
		return
	shield_overlay = ColorRect.new()
	shield_overlay.name = "ShieldOverlay"
	shield_overlay.color = Color(0.28, 0.82, 1.0, 0.92)
	shield_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shield_overlay.z_index = 1
	hp_bar.add_child(shield_overlay)
	# Keep the HP number above the colored shield segment.
	hp_bar.move_child(shield_overlay, hp_bar.get_child_count() - 1)
	hp_bar.move_child(hp_label, hp_bar.get_child_count() - 1)
	_update_shield_overlay()

func _update_shield_overlay() -> void:
	if shield_overlay == null or hp_bar == null:
		return
	var total_capacity := _hp_maximum_value + _shield_value
	if total_capacity <= 0.0 or _shield_value <= 0.0:
		shield_overlay.visible = false
		return
	var inner_width := maxf(0.0, hp_bar.size.x - 4.0)
	var inner_height := maxf(0.0, hp_bar.size.y - 4.0)
	var current_ratio := clampf(_last_hp_value / total_capacity, 0.0, 1.0)
	var shield_ratio := clampf(_shield_value / total_capacity, 0.0, 1.0 - current_ratio)
	shield_overlay.position = Vector2(2.0 + inner_width * current_ratio, 2.0)
	shield_overlay.size = Vector2(inner_width * shield_ratio, inner_height)
	shield_overlay.visible = shield_overlay.size.x > 0.5 and shield_overlay.size.y > 0.5

func _resolve_skill_manager() -> Node:
	if player_node == null or not is_instance_valid(player_node):
		return skill_manager
	var candidate := player_node.get_node_or_null("SkillManager")
	if candidate != skill_manager:
		skill_manager = candidate
		_skill_manager_signal_connected = false
	if skill_manager and not _skill_manager_signal_connected and skill_manager.has_signal("skill_cooldown_updated"):
		skill_manager.skill_cooldown_updated.connect(_on_skill_cooldown_updated)
		_skill_manager_signal_connected = true
	if skill_manager and skill_manager.has_signal("ultimate_charge_updated"):
		if not skill_manager.ultimate_charge_updated.is_connected(_on_ultimate_charge_updated):
			skill_manager.ultimate_charge_updated.connect(_on_ultimate_charge_updated)
			_on_ultimate_charge_updated(
				float(skill_manager.call("get_ultimate_charge")),
				float(skill_manager.call("get_ultimate_charge_max")))
	if skill_manager and skill_manager.has_signal("skill_auto_cast"):
		if not skill_manager.skill_auto_cast.is_connected(_on_skill_auto_cast):
			skill_manager.skill_auto_cast.connect(_on_skill_auto_cast)
	_update_ultimate_status()
	return skill_manager

func _process(delta: float):
	_boss_scan_timer = maxf(0.0, _boss_scan_timer - delta)
	if not is_instance_valid(player_node):
		player_node = get_tree().get_first_node_in_group("player")
		if player_node:
			_setup_player(player_node)
	_skill_manager_resolve_timer -= delta
	if _skill_manager_resolve_timer <= 0.0 or not is_instance_valid(skill_manager):
		_skill_manager_resolve_timer = SKILL_MANAGER_RESOLVE_INTERVAL
		_resolve_skill_manager()

	_indicator_update_timer += delta
	if _indicator_update_timer >= 0.12:
		_indicator_update_timer = 0.0
		indicator_overlay.queue_redraw()
		_update_encounter_strip()
	_ultimate_status_timer += delta
	if _ultimate_status_timer >= 0.10:
		_ultimate_status_timer = 0.0
		_update_ultimate_status()

func _build_damage_feedback_overlay() -> void:
	# Four edge strips make incoming damage readable without tinting the whole
	# playfield or obscuring the HUD/buttons. They are presentation-only and do
	# not intercept touch input.
	for edge in _damage_edge_controls:
		if is_instance_valid(edge):
			edge.queue_free()
	_damage_edge_controls.clear()
	_add_damage_edge("DamageEdgeTop", 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 78.0)
	_add_damage_edge("DamageEdgeBottom", 0.0, 1.0, 1.0, 1.0, 0.0, -78.0, 0.0, 0.0)
	_add_damage_edge("DamageEdgeLeft", 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 54.0, 0.0)
	_add_damage_edge("DamageEdgeRight", 1.0, 0.0, 1.0, 1.0, -54.0, 0.0, 0.0, 0.0)
	_set_damage_edge_alpha(0.0)

func _add_damage_edge(
	control_name: String,
	anchor_left: float,
	anchor_top: float,
	anchor_right: float,
	anchor_bottom: float,
	offset_left: float,
	offset_top: float,
	offset_right: float,
	offset_bottom: float
) -> void:
	var edge := ColorRect.new()
	edge.name = control_name
	edge.anchor_left = anchor_left
	edge.anchor_top = anchor_top
	edge.anchor_right = anchor_right
	edge.anchor_bottom = anchor_bottom
	edge.offset_left = offset_left
	edge.offset_top = offset_top
	edge.offset_right = offset_right
	edge.offset_bottom = offset_bottom
	edge.color = UiStyle.DANGER_EDGE
	edge.modulate = Color(1.0, 1.0, 1.0, 0.0)
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edge.z_index = 80
	add_child(edge)
	_damage_edge_controls.append(edge)

func _set_damage_edge_alpha(alpha: float) -> void:
	var clamped_alpha := clampf(alpha, 0.0, 0.7)
	for edge in _damage_edge_controls:
		if not is_instance_valid(edge):
			continue
		var tint := edge.modulate
		tint.a = clamped_alpha
		edge.modulate = tint

func _update_damage_feedback(curr: float, maximum: float, flash: bool) -> void:
	var ratio := curr / maxf(1.0, maximum)
	# Keep a restrained red edge warning while critical, then add a clear flash
	# on the exact damage event. This remains useful on small mobile screens.
	var danger := clampf((0.28 - ratio) / 0.28, 0.0, 1.0)
	_damage_feedback_base_alpha = danger * 0.16
	if flash:
		if _damage_feedback_tween != null and _damage_feedback_tween.is_running():
			_damage_feedback_tween.kill()
		_damage_feedback_tween = create_tween()
		_damage_feedback_tween.tween_method(
			_set_damage_edge_alpha,
			maxf(0.34, _damage_feedback_base_alpha + 0.22),
			_damage_feedback_base_alpha,
			0.34
		).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		_set_damage_edge_alpha(_damage_feedback_base_alpha)

func _build_infinite_dungeon_controls():
	dungeon_gold_label = Label.new()
	dungeon_gold_label.name = "DungeonGoldLabel"
	dungeon_gold_label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(14))
	dungeon_gold_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.28))
	dungeon_gold_label.text = "💰 0"
	add_child(dungeon_gold_label)

func _register_hud_controls():
	_hud_controls.clear()
	_hud_defaults.clear()
	_hud_controls["상단 상태 HUD"] = top_status_panel
	_hud_controls["보스 진행"] = encounter_strip
	_hud_controls["미니맵"] = $MinimapContainer
	_hud_controls["카메라 확대"] = camera_zoom_control
	_hud_controls["우측 스킬"] = action_dock
	_hud_controls["하단 처치·골드"] = bottom_stats_panel
	for control_name in _hud_controls:
		var control: Control = _hud_controls[control_name]
		_hud_defaults[control_name] = _capture_hud_control(control)
	_update_mobile_dpad_touch_exclusions()

func _update_mobile_dpad_touch_exclusions() -> void:
	if not is_instance_valid(dpad) or not dpad.has_method("set_touch_exclusion_controls"):
		return
	var controls: Array[Control] = []
	for control_value in _hud_controls.values():
		if control_value is Control:
			controls.append(control_value)
	dpad.call("set_touch_exclusion_controls", controls)

func _capture_hud_control(control: Control) -> Dictionary:
	return {"position": control.position, "size": control.size, "scale": control.scale, "modulate": control.modulate, "visible": control.visible, "mouse_filter": control.mouse_filter, "anchors": [control.anchor_left, control.anchor_top, control.anchor_right, control.anchor_bottom], "offsets": [control.offset_left, control.offset_top, control.offset_right, control.offset_bottom]}

func begin_hud_edit():
	_hud_before_edit.clear()
	for key in _hud_controls:
		_hud_before_edit[key] = _capture_hud_control(_hud_controls[key])
	if _hud_editor:
		_hud_old_layer = layer
		layer = 30
		get_tree().paused = true
		_hud_editor.visible = true
		_fit_hud_editor()
		return
	_hud_old_layer = layer
	layer = 30
	get_tree().paused = true
	_hud_editor = PanelContainer.new()
	_hud_editor.name = "HudLayoutEditor"
	_hud_editor.set_anchors_preset(Control.PRESET_CENTER)
	_hud_editor.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hud_editor.grow_vertical = Control.GROW_DIRECTION_BOTH
	_hud_editor.add_theme_stylebox_override("panel", UiStyle.hud_panel(UiStyle.RUST, Vector2(2, 2)))
	_hud_editor.custom_minimum_size = Vector2(300, 420)
	var editor_scroll := ScrollContainer.new()
	editor_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	editor_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	editor_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	editor_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hud_editor.add_child(editor_scroll)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	editor_scroll.add_child(box)
	box.add_child(UiStyle.make_label("HUD 배치 편집 · 요소를 드래그하세요", 16, Color(1, 0.85, 0.35)))
	var select := OptionButton.new()
	for name in _hud_controls.keys():
		select.add_item(str(name))
	select.item_selected.connect(_on_hud_target_selected)
	box.add_child(select)
	_hud_size_slider = _make_hud_slider(box, "크기", 0.6, 1.6, 1.0)
	_hud_size_slider.value_changed.connect(_on_hud_size_changed)
	_hud_alpha_slider = _make_hud_slider(box, "투명도", 0.2, 1.0, 1.0)
	_hud_alpha_slider.value_changed.connect(_on_hud_alpha_changed)
	_hud_visible_check = CheckButton.new()
	_hud_visible_check.text = "선택한 요소 표시"
	_hud_visible_check.button_pressed = true
	_hud_visible_check.toggled.connect(_on_hud_visibility_changed)
	box.add_child(_hud_visible_check)
	var presets := HBoxContainer.new()
	box.add_child(presets)
	for i in range(4):
		var b := Button.new()
		b.text = "기본" if i == 0 else "프리셋 %d" % i
		b.pressed.connect(_select_hud_preset.bind(i))
		presets.add_child(b)
	var actions := HBoxContainer.new()
	box.add_child(actions)
	var save_button := Button.new()
	save_button.text = "저장"
	save_button.pressed.connect(_save_hud_preset)
	actions.add_child(save_button)
	var reset_button := Button.new()
	reset_button.text = "기본 배치"
	reset_button.pressed.connect(_reset_hud_layout)
	actions.add_child(reset_button)
	var cancel_button := Button.new()
	cancel_button.text = "취소"
	cancel_button.pressed.connect(_cancel_hud_edit)
	actions.add_child(cancel_button)
	_hud_overlap_label = UiStyle.make_label("겹침 확인 중", 12, Color(1, 0.7, 0.5))
	box.add_child(_hud_overlap_label)
	add_child(_hud_editor)
	get_viewport().size_changed.connect(_fit_hud_editor)
	_fit_hud_editor()
	select.select(0)
	_on_hud_target_selected(0)
	_update_hud_overlap_warning()

func _fit_hud_editor() -> void:
	if _hud_editor == null:
		return
	var viewport := get_viewport()
	if viewport == null:
		return
	var viewport_size := viewport.get_visible_rect().size
	var safe := UiStyle.safe_insets(viewport)
	var center_shift := UiStyle.safe_center_offset(viewport)
	var width := minf(360.0, viewport_size.x - safe.x - safe.z - 24.0)
	var height := minf(500.0, viewport_size.y - safe.y - safe.w - 32.0)
	_hud_editor.offset_left = center_shift.x - width * 0.5
	_hud_editor.offset_right = center_shift.x + width * 0.5
	_hud_editor.offset_top = center_shift.y - height * 0.5
	_hud_editor.offset_bottom = center_shift.y + height * 0.5
	_hud_editor.custom_minimum_size = Vector2(width, height)

func _make_hud_slider(parent: VBoxContainer, caption: String, minimum: float, maximum: float, initial: float) -> HSlider:
	parent.add_child(UiStyle.make_label(caption, 13))
	var slider := HSlider.new()
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = 0.05
	slider.value = initial
	parent.add_child(slider)
	return slider

func _on_hud_target_selected(index: int):
	if index < 0 or index >= _hud_controls.size(): return
	var key: String = _hud_controls.keys()[index]
	_hud_target = _hud_controls[key]
	_hud_target.mouse_filter = Control.MOUSE_FILTER_STOP
	_hud_size_slider.value = _hud_target.scale.x
	_hud_alpha_slider.value = _hud_target.modulate.a
	_hud_visible_check.button_pressed = _hud_target.visible

func _move_hud_target(position: Vector2):
	var viewport := get_viewport()
	if viewport == null or _hud_target == null:
		return
	var screen := viewport.get_visible_rect().size
	var scaled_size := _hud_target.size * _hud_target.scale
	_hud_target.global_position = Vector2(clampf(position.x, 0.0, maxf(0.0, screen.x - scaled_size.x)), clampf(position.y, 0.0, maxf(0.0, screen.y - scaled_size.y)))
	_hud_target.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_update_hud_overlap_warning()

func _input(event: InputEvent):
	if _hud_editor == null or not _hud_editor.visible or _hud_target == null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var mouse := get_viewport().get_mouse_position()
		if event.pressed and not _hud_editor.get_global_rect().has_point(mouse) and _hud_target.get_global_rect().has_point(mouse):
			_hud_dragging = true
			_hud_drag_offset = mouse - _hud_target.global_position
		elif not event.pressed:
			_hud_dragging = false
	elif event is InputEventMouseMotion and _hud_dragging:
		_move_hud_target(get_viewport().get_mouse_position() - _hud_drag_offset)
	elif event is InputEventScreenTouch:
		if event.pressed and not _hud_editor.get_global_rect().has_point(event.position) and _hud_target.get_global_rect().has_point(event.position):
			_hud_dragging = true
			_hud_drag_offset = event.position - _hud_target.global_position
		else:
			_hud_dragging = false
	elif event is InputEventScreenDrag and _hud_dragging:
		_move_hud_target(event.position - _hud_drag_offset)

func _on_hud_size_changed(value: float):
	if _hud_target: _hud_target.scale = Vector2.ONE * value
	_update_hud_overlap_warning()

func _on_hud_alpha_changed(value: float):
	if _hud_target: _hud_target.modulate.a = value

func _on_hud_visibility_changed(value: bool):
	if _hud_target: _hud_target.visible = value

func _select_hud_preset(index: int):
	_hud_preset = index
	if index == 0:
		_reset_hud_layout()
	else:
		_load_hud_layout(index)

func _save_hud_preset():
	var viewport := get_viewport()
	if viewport == null:
		return
	var config := ConfigFile.new()
	config.load(HUD_CONFIG_PATH)
	config.set_value("meta", "active_preset", _hud_preset)
	if _hud_preset == 0:
		config.save(HUD_CONFIG_PATH)
		_hud_editor.visible = false
		_restore_hud_mouse_filters()
		layer = _hud_old_layer
		return
	for key in _hud_controls:
		var c: Control = _hud_controls[key]
		var screen := viewport.get_visible_rect().size
		config.set_value("preset_%d" % _hud_preset, str(key), {"x": c.global_position.x / screen.x, "y": c.global_position.y / screen.y, "scale": c.scale.x, "alpha": c.modulate.a, "visible": c.visible})
	config.save(HUD_CONFIG_PATH)
	_hud_editor.visible = false
	_restore_hud_mouse_filters()
	layer = _hud_old_layer

func _load_active_hud_layout():
	var config := ConfigFile.new()
	if config.load(HUD_CONFIG_PATH) != OK:
		return
	_hud_preset = clampi(int(config.get_value("meta", "active_preset", 0)), 0, 3)
	if _hud_preset > 0:
		_load_hud_layout(_hud_preset)

func _on_viewport_resized() -> void:
	if _hud_preset == 0:
		_layout_battle_hud()
		_register_hud_controls()
	_update_shield_overlay()

func _layout_battle_hud() -> void:
	var viewport := get_viewport()
	if viewport == null:
		return
	var safe := UiStyle.safe_insets(viewport)
	var screen := viewport.get_visible_rect().size
	var compact := screen.x < 600.0
	var usable_width := screen.x - safe.x - safe.z
	var reference_width := usable_width if screen.y >= screen.x else minf(usable_width, 630.0)
	var reference_scale := reference_width / 552.0
	var reference_left := safe.x + (usable_width - reference_width) * 0.5
	top_status_panel.offset_left = reference_left + 14.0 * reference_scale
	var top_panel_width := clampf(reference_width * 0.50, 198.0, 236.0)
	top_status_panel.offset_right = top_status_panel.offset_left + top_panel_width
	top_status_panel.offset_top = roundf(12.0 * reference_scale) + safe.y
	top_status_panel.offset_bottom = top_status_panel.offset_top + maxf(60.0, 72.0 * reference_scale)
	var top_stats_width := clampf(reference_width * 0.34, 132.0, 158.0)
	var top_stats_right := maxf(10.0, 14.0 * reference_scale)
	bottom_stats_panel.offset_right = reference_left + reference_width - screen.x - top_stats_right
	bottom_stats_panel.offset_left = bottom_stats_panel.offset_right - top_stats_width
	bottom_stats_panel.offset_top = 13 + safe.y
	bottom_stats_panel.offset_bottom = 67 + safe.y
	# Keep the combat controls compact so the playfield remains visible on a
	# narrow portrait screen. HP and EXP are stacked directly above the skills.
	# Six touch targets need enough width for the icon, cooldown and shortcut
	# without colliding on a 360–460px portrait display.
	var dock_width := minf(usable_width - 12.0, reference_width * 0.96)
	var skill_gap := 5.0 if compact else 6.0
	var slot_count := maxi(1, _skill_panels.size())
	var slot_width := floorf((dock_width - float(slot_count - 1) * skill_gap) / float(slot_count))
	var slot_height := clampf(roundf(116.0 * reference_scale), 92.0, 132.0)
	var skill_list := action_dock.get_node_or_null("Controls/SkillList") as HBoxContainer
	if skill_list:
		skill_list.add_theme_constant_override("separation", int(skill_gap))
	for skill_panel in _skill_panels.values():
		(skill_panel as Control).custom_minimum_size = Vector2(slot_width, slot_height)
	action_dock.offset_left = -dock_width * 0.5
	action_dock.offset_right = dock_width * 0.5
	action_dock.offset_bottom = -32.0 * reference_scale - safe.w
	action_dock.offset_top = action_dock.offset_bottom - action_dock.get_combined_minimum_size().y
	_layout_encounter_strip()
	$MinimapContainer.offset_top = 112 + safe.y
	$MinimapContainer.offset_bottom = 272 + safe.y
	$MinimapContainer.offset_left = -176 - safe.z
	$MinimapContainer.offset_right = -16 - safe.z
	var compact_portrait := screen.y >= screen.x and screen.x < 600.0
	camera_zoom_control.offset_top = (284.0 if compact_portrait else 184.0) + safe.y
	camera_zoom_control.offset_bottom = camera_zoom_control.offset_top + 44.0
	_update_mobile_dpad_reserved_bottom()
	if is_instance_valid(_action_scrim):
		_action_scrim.offset_top = -clampf(screen.y * 0.31, 190.0, 360.0)


func _update_mobile_dpad_reserved_bottom() -> void:
	if dpad == null or not is_instance_valid(dpad) or action_dock == null:
		return
	if not dpad.has_method("set_reserved_bottom"):
		return
	var viewport := get_viewport()
	var screen := viewport.get_visible_rect().size
	var safe := UiStyle.safe_insets(viewport)
	var usable_width := screen.x - safe.x - safe.z
	var reference_width := usable_width if screen.y >= screen.x else minf(usable_width, 630.0)
	var reference_scale := reference_width / 552.0
	dpad.call("set_reserved_bottom",
		action_dock.get_combined_minimum_size().y + 32.0 * reference_scale + 12.0)


func _style_native_hud() -> void:
	if top_status_panel:
		# 상단 정보는 남기되 전체 폭을 덮는 남색/차콜 표면은 표시하지 않습니다.
		top_status_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	if bottom_stats_panel:
		bottom_stats_panel.add_theme_stylebox_override("panel", _flat_style(HUD_SURFACE, HUD_BORDER, 1, 9))
	var timer := time_label.get_parent() as PanelContainer
	timer.add_theme_stylebox_override("panel", _flat_style(HUD_SURFACE, HUD_BORDER, 1, 9))
	encounter_label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(14))
	boss_health.custom_minimum_size.y = 12
	exp_bar.custom_minimum_size.y = 12
	_hud_skill_normal_style = _flat_style(HUD_SKILL_SURFACE, HUD_BORDER, 1, 9)
	_hud_skill_selected_style = _flat_style(Color("#3b2d1c"), UiStyle.GOLD_BRIGHT, 2, 9)
	_hud_skill_disabled_style = _flat_style(Color("#171b20"), Color("#303840"), 1, 9)
	for key in CharacterSkillDatabase.COMBAT_SLOTS:
		var panel: Panel = _skill_panels[str(key)]
		panel.add_theme_stylebox_override("panel", _hud_skill_normal_style)
	MobileChrome.style_screen_secondary_action(pause_button)
	pause_button.text = "Ⅱ"
	pause_button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(20))
	pause_button.accessibility_name = "전투 일시정지"
	hp_bar.add_theme_stylebox_override("background", _flat_style(Color("#242a31"), Color("#69747d"), 1, 6))
	hp_bar.add_theme_stylebox_override("fill", _flat_style(Color("#ab392e"), Color("#e16c4c"), 2, 6))
	exp_bar.add_theme_stylebox_override("background", _flat_style(Color("#242a31"), Color("#69747d"), 1, 6))
	exp_bar.add_theme_stylebox_override("fill", _flat_style(Color("#b78632"), Color("#f0c15a"), 1, 6))
	if auto_battle_button:
		MobileChrome.style_screen_secondary_action(auto_battle_button)

func _load_hud_layout(index: int):
	var config := ConfigFile.new()
	if config.load(HUD_CONFIG_PATH) != OK: return
	var section := "preset_%d" % index
	var viewport := get_viewport()
	if viewport == null:
		return
	var screen := viewport.get_visible_rect().size
	var has_group_layout := config.has_section_key(section, "상단 상태 HUD") or config.has_section_key(section, "우측 스킬") or config.has_section_key(section, "하단 처치·골드")
	for key in _hud_controls:
		var value: Variant = config.get_value(section, str(key), {})
		if value is Dictionary and not value.is_empty():
			var c: Control = _hud_controls[key]
			c.set_anchors_preset(Control.PRESET_TOP_LEFT)
			c.position = Vector2(float(value.get("x", 0.0)) * screen.x, float(value.get("y", 0.0)) * screen.y)
			c.scale = Vector2.ONE * float(value.get("scale", 1.0))
			c.modulate.a = float(value.get("alpha", 1.0))
			c.visible = bool(value.get("visible", true))
	if not has_group_layout:
		_load_legacy_hud_layout(config, section, screen)

func _load_legacy_hud_layout(config: ConfigFile, section: String, screen: Vector2):
	var legacy_map := {
			"TopLeft": "상단 상태 HUD",
		"MinimapContainer": "미니맵",
		"BottomCenter": "우측 스킬"
	}
	for legacy_key in legacy_map:
		var value: Variant = config.get_value(section, legacy_key, {})
		if not (value is Dictionary) or value.is_empty():
			continue
		var control: Control = _hud_controls[legacy_map[legacy_key]]
		control.set_anchors_preset(Control.PRESET_TOP_LEFT)
		control.position = Vector2(float(value.get("x", 0.0)) * screen.x, float(value.get("y", 0.0)) * screen.y)
		control.scale = Vector2.ONE * float(value.get("scale", 1.0))
		control.modulate.a = float(value.get("alpha", 1.0))
		control.visible = bool(value.get("visible", true))

func _reset_hud_layout():
	for key in _hud_controls:
		var c: Control = _hud_controls[key]
		var d: Dictionary = _hud_defaults[key]
		c.anchor_left = d.anchors[0]; c.anchor_top = d.anchors[1]; c.anchor_right = d.anchors[2]; c.anchor_bottom = d.anchors[3]
		c.offset_left = d.offsets[0]; c.offset_top = d.offsets[1]; c.offset_right = d.offsets[2]; c.offset_bottom = d.offsets[3]
		c.scale = d.scale; c.modulate = d.modulate; c.visible = d.visible
		c.mouse_filter = d.mouse_filter
	_update_hud_overlap_warning()

func _cancel_hud_edit():
	for key in _hud_controls:
		var c: Control = _hud_controls[key]
		var d: Dictionary = _hud_before_edit[key]
		c.anchor_left = d.anchors[0]; c.anchor_top = d.anchors[1]; c.anchor_right = d.anchors[2]; c.anchor_bottom = d.anchors[3]
		c.offset_left = d.offsets[0]; c.offset_top = d.offsets[1]; c.offset_right = d.offsets[2]; c.offset_bottom = d.offsets[3]
		c.scale = d.scale; c.modulate = d.modulate; c.visible = d.visible; c.mouse_filter = d.mouse_filter
	_hud_editor.queue_free()
	_hud_editor = null
	layer = _hud_old_layer

func _restore_hud_mouse_filters():
	for key in _hud_controls:
		_hud_controls[key].mouse_filter = _hud_defaults[key].mouse_filter

func _update_hud_overlap_warning():
	if _hud_overlap_label == null: return
	var overlap := false
	for a in _hud_controls.values():
		if not a.visible: continue
		for b in _hud_controls.values():
			if a == b or not b.visible: continue
			if a.is_ancestor_of(b) or b.is_ancestor_of(a): continue
			if Rect2(a.global_position, a.size * a.scale).intersects(Rect2(b.global_position, b.size * b.scale)):
				overlap = true
	_hud_overlap_label.text = "⚠ HUD 요소가 겹칩니다" if overlap else "배치 정상"

# ------------------------------------------------------------
# ACTION BUTTONS (skills / items / combat controls)
# ------------------------------------------------------------

func _style_action_panels():
	_skill_panels = {
		"q": $BottomCenter/SkillContainer/SkillQ,
		"w": $BottomCenter/SkillContainer/SkillW,
		"e": $BottomCenter/SkillContainer/SkillE,
		"r": $BottomCenter/SkillContainer/SkillR,
		"d": $BottomCenter/SkillContainer/SkillD,
		"f": $BottomCenter/SkillContainer/SkillF
	}
	_ultimate_style_normal = UiStyle.hud_panel(UiStyle.RUST, Vector2.ZERO, 0.93)
	_ultimate_style_ready = _flat_style(HUD_SKILL_SURFACE, UiStyle.EVENT, 2, 9)
	_ultimate_style_queued_on = _flat_style(HUD_SKILL_SURFACE, UiStyle.AMBER, 2, 9)
	_ultimate_style_queued_off = _flat_style(HUD_SKILL_SURFACE, HUD_BORDER, 1, 9)
	for key in _skill_panels:
		var skill_panel := _skill_panels[key] as Control
		skill_panel.custom_minimum_size = Vector2(87, 83)
		if skill_panel is Panel:
			if str(key) == "r":
				skill_panel.add_theme_stylebox_override("panel", _ultimate_style_normal)
			else:
				skill_panel.add_theme_stylebox_override("panel", UiStyle.hud_panel(UiStyle.RUST, Vector2.ZERO, 0.93))
		if str(key) == "r":
			var gauge := ColorRect.new()
			gauge.name = "UltimateGauge"
			gauge.anchors_preset = Control.PRESET_TOP_WIDE
			gauge.offset_left = 3
			gauge.offset_right = 0
			gauge.offset_top = 2
			gauge.offset_bottom = 6
			gauge.color = UiStyle.GOLD
			gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			gauge.visible = false
			skill_panel.add_child(gauge)
		_add_skill_damage_label(skill_panel)
		var action_id: String = "skill_" + str(key)
		_setup_panel(skill_panel, action_id, Callable(self, "_cast_skill").bind(str(key)), _skill_tooltip.bind(str(key)))
	if pause_button:
		UiStyle.apply_button(pause_button)
		pause_button.text = "⏸"
		pause_button.tooltip_text = "전투 일시정지 [ESC]"

func _create_runtime_skill_panel(key: String) -> Panel:
	var panel := Panel.new()
	panel.name = "Skill" + key.to_upper()
	panel.custom_minimum_size = Vector2(48, 48)
	panel.add_theme_stylebox_override("panel", _flat_style(UiStyle.INK, UiStyle.STEEL_DARK, 1, 5))
	var stack := VBoxContainer.new()
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack.add_theme_constant_override("separation", 0)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(stack)
	var icon := Label.new()
	icon.name = "Icon"
	icon.size_flags_vertical = Control.SIZE_EXPAND_FILL
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	icon.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(20))
	stack.add_child(icon)
	var key_label := Label.new()
	key_label.name = "KeyLabel"
	key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key_label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(12))
	stack.add_child(key_label)
	_add_skill_damage_label(panel)
	$BottomCenter/SkillContainer.add_child(panel)
	return panel

func _add_skill_damage_label(panel: Control) -> void:
	if panel == null or panel.find_child("DamageLabel", true, false) != null:
		return
	var icon := panel.find_child("Icon", true, false) as Label
	var key := panel.find_child("KeyLabel", true, false) as Label
	if icon:
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon.offset_top = 3
		icon.offset_bottom = -58
		icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		icon.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(28))
	if key:
		key.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		key.offset_left = 4
		key.offset_right = -4
		key.offset_top = -23
		key.offset_bottom = -3
		key.grow_vertical = Control.GROW_DIRECTION_END
		key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		key.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(14))
		key.add_theme_color_override("font_color", UiStyle.MUTED)
		key.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var overlay := panel.get_node_or_null("CDOverlay") as Control
	if overlay:
		overlay.offset_bottom = -56
	var cooldown := panel.get_node_or_null("CDLabel") as Label
	if cooldown:
		cooldown.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		cooldown.offset_top = 6
		cooldown.offset_bottom = 32
		cooldown.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(16))
		cooldown.add_theme_color_override("font_color", UiStyle.IVORY)
	var damage_row := HBoxContainer.new()
	damage_row.name = "DamageRow"
	damage_row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	damage_row.offset_left = 3
	damage_row.offset_top = -52
	damage_row.offset_right = -3
	damage_row.offset_bottom = -26
	damage_row.alignment = BoxContainer.ALIGNMENT_CENTER
	damage_row.add_theme_constant_override("separation", 2)
	damage_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(damage_row)
	var damage_type := Label.new()
	damage_type.name = "DamageTypeLabel"
	damage_type.custom_minimum_size = Vector2(44, 0)
	damage_type.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	damage_type.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	damage_type.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(11))
	damage_type.add_theme_color_override("font_color", UiStyle.GOLD_BRIGHT)
	damage_type.add_theme_color_override("font_outline_color", Color("#171016"))
	damage_type.add_theme_constant_override("outline_size", 2)
	damage_type.mouse_filter = Control.MOUSE_FILTER_IGNORE
	damage_row.add_child(damage_type)
	var damage := Label.new()
	damage.name = "DamageLabel"
	damage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	damage.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	damage.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	damage.add_theme_color_override("font_color", UiStyle.IVORY)
	damage.add_theme_color_override("font_outline_color", Color("#171016"))
	damage.add_theme_constant_override("outline_size", 3)
	damage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	damage_row.add_child(damage)
	damage.resized.connect(_fit_skill_damage_label.bind(damage))
	_fit_skill_damage_label(damage)

func _fit_skill_damage_label(label: Label) -> void:
	var font := label.get_theme_font("font")
	var available_width := maxf(1.0, label.size.x)
	var font_size := clampi(roundi(available_width * 0.34), 18, 32)
	while font_size > 12 and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > available_width:
		font_size -= 1
	label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(font_size))
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

func _setup_panel(panel: Control, action_id: String, on_activate: Callable, tooltip_builder: Callable):
	if panel == null:
		return
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for child in panel.get_children():
		if child is Control:
			child.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var hold_timer := Timer.new()
	hold_timer.one_shot = true
	hold_timer.wait_time = 0.55
	hold_timer.timeout.connect(func():
		if not is_instance_valid(panel):
			return
		panel.set_meta("long_pressed", true)
		var skill_key := action_id.trim_prefix("skill_")
		if skill_key != "r" and skill_manager and skill_manager.has_method("toggle_skill_auto") and skill_manager.get("skill_auto_enabled").has(skill_key):
			skill_manager.call("toggle_skill_auto", skill_key)
		var info_value: Variant = tooltip_builder.call()
		var info: Dictionary = info_value if info_value is Dictionary else {}
		if skill_key == "r":
			info["body"] = str(info.get("body", "")) + " · 자동 전용 (게이지 100% + 범위 내 적 8명)"
		elif skill_manager and skill_manager.has_method("is_skill_auto_enabled") and skill_manager.get("skill_auto_enabled").has(skill_key):
			info["body"] = str(info.get("body", "")) + " · 자동 사용: " + ("ON" if bool(skill_manager.call("is_skill_auto_enabled", skill_key)) else "OFF")
		UiFeedback.show_tooltip(str(info.get("title", "")), str(info.get("body", "")), panel.get_global_rect().position + Vector2(0, panel.size.y + 8))
	)
	panel.add_child(hold_timer)

	var touch := {"index": -1, "origin": Vector2.ZERO}
	var cancel_touch := func():
		touch.index = -1
		if is_instance_valid(hold_timer):
			hold_timer.stop()
		if not is_instance_valid(panel):
			return
		UiStyle.press_feedback(panel, false)
		panel.set_meta("long_pressed", false)
		UiFeedback.hide_tooltip()
	var state_changed_cb: Callable = func(_state): cancel_touch.call()
	GameManager.state_changed.connect(state_changed_cb)
	panel.tree_exiting.connect(func():
		if GameManager.state_changed.is_connected(state_changed_cb):
			GameManager.state_changed.disconnect(state_changed_cb)
	)
	panel.visibility_changed.connect(func():
		if not is_instance_valid(panel) or not panel.is_visible_in_tree():
			cancel_touch.call()
	)
	panel.gui_input.connect(func(event: InputEvent):
		if get_tree().paused:
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
			UiStyle.press_feedback(panel, event.pressed)
			if event.pressed:
				on_activate.call()
			panel.accept_event()
		elif event is InputEventScreenTouch:
			if event.pressed and touch.index == -1:
				touch.index = event.index
				touch.origin = event.position
				panel.set_meta("long_pressed", false)
				UiStyle.press_feedback(panel, true)
				hold_timer.start()
			elif not event.pressed and event.index == touch.index:
				var tapped: bool = not event.canceled and not bool(panel.get_meta("long_pressed", false))
				tapped = tapped and Rect2(Vector2.ZERO, panel.size).has_point(event.position)
				cancel_touch.call()
				if tapped:
					on_activate.call()
			panel.accept_event()
		elif event is InputEventScreenDrag and event.index == touch.index:
			if event.position.distance_to(touch.origin) > 16.0:
				cancel_touch.call()
			panel.accept_event()
	)
	panel.mouse_entered.connect(func():
		if GameActions.is_mobile():
			return
		var info_value: Variant = tooltip_builder.call()
		var info: Dictionary = info_value if info_value is Dictionary else {}
		UiFeedback.show_tooltip(str(info.get("title", "")), str(info.get("body", "")), panel.get_global_rect().position + Vector2(0, panel.size.y + 8))
	)
	panel.mouse_exited.connect(func():
		UiStyle.press_feedback(panel, false)
		UiFeedback.hide_tooltip()
	)
	panel.set_meta("action_id", action_id)

func _build_battle_action_bar():
	_build_top_status_panel()
	_build_bottom_stats_panel()
	# 스테이지 전체를 덮던 남색 하단 스크림은 생성하지 않습니다.
	# 개별 스킬 패널만 대비를 제공하고 월드 배경은 그대로 노출합니다.
	_action_scrim = null
	action_dock = PanelContainer.new()
	action_dock.name = "ActionDock"
	action_dock.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	action_dock.grow_vertical = Control.GROW_DIRECTION_BEGIN
	action_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	action_dock.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	add_child(action_dock)
	var controls := VBoxContainer.new()
	controls.name = "Controls"
	controls.add_theme_constant_override("separation", 12)
	controls.alignment = BoxContainer.ALIGNMENT_END
	controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	action_dock.add_child(controls)
	var skill_list := HBoxContainer.new()
	skill_list.name = "SkillList"
	skill_list.add_theme_constant_override("separation", 8)
	skill_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skill_list.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_child(skill_list)
	for skill_panel in _skill_panels.values():
		_reparent_control(skill_panel as Control, skill_list)
	auto_battle_button = Button.new()
	auto_battle_button.name = "AutoBattleButton"
	auto_battle_button.custom_minimum_size = Vector2(112, 48)
	auto_battle_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	UiStyle.apply_button(auto_battle_button)
	auto_battle_button.toggle_mode = true
	auto_battle_button.pressed.connect(_toggle_auto_battle)
	auto_battle_button.mouse_entered.connect(func(): UiFeedback.show_tooltip("자동 스킬 시전", "준비된 액티브 스킬을 자동 시전합니다. · HP 70% 이하일 때 회복 스킬을 우선 사용합니다.", auto_battle_button.global_position + Vector2(0, 46)))
	auto_battle_button.mouse_exited.connect(func(): UiFeedback.hide_tooltip())
	controls.add_child(auto_battle_button)
	controls.move_child(auto_battle_button, 0)
	hp_level_row = HBoxContainer.new()
	hp_level_row.name = "HpLevelRow"
	hp_level_row.add_theme_constant_override("separation", 8)
	hp_level_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hp_level_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	controls.add_child(hp_level_row)
	controls.move_child(hp_level_row, 1)
	_reparent_control(level_label, hp_level_row)
	level_label.custom_minimum_size = Vector2(48, 24)
	level_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	level_label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(16))
	level_label.add_theme_color_override("font_color", UiStyle.GOLD_BRIGHT)
	UiStyle.ink_outline(level_label, 5)
	_reparent_control(hp_bar, hp_level_row)
	hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if exp_row != null:
		_reparent_control(exp_row, controls)
		controls.move_child(exp_row, 2)
		exp_row.add_theme_constant_override("separation", 8)
		exp_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var exp_caption := exp_row.get_child(0) as Label
		if exp_caption != null:
			exp_caption.custom_minimum_size = Vector2(48, 24)
			exp_caption.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			exp_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			exp_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			exp_caption.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(16))
		exp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		exp_bar.custom_minimum_size = Vector2(0, 14)
	hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(16))
	UiStyle.ink_outline(hp_label, 5)
	$BottomRight.visible = false
	var old_containers: Array[Control] = [$TopLeft, $TopRight, $BottomCenter, $BottomRight]
	for old_container in old_containers:
		old_container.visible = false
	# Dungeon gold remains in GameManager for rewards, but is not shown during play.
	# Menu, character, upgrade, and result screens use their own MobileChrome wallet.
	dungeon_gold_label.visible = false
	_style_hud_buttons()
	auto_battle_button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(14))
	_update_auto_battle_label()
	_layout_minimap()
	_build_camera_zoom_control()
	_layout_encounter_strip()
	_layout_dungeon_gold()

func _build_camera_zoom_control():
	camera_zoom_control = HBoxContainer.new()
	camera_zoom_control.name = "CameraZoomControl"
	camera_zoom_control.set_anchors_preset(Control.PRESET_TOP_LEFT)
	camera_zoom_control.offset_left = 22.0
	camera_zoom_control.offset_top = 184.0
	camera_zoom_control.offset_right = 300.0
	camera_zoom_control.offset_bottom = 222.0
	camera_zoom_control.add_theme_constant_override("separation", 4)
	camera_zoom_control.alignment = BoxContainer.ALIGNMENT_END
	camera_zoom_control.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var zoom_out := UiStyle.make_button("−", Vector2(36, 34))
	zoom_out.tooltip_text = "카메라 축소"
	zoom_out.pressed.connect(_adjust_game_camera_zoom.bind(-1))
	camera_zoom_control.add_child(zoom_out)
	var zoom_reset := UiStyle.make_button("기본", Vector2(48, 34))
	zoom_reset.tooltip_text = "카메라 거리를 기본값으로 되돌립니다."
	zoom_reset.pressed.connect(_reset_game_camera_zoom)
	camera_zoom_control.add_child(zoom_reset)
	var zoom_in := UiStyle.make_button("+", Vector2(36, 34))
	zoom_in.tooltip_text = "카메라 확대"
	zoom_in.pressed.connect(_adjust_game_camera_zoom.bind(1))
	camera_zoom_control.add_child(zoom_in)
	camera_view_button = UiStyle.make_button("쿼터뷰", Vector2(96, 48))
	camera_view_button.name = "CameraViewToggle"
	camera_view_button.visible = true
	camera_view_button.custom_minimum_size = Vector2(96, 48)
	camera_view_button.tooltip_text = "쿼터뷰와 숄더뷰 전환"
	camera_view_button.mouse_filter = Control.MOUSE_FILTER_STOP
	camera_view_button.focus_mode = Control.FOCUS_NONE
	camera_view_button.pressed.connect(_toggle_camera_view)
	camera_zoom_control.add_child(camera_view_button)
	add_child(camera_zoom_control)
	_update_camera_view_button()

func _adjust_game_camera_zoom(steps: int):
	if player_node == null or not is_instance_valid(player_node):
		player_node = get_tree().get_first_node_in_group("player")
	if player_node == null:
		return
	var camera := player_node.get_node_or_null("CameraPivot/SpringArm3D/Camera3D")
	if camera and camera.has_method("adjust_zoom"):
		camera.call("adjust_zoom", steps)

func _reset_game_camera_zoom():
	if player_node == null or not is_instance_valid(player_node):
		player_node = get_tree().get_first_node_in_group("player")
	if player_node == null:
		return
	var camera := player_node.get_node_or_null("CameraPivot/SpringArm3D/Camera3D")
	if camera and camera.has_method("reset_zoom"):
		camera.call("reset_zoom")

func _get_battle_camera() -> Node:
	if player_node == null or not is_instance_valid(player_node):
		player_node = get_tree().get_first_node_in_group("player")
	if player_node == null:
		return null
	return player_node.get_node_or_null("CameraPivot/SpringArm3D/Camera3D")

func _toggle_camera_view() -> void:
	var camera := _get_battle_camera()
	if camera == null or not camera.has_method("set_view_mode"):
		return
	var next_mode := "shoulder" if GameData.camera_view_mode != "shoulder" else "quarter"
	GameData.camera_view_mode = next_mode
	camera.call("set_view_mode", next_mode, true)
	_update_camera_view_button()
	get_viewport().set_input_as_handled()

func _update_camera_view_button() -> void:
	if not is_instance_valid(camera_view_button):
		return
	var camera := _get_battle_camera()
	var mode := GameData.camera_view_mode
	if camera != null and camera.has_method("get_view_mode"):
		mode = str(camera.call("get_view_mode"))
	camera_view_button.text = "숄더뷰" if mode == "shoulder" else "쿼터뷰"
	camera_view_button.tooltip_text = "현재 카메라: %s · 눌러 전환" % camera_view_button.text
func _build_top_status_panel():
	top_status_panel = PanelContainer.new()
	top_status_panel.name = "TopStatusPanel"
	top_status_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	# 상단 정보는 남기되 전체 폭을 덮는 남색/차콜 표면은 표시하지 않습니다.
	top_status_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	top_status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_status_panel)
	var stats := VBoxContainer.new()
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats.add_theme_constant_override("separation", 3)
	top_status_panel.add_child(stats)
	exp_bar.show_percentage = false
	exp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	exp_bar.custom_minimum_size = Vector2(112, 9)
	exp_bar.add_theme_stylebox_override("background", _flat_style(HUD_SURFACE, HUD_BORDER, 1, 5))
	exp_bar.add_theme_stylebox_override("fill", _flat_style(Color("#8bd4ae"), Color("#b5f2d1"), 1, 5))
	var stat_row := HBoxContainer.new()
	stat_row.name = "StatRow"
	stat_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stat_row.add_theme_constant_override("separation", 8)
	stat_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats.add_child(stat_row)
	for label in [dungeon_gold_label, kill_label]:
		_reparent_control(label, stat_row)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(20 if label == dungeon_gold_label else 16))
		label.add_theme_color_override("font_color", UiStyle.GOLD_BRIGHT if label == dungeon_gold_label else UiStyle.MUTED)
		UiStyle.ink_outline(label, 6)
	exp_row = HBoxContainer.new()
	exp_row.name = "ExpRow"
	exp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	exp_row.add_theme_constant_override("separation", 6)
	var exp_caption := UiStyle.make_label("EXP", 12, UiStyle.GOLD_BRIGHT)
	exp_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	exp_row.add_child(exp_caption)
	_reparent_control(exp_bar, exp_row)
	exp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	exp_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats.add_child(exp_row)
	top_status_panel.custom_minimum_size = Vector2(210.0, 60.0)
	$TopCenter.visible = false

func _build_bottom_stats_panel():
	bottom_stats_panel = PanelContainer.new()
	bottom_stats_panel.name = "KillPausePanel"
	bottom_stats_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	bottom_stats_panel.add_theme_stylebox_override("panel", _flat_style(HUD_SURFACE, HUD_BORDER, 1, 8))
	bottom_stats_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bottom_stats_panel)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 5)
	bottom_stats_panel.add_child(row)
	speed_button = UiStyle.make_button("×1", Vector2(48, 44))
	speed_button.name = "BattleSpeedButton"
	speed_button.tooltip_text = "전투 배속 전환"
	speed_button.pressed.connect(_toggle_battle_speed)
	row.add_child(speed_button)
	_reparent_control(pause_button, row)
	pause_button.custom_minimum_size = Vector2(46, 44)
	pause_button.text = "Ⅱ"
	settings_button = UiStyle.make_button("⚙", Vector2(46, 44))
	settings_button.name = "BattleSettingsButton"
	settings_button.tooltip_text = "전투 설정"
	settings_button.pressed.connect(_open_battle_settings)
	row.add_child(settings_button)

func _layout_dungeon_gold():
	if dungeon_gold_label:
		dungeon_gold_label.add_theme_color_override("font_color", UiStyle.GOLD_BRIGHT)

func _on_boss_defeated(defeated_count: int, next_reward_multiplier: float):
	_pulse_hud(encounter_strip, UiStyle.GOLD_BRIGHT, 0.42)
	UiFeedback.confirm_with_cancel(
		"보스 처치!",
		"보스 %d마리를 처치했습니다. 다음 보스를 쓰러뜨리면 보상이 %.1f배로 증가합니다. 계속 도전할까요?" % [defeated_count, next_reward_multiplier],
		GameManager.continue_boss_chain,
		GameManager.decline_boss_chain
	)

func _build_encounter_strip():
	encounter_strip = VBoxContainer.new()
	encounter_strip.name = "EncounterStrip"
	encounter_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	encounter_strip.add_theme_constant_override("separation", 2)
	add_child(encounter_strip)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	encounter_strip.add_child(header)
	battle_title_label = UiStyle.make_label("전투 진행 중", 14, UiStyle.IVORY)
	battle_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	battle_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(battle_title_label)
	var timer_plate := PanelContainer.new()
	timer_plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	timer_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timer_plate.custom_minimum_size.x = 100
	timer_plate.add_theme_stylebox_override("panel", _flat_style(HUD_SURFACE, HUD_BORDER, 1, 10))
	header.add_child(timer_plate)
	_reparent_control(time_label, timer_plate)
	time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	time_label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(22))
	time_label.add_theme_color_override("font_color", HUD_ACCENT)
	time_label.add_theme_color_override("font_outline_color", Color("#101824"))
	time_label.add_theme_constant_override("outline_size", 3)
	encounter_label = UiStyle.make_label("", 15)
	encounter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	encounter_label.add_theme_color_override("font_outline_color", Color("#101824"))
	encounter_label.add_theme_constant_override("outline_size", 3)
	encounter_strip.add_child(encounter_label)
	boss_health = ProgressBar.new()
	boss_health.custom_minimum_size.y = 9
	boss_health.show_percentage = false
	boss_health.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_health.add_theme_stylebox_override("background", _flat_style(Color("#221521"), Color.TRANSPARENT, 0, 4))
	boss_health.add_theme_stylebox_override("fill", _flat_style(Color("#cb595a"), Color.TRANSPARENT, 0, 4))
	encounter_strip.add_child(boss_health)
	_update_encounter_strip()

func _layout_encounter_strip():
	var viewport := get_viewport()
	if viewport == null:
		return
	var safe := UiStyle.safe_insets(viewport)
	var screen := viewport.get_visible_rect().size
	var usable_width := screen.x - safe.x - safe.z
	var reference_width := usable_width if screen.y >= screen.x else minf(usable_width, 630.0)
	var reference_scale := reference_width / 552.0
	var reference_left := safe.x + (usable_width - reference_width) * 0.5
	var strip_width := clampf(reference_width * 0.44, 150.0, 194.0)
	var compact := screen.x < 390.0
	encounter_strip.set_anchors_preset(Control.PRESET_TOP_LEFT)
	encounter_strip.offset_left = reference_left + 14.0 * reference_scale
	encounter_strip.offset_right = encounter_strip.offset_left + strip_width
	encounter_strip.offset_top = safe.y + 78.0 * reference_scale
	encounter_strip.offset_bottom = encounter_strip.offset_top + 58.0 * reference_scale
	battle_title_label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(11 if compact else 12))
	var timer_plate := time_label.get_parent() as PanelContainer
	timer_plate.custom_minimum_size.x = clampf(96.0 * reference_scale, 78.0, 104.0)

func _update_encounter_strip():
	if (boss_target == null or not is_instance_valid(boss_target) or bool(boss_target.get("is_dead"))) and _boss_scan_timer <= 0.0:
		boss_target = null
		_boss_scan_timer = 0.6
		if GameManager.battle_time >= maxf(0.0, GameManager.next_boss_time - 1.0):
			for enemy in get_tree().get_nodes_in_group("enemies"):
				if not is_instance_valid(enemy) or bool(enemy.get("is_dead")):
					continue
				var monster_id := str(enemy.get("monster_id"))
				if bool(MonsterManager.get_definition(monster_id).get("is_boss", false)):
					boss_target = enemy as Node3D
					break
	var remaining := maxf(0.0, GameManager.next_boss_time - GameManager.battle_time)
	var active := is_instance_valid(boss_target) and not bool(boss_target.get("is_dead"))
	var kill_text := kill_label.text if is_instance_valid(kill_label) else "⚔ 0"
	boss_health.visible = active
	if active:
		var definition := MonsterManager.get_definition(str(boss_target.get("monster_id")))
		battle_title_label.text = "보스 진행 중   %s" % kill_text
		encounter_label.text = str(definition.get("name", "보스"))
		boss_health.max_value = float(boss_target.get("max_hp"))
		boss_health.value = float(boss_target.get("current_hp"))
	elif GameManager.boss_decision_pending:
		battle_title_label.text = "보스 처치   %s" % kill_text
		encounter_label.text = "보스 처치"
	else:
		battle_title_label.text = "다음 보스  %s   %s" % [UiStyle.format_time(ceilf(remaining)), kill_text]
		encounter_label.text = ""

func _layout_minimap():
	var minimap_container := $MinimapContainer as Control
	minimap_container.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	minimap_container.offset_left = -176.0
	minimap_container.offset_top = 20.0
	minimap_container.offset_right = -16.0
	minimap_container.offset_bottom = 180.0
	minimap_container.visible = false

func _style_hud_buttons():
	MobileChrome.style_screen_secondary_action(pause_button)
	pause_button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(20))
	if speed_button:
		MobileChrome.style_screen_secondary_action(speed_button)
		speed_button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(14))
	if settings_button:
		MobileChrome.style_screen_secondary_action(settings_button)
		settings_button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(19))


func _pulse_hud(control: Control, tint: Color = UiStyle.GOLD_BRIGHT, duration: float = 0.32) -> void:
	if not is_instance_valid(control):
		return
	var instance_id := control.get_instance_id()
	var previous: Variant = _hud_pulse_tweens.get(instance_id)
	if previous is Tween and previous.is_running():
		previous.kill()
	var base_scale: Vector2 = control.get_meta("_hud_event_base_scale", control.scale)
	var base_modulate: Color = control.get_meta("_hud_event_base_modulate", control.modulate)
	control.set_meta("_hud_event_base_scale", base_scale)
	control.set_meta("_hud_event_base_modulate", base_modulate)
	var pulse_modulate := base_modulate.lerp(tint, 0.28)
	var tween := control.create_tween()
	_hud_pulse_tweens[instance_id] = tween
	tween.tween_property(control, "scale", base_scale * 1.045, duration * 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(control, "modulate", pulse_modulate, duration * 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(control, "scale", base_scale, duration * 0.66).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tween.parallel().tween_property(control, "modulate", base_modulate, duration * 0.66).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func _animate_hud_progress(bar: ProgressBar, value: float, duration: float = 0.18) -> void:
	if not is_instance_valid(bar):
		return
	var instance_id := bar.get_instance_id()
	var previous: Variant = _hud_progress_tweens.get(instance_id)
	if previous is Tween and previous.is_running():
		previous.kill()
	var target := clampf(value, bar.min_value, bar.max_value)
	if is_equal_approx(bar.value, target):
		bar.value = target
		return
	var tween := create_tween()
	_hud_progress_tweens[instance_id] = tween
	tween.tween_property(bar, "value", target, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _flat_style(bg: Color, border: Color, border_width: int, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.border_width_left = border_width
	style.border_width_top = border_width
	style.border_width_right = border_width
	style.border_width_bottom = border_width
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_left = radius
	style.corner_radius_bottom_right = radius
	style.corner_detail = 1
	return style

func _reparent_control(control: Control, new_parent: Control):
	var old_parent := control.get_parent()
	if old_parent:
		old_parent.remove_child(control)
	new_parent.add_child(control)


func _build_mobile_dpad():
	if not GameActions.is_mobile():
		if dpad and is_instance_valid(dpad):
			dpad.queue_free()
		dpad = null
		return
	if dpad and is_instance_valid(dpad):
		return
	dpad = VIRTUAL_DPAD.instantiate()
	dpad.set("use_combat_layout", true)
	add_child(dpad)
	call_deferred("_update_mobile_dpad_reserved_bottom")
	call_deferred("_update_mobile_dpad_touch_exclusions")

func _cast_skill(key: String):
	_resolve_skill_manager()
	if skill_manager == null or not is_instance_valid(skill_manager):
		UiFeedback.show_error("스킬 시스템을 찾을 수 없습니다.")
		return
	var panel := _skill_panels.get(key) as Control
	if panel:
		# HTML v6의 스킬 카드 클릭 피드백과 동일하게, 데이터 판정과
		# 무관한 눌림 연출만 먼저 보여줍니다.
		_pulse_hud(panel, UiStyle.GOLD_BRIGHT, 0.24)
	skill_manager.call("press_skill", key)

func _toggle_auto_battle():
	_resolve_skill_manager()
	var was_enabled := bool(skill_manager.get("auto_battle_enabled")) if skill_manager else true
	var enabled: bool = not was_enabled
	if skill_manager and skill_manager.has_method("set_auto_battle"):
		skill_manager.call("set_auto_battle", enabled)
	_update_auto_battle_label()
	if auto_battle_button and enabled != was_enabled:
		_pulse_hud(auto_battle_button, UiStyle.RECOVERY if enabled else UiStyle.MUTED, 0.30)

func _update_auto_battle_label():
	_resolve_skill_manager()
	var enabled := bool(skill_manager.get("auto_battle_enabled")) if skill_manager else true
	auto_battle_button.set_pressed_no_signal(enabled)
	auto_battle_button.text = "자동 시전: %s" % ("켜짐" if enabled else "꺼짐")
	if enabled:
		MobileChrome.style_screen_primary_action(auto_battle_button)
	else:
		MobileChrome.style_screen_secondary_action(auto_battle_button)

func _toggle_battle_speed() -> void:
	Engine.time_scale = 1.0 if is_equal_approx(Engine.time_scale, 2.0) else 2.0
	if speed_button:
		speed_button.text = "×2" if is_equal_approx(Engine.time_scale, 2.0) else "×1"
		speed_button.tooltip_text = "현재 전투 배속: %s" % speed_button.text
		_pulse_hud(speed_button, UiStyle.GOLD_BRIGHT, 0.26)

func _open_battle_settings() -> void:
	if settings_button:
		_pulse_hud(settings_button, UiStyle.GOLD_BRIGHT, 0.26)
	if GameManager.current_state == GameManager.GameState.PLAYING:
		GameManager.pause_game()
	var pause_menu := get_tree().get_first_node_in_group("pause_menu")
	if pause_menu == null and get_tree().current_scene:
		pause_menu = get_tree().current_scene.get_node_or_null("PauseMenu")
	var settings_ui := pause_menu.get_node_or_null("SettingsUI") if pause_menu else null
	if settings_ui and settings_ui.has_method("open"):
		settings_ui.call("open")

func _on_action_requested(action_id: String):
	match action_id:
		"skill_q", "skill_w", "skill_e", "skill_r", "skill_d", "skill_f":
			_cast_skill(action_id.trim_prefix("skill_"))
		"auto_battle":
			_toggle_auto_battle()
		"pause":
			GameManager.toggle_pause()

# ------------------------------------------------------------
# TOOLTIPS
# ------------------------------------------------------------

func _skill_tooltip(key: String) -> Dictionary:
	var skill_id := GameData.get_equipped_skill(key)
	var meta: Dictionary = GameData.skill_meta.get(skill_id, {})
	if meta.is_empty():
		return {"title": "빈 스킬 슬롯", "body": ""}
	var level := int(GameData.skill_levels.get(skill_id, 1))
	var cd := float(GameData.skill_cooldowns.get(skill_id, meta.get("base_cd", 1.0)))
	var dmg := float(meta.get("base_dmg_ratio", 1.0)) + float(meta.get("dmg_step", 0.0)) * (level - 1)
	var body := "%s · 쿨타임 %.1f초" % [str(meta.get("desc", "")), cd]
	if str(meta.get("cast_type", "")) != "heal" and str(meta.get("cast_type", "")) != "passive":
		body += " · 피해 계수 x%.2f · 범위 %.1f" % [dmg, float(meta.get("range", 0.0))]
	if not GameData.is_survival_skill_unlocked(skill_id):
		body += " · 서바이벌 Lv.%d에 습득" % int(meta.unlock_level)
	var current := 0.0
	if skill_manager and is_instance_valid(skill_manager):
		current = float(skill_manager.call("get_cooldown", key))
	if current > 0.05:
		body += " · ⏳ 쿨타임 %.1f초 남음" % current
	if key == "r":
		var charge := 0.0
		var charge_max := 1.0
		if skill_manager and is_instance_valid(skill_manager):
			charge = float(skill_manager.call("get_ultimate_charge"))
			charge_max = float(skill_manager.call("get_ultimate_charge_max"))
		body += " · 필살 자동 전용 · 게이지 %d%% (범위 내 적 8명 필요)" % int(100.0 * charge / maxf(0.001, charge_max))
	elif skill_manager and skill_manager.has_method("is_skill_auto_enabled") and skill_manager.get("skill_auto_enabled").has(key):
		body += " · 자동 사용: %s (길게 눌러 전환)" % ("ON" if bool(skill_manager.call("is_skill_auto_enabled", key)) else "OFF")
	body = UiStyle.single_line_text(body)
	return {"title": "%s %s" % [meta.name, GameActions.get_shortcut_text("skill_" + key)], "body": body}

func _update_skill_slot_labels():
	for slot in _skill_panels:
		var panel: Control = _skill_panels[slot]
		var skill_id := GameData.get_equipped_skill(str(slot))
		var meta: Dictionary = GameData.skill_meta.get(skill_id, {})
		var icon := panel.find_child("Icon", true, false) as Label
		if icon:
			icon.text = str(meta.get("icon", "—"))
		var key_label := panel.find_child("KeyLabel", true, false) as Label
		if key_label:
			if skill_id.is_empty():
				key_label.text = "—"
			elif not GameData.is_survival_skill_unlocked(skill_id):
				key_label.text = "Lv.%d" % int(meta.get("unlock_level", 1))
			elif str(slot) == "r":
				key_label.text = "필살 R"
			else:
				key_label.text = str(slot).to_upper() if GameActions.is_mobile() else GameActions.get_key_name("skill_" + str(slot))
		panel.tooltip_text = str(meta.get("name", "빈 스킬 슬롯"))
		var damage_label := panel.find_child("DamageLabel", true, false) as Label
		if damage_label:
			damage_label.text = _skill_damage_text(str(slot))
			_fit_skill_damage_label(damage_label)
			damage_label.tooltip_text = "예상 스킬 피해: %s" % damage_label.text if not damage_label.text.is_empty() else "피해 정보 없음"
		var damage_type_label := panel.find_child("DamageTypeLabel", true, false) as Label
		if damage_type_label:
			damage_type_label.text = _skill_damage_type_text(str(slot))
	_update_skill_availability()

func _skill_damage_type_text(key: String) -> String:
	var skill_id := GameData.get_equipped_skill(key)
	var meta: Dictionary = GameData.skill_meta.get(skill_id, {})
	if meta.is_empty():
		return ""
	var cast_type := str(meta.get("cast_type", ""))
	if cast_type == "heal":
		return "회복"
	if cast_type == "passive":
		return ""
	return "마법 피해" if bool(meta.get("uses_magic_power", false)) else "물리 피해"

func _skill_damage_text(key: String) -> String:
	var skill_id := GameData.get_equipped_skill(key)
	var meta: Dictionary = GameData.skill_meta.get(skill_id, {})
	if meta.is_empty() or str(meta.get("cast_type", "")) in ["heal", "passive"]:
		return ""
	var stats := GameData.get_character_stat_manager(GameData.get_leader_id())
	var uses_magic := bool(meta.get("uses_magic_power", false))
	var power := stats.mag_atk() if uses_magic else stats.phys_atk()
	power *= GameData.attack_damage_mult
	var level := int(GameData.skill_levels.get(skill_id, 1))
	var ratio := float(meta.get("base_dmg_ratio", 0.0)) + float(meta.get("dmg_step", 0.0)) * float(level - 1)
	var multiplier := 1.0 + GameData.get_survival_bonus("damage") + GameData.get_survival_bonus("damage_reckless") + GameData.get_survival_bonus("skill_damage")
	multiplier += GameData.get_survival_bonus("magic_damage") if uses_magic else GameData.get_survival_bonus("physical_damage")
	if str(meta.get("bonus_type", "")) == "fire":
		multiplier += GameData.get_survival_bonus("fire_damage")
	if str(meta.get("bonus_type", "")) == "area":
		multiplier += GameData.get_survival_bonus("area_damage")
	var sequence := PackedFloat32Array(meta.get("effect_sequence_damage_ratios", PackedFloat32Array()))
	if sequence.size() > 0:
		var base_ratio := maxf(0.001, float(meta.get("base_dmg_ratio", 1.0)))
		var sequence_total := 0.0
		for hit_ratio in sequence:
			sequence_total += float(hit_ratio) * ratio / base_ratio
		return "%d" % roundi(power * sequence_total * multiplier)
	return "%d" % roundi(power * ratio * multiplier)

func _update_skill_availability():
	if _skill_panels.is_empty():
		return
	for slot in _skill_panels:
		var skill_id := GameData.get_equipped_skill(str(slot))
		var panel: Control = _skill_panels[slot]
		var unlocked := GameData.is_survival_skill_unlocked(skill_id)
		panel.visible = true
		panel.modulate = Color.WHITE if unlocked else Color(0.58, 0.59, 0.67)
		if panel is Panel and _hud_skill_normal_style != null:
			panel.add_theme_stylebox_override(
				"panel",
				_hud_skill_normal_style if unlocked else _hud_skill_disabled_style
			)
	if action_dock != null and _hud_preset == 0 and (_hud_editor == null or not _hud_editor.visible):
		_layout_battle_hud()

# ------------------------------------------------------------
# SIGNALS / INPUT
# ------------------------------------------------------------

func _unhandled_input(event: InputEvent):
	if GameActions.is_capturing():
		return
	if get_tree().paused:
		return
	var action_id := GameActions.get_action_for_event(event)
	if action_id == "auto_battle" and GameActions.is_battle_action(action_id):
		GameActions.trigger(action_id)
		get_viewport().set_input_as_handled()

func _on_hp_changed(curr: float, maximum: float):
	var previous := _last_hp_value
	_last_hp_value = curr
	_hp_maximum_value = maximum
	hp_bar.max_value = maximum + _shield_value
	_animate_hud_progress(hp_bar, curr, 0.16)
	hp_label.text = "%d / %d" % [ceili(curr), ceili(maximum)]
	_update_shield_overlay()
	var took_damage := previous >= 0.0 and curr < previous - 0.001
	if previous >= 0.0 and not is_equal_approx(previous, curr):
		_pulse_hud(hp_bar, UiStyle.ATTACK if took_damage else UiStyle.RECOVERY, 0.24)
	if took_damage:
		_pulse_hud(hp_label, UiStyle.DANGER_EDGE, 0.30)
	_update_damage_feedback(curr, maximum, took_damage)

func _on_shield_changed(amount: float, _duration_remaining: float = 0.0) -> void:
	_shield_value = maxf(0.0, amount)
	if _hp_maximum_value <= 0.0 and player_node != null:
		_hp_maximum_value = float(player_node.get("max_hp"))
	hp_bar.max_value = _hp_maximum_value + _shield_value
	_update_shield_overlay()
	if _shield_value > 0.0:
		_pulse_hud(hp_bar, UiStyle.RECOVERY, 0.25)

func _on_exp_changed(curr: int, needed: int):
	var previous := _last_exp_value
	_last_exp_value = curr
	exp_bar.max_value = needed
	_animate_hud_progress(exp_bar, curr, 0.20)
	if previous >= 0.0 and curr > previous:
		_pulse_hud(exp_bar, UiStyle.RECOVERY, 0.24)

func _on_leveled_up(lvl: int):
	level_label.text = "Lv." + str(lvl)
	_pulse_hud(level_label, UiStyle.GOLD_BRIGHT, 0.48)
	_update_skill_slot_labels()

func _on_time_updated(time_sec: float):
	var mins := int(time_sec / 60.0)
	var secs = int(time_sec) % 60
	time_label.text = "%02d:%02d" % [mins, secs]
	var stage_info: Dictionary = GameData.stages.get(GameData.current_selected_stage_id, {})
	var stage_number := int(stage_info.get("stage_number", 1))
	stage_label.text = "STAGE %02d" % stage_number
	var current_gold := int(GameManager.dungeon_gold)
	if _last_dungeon_gold_value >= 0 and current_gold != _last_dungeon_gold_value:
		_pulse_hud(dungeon_gold_label, UiStyle.GOLD_BRIGHT, 0.30)
	_last_dungeon_gold_value = current_gold
	dungeon_gold_label.text = "🪙 %d" % current_gold

func _on_kill_count_changed(count: int):
	kill_label.text = "⚔ %d" % count
	if encounter_strip != null and is_instance_valid(encounter_strip):
		_update_encounter_strip()
	if _last_kill_value >= 0 and count > _last_kill_value:
		_pulse_hud(kill_label, UiStyle.RECOVERY, 0.24)
	_last_kill_value = count

func _on_skill_cooldown_updated(skill_key: String, current_cd: float, max_cd: float):
	var panel := _skill_panels.get(skill_key) as Control
	if panel == null:
		return
	var previous_cd := float(_last_cooldowns.get(skill_key, -1.0))
	_last_cooldowns[skill_key] = current_cd
	var overlay := panel.get_node_or_null("CDOverlay") as ColorRect
	if overlay:
		if current_cd > 0.05:
			overlay.visible = true
			var ratio = current_cd / max_cd
			overlay.anchor_top = 1.0 - ratio
		else:
			overlay.visible = false
	if skill_key == "r":
		_update_ultimate_status()
		return
	var label := panel.get_node_or_null("CDLabel") as Label
	if label:
		if current_cd > 0.05:
			label.visible = true
			label.text = "%.1f" % current_cd
		else:
			label.visible = false
	if previous_cd > 0.05 and current_cd <= 0.05:
		_pulse_hud(panel, UiStyle.RECOVERY, 0.28)

func _on_ultimate_charge_updated(_current: float, _max_charge: float) -> void:
	_update_ultimate_status()

func _on_skill_auto_cast(skill_key: String) -> void:
	var panel := _skill_panels.get(skill_key) as Control
	if panel:
		_pulse_hud(panel, UiStyle.EVENT, 0.28)
	if skill_key != "r":
		return
	_ultimate_flash_until = Time.get_ticks_msec() + 250
	_update_ultimate_status()

func _update_ultimate_status() -> void:
	if skill_manager == null or not is_instance_valid(skill_manager) or not skill_manager.has_method("get_ultimate_status"):
		return
	var panel := _skill_panels.get("r") as Control
	if panel == null:
		return
	var status_value: Variant = skill_manager.call("get_ultimate_status")
	var status: Dictionary = status_value if status_value is Dictionary else {}
	if status.is_empty():
		return
	var charge_ratio := float(status.get("charge_ratio", 0.0))
	var cooldown := float(status.get("cooldown", 0.0))
	var ready := bool(status.get("ready", false))
	var queued := bool(status.get("queued", false))
	var auto_enabled := bool(status.get("auto_enabled", true))
	var unlocked := bool(status.get("unlocked", true))
	var playing := bool(status.get("playing", false))
	var player_alive := bool(status.get("player_alive", true))
	var now := Time.get_ticks_msec()
	var flashing := now < _ultimate_flash_until
	if ready and not _last_ultimate_ready:
		_pulse_hud(panel, UiStyle.EVENT, 0.42)
	_last_ultimate_ready = ready
	var gauge := panel.get_node_or_null("UltimateGauge") as ColorRect
	if gauge:
		gauge.visible = charge_ratio > 0.001
		gauge.anchor_right = charge_ratio
		gauge.offset_right = 0.0
		gauge.color = UiStyle.EVENT if charge_ratio >= 0.999 else UiStyle.AMBER
	var label := panel.get_node_or_null("CDLabel") as Label
	if label:
		label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(20))
		label.add_theme_color_override("font_color", UiStyle.IVORY)
		if flashing:
			label.text = "발동"
			label.add_theme_color_override("font_color", UiStyle.EVENT)
			label.visible = true
		elif cooldown > 0.05:
			label.text = "%.1f" % cooldown
			label.visible = true
		elif not unlocked:
			label.visible = false
		elif not auto_enabled:
			label.text = "OFF"
			label.visible = true
		elif not playing or not player_alive:
			label.visible = false
		elif queued:
			label.text = "대기"
			label.visible = true
		elif charge_ratio < 0.999:
			label.text = "%d%%" % int(round(charge_ratio * 100.0))
			label.visible = true
		elif ready:
			label.text = "READY"
			label.add_theme_color_override("font_color", UiStyle.EVENT)
			label.visible = true
		else:
			label.visible = false
	var style: StyleBox = null
	if ready or flashing:
		style = _hud_skill_selected_style if _hud_skill_selected_style != null else _ultimate_style_ready
	elif queued:
		style = _ultimate_style_queued_on if int(now / 500) % 2 == 0 else _ultimate_style_queued_off
	else:
		style = _hud_skill_normal_style if _hud_skill_normal_style != null else _ultimate_style_normal
	if panel is Panel and style != null:
		var state_key := str(style.get_instance_id())
		if str(panel.get_meta("ultimate_style_state", "")) != state_key:
			panel.set_meta("ultimate_style_state", state_key)
			panel.add_theme_stylebox_override("panel", style)


func _on_pause_button_pressed():
	GameManager.toggle_pause()
