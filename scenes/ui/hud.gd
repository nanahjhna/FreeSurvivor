extends CanvasLayer

const SKILL_RANGE := preload("res://scripts/skill_range.gd")

@onready var hp_bar: ProgressBar = $TopLeft/Bars/HPBar
@onready var hp_label: Label = $TopLeft/Bars/HPBar/Label
@onready var exp_bar: ProgressBar = $TopLeft/Bars/ExpRow/EXPBar
@onready var level_label: Label = $TopLeft/PortraitPanel/LevelLabel
@onready var time_label: Label = $TopCenter/TimeLabel
@onready var stage_label: Label = $TopCenter/StageLabel
@onready var kill_label: Label = $TopRight/KillContainer/KillLabel
@onready var minimap_container: Control = $MinimapContainer

# Offscreen warning overlay
@onready var indicator_overlay: Control = $IndicatorOverlay
@onready var pause_button: Button = $TopRight/PauseButton

var player_node: Node3D = null
var skill_manager: Node = null
var _skill_manager_signal_connected := false
var dpad: CanvasLayer = null

var auto_battle_button: Button
var basic_attack_button: Button
var top_stack: VBoxContainer
var top_row: HBoxContainer
var top_controls: HBoxContainer
var _landscape_top_spacers: Array[Control] = []
var boss_row: VBoxContainer
var action_dock: PanelContainer
var hp_level_row: HBoxContainer
var _action_scrim: TextureRect
var battle_title_label: Label
var next_boss_label: Label
var boss_status_row: HBoxContainer
var timer_plate: PanelContainer
var boss_health: ProgressBar
var boss_health_value_label: Label
var minimap_slot: HBoxContainer
var boss_target: Node3D
var _boss_scan_timer := 0.0
var landscape_skill_grid: Control
var landscape_root: Control
var landscape_action_panel: PanelContainer
var landscape_action_cluster: Control
var landscape_mode_badge: PanelContainer
var landscape_status_panel: PanelContainer
var landscape_status_cluster: VBoxContainer
var landscape_exp_row: Control
var buff_status_panel: PanelContainer
var buff_status_title: Label
var buff_status_toggle: Button
var buff_status_rows: VBoxContainer
var _buff_details_expanded := false
var _landscape_manual_mode := false
var _auto_battle_before_landscape := true
var _indicator_update_timer: float = 0.0
var _hud_controls: Dictionary = {}
var _buff_status_controls: Dictionary = {}
var _buff_status_refresh_timer := 0.0

var _skill_panels: Dictionary = {}
var _skill_manager_resolve_timer := 0.0
const SKILL_MANAGER_RESOLVE_INTERVAL := 0.25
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

func _augment_branch_tint(branch: String) -> Color:
	match branch:
		"area": return Color("#ffbe64")
		"focus": return Color("#82caff")
		"utility": return Color("#8ae2a5")
	return Color.WHITE

func _augment_branch_title(branch: String) -> String:
	var key := str({"area": "UI_AUGMENT_BRANCH_AREA", "focus": "UI_AUGMENT_BRANCH_FOCUS", "utility": "UI_AUGMENT_BRANCH_UTILITY"}.get(branch, ""))
	return tr(key) if not key.is_empty() else ""

# HTML v6의 presentation-only HUD 이벤트 상태입니다. 실제 전투·저장 데이터는
# 읽기만 하고, 숫자 보간·펄스·상태 전환 연출만 여기서 관리합니다.
var _hud_pulse_tweens: Dictionary = {}
var _hud_progress_tweens: Dictionary = {}
var _last_hp_value: float = -1.0
var _last_exp_value: float = -1.0
var _last_kill_value: int = -1
var _last_level_value: int = -1
var _last_cooldowns: Dictionary = {}
var _last_ultimate_ready := false
var _damage_edge_controls: Array[ColorRect] = []
var _damage_feedback_tween: Tween
var _low_health_vignette: ColorRect
var _landscape_layout_positions: Dictionary = {}
var _landscape_layout_snapshot: Dictionary = {}
var _layout_edit_mode := false
var _layout_drag_control: Control = null
var _layout_drag_key := ""
var _layout_drag_touch_index := -1
var _layout_drag_position := Vector2.ZERO
var _landscape_action_style_applied := false
var _landscape_skill_styles: Dictionary[int, StyleBoxFlat] = {}

const VIRTUAL_DPAD: PackedScene = preload("res://scenes/ui/virtual_dpad.tscn")
const HUD_SURFACE := Color("#151a20")
const HUD_SKILL_SURFACE := Color("#20262d")
const HUD_BORDER := Color("#52606b")
const HUD_ACCENT := Color("#b9f3ff")
const PHYSICAL_DAMAGE_COLOR := Color("#ffc56e")
const MAGIC_DAMAGE_COLOR := Color("#9dd6ff")
const LAND_MARGIN := 18.0
const LAND_SKILL_SIDE := 78.0
const LAND_PRIMARY_SIDE := 112.0
const LAND_BUTTON_GAP := 8.0
const LAND_TOP_BUTTON_SIDE := 92.0
const LAND_SKILL_TOUCH_SIDE := 94.0
const LAND_PRIMARY_TOUCH_SIDE := 134.0
const LAND_ACTION_CLUSTER_SIZE := Vector2(480.0, 410.0)
const LAND_STICK_SIDE := 158.0
const VIRTUAL_DPAD_SCRIPT := preload("res://scenes/ui/virtual_dpad.gd")
const LAND_BASIC_ATTACK_HEIGHT := 50.0
const BUFF_STATUS_REFRESH_INTERVAL := 0.10
const HUD_LAYOUT_CONFIG_PATH := "user://hud_layout.cfg"
const HUD_LAYOUT_SECTION := "landscape_manual"

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_shield_overlay()
	_connect_signals()
	_style_action_panels()
	_load_landscape_layout()
	_build_top_stack()
	_build_buff_status_panel()
	_build_battle_action_bar()
	_build_mobile_dpad()
	_style_native_hud()
	_layout_top_stack()
	_layout_battle_hud()
	_build_damage_feedback_overlay()
	_build_low_health_vignette()
	_sync_landscape_manual_mode()
	_register_hud_controls()
	get_viewport().size_changed.connect(_on_viewport_resized)
	GameActions.action_requested.connect(_on_action_requested)
	GameActions.input_mode_changed.connect(_build_mobile_dpad)
	GameManager.state_changed.connect(_on_game_state_changed)
	LocalizationManager.locale_changed.connect(_on_locale_changed)
	var state_playing_cb: Callable = func(state):
		if not is_instance_valid(self):
			return
		if state == GameManager.GameState.PLAYING:
			_update_skill_slot_labels()
	GameManager.state_changed.connect(state_playing_cb)
	tree_exiting.connect(func():
		if GameManager.state_changed.is_connected(state_playing_cb):
			GameManager.state_changed.disconnect(state_playing_cb)
		if GameManager.state_changed.is_connected(_on_game_state_changed):
			GameManager.state_changed.disconnect(_on_game_state_changed)
	)
	_update_skill_slot_labels()
	_update_buff_status()
	_on_time_updated(GameManager.battle_time)
	_on_kill_count_changed(GameManager.kill_count)
	_on_leveled_up(GameData.player_level)
	_on_game_state_changed(GameManager.current_state)
	tree_exiting.connect(func():
		if is_equal_approx(Engine.time_scale, 2.0):
			Engine.time_scale = 1.0
	)

func _connect_signals():
	GameManager.time_updated.connect(_on_time_updated)
	GameManager.kill_count_changed.connect(_on_kill_count_changed)
	GameData.data_updated.connect(_update_skill_slot_labels)
	GameData.survival_modifiers_changed.connect(_on_survival_modifiers_changed)
	GameData.augment_changed.connect(_on_augment_changed)

	player_node = get_tree().get_first_node_in_group("player")
	if player_node:
		_setup_player(player_node)

func _setup_player(p: Node3D):
	if player_node != null and player_node.has_signal("basic_attack_step_changed") and player_node.basic_attack_step_changed.is_connected(_on_basic_attack_step_changed):
		player_node.basic_attack_step_changed.disconnect(_on_basic_attack_step_changed)
	player_node = p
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
	if p.has_signal("basic_attack_step_changed") and not p.basic_attack_step_changed.is_connected(_on_basic_attack_step_changed):
		p.basic_attack_step_changed.connect(_on_basic_attack_step_changed)
	skill_manager = p.get_node_or_null("SkillManager")
	_resolve_skill_manager()
	_update_basic_attack_button()


func _on_locale_changed(_locale: String) -> void:
	if not is_node_ready():
		return
	if is_instance_valid(pause_button):
		pause_button.tooltip_text = tr("UI_PAUSE_BATTLE_TOOLTIP")
	if is_instance_valid(speed_button):
		speed_button.tooltip_text = tr("UI_BATTLE_SPEED_TOOLTIP")
	if is_instance_valid(settings_button):
		settings_button.tooltip_text = tr("UI_BATTLE_SETTINGS_TOOLTIP")
	_update_auto_battle_label()
	_update_boss_row()
	_update_buff_status()
	_update_skill_slot_labels()
	_update_basic_attack_button()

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
		_update_boss_row()
	if GameManager.current_state == GameManager.GameState.PLAYING and not _buff_status_controls.is_empty():
		_buff_status_refresh_timer -= delta
		if _buff_status_refresh_timer <= 0.0:
			_buff_status_refresh_timer = BUFF_STATUS_REFRESH_INTERVAL
			_update_buff_timers()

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

func _build_low_health_vignette() -> void:
	_low_health_vignette = ColorRect.new()
	_low_health_vignette.name = "LowHealthVignette"
	_low_health_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_low_health_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = preload("res://scenes/ui/low_health_vignette.gdshader")
	_low_health_vignette.material = material
	_low_health_vignette.hide()
	add_child(_low_health_vignette)
	move_child(_low_health_vignette, 0)

func _refresh_low_health_vignette(state: int) -> void:
	if is_instance_valid(_low_health_vignette):
		_low_health_vignette.visible = state == GameManager.GameState.PLAYING \
			and _last_hp_value > 0.0 and _last_hp_value <= _hp_maximum_value * 0.30

func _update_damage_feedback(flash: bool) -> void:
	if flash:
		if _damage_feedback_tween != null and _damage_feedback_tween.is_running():
			_damage_feedback_tween.kill()
		_damage_feedback_tween = create_tween()
		_damage_feedback_tween.tween_method(
			_set_damage_edge_alpha,
			0.34,
			0.0,
			0.34
		).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		_set_damage_edge_alpha(0.0)

func _register_hud_controls():
	_hud_controls.clear()
	_hud_controls["상단 전투 HUD"] = top_stack
	_hud_controls["미니맵"] = minimap_container
	var screen := get_viewport().get_visible_rect().size
	if screen.x > screen.y:
		_hud_controls["상단 전투 HUD"] = top_row.get_node_or_null("StageSide")
		_hud_controls["가로 타이머"] = timer_plate
		_hud_controls["가로 상단 버튼"] = top_controls
		_hud_controls["가로 스킬 조작"] = landscape_action_panel
		_hud_controls["가로 HP/EXP"] = landscape_status_panel
	else:
		_hud_controls["하단 전투 조작"] = action_dock
	_update_mobile_dpad_touch_exclusions()

func _update_mobile_dpad_touch_exclusions() -> void:
	if not is_instance_valid(dpad) or not dpad.has_method("set_touch_exclusion_controls"):
		return
	var controls: Array[Control] = []
	for control_value in _hud_controls.values():
		if control_value is Control:
			controls.append(control_value)
	dpad.call("set_touch_exclusion_controls", controls)

func _on_viewport_resized() -> void:
	_finish_layout_drag()
	_layout_top_stack()
	_layout_battle_hud()
	_sync_landscape_manual_mode()
	_register_hud_controls()
	_update_shield_overlay()

func _sync_landscape_manual_mode() -> void:
	var screen := get_viewport().get_visible_rect().size
	var wants_manual := screen.x > screen.y and GameManager.current_location == GameManager.Location.BATTLE
	if wants_manual != _landscape_manual_mode:
		_resolve_skill_manager()
		if wants_manual:
			_auto_battle_before_landscape = (not not (skill_manager.get("auto_battle_enabled"))) if skill_manager else true
			if skill_manager and skill_manager.has_method("set_auto_battle"):
				skill_manager.call("set_auto_battle", false)
		elif skill_manager and skill_manager.has_method("set_auto_battle"):
			skill_manager.call("set_auto_battle", _auto_battle_before_landscape)
		_landscape_manual_mode = wants_manual
	GameManager.manual_landscape_reward_active = wants_manual
	if auto_battle_button:
		auto_battle_button.disabled = wants_manual
		if wants_manual:
			auto_battle_button.set_pressed_no_signal(false)
			auto_battle_button.text = tr("UI_MANUAL_BONUS")
			auto_battle_button.tooltip_text = tr("UI_MANUAL_REWARD_BONUS")
		else:
			auto_battle_button.tooltip_text = tr("UI_AUTO_CAST_TOOLTIP")
			_update_auto_battle_label()
	_update_basic_attack_button()

func _layout_top_stack() -> void:
	var viewport := get_viewport()
	if viewport == null or top_stack == null:
		return
	var safe := UiStyle.safe_insets(viewport)
	var screen := viewport.get_visible_rect().size
	if screen.x > screen.y:
		_layout_top_stack_landscape(screen, safe)
		_layout_buff_status(screen, safe)
		return
	_layout_top_stack_portrait(screen, safe)
	_layout_buff_status(screen, safe)
	_update_boss_row()

func _layout_buff_status(screen: Vector2, safe: Vector4) -> void:
	if not is_instance_valid(buff_status_panel) or not is_instance_valid(top_stack):
		return
	var landscape := screen.x > screen.y
	var usable_width := maxf(160.0, screen.x - safe.x - safe.z - 28.0)
	var panel_width := minf(260.0, usable_width)
	if landscape:
		panel_width = minf(190.0, usable_width)
		buff_status_title.visible = false
		buff_status_toggle.visible = true
		buff_status_rows.visible = _buff_details_expanded
	else:
		buff_status_title.visible = true
		buff_status_toggle.visible = false
		buff_status_rows.visible = true
	buff_status_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	buff_status_panel.offset_right = -safe.z - 14.0
	buff_status_panel.offset_left = buff_status_panel.offset_right - panel_width
	buff_status_panel.offset_top = top_stack.offset_bottom + 8.0
	buff_status_panel.offset_bottom = buff_status_panel.offset_top + buff_status_panel.get_combined_minimum_size().y

func _layout_top_stack_portrait(screen: Vector2, safe: Vector4) -> void:
	for spacer in _landscape_top_spacers:
		spacer.hide()
	timer_plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fit_top_row_labels(1.0)
	top_stack.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_stack.offset_left = safe.x + 14.0
	top_stack.offset_right = -safe.z - 14.0
	top_stack.offset_top = safe.y + 10.0
	top_stack.offset_bottom = top_stack.offset_top + top_stack.get_combined_minimum_size().y
	top_row.custom_minimum_size.y = 72.0
	var center_width := maxf(96.0, minf(130.0, (screen.x - safe.x - safe.z - 324.0) * 0.5))
	if timer_plate != null:
		timer_plate.custom_minimum_size = Vector2(center_width, 72.0)
	top_controls.custom_minimum_size = Vector2(150.0, 72.0)
	var stage_side := top_row.get_node_or_null("StageSide") as Control
	if stage_side:
		stage_side.custom_minimum_size = Vector2(150.0, 72.0)
	boss_health.custom_minimum_size = Vector2(0.0, 20.0)
	boss_health.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _layout_top_stack_landscape(screen: Vector2, safe: Vector4) -> void:
	var scale := _landscape_hud_scale(screen, safe)
	var ui_scale := maxf(scale, 0.82)
	var margin := LAND_MARGIN * scale
	for spacer in _landscape_top_spacers:
		spacer.show()
	timer_plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_fit_top_row_labels(scale)
	top_stack.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_stack.offset_left = safe.x + margin
	top_stack.offset_right = -safe.z - margin
	top_stack.offset_top = safe.y + 10.0 * scale
	top_stack.offset_bottom = top_stack.offset_top + top_stack.get_combined_minimum_size().y
	var row_gap := float(top_row.get_theme_constant("separation"))
	var button_gap := float(top_controls.get_theme_constant("separation"))
	var timer_width := 160.0 * ui_scale
	var available_width := screen.x - safe.x - safe.z - 2.0 * margin
	var max_button_side := (available_width - timer_width - 4.0 * (row_gap + button_gap)) / 6.0
	var button_side := maxf(1.0, minf(maxf(46.0, LAND_TOP_BUTTON_SIDE * scale), floorf(max_button_side)))
	var row_height := maxf(62.0 * ui_scale, button_side)
	var side_size := Vector2(maxf(142.0 * ui_scale, button_side * 3.0 + button_gap * 2.0), row_height)
	for button in [speed_button, pause_button, settings_button]:
		button.custom_minimum_size = Vector2.ONE * button_side
		button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(24.0 * ui_scale))
	top_row.custom_minimum_size.y = row_height
	top_controls.custom_minimum_size = side_size
	var stage_side := top_row.get_node_or_null("StageSide") as Control
	if stage_side:
		stage_side.custom_minimum_size = side_size
	timer_plate.custom_minimum_size = Vector2(timer_width, row_height)
	boss_health.custom_minimum_size = Vector2(300.0, 20.0) * ui_scale
	boss_health.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

func _fit_top_row_labels(scale: float) -> void:
	var ui_scale := maxf(scale, 0.82)
	time_label.custom_minimum_size.x = 72.0 * ui_scale
	kill_label.custom_minimum_size.x = 56.0 * ui_scale
	next_boss_label.custom_minimum_size.y = 20.0 * ui_scale
	time_label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(24.0 * ui_scale))
	kill_label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(14.0 * ui_scale))
	next_boss_label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(14.0 * ui_scale))
	stage_label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(16.0 * ui_scale))
	top_controls.add_theme_constant_override("separation", roundi(8.0 * ui_scale))
	for button in [speed_button, pause_button, settings_button]:
		button.custom_minimum_size = Vector2.ONE * maxf(46.0 * ui_scale, 44.0)
		button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(20.0 * ui_scale))

func _landscape_hud_scale(screen: Vector2, safe: Vector4) -> float:
	var usable := screen - Vector2(safe.x + safe.z, safe.y + safe.w)
	return clampf(minf(usable.x / 1120.0, usable.y / 720.0), 0.25, 2.5)

func _layout_battle_hud() -> void:
	var viewport := get_viewport()
	if viewport == null or action_dock == null:
		return
	var safe := UiStyle.safe_insets(viewport)
	var screen := viewport.get_visible_rect().size
	if screen.x > screen.y:
		_layout_battle_hud_landscape(screen, safe)
	else:
		_layout_battle_hud_portrait(screen, safe)
	_update_mobile_dpad_reserved_bottom()

func _layout_battle_hud_portrait(screen: Vector2, safe: Vector4) -> void:
	_layout_edit_mode = false
	var controls := action_dock.get_node_or_null("Controls") as VBoxContainer
	if not controls or not landscape_action_cluster or not landscape_status_cluster:
		return
	controls.hide()
	landscape_root.show()
	if is_instance_valid(landscape_mode_badge):
		landscape_mode_badge.visible = false
	action_dock.set_anchors_preset(Control.PRESET_FULL_RECT)
	action_dock.offset_left = 0.0
	action_dock.offset_top = 0.0
	action_dock.offset_right = 0.0
	action_dock.offset_bottom = 0.0
	var skill_list := action_dock.get_node_or_null("Controls/SkillList") as HBoxContainer
	if not skill_list:
		return
	_reparent_control(basic_attack_button, landscape_action_cluster)
	_reparent_control(auto_battle_button, landscape_status_cluster)
	_reparent_control(hp_level_row, landscape_status_cluster)
	_reparent_control(landscape_exp_row, landscape_status_cluster)
	if is_instance_valid(minimap_slot):
		_reparent_control(landscape_status_panel, minimap_slot)
		minimap_slot.move_child(landscape_status_panel, 0)
	for skill_panel in _skill_panels.values():
		_reparent_control(skill_panel as Control, landscape_skill_grid)
	_set_landscape_action_styles(true)
	auto_battle_button.visible = true
	basic_attack_button.visible = true
	var usable_width := screen.x - safe.x - safe.z
	var scale := clampf(usable_width / 860.0, 0.50, 0.74)
	var ui_scale := maxf(scale, 0.56)
	var margin := 10.0
	var safe_end := screen - Vector2(safe.z, safe.w)
	var skill_side := LAND_SKILL_TOUCH_SIDE * scale
	var primary_side := LAND_PRIMARY_TOUCH_SIDE * scale
	var cluster_size := _landscape_cluster_size() * scale
	landscape_action_cluster.custom_minimum_size = cluster_size
	landscape_action_cluster.size = cluster_size
	landscape_action_panel.size = cluster_size + Vector2(20.0, 18.0)
	landscape_action_panel.position = safe_end - Vector2.ONE * margin - landscape_action_panel.size
	basic_attack_button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(20.0 * scale))
	_apply_landscape_button_positions(cluster_size, skill_side, primary_side)
	_fit_status_bars(ui_scale)
	var status_width := clampf(usable_width * 0.46, 180.0, 320.0)
	landscape_status_cluster.custom_minimum_size = Vector2.ZERO
	landscape_status_cluster.add_theme_constant_override("separation", roundi(6.0 * ui_scale))
	landscape_status_panel.custom_minimum_size = Vector2(status_width, 0.0)
	landscape_status_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	landscape_status_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	landscape_status_panel.position = Vector2.ZERO
	_layout_minimap()
	_update_landscape_dpad_layout(screen, safe)

func _layout_battle_hud_landscape(screen: Vector2, safe: Vector4) -> void:
	var controls := action_dock.get_node_or_null("Controls") as VBoxContainer
	if not controls or not landscape_action_cluster or not landscape_status_cluster:
		return
	controls.hide()
	landscape_root.show()
	action_dock.set_anchors_preset(Control.PRESET_FULL_RECT)
	action_dock.offset_left = 0.0
	action_dock.offset_top = 0.0
	action_dock.offset_right = 0.0
	action_dock.offset_bottom = 0.0
	var skill_list := action_dock.get_node_or_null("Controls/SkillList") as HBoxContainer
	if not skill_list:
		return
	_reparent_control(auto_battle_button, landscape_action_cluster)
	_reparent_control(basic_attack_button, landscape_action_cluster)
	_reparent_control(landscape_status_panel, landscape_root)
	_reparent_control(hp_level_row, landscape_status_cluster)
	_reparent_control(landscape_exp_row, landscape_status_cluster)
	for skill_panel in _skill_panels.values():
		_reparent_control(skill_panel as Control, landscape_skill_grid)
	_set_landscape_action_styles(true)
	landscape_mode_badge.visible = true
	auto_battle_button.visible = false
	basic_attack_button.visible = true
	var scale := _landscape_hud_scale(screen, safe)
	var ui_scale := maxf(scale, 0.82)
	var margin := LAND_MARGIN * scale
	var safe_end := screen - Vector2(safe.z, safe.w)
	var skill_side := LAND_SKILL_TOUCH_SIDE * scale
	var primary_side := LAND_PRIMARY_TOUCH_SIDE * scale
	var cluster_size := _landscape_cluster_size() * scale
	landscape_action_cluster.custom_minimum_size = cluster_size
	landscape_action_cluster.size = cluster_size
	landscape_action_panel.size = cluster_size + Vector2(26.0, 22.0)
	landscape_action_panel.position = safe_end - Vector2.ONE * margin - landscape_action_panel.size
	landscape_mode_badge.custom_minimum_size = Vector2(124.0, 30.0) * ui_scale
	landscape_mode_badge.size = landscape_mode_badge.custom_minimum_size
	landscape_mode_badge.position = Vector2(safe_end.x - margin - landscape_mode_badge.size.x, landscape_action_panel.position.y - 6.0 * scale - landscape_mode_badge.size.y)
	var mode_badge_label := landscape_mode_badge.get_child(0) as Label
	if mode_badge_label:
		mode_badge_label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(14.0 * ui_scale))
	basic_attack_button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(20.0 * scale))
	_apply_landscape_button_positions(cluster_size, skill_side, primary_side)
	_fit_status_bars(ui_scale)
	var status_left := safe.x + (safe_end.x - safe.x) * VIRTUAL_DPAD_SCRIPT.LANDSCAPE_TOUCH_WIDTH + margin
	var status_right := landscape_action_panel.position.x - margin
	var status_width := minf(324.0 * scale, maxf(1.0, status_right - status_left))
	landscape_status_cluster.custom_minimum_size = Vector2.ZERO
	landscape_status_cluster.add_theme_constant_override("separation", roundi(6.0 * ui_scale))
	landscape_status_panel.custom_minimum_size = Vector2(status_width, 52.0 * ui_scale + 24.0)
	landscape_status_panel.size = landscape_status_panel.custom_minimum_size
	landscape_status_panel.position = Vector2((status_left + status_right - landscape_status_panel.size.x) * 0.5, safe_end.y - margin - landscape_status_panel.size.y)
	_layout_minimap()
	_update_landscape_dpad_layout(screen, safe)

func _fit_status_bars(scale: float) -> void:
	var bump := 1.15 if scale < 0.999 else 1.0
	hp_level_row.custom_minimum_size = Vector2(0.0, 24.0 * scale * bump)
	hp_level_row.add_theme_constant_override("separation", roundi(8.0 * scale))
	hp_bar.custom_minimum_size.y = 24.0 * scale * bump
	hp_label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(16.0 * scale * bump))
	level_label.custom_minimum_size = Vector2(48.0, 24.0 * scale * bump)
	level_label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(16.0 * scale * bump))
	landscape_exp_row.custom_minimum_size = Vector2(0.0, 14.0 * scale * bump)
	landscape_exp_row.add_theme_constant_override("separation", roundi(8.0 * scale))
	exp_bar.custom_minimum_size.y = 14.0 * scale * bump
	var exp_label := landscape_exp_row.get_node_or_null("ExpLabel") as Label
	if exp_label != null:
		exp_label.custom_minimum_size.x = 48.0 * scale * bump
		exp_label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(18.0 * scale * bump))

func _update_landscape_dpad_layout(screen: Vector2, safe: Vector4) -> void:
	if not is_instance_valid(dpad):
		return
	var is_landscape := screen.x > screen.y
	if dpad.has_method("set_landscape_layout"):
		var scale := _landscape_hud_scale(screen, safe)
		var half_side := LAND_STICK_SIDE * scale * 0.5
		var inset := LAND_MARGIN * scale + half_side
		var center := Vector2(safe.x + inset, screen.y - safe.w - inset)
		dpad.call("set_landscape_layout", is_landscape, center, LAND_STICK_SIDE * scale)

func _landscape_cluster_size() -> Vector2:
	return LAND_ACTION_CLUSTER_SIZE

func _default_landscape_layout_positions() -> Dictionary:
	# 평타를 오른손 엄지의 기준점으로 두고, 스킬을 그 주변에 부채꼴로
	# 배치합니다. 값은 각 컨트롤의 중심을 클러스터 안에서 정규화한 좌표입니다.
	# 오른쪽 위에서 아래쪽으로 Q/W/E, F, D, R이 이어져 한 손가락으로
	# 평타와 인접 스킬을 오갈 수 있도록 합니다.
	return {
		"basic_attack": Vector2(0.90, 0.78),
		"q": Vector2(0.14, 0.32),
		"w": Vector2(0.45, 0.12),
		"e": Vector2(0.76, 0.08),
		"r": Vector2(0.12, 0.68)
	}

func _load_landscape_layout() -> void:
	_landscape_layout_positions = _default_landscape_layout_positions()
	var config := ConfigFile.new()
	if config.load(HUD_LAYOUT_CONFIG_PATH) != OK:
		return
	# Older builds stored every slot, even if the user accepted one of the old
	# stock layouts. Those layouts should migrate to the new attack-centered
	# cluster, while an actually customized layout must remain untouched.
	var old_grid_cluster := Vector2(3.0 * (LAND_SKILL_SIDE + LAND_BUTTON_GAP) + LAND_PRIMARY_SIDE, 2.0 * LAND_SKILL_SIDE + LAND_BUTTON_GAP)
	var old_grid_column := (LAND_SKILL_SIDE + LAND_BUTTON_GAP) / (old_grid_cluster.x - LAND_SKILL_SIDE)
	var old_grid_defaults := {
		"basic_attack": Vector2.ONE,
		"q": Vector2.ZERO,
		"w": Vector2(old_grid_column, 0.0),
		"e": Vector2(old_grid_column * 2.0, 0.0),
		"r": Vector2(0.0, 1.0),
		"d": Vector2(old_grid_column, 1.0),
		"f": Vector2(old_grid_column * 2.0, 1.0)
	}
	var legacy_defaults := {
		"basic_attack": Vector2(0.78, 0.70), "q": Vector2(0.22, 0.22), "w": Vector2(0.50, 0.22),
		"e": Vector2(0.78, 0.22), "r": Vector2(0.18, 0.56), "d": Vector2(0.42, 0.56), "f": Vector2(0.30, 0.86)
	}
	var saved_positions := {}
	for key in _landscape_layout_positions.keys():
		var value: Variant = config.get_value(HUD_LAYOUT_SECTION, str(key), null)
		if value is Vector2:
			saved_positions[key] = value.clamp(Vector2.ZERO, Vector2.ONE)
	if saved_positions != old_grid_defaults and saved_positions != legacy_defaults:
		_landscape_layout_positions.merge(saved_positions, true)

func _save_landscape_layout() -> void:
	var config := ConfigFile.new()
	config.load(HUD_LAYOUT_CONFIG_PATH)
	for key in _landscape_layout_positions.keys():
		config.set_value(HUD_LAYOUT_SECTION, str(key), _landscape_layout_positions[key])
	config.save(HUD_LAYOUT_CONFIG_PATH)

func _apply_landscape_button_positions(cluster_size: Vector2, skill_side: float, primary_side: float) -> void:
	if not is_instance_valid(landscape_skill_grid):
		return
	landscape_skill_grid.size = cluster_size
	var skill_size := Vector2(skill_side, skill_side)
	for key in CharacterSkillDatabase.COMBAT_SLOTS:
		var panel := _skill_panels.get(key) as Control
		if panel == null:
			continue
		panel.custom_minimum_size = skill_size
		panel.size = skill_size
		_layout_skill_card_contents(panel, skill_side / LAND_SKILL_SIDE, 14.0)
		panel.position = _landscape_layout_control_position(str(key), skill_size, cluster_size)
	basic_attack_button.custom_minimum_size = Vector2(primary_side, primary_side)
	basic_attack_button.size = Vector2(primary_side, primary_side)
	basic_attack_button.position = _landscape_layout_control_position("basic_attack", Vector2(primary_side, primary_side), cluster_size)

func _landscape_layout_control_position(key: String, control_size: Vector2, area_size: Vector2) -> Vector2:
	var default_positions := _default_landscape_layout_positions()
	var center: Vector2 = _landscape_layout_positions.get(key, default_positions.get(key, Vector2(0.5, 0.5)))
	var min_center := control_size * 0.5
	var max_center := Vector2(
		maxf(min_center.x, area_size.x - min_center.x),
		maxf(min_center.y, area_size.y - min_center.y)
	)
	var clamped_center := Vector2(
		lerpf(min_center.x, max_center.x, clampf(center.x, 0.0, 1.0) if max_center.x > min_center.x else 0.5),
		lerpf(min_center.y, max_center.y, clampf(center.y, 0.0, 1.0) if max_center.y > min_center.y else 0.5)
	)
	return clamped_center - control_size * 0.5

func _capture_landscape_layout_position(key: String, control: Control) -> void:
	if not is_instance_valid(control) or not is_instance_valid(landscape_action_cluster):
		return
	var area_size := landscape_action_cluster.size
	if area_size.x <= 1.0 or area_size.y <= 1.0:
		return
	var travel := (area_size - control.size).max(Vector2.ONE)
	_landscape_layout_positions[key] = (control.position / travel).clamp(Vector2.ZERO, Vector2.ONE)

func _set_landscape_action_styles(landscape: bool) -> void:
	if not is_instance_valid(basic_attack_button) or _landscape_action_style_applied == landscape:
		return
	_landscape_action_style_applied = landscape
	_update_skill_panel_styles()
	if not landscape:
		UiStyle.apply_button(basic_attack_button, true)
		return
	var basic_normal := _flat_style(HUD_SKILL_SURFACE, HUD_ACCENT, 2, 999)
	var basic_hover := _flat_style(Color("#2b3540"), UiStyle.GOLD_BRIGHT, 2, 999)
	var basic_pressed := _flat_style(Color("#394652"), UiStyle.GOLD_BRIGHT, 3, 999)
	var basic_disabled := _flat_style(Color("#151a20"), Color("#303840"), 1, 999)
	basic_attack_button.add_theme_stylebox_override("normal", basic_normal)
	basic_attack_button.add_theme_stylebox_override("hover", basic_hover)
	basic_attack_button.add_theme_stylebox_override("pressed", basic_pressed)
	basic_attack_button.add_theme_stylebox_override("disabled", basic_disabled)


func _skill_style_for_layout(style: StyleBox) -> StyleBox:
	if not _landscape_action_style_applied or not style is StyleBoxFlat:
		return style
	var key := style.get_instance_id()
	if not _landscape_skill_styles.has(key):
		var rounded := style.duplicate() as StyleBoxFlat
		rounded.set_corner_radius_all(999)
		rounded.corner_detail = 8
		if style == _ultimate_style_normal:
			rounded.border_color = UiStyle.GOLD_BRIGHT
		_landscape_skill_styles[key] = rounded
	return _landscape_skill_styles[key]

func _layout_skill_card_contents(panel: Control, scale: float, damage_font_size: float = 10.0) -> void:
	var icon := panel.get_node_or_null("Icon") as Label
	if icon:
		icon.offset_bottom = 33.0 * scale
		icon.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(28.0 * scale))
	var key_label := panel.get_node_or_null("KeyLabel") as Label
	if key_label:
		key_label.offset_top = -23.0 * scale
		key_label.offset_bottom = -3.0 * scale
		key_label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(13.0 * scale))
	var damage_label := panel.get_node_or_null("DamageLabel") as Label
	if damage_label:
		damage_label.offset_top = 34.0 * scale
		damage_label.offset_bottom = 52.0 * scale
		damage_label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(damage_font_size * scale))
	var cd_label := panel.get_node_or_null("CDLabel") as Label
	if cd_label:
		cd_label.offset_top = 6.0 * scale
		cd_label.offset_bottom = 32.0 * scale
		cd_label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(16.0 * scale))
	var cd_overlay := panel.get_node_or_null("CDOverlay") as Control
	if cd_overlay:
		cd_overlay.offset_bottom = -23.0 * scale

func _bind_layout_edit_controls() -> void:
	var controls: Dictionary = {"basic_attack": basic_attack_button}
	for key in CharacterSkillDatabase.COMBAT_SLOTS:
		controls[key] = _skill_panels.get(key) as Control
	for key in controls.keys():
		var control := controls[key] as Control
		if control == null or control.get_meta("_layout_edit_bound", false):
			continue
		var captured_control := control
		var captured_key := str(key)
		control.gui_input.connect(func(event: InputEvent):
			_on_layout_edit_gui_input(captured_control, captured_key, event)
		)
		control.set_meta("_layout_edit_bound", true)

func _on_layout_edit_gui_input(control: Control, key: String, event: InputEvent) -> void:
	if not _layout_edit_mode or not is_instance_valid(control):
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_layout_drag_control = control
		_layout_drag_key = key
		_layout_drag_position = control.position
		_layout_drag_touch_index = -1
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch and event.pressed:
		_layout_drag_control = control
		_layout_drag_key = key
		_layout_drag_position = control.position
		_layout_drag_touch_index = event.index
		get_viewport().set_input_as_handled()

func _input(event: InputEvent) -> void:
	if not _layout_edit_mode or _layout_drag_control == null or not is_instance_valid(_layout_drag_control):
		return
	if event is InputEventMouseMotion and _layout_drag_touch_index == -1:
		_move_layout_drag(event.relative)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and _layout_drag_touch_index == -1:
		_finish_layout_drag()
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == _layout_drag_touch_index:
		_move_layout_drag(event.relative)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch and not event.pressed and event.index == _layout_drag_touch_index:
		_finish_layout_drag()
		get_viewport().set_input_as_handled()

func _move_layout_drag(delta: Vector2) -> void:
	if not is_instance_valid(_layout_drag_control) or not is_instance_valid(landscape_action_cluster):
		return
	var travel := (landscape_action_cluster.size - _layout_drag_control.size).max(Vector2.ZERO)
	_layout_drag_position = (_layout_drag_position + delta).clamp(Vector2.ZERO, travel)
	var target_rect := Rect2(_layout_drag_position, _layout_drag_control.size)
	var gap := _layout_drag_control.size.x * 0.06
	var controls := _skill_panels.values()
	controls.append(basic_attack_button)
	for node in controls:
		var other := node as Control
		if other == _layout_drag_control or not is_instance_valid(other):
			continue
		if target_rect.grow(gap).intersects(Rect2(other.position, other.size)):
			return
	_layout_drag_control.position = _layout_drag_position
	_capture_landscape_layout_position(_layout_drag_key, _layout_drag_control)

func _finish_layout_drag() -> void:
	_layout_drag_control = null
	_layout_drag_key = ""
	_layout_drag_touch_index = -1

func set_layout_edit_mode(enabled: bool) -> void:
	if enabled:
		if _layout_edit_mode:
			return
		_landscape_layout_snapshot = _landscape_layout_positions.duplicate(true)
		_layout_edit_mode = true
		_bind_layout_edit_controls()
		_layout_battle_hud()
		if is_instance_valid(action_dock):
			action_dock.visible = true
			action_dock.modulate.a = 1.0
		basic_attack_button.disabled = false
	else:
		_finish_layout_drag()
		_layout_edit_mode = false
		_landscape_layout_snapshot.clear()
		_on_game_state_changed(GameManager.current_state)

func save_layout_edit() -> void:
	_save_landscape_layout()
	set_layout_edit_mode(false)

func cancel_layout_edit() -> void:
	if not _landscape_layout_snapshot.is_empty():
		_landscape_layout_positions = _landscape_layout_snapshot.duplicate(true)
		_layout_battle_hud()
	set_layout_edit_mode(false)

func reset_layout_edit() -> void:
	_landscape_layout_positions = _default_landscape_layout_positions()
	_layout_battle_hud()

func _update_mobile_dpad_reserved_bottom() -> void:
	if dpad == null or not is_instance_valid(dpad) or action_dock == null:
		return
	if not dpad.has_method("set_reserved_bottom"):
		return
	var screen := get_viewport().get_visible_rect().size
	if screen.x > screen.y:
		dpad.call("set_reserved_bottom", 0.0)
	else:
		dpad.call("set_reserved_bottom", action_dock.get_combined_minimum_size().y + 44.0)


func _style_native_hud() -> void:
	if timer_plate != null:
		timer_plate.add_theme_stylebox_override("panel", _flat_style(HUD_SURFACE, HUD_BORDER, 1, 9))
	stage_label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(15))
	if next_boss_label:
		next_boss_label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(12))
		next_boss_label.add_theme_color_override("font_color", UiStyle.MUTED)
	stage_label.add_theme_color_override("font_color", UiStyle.GOLD_BRIGHT)
	battle_title_label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(16))
	boss_health.custom_minimum_size.y = 20
	exp_bar.custom_minimum_size.y = 14
	_hud_skill_normal_style = _flat_style(HUD_SKILL_SURFACE, HUD_BORDER, 1, 9)
	_hud_skill_selected_style = _flat_style(Color("#3b2d1c"), UiStyle.GOLD_BRIGHT, 2, 9)
	_hud_skill_disabled_style = _flat_style(Color("#171b20"), Color("#303840"), 1, 9)
	for key in CharacterSkillDatabase.COMBAT_SLOTS:
		var panel: Panel = _skill_panels[str(key)]
		panel.add_theme_stylebox_override("panel", _hud_skill_normal_style)
	_style_hud_buttons()
	hp_bar.add_theme_stylebox_override("background", _flat_style(Color("#242a31"), Color("#69747d"), 1, 6))
	hp_bar.add_theme_stylebox_override("fill", _flat_style(Color("#ab392e"), Color("#e16c4c"), 2, 6))
	exp_bar.add_theme_stylebox_override("background", _flat_style(Color("#242a31"), Color("#69747d"), 1, 6))
	exp_bar.add_theme_stylebox_override("fill", _flat_style(Color("#b78632"), Color("#f0c15a"), 1, 6))

# ------------------------------------------------------------
# ACTION BUTTONS (skills / items / combat controls)
# ------------------------------------------------------------

func _style_action_panels():
	_skill_panels = {
		"q": $BottomCenter/SkillContainer/SkillQ,
		"w": $BottomCenter/SkillContainer/SkillW,
		"e": $BottomCenter/SkillContainer/SkillE,
		"r": $BottomCenter/SkillContainer/SkillR
	}
	# D/F nodes remain in the scene only so old layouts/resources can load, but
	# they are not part of the four-slot combat UI.
	for legacy_name in ["SkillD", "SkillF"]:
		var legacy_panel := $BottomCenter/SkillContainer.get_node_or_null(legacy_name) as Control
		if legacy_panel:
			legacy_panel.visible = false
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
		var icon := skill_panel.find_child("Icon", true, false) as Label
		if icon:
			# Reserve a dedicated row below the icon for the damage value. The
			# previous full-card icon bounds caused the damage text to sit on top
			# of the skill icon.
			icon.set_anchors_preset(Control.PRESET_TOP_WIDE)
			icon.offset_left = 2
			icon.offset_right = -2
			icon.offset_top = 0
			icon.offset_bottom = 33
			icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			icon.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(28))
		var key_label := skill_panel.find_child("KeyLabel", true, false) as Label
		if key_label:
			key_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
			key_label.offset_left = 4
			key_label.offset_right = -4
			key_label.offset_top = -23
			key_label.offset_bottom = -3
			key_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			key_label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(13))
			key_label.add_theme_color_override("font_color", UiStyle.MUTED)
		var cd_label := skill_panel.find_child("CDLabel", true, false) as Label
		if cd_label:
			cd_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
			cd_label.offset_top = 6
			cd_label.offset_bottom = 32
			cd_label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(16))
			cd_label.add_theme_color_override("font_color", UiStyle.IVORY)
		var damage_label := skill_panel.get_node_or_null("DamageLabel") as Label
		if damage_label == null:
			damage_label = Label.new()
			damage_label.name = "DamageLabel"
			skill_panel.add_child(damage_label)
		damage_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
		damage_label.offset_left = 2
		damage_label.offset_right = -2
		damage_label.offset_top = 34
		damage_label.offset_bottom = 52
		damage_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		damage_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		damage_label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(10))
		damage_label.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.06, 0.95))
		damage_label.add_theme_constant_override("outline_size", 4)
		damage_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		damage_label.visible = false
		var cd_overlay := skill_panel.find_child("CDOverlay", true, false) as Control
		if cd_overlay:
			cd_overlay.offset_bottom = -23
		if str(key) == "r":
			var gauge := ColorRect.new()
			gauge.name = "UltimateGauge"
			gauge.anchors_preset = Control.PRESET_TOP_WIDE
			gauge.offset_left = 3
			gauge.offset_right = 0
			gauge.offset_top = 4
			gauge.offset_bottom = 8
			gauge.color = UiStyle.GOLD
			gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			gauge.visible = false
			skill_panel.add_child(gauge)
		var action_id: String = "skill_" + str(key)
		_setup_panel(skill_panel, action_id, Callable(self, "_cast_skill").bind(str(key)), _skill_tooltip.bind(str(key)))
	if pause_button:
		UiStyle.apply_button(pause_button)
		pause_button.text = "⏸"
		pause_button.tooltip_text = tr("UI_PAUSE_BATTLE_TOOLTIP")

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
		if skill_key != "r" and skill_manager and skill_manager.has_method("is_skill_auto_enabled") and skill_manager.get("skill_auto_enabled").has(skill_key):
			info["body"] = str(info.get("body", "")) + " · " + tr("UI_AUTO_USE_TOGGLE").format(["ON" if (not not (skill_manager.call("is_skill_auto_enabled", skill_key))) else "OFF"])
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
	var viewport := get_viewport()
	var cancel_on_resize := func():
		if touch.index >= 0:
			cancel_touch.call()
	viewport.size_changed.connect(cancel_on_resize)
	panel.tree_exiting.connect(func():
		if is_instance_valid(viewport) and viewport.size_changed.is_connected(cancel_on_resize):
			viewport.size_changed.disconnect(cancel_on_resize)
		if GameManager.state_changed.is_connected(state_changed_cb):
			GameManager.state_changed.disconnect(state_changed_cb)
	)
	panel.visibility_changed.connect(func():
		if not is_instance_valid(panel) or not panel.is_visible_in_tree():
			cancel_touch.call()
	)
	panel.gui_input.connect(func(event: InputEvent):
		if _layout_edit_mode or get_tree().paused or GameManager.current_state != GameManager.GameState.PLAYING:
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
				var tapped: bool = not event.canceled and not (not not (panel.get_meta("long_pressed", false)))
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
	controls.add_theme_constant_override("separation", 6)
	controls.alignment = BoxContainer.ALIGNMENT_END
	controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	action_dock.add_child(controls)
	var skill_list := HBoxContainer.new()
	skill_list.name = "SkillList"
	skill_list.add_theme_constant_override("separation", 6)
	skill_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skill_list.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_child(skill_list)
	for skill_panel in _skill_panels.values():
		_reparent_control(skill_panel as Control, skill_list)
	auto_battle_button = Button.new()
	auto_battle_button.name = "AutoBattleButton"
	auto_battle_button.custom_minimum_size = Vector2(150, 44)
	auto_battle_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	UiStyle.apply_button(auto_battle_button)
	auto_battle_button.toggle_mode = true
	auto_battle_button.pressed.connect(_toggle_auto_battle)
	auto_battle_button.mouse_entered.connect(func(): UiFeedback.show_tooltip(tr("UI_AUTO_SKILL_CAST"), tr("UI_AUTO_SKILL_CAST_HINT"), auto_battle_button.global_position + Vector2(0, 46)))
	auto_battle_button.mouse_exited.connect(func(): UiFeedback.hide_tooltip())
	controls.add_child(auto_battle_button)
	controls.move_child(auto_battle_button, 0)
	basic_attack_button = Button.new()
	basic_attack_button.name = "BasicAttackButton"
	basic_attack_button.custom_minimum_size = Vector2(150.0, 150.0)
	basic_attack_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	basic_attack_button.tooltip_text = tr("UI_BASIC_ATTACK_COMBO_TOOLTIP")
	UiStyle.apply_button(basic_attack_button, true)
	basic_attack_button.pressed.connect(_try_basic_attack)
	basic_attack_button.visible = false
	controls.add_child(basic_attack_button)
	hp_level_row = HBoxContainer.new()
	hp_level_row.name = "HpLevelRow"
	hp_level_row.custom_minimum_size.y = 24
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
	hp_bar.custom_minimum_size.y = 24
	hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	exp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	exp_bar.custom_minimum_size = Vector2(0, 14)
	exp_bar.size_flags_stretch_ratio = 1.0
	var exp_row := exp_bar.get_parent() as Control
	if exp_row != null:
		landscape_exp_row = exp_row
		exp_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var exp_label := exp_row.get_node_or_null("ExpLabel") as Label
		if exp_label != null:
			exp_label.text = "EXP"
			exp_label.custom_minimum_size.x = 48.0
			exp_label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(18))
			exp_label.add_theme_color_override("font_color", UiStyle.GOLD_BRIGHT)
		exp_row.add_theme_constant_override("separation", 8)
		_reparent_control(exp_row, controls)
		controls.move_child(exp_row, 2)
	else:
		_reparent_control(exp_bar, controls)
		controls.move_child(exp_bar, 2)
		landscape_exp_row = exp_bar
	hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(16))
	UiStyle.ink_outline(hp_label, 5)
	$BottomRight.visible = false
	var old_containers: Array[Control] = [$TopLeft, $TopRight, $BottomCenter, $BottomRight]
	for old_container in old_containers:
		old_container.visible = false
	landscape_root = Control.new()
	landscape_root.name = "LandscapeRoot"
	landscape_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	landscape_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	action_dock.add_child(landscape_root)
	landscape_action_panel = PanelContainer.new()
	landscape_action_panel.name = "LandscapeActionPanel"
	landscape_action_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The controls are already individually surfaced. A filled container here
	# creates the large dark rectangle seen behind the action buttons on Android
	# landscape, which makes the playfield harder to read and competes with the
	# buttons themselves. Keep the container for sizing/layout, but make its
	# surface fully transparent.
	landscape_action_panel.add_theme_stylebox_override("panel", _flat_style(Color(0.0, 0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0, 0.0), 0, 12))
	landscape_root.add_child(landscape_action_panel)
	var action_margin := MarginContainer.new()
	action_margin.add_theme_constant_override("margin_left", 12)
	action_margin.add_theme_constant_override("margin_top", 8)
	action_margin.add_theme_constant_override("margin_right", 12)
	action_margin.add_theme_constant_override("margin_bottom", 12)
	action_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	landscape_action_panel.add_child(action_margin)
	landscape_action_cluster = Control.new()
	landscape_action_cluster.name = "LandscapeActionCluster"
	landscape_action_cluster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	action_margin.add_child(landscape_action_cluster)
	landscape_mode_badge = PanelContainer.new()
	landscape_mode_badge.name = "LandscapeManualBadge"
	landscape_mode_badge.custom_minimum_size = Vector2(0.0, 42.0)
	landscape_mode_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	landscape_mode_badge.add_theme_stylebox_override("panel", _flat_style(Color("#3b2b18e8"), UiStyle.GOLD_BRIGHT, 1, 8))
	var badge_label := UiStyle.make_label(tr("UI_MANUAL_BONUS"), 12, UiStyle.GOLD_BRIGHT)
	badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	landscape_mode_badge.add_child(badge_label)
	landscape_root.add_child(landscape_mode_badge)
	landscape_skill_grid = Control.new()
	landscape_skill_grid.name = "LandscapeSkillGrid"
	landscape_skill_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	landscape_action_cluster.add_child(landscape_skill_grid)
	landscape_status_panel = PanelContainer.new()
	landscape_status_panel.name = "LandscapeStatusPanel"
	landscape_status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	landscape_status_panel.add_theme_stylebox_override("panel", _flat_style(Color("#101720fa"), Color("#8193a4"), 2, 12))
	landscape_root.add_child(landscape_status_panel)
	var status_margin := MarginContainer.new()
	status_margin.add_theme_constant_override("margin_left", 10)
	status_margin.add_theme_constant_override("margin_top", 10)
	status_margin.add_theme_constant_override("margin_right", 10)
	status_margin.add_theme_constant_override("margin_bottom", 10)
	status_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	landscape_status_panel.add_child(status_margin)
	landscape_status_cluster = VBoxContainer.new()
	landscape_status_cluster.name = "LandscapeStatusCluster"
	landscape_status_cluster.add_theme_constant_override("separation", 6)
	landscape_status_cluster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_margin.add_child(landscape_status_cluster)
	landscape_root.hide()
	_style_hud_buttons()
	auto_battle_button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(14))
	basic_attack_button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(15))
	_update_auto_battle_label()
	_update_basic_attack_button()
	_layout_minimap()

func _build_top_stack() -> void:
	top_stack = VBoxContainer.new()
	top_stack.name = "TopStack"
	top_stack.add_theme_constant_override("separation", 3)
	top_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_stack)
	top_row = HBoxContainer.new()
	top_row.name = "TopRow"
	top_row.add_theme_constant_override("separation", 4)
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_stack.add_child(top_row)
	var stage_side := PanelContainer.new()
	stage_side.name = "StageSide"
	stage_side.custom_minimum_size = Vector2(150.0, 48.0)
	stage_side.add_theme_stylebox_override("panel", _flat_style(HUD_SURFACE, HUD_BORDER, 1, 9))
	top_row.add_child(stage_side)
	_reparent_control(stage_label, stage_side)
	stage_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stage_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_add_landscape_top_spacer()
	timer_plate = PanelContainer.new()
	timer_plate.name = "TimerPlate"
	timer_plate.custom_minimum_size = Vector2(100.0, 72.0)
	timer_plate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	timer_plate.add_theme_stylebox_override("panel", _flat_style(HUD_SURFACE, HUD_BORDER, 1, 9))
	timer_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(timer_plate)
	var timer_content := VBoxContainer.new()
	timer_content.name = "TimerContent"
	timer_content.alignment = BoxContainer.ALIGNMENT_CENTER
	timer_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timer_plate.add_child(timer_content)
	var timer_main_row := HBoxContainer.new()
	timer_main_row.name = "TimerMainRow"
	timer_main_row.add_theme_constant_override("separation", 6)
	timer_main_row.alignment = BoxContainer.ALIGNMENT_CENTER
	timer_main_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timer_content.add_child(timer_main_row)
	_reparent_control(time_label, timer_main_row)
	time_label.custom_minimum_size = Vector2(64.0, 0.0)
	time_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	time_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	time_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	time_label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(22))
	time_label.add_theme_color_override("font_color", HUD_ACCENT)
	_reparent_control(kill_label, timer_main_row)
	kill_label.custom_minimum_size = Vector2(46.0, 0.0)
	kill_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	kill_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	kill_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	kill_label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(12))
	kill_label.add_theme_color_override("font_color", UiStyle.MUTED)
	next_boss_label = UiStyle.make_label(tr("UI_NEXT_BOSS_TIME").format(["00:30"]), 12, UiStyle.MUTED)
	next_boss_label.name = "NextBossLabel"
	next_boss_label.custom_minimum_size = Vector2(0.0, 18.0)
	next_boss_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	next_boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	next_boss_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	next_boss_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timer_content.add_child(next_boss_label)
	_add_landscape_top_spacer()
	top_controls = HBoxContainer.new()
	top_controls.name = "TopControls"
	top_controls.custom_minimum_size = Vector2(150.0, 72.0)
	top_controls.add_theme_constant_override("separation", 6)
	top_controls.alignment = BoxContainer.ALIGNMENT_END
	top_row.add_child(top_controls)
	speed_button = UiStyle.make_button("×1", Vector2(42, 42))
	speed_button.name = "BattleSpeedButton"
	speed_button.tooltip_text = tr("UI_BATTLE_SPEED_TOOLTIP")
	speed_button.pressed.connect(_toggle_battle_speed)
	top_controls.add_child(speed_button)
	_reparent_control(pause_button, top_controls)
	pause_button.custom_minimum_size = Vector2(42, 42)
	pause_button.text = "Ⅱ"
	settings_button = UiStyle.make_button("⚙", Vector2(42, 42))
	settings_button.name = "BattleSettingsButton"
	settings_button.tooltip_text = tr("UI_BATTLE_SETTINGS_TOOLTIP")
	settings_button.pressed.connect(_open_battle_settings)
	top_controls.add_child(settings_button)
	boss_row = VBoxContainer.new()
	boss_row.name = "BossRow"
	boss_row.add_theme_constant_override("separation", 4)
	boss_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_stack.add_child(boss_row)
	var status_row := HBoxContainer.new()
	status_row.name = "BossStatusRow"
	status_row.add_theme_constant_override("separation", 8)
	boss_row.add_child(status_row)
	boss_status_row = status_row
	battle_title_label = UiStyle.make_label(tr("UI_NEXT_BOSS_TIME").format(["00:30"]), 14, UiStyle.IVORY)
	battle_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	battle_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_row.add_child(battle_title_label)
	var tree_points := UiStyle.make_label("", 14, UiStyle.GOLD_BRIGHT)
	tree_points.name = "SkillPointsBadge"
	tree_points.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tree_points.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_row.add_child(tree_points)
	var update_tree_points := func(points: int):
		tree_points.visible = points > 0
		tree_points.text = tr("UI_SKILL_POINTS_COUNT").format([points])
	GameData.skill_points_changed.connect(update_tree_points)
	tree_points.tree_exiting.connect(func(): GameData.skill_points_changed.disconnect(update_tree_points))
	update_tree_points.call(GameData.run_skill_points)
	var skill_tree := preload("res://scenes/ui/skill_tree_panel.gd").new()
	skill_tree.name = "BattleSkillTree"
	add_child(skill_tree)
	var augment_cards := preload("res://scenes/ui/level_up_panel.tscn").instantiate()
	augment_cards.name = "BattleAugmentCards"
	add_child(augment_cards)
	boss_health = ProgressBar.new()
	boss_health.name = "BossHealth"
	boss_health.custom_minimum_size = Vector2(0.0, 20.0)
	boss_health.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_health.show_percentage = false
	boss_health.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_health.add_theme_stylebox_override("background", _flat_style(Color("#221521"), Color("#80505b"), 1, 6))
	boss_health.add_theme_stylebox_override("fill", _flat_style(Color("#e04f55"), Color("#ffd0b0"), 1, 6))
	boss_health_value_label = UiStyle.make_label("", 12, UiStyle.IVORY)
	boss_health_value_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	boss_health_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_health_value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	boss_health_value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_health.add_child(boss_health_value_label)
	boss_row.add_child(boss_health)
	boss_health.hide()
	minimap_slot = HBoxContainer.new()
	minimap_slot.name = "MinimapSlot"
	minimap_slot.custom_minimum_size = Vector2(0.0, 184.0)
	minimap_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	minimap_slot.alignment = BoxContainer.ALIGNMENT_BEGIN
	minimap_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_row.add_child(minimap_slot)
	_reparent_control(minimap_container, minimap_slot)
	minimap_container.custom_minimum_size = Vector2(160.0, 184.0)
	minimap_container.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	minimap_container.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	minimap_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_hud_buttons()
	_update_boss_row()

func _add_landscape_top_spacer() -> void:
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.hide()
	top_row.add_child(spacer)
	_landscape_top_spacers.append(spacer)

func _build_buff_status_panel() -> void:
	buff_status_panel = PanelContainer.new()
	buff_status_panel.name = "BuffStatusPanel"
	buff_status_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	buff_status_panel.visible = false
	buff_status_panel.add_theme_stylebox_override("panel", _flat_style(Color("#121920"), Color("#5f8590"), 1, 9))
	add_child(buff_status_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_top", 7)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_bottom", 7)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	buff_status_panel.add_child(margin)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 4)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(content)

	buff_status_title = UiStyle.make_label(tr("UI_ACTIVE_BUFFS"), 14, HUD_ACCENT)
	buff_status_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	buff_status_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(buff_status_title)
	buff_status_toggle = UiStyle.make_button(tr("UI_BUFFS"), Vector2(0, 30))
	buff_status_toggle.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(12))
	buff_status_toggle.tooltip_text = tr("UI_SHOW_ACTIVE_BUFFS")
	buff_status_toggle.visible = false
	buff_status_toggle.pressed.connect(func():
		_buff_details_expanded = not _buff_details_expanded
		_update_buff_status()
	)
	content.add_child(buff_status_toggle)

	buff_status_rows = VBoxContainer.new()
	buff_status_rows.add_theme_constant_override("separation", 3)
	buff_status_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(buff_status_rows)
	buff_status_panel.minimum_size_changed.connect(_refresh_buff_panel_layout)

func _make_buff_status_row(buff_id: String, definition: Dictionary) -> Dictionary:
	var row := HBoxContainer.new()
	row.name = "Buff_%s" % buff_id
	row.custom_minimum_size = Vector2(0.0, 32.0)
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var color_value: Variant = definition.get("color", HUD_ACCENT)
	var buff_color: Color = color_value if color_value is Color else HUD_ACCENT
	var icon := UiStyle.make_label("●", 15, buff_color)
	icon.custom_minimum_size = Vector2(15.0, 0.0)
	icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 0)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(info)
	var name_label := UiStyle.make_label(str(definition.get("name", buff_id)), 13, UiStyle.IVORY)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(name_label)
	var effect_label := UiStyle.make_label(str(definition.get("effect_text", tr("UI_BUFF_APPLIED"))), 11, UiStyle.MUTED)
	effect_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	effect_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(effect_label)

	var timer_label := UiStyle.make_label("", 14, buff_color)
	timer_label.custom_minimum_size = Vector2(42.0, 0.0)
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	timer_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	timer_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(timer_label)
	return {"row": row, "timer": timer_label, "seconds": 0}

func _on_survival_modifiers_changed() -> void:
	_update_skill_damage_labels()
	_update_buff_status()


func _on_augment_changed(slot: String, tier: int) -> void:
	_update_skill_slot_labels()
	if GameData.augment_run.awakened:
		_on_leveled_up(GameData.player_level)
	var panel := _skill_panels.get(slot) as Control
	if panel != null:
		var icon := panel.find_child("Icon", true, false) as Label
		var state: Dictionary = GameData.augment_run.get_state(GameData.get_equipped_skill(slot))
		if icon != null:
			_pulse_hud(icon, _augment_branch_tint(str(state.get("branch", ""))), 0.32 if tier >= 4 else 0.20)

func _refresh_buff_panel_layout() -> void:
	if buff_status_panel.visible:
		var viewport := get_viewport()
		_layout_buff_status(viewport.get_visible_rect().size, UiStyle.safe_insets(viewport))

func _update_buff_status() -> void:
	if not is_instance_valid(buff_status_panel) or not is_instance_valid(buff_status_rows):
		return
	var active_ids: Array[String] = []
	for buff_id_value in GameData.shrine_buffs.keys():
		var buff_id := str(buff_id_value)
		var entry: Dictionary = GameData.shrine_buffs[buff_id_value]
		if float(entry.get("remaining", 0.0)) > 0.0:
			active_ids.append(buff_id)
	active_ids.sort()

	for existing_id_value in _buff_status_controls.keys():
		var existing_id := str(existing_id_value)
		if active_ids.has(existing_id):
			continue
		var stale_info: Dictionary = _buff_status_controls[existing_id_value]
		var stale_row := stale_info.get("row") as Control
		if is_instance_valid(stale_row):
			stale_row.hide()
			stale_row.queue_free()
		_buff_status_controls.erase(existing_id_value)

	for buff_id in active_ids:
		if _buff_status_controls.has(buff_id):
			continue
		var definition := GameData.get_shrine_buff_definition(buff_id)
		if definition.is_empty():
			continue
		var row_info := _make_buff_status_row(buff_id, definition)
		_buff_status_controls[buff_id] = row_info
		buff_status_rows.add_child(row_info["row"])

	var active_count := _buff_status_controls.size()
	var hide_hud := GameManager.current_state in [GameManager.GameState.LEVEL_UP, GameManager.GameState.BOSS_DECISION, GameManager.GameState.VICTORY, GameManager.GameState.GAME_OVER]
	buff_status_panel.visible = active_count > 0 and not hide_hud
	if active_count > 0:
		buff_status_title.text = tr("UI_ACTIVE_BUFFS_COUNT").format([active_count])
		buff_status_toggle.text = tr("UI_BUFFS_TOGGLE").format([active_count, tr("UI_COLLAPSE") if _buff_details_expanded else tr("UI_DETAILS")])
		_update_buff_timers()
		_refresh_buff_panel_layout()

func _update_buff_timers() -> void:
	for buff_id in _buff_status_controls:
		var entry: Dictionary = GameData.shrine_buffs.get(buff_id, {})
		var seconds := maxi(1, ceili(float(entry.get("remaining", 0.0))))
		var row_info: Dictionary = _buff_status_controls[buff_id]
		if seconds == int(row_info["seconds"]):
			continue
		row_info["seconds"] = seconds
		var timer_label := row_info["timer"] as Label
		timer_label.text = "%ds" % seconds

func _update_boss_row():
	if (boss_target == null or not is_instance_valid(boss_target) or (not not (boss_target.get("is_dead")))) and _boss_scan_timer <= 0.0:
		boss_target = null
		_boss_scan_timer = 0.6
		if GameManager.battle_time >= maxf(0.0, GameManager.next_boss_time - 1.0):
			for enemy in get_tree().get_nodes_in_group("enemies"):
				if not is_instance_valid(enemy) or (not not (enemy.get("is_dead"))):
					continue
				var monster_id := str(enemy.get("monster_id"))
				if (not not (MonsterManager.get_definition(monster_id).get("is_boss", false))):
					boss_target = enemy as Node3D
					break
	var remaining := maxf(0.0, GameManager.next_boss_time - GameManager.battle_time)
	var active: bool = is_instance_valid(boss_target) and not (not not (boss_target.get("is_dead")))
	boss_health.visible = active
	if boss_health_value_label != null:
		boss_health_value_label.visible = active
	if active:
		battle_title_label.visible = true
		next_boss_label.text = tr("UI_BOSS_FIGHTING")
		var monster_id := str(boss_target.get("monster_id"))
		var definition := MonsterManager.get_definition(monster_id)
		var monster_name_key := "UI_MONSTER_NAME_" + monster_id.to_upper()
		var localized_monster_name := tr(monster_name_key)
		battle_title_label.text = str(definition.get("name", tr("UI_BOSS"))) if localized_monster_name == monster_name_key else localized_monster_name
		var max_hp := maxf(1.0, float(boss_target.get("max_hp")))
		var current_hp := clampf(float(boss_target.get("current_hp")), 0.0, max_hp)
		var previous_max := boss_health.max_value
		boss_health.max_value = max_hp
		if not is_equal_approx(previous_max, max_hp):
			boss_health.value = current_hp
		else:
			_animate_hud_progress(boss_health, current_hp, 0.16)
		if boss_health_value_label != null:
			boss_health_value_label.text = "%d / %d" % [int(round(current_hp)), int(round(max_hp))]
	elif GameManager.boss_decision_pending:
		battle_title_label.visible = true
		battle_title_label.text = tr("UI_BOSS_DEFEATED")
		next_boss_label.text = tr("UI_BOSS_DEFEATED")
	else:
		battle_title_label.visible = false
		battle_title_label.text = ""
		next_boss_label.text = tr("UI_NEXT_BOSS_TIME").format([UiStyle.format_time(ceilf(remaining))])

func _on_game_state_changed(state: int) -> void:
	_refresh_low_health_vignette(state)
	_sync_landscape_manual_mode()
	var hide_hud := state in [GameManager.GameState.LEVEL_UP, GameManager.GameState.BOSS_DECISION, GameManager.GameState.VICTORY, GameManager.GameState.GAME_OVER]
	var dim_hud := state == GameManager.GameState.PAUSED
	set_process(state == GameManager.GameState.PLAYING)
	indicator_overlay.visible = not hide_hud
	if is_instance_valid(top_stack):
		top_stack.visible = not hide_hud
		top_stack.modulate.a = 0.25 if dim_hud else 1.0
	if is_instance_valid(action_dock):
		action_dock.visible = not hide_hud
		action_dock.modulate.a = 0.25 if dim_hud else 1.0
	if is_instance_valid(basic_attack_button):
		basic_attack_button.disabled = not _layout_edit_mode and state != GameManager.GameState.PLAYING
	if is_instance_valid(buff_status_panel):
		buff_status_panel.visible = not hide_hud and not GameData.shrine_buffs.is_empty()
		buff_status_panel.modulate.a = 0.25 if dim_hud else 1.0
	if is_instance_valid(dpad):
		dpad.visible = not hide_hud
		if dpad.has_method("set_input_suppressed"):
			dpad.call("set_input_suppressed", hide_hud or dim_hud)
		for child in dpad.get_children():
			if child is CanvasItem:
				child.modulate.a = 0.25 if dim_hud else 1.0
	_update_buff_status()
	if state == GameManager.GameState.PLAYING:
		_update_boss_row()
		_update_ultimate_status()

func _layout_minimap():
	if not is_instance_valid(minimap_container):
		return
	var viewport := get_viewport()
	var safe := UiStyle.safe_insets(viewport)
	var screen := viewport.get_visible_rect().size
	var portrait := screen.x <= screen.y
	minimap_container.custom_minimum_size = Vector2(160.0, 184.0)
	if is_instance_valid(minimap_slot) and minimap_container.get_parent() == minimap_slot:
		minimap_slot.alignment = BoxContainer.ALIGNMENT_BEGIN
		minimap_container.size_flags_horizontal = Control.SIZE_SHRINK_END if portrait else Control.SIZE_SHRINK_BEGIN
		minimap_container.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if portrait and is_instance_valid(landscape_status_panel) and landscape_status_panel.get_parent() == minimap_slot:
			landscape_status_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			minimap_slot.move_child(landscape_status_panel, 0)
			minimap_slot.move_child(minimap_container, minimap_slot.get_child_count() - 1)
		else:
			minimap_slot.move_child(minimap_container, 0)
	else:
		# Fallback for the pre-stack scene layout.
		if portrait:
			minimap_container.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			minimap_container.offset_right = -(safe.z + 16.0)
			minimap_container.offset_left = minimap_container.offset_right - 180.0
			minimap_container.offset_top = safe.y + 78.0
			minimap_container.offset_bottom = minimap_container.offset_top + 180.0
		else:
			minimap_container.set_anchors_preset(Control.PRESET_TOP_LEFT)
			minimap_container.offset_left = safe.x + 16.0
			minimap_container.offset_top = safe.y + 78.0
			minimap_container.offset_right = minimap_container.offset_left + 180.0
			minimap_container.offset_bottom = minimap_container.offset_top + 180.0
	minimap_container.visible = true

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
	style.corner_detail = 8 if radius == 999 else 1
	return style

func _reparent_control(control: Control, new_parent: Control):
	var old_parent := control.get_parent()
	if old_parent == new_parent:
		return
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
	_update_landscape_dpad_layout(get_viewport().get_visible_rect().size, UiStyle.safe_insets(get_viewport()))
	_on_game_state_changed(GameManager.current_state)
	call_deferred("_update_mobile_dpad_reserved_bottom")
	call_deferred("_update_mobile_dpad_touch_exclusions")

func _cast_skill(key: String):
	if _layout_edit_mode:
		return
	if GameManager.current_state != GameManager.GameState.PLAYING:
		return
	_resolve_skill_manager()
	if skill_manager == null or not is_instance_valid(skill_manager):
		UiFeedback.show_error(tr("UI_SKILL_SYSTEM_MISSING"))
		return
	var panel := _skill_panels.get(key) as Control
	if panel:
		# HTML v6의 스킬 카드 클릭 피드백과 동일하게, 데이터 판정과
		# 무관한 눌림 연출만 먼저 보여줍니다.
		_pulse_hud(panel, UiStyle.GOLD_BRIGHT, 0.24)
	skill_manager.call("press_skill", key)

func _toggle_auto_battle():
	if _landscape_manual_mode:
		return
	_resolve_skill_manager()
	var was_enabled: bool = (not not (skill_manager.get("auto_battle_enabled"))) if skill_manager else true
	var enabled: bool = not was_enabled
	if skill_manager and skill_manager.has_method("set_auto_battle"):
		skill_manager.call("set_auto_battle", enabled)
	_update_auto_battle_label()
	if auto_battle_button and enabled != was_enabled:
		_pulse_hud(auto_battle_button, UiStyle.RECOVERY if enabled else UiStyle.MUTED, 0.30)

func _try_basic_attack() -> void:
	_resolve_skill_manager()
	var auto_enabled: bool = (not not (skill_manager.get("auto_battle_enabled"))) if skill_manager else false
	if auto_enabled:
		if _landscape_manual_mode:
			return
		if skill_manager and skill_manager.has_method("set_auto_battle"):
			skill_manager.call("set_auto_battle", false)
		_update_auto_battle_label()
	if _layout_edit_mode or GameManager.current_state != GameManager.GameState.PLAYING:
		return
	if player_node == null or not is_instance_valid(player_node):
		player_node = get_tree().get_first_node_in_group("player")
	if player_node == null or not player_node.has_method("try_manual_attack"):
		return
	if (not not (player_node.call("try_manual_attack"))):
		_update_basic_attack_button()
		_pulse_hud(basic_attack_button, UiStyle.GOLD_BRIGHT, 0.22)

func _on_basic_attack_step_changed(_next_step: int) -> void:
	_update_basic_attack_button()

func _update_basic_attack_button() -> void:
	if not is_instance_valid(basic_attack_button):
		return
	var step := 1
	var count := 3
	if player_node != null and is_instance_valid(player_node):
		if player_node.has_method("get_basic_attack_combo_step"):
			step = int(player_node.call("get_basic_attack_combo_step"))
		if player_node.has_method("get_basic_attack_combo_size"):
			count = int(player_node.call("get_basic_attack_combo_size"))
	basic_attack_button.text = "⚔\n%s\n%d / %d" % [tr("UI_BASIC_ATTACK_SHORT"), step, count]
	basic_attack_button.tooltip_text = tr("UI_BASIC_ATTACK_COMBO_STEP").format([step, count])
	basic_attack_button.disabled = not _layout_edit_mode and GameManager.current_state != GameManager.GameState.PLAYING

func _update_auto_battle_label():
	if not is_instance_valid(auto_battle_button):
		return
	_resolve_skill_manager()
	var enabled: bool = (not not (skill_manager.get("auto_battle_enabled"))) if skill_manager else true
	auto_battle_button.set_pressed_no_signal(enabled)
	auto_battle_button.text = tr("UI_AUTO_ON") if enabled else tr("UI_AUTO_OFF")
	auto_battle_button.tooltip_text = tr("UI_AUTO_CAST_TOOLTIP")
	if enabled:
		MobileChrome.style_screen_primary_action(auto_battle_button)
	else:
		MobileChrome.style_screen_secondary_action(auto_battle_button)

func _toggle_battle_speed() -> void:
	Engine.time_scale = 1.0 if is_equal_approx(Engine.time_scale, 2.0) else 2.0
	if speed_button:
		speed_button.text = "×2" if is_equal_approx(Engine.time_scale, 2.0) else "×1"
		speed_button.tooltip_text = tr("UI_CURRENT_BATTLE_SPEED").format([speed_button.text])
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
		"skill_q", "skill_w", "skill_e", "skill_r":
			_cast_skill(action_id.trim_prefix("skill_"))
		"basic_attack":
			_try_basic_attack()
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
		return {"title": tr("UI_EMPTY_SKILL_SLOT_TITLE"), "body": ""}
	var level := int(GameData.skill_levels.get(skill_id, 1))
	var cd := GameData.get_effective_skill_cooldown(key)
	var dmg := float(meta.get("base_dmg_ratio", 1.0)) + float(meta.get("dmg_step", 0.0)) * (level - 1)
	var localized_skill_desc: String = LocalizationManager.translate_content("UI_SKILL", skill_id, "DESCRIPTION", str(meta.get("desc", "")))
	var body := tr("UI_SKILL_COOLDOWN_FORMAT").format([localized_skill_desc, cd])
	var evolution: Dictionary = GameData.augment_run.get_state(skill_id)
	if int(evolution.get("tier", 0)) > 0:
		var max_tier := 3 if GameData.augment_run.battle_level_cap() > 0 else 4
		body = tr("UI_SKILL_EVOLUTION_TOOLTIP").format([_augment_branch_title(str(evolution["branch"])), evolution["tier"], max_tier, evolution["name"], String.num(cd, 1), evolution["description"]])
	if str(meta.get("cast_type", "")) != "heal" and str(meta.get("cast_type", "")) != "passive":
		var skill_range := float(meta.get("range", 0.0))
		skill_range *= SKILL_RANGE.multiplier(0.0, 0.0)
		body += " · " + tr("UI_DAMAGE_RANGE_TOOLTIP").format([dmg, skill_range])
	if not GameData.is_survival_skill_unlocked(skill_id):
		body += " · " + tr("UI_UNLOCK_SURVIVAL_LEVEL").format([GameData.get_skill_unlock_level(skill_id)])
	var current := 0.0
	if skill_manager and is_instance_valid(skill_manager):
		current = float(skill_manager.call("get_cooldown", key))
	if current > 0.05:
		body += " · " + tr("UI_COOLDOWN_REMAINING").format([current])
	if key == "r":
		var charge := 0.0
		var charge_max := 1.0
		if skill_manager and is_instance_valid(skill_manager):
			charge = float(skill_manager.call("get_ultimate_charge"))
			charge_max = float(skill_manager.call("get_ultimate_charge_max"))
		var cast_hint := tr("UI_ULTIMATE_MANUAL_READY") if bool(meta.get("manual_ultimate", false)) else tr("UI_ULTIMATE_AUTO_ONLY")
		body += " · " + tr("UI_ULTIMATE_GAUGE").format([cast_hint, int(100.0 * charge / maxf(0.001, charge_max))])
	elif skill_manager and skill_manager.has_method("is_skill_auto_enabled") and skill_manager.get("skill_auto_enabled").has(key):
		body += " · " + tr("UI_AUTO_USE_TOGGLE").format(["ON" if (not not (skill_manager.call("is_skill_auto_enabled", key))) else "OFF"])
	var expected_damage := _skill_damage_text(key)
	if not expected_damage.is_empty():
		body += " · " + tr("UI_EXPECTED_DAMAGE").format([expected_damage])
	body = UiStyle.single_line_text(body)
	return {"title": "%s %s" % [meta.name, GameActions.get_shortcut_text("skill_" + key)], "body": body}

func _update_skill_slot_labels():
	var max_tier := 3 if GameData.augment_run.battle_level_cap() > 0 else 4
	for slot in _skill_panels:
		var panel: Control = _skill_panels[slot]
		var skill_id := GameData.get_equipped_skill(str(slot))
		var meta: Dictionary = GameData.skill_meta.get(skill_id, {})
		var evolution: Dictionary = GameData.augment_run.get_state(skill_id)
		var tier := int(evolution.get("tier", 0))
		var tint := _augment_branch_tint(str(evolution.get("branch", "")))
		var icon := panel.find_child("Icon", true, false) as Label
		if icon:
			icon.text = str(meta.get("icon", "—"))
			if tier > 0:
				icon.add_theme_color_override("font_color", tint)
			else:
				icon.remove_theme_color_override("font_color")
		var key_label := panel.find_child("KeyLabel", true, false) as Label
		if key_label:
			if tier > 0:
				key_label.add_theme_color_override("font_color", tint)
			else:
				key_label.remove_theme_color_override("font_color")
			if skill_id.is_empty():
				key_label.text = "—"
			elif not GameData.is_survival_skill_unlocked(skill_id):
				key_label.text = "Lv.%d" % GameData.get_skill_unlock_level(skill_id)
			elif tier > 0:
				key_label.text = "✦ MAX" if GameData.augment_run.awakened else ("MAX" if tier == max_tier else "%d/%d" % [tier, max_tier])
			elif GameData.get_skill_evolution_level(skill_id) >= 3:
				key_label.text = "MAX" if str(slot) != "r" else "R · MAX"
			elif str(slot) == "r":
				key_label.text = tr("UI_ULTIMATE_R")
			else:
				key_label.text = "" if GameActions.is_mobile() else GameActions.get_key_name("skill_" + str(slot))
		panel.tooltip_text = LocalizationManager.translate_content("UI_SKILL", skill_id, "NAME", str(meta.get("name", tr("UI_EMPTY_SKILL_SLOT_TITLE"))))
	_update_skill_damage_labels()
	_update_skill_availability()

func _update_skill_damage_labels() -> void:
	if _skill_panels.is_empty():
		return
	var stats := GameData.get_character_stat_manager(GameData.get_leader_id())
	for slot in _skill_panels:
		var panel := _skill_panels[slot] as Control
		if panel == null:
			continue
		var damage_label := panel.get_node_or_null("DamageLabel") as Label
		if damage_label == null:
			continue
		var info := _skill_damage_info(str(slot), stats)
		var damage := int(info.get("damage", 0))
		var visible := damage > 0 and not str(info.get("skill_id", "")).is_empty()
		damage_label.visible = visible
		if not visible:
			continue
		var is_magic: bool = (not not (info.get("uses_magic", false)))
		damage_label.text = tr("UI_DAMAGE_TYPE_VALUE").format([tr("UI_DAMAGE_TYPE_MAGIC" if is_magic else "UI_DAMAGE_TYPE_PHYSICAL"), damage])
		damage_label.add_theme_color_override("font_color", MAGIC_DAMAGE_COLOR if is_magic else PHYSICAL_DAMAGE_COLOR)


func _skill_damage_info(key: String, stats: StatManager = null) -> Dictionary:
	var skill_id := GameData.get_equipped_skill(key)
	var meta: Dictionary = GameData.skill_meta.get(skill_id, {})
	if meta.is_empty() or str(meta.get("cast_type", "")) in ["heal", "passive"]:
		return {"skill_id": skill_id, "damage": 0, "uses_magic": false, "text": ""}
	if stats == null:
		stats = GameData.get_character_stat_manager(GameData.get_leader_id())
	var uses_magic: bool = (not not (meta.get("uses_magic_power", false)))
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
		var sequence_damage := roundi(power * sequence_total * multiplier)
		return {
			"skill_id": skill_id,
			"damage": sequence_damage,
			"uses_magic": uses_magic,
		"text": tr("UI_DAMAGE_TYPE_VALUE").format([tr("UI_DAMAGE_TYPE_MAGIC" if uses_magic else "UI_DAMAGE_TYPE_PHYSICAL"), sequence_damage]),
		}
	var damage := roundi(power * ratio * multiplier)
	return {
		"skill_id": skill_id,
		"damage": damage,
		"uses_magic": uses_magic,
		"text": tr("UI_DAMAGE_TYPE_VALUE").format([tr("UI_DAMAGE_TYPE_MAGIC" if uses_magic else "UI_DAMAGE_TYPE_PHYSICAL"), damage]),
	}


func _skill_damage_text(key: String) -> String:
	return str(_skill_damage_info(key).get("text", ""))

func _update_skill_availability():
	_update_skill_panel_styles()
	if action_dock != null:
		_layout_battle_hud()

func _update_skill_panel_styles() -> void:
	for slot in _skill_panels:
		var skill_id := GameData.get_equipped_skill(str(slot))
		var panel: Control = _skill_panels[slot]
		var unlocked := GameData.is_survival_skill_unlocked(skill_id)
		panel.visible = true
		panel.modulate = Color.WHITE if unlocked else Color(0.58, 0.59, 0.67)
		if panel is Panel and _hud_skill_normal_style != null:
			panel.add_theme_stylebox_override(
				"panel",
				_skill_style_for_layout(_hud_skill_normal_style if unlocked else _hud_skill_disabled_style)
			)
	_update_ultimate_status()

# ------------------------------------------------------------
# SIGNALS / INPUT
# ------------------------------------------------------------

func _unhandled_input(event: InputEvent):
	if GameActions.is_capturing():
		return
	if get_tree().paused:
		return
	var action_id := GameActions.get_action_for_event(event)
	if action_id in ["auto_battle", "basic_attack"] and GameActions.is_battle_action(action_id):
		GameActions.trigger(action_id)
		get_viewport().set_input_as_handled()

func _on_hp_changed(curr: float, maximum: float):
	var previous := _last_hp_value
	_last_hp_value = curr
	_hp_maximum_value = maximum
	hp_bar.max_value = maximum + _shield_value
	hp_bar.value = clampf(curr, hp_bar.min_value, hp_bar.max_value)
	hp_label.text = "%d / %d" % [ceili(curr), ceili(maximum)]
	_update_shield_overlay()
	var took_damage := previous >= 0.0 and curr < previous - 0.001
	if previous >= 0.0 and not is_equal_approx(previous, curr):
		_pulse_hud(hp_bar, UiStyle.ATTACK if took_damage else UiStyle.RECOVERY, 0.24)
	if took_damage:
		_pulse_hud(hp_label, UiStyle.DANGER_EDGE, 0.30)
	_update_damage_feedback(took_damage)
	_refresh_low_health_vignette(GameManager.current_state)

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
	level_label.text = "Lv.%d%s" % [lvl, " ✦" if GameData.augment_run.awakened else ""]
	_pulse_hud(level_label, UiStyle.GOLD_BRIGHT, 0.48)
	_update_skill_slot_labels()
	var first_sync := _last_level_value < 0
	_last_level_value = lvl
	if first_sync:
		return
	for slot in CharacterSkillDatabase.COMBAT_SLOTS:
		if GameData.get_skill_unlock_level_for_slot(slot) != lvl:
			continue
		var skill_id := GameData.get_equipped_skill(slot)
		var meta: Dictionary = GameData.skill_meta.get(skill_id, {})
		var skill_name: String = LocalizationManager.translate_content("UI_SKILL", skill_id, "NAME", str(meta.get("name", slot.to_upper())))
		var panel := _skill_panels.get(slot) as Control
		if panel:
			_pulse_hud(panel, UiStyle.GOLD_BRIGHT, 0.52)
		UiFeedback.show_info(tr("UI_SKILL_UNLOCKED_TOAST").format([slot.to_upper(), skill_name]))

func _on_time_updated(time_sec: float):
	var mins := int(time_sec / 60.0)
	var secs = int(time_sec) % 60
	time_label.text = "%02d:%02d" % [mins, secs]
	var stage_info: Dictionary = GameData.stages.get(GameData.current_selected_stage_id, {})
	var stage_number := int(stage_info.get("stage_number", 1))
	stage_label.text = "STAGE %02d" % stage_number

func _on_kill_count_changed(count: int):
	kill_label.text = "⚔ %d" % count
	_update_boss_row()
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
	var ready: bool = (not not (status.get("ready", false)))
	var queued: bool = (not not (status.get("queued", false)))
	var auto_enabled: bool = (not not (status.get("auto_enabled", true)))
	var manual_enabled := bool(status.get("manual_enabled", false))
	var unlocked: bool = (not not (status.get("unlocked", true)))
	var playing: bool = (not not (status.get("playing", false)))
	var player_alive: bool = (not not (status.get("player_alive", true)))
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
		label.add_theme_color_override("font_color", UiStyle.IVORY)
		if flashing:
			label.text = tr("UI_TRIGGERED")
			label.add_theme_color_override("font_color", UiStyle.EVENT)
			label.visible = true
		elif cooldown > 0.05:
			label.text = "%.1f" % cooldown
			label.visible = true
		elif not unlocked:
			label.visible = false
		elif not auto_enabled and not manual_enabled:
			label.text = "OFF"
			label.visible = true
		elif not playing or not player_alive:
			label.visible = false
		elif queued:
			label.text = tr("UI_WAITING")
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
		style = _ultimate_style_normal if _landscape_action_style_applied else _hud_skill_normal_style
	style = _skill_style_for_layout(style)
	if panel is Panel and style != null and panel.get_theme_stylebox("panel") != style:
		panel.add_theme_stylebox_override("panel", style)


func _on_pause_button_pressed():
	GameManager.toggle_pause()
