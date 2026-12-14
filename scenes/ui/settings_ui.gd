extends CanvasLayer

signal closed()

@onready var master_slider: HSlider = $CenterContainer/Panel/Margin/VBox/Content/VolumeBox/MasterRow/MasterSlider
@onready var bgm_slider: HSlider = $CenterContainer/Panel/Margin/VBox/Content/VolumeBox/BGMRow/BGMSlider
@onready var sfx_slider: HSlider = $CenterContainer/Panel/Margin/VBox/Content/VolumeBox/SFXRow/SFXSlider
@onready var fullscreen_check: CheckBox = $CenterContainer/Panel/Margin/VBox/Content/DisplayBox/FullscreenCheck
@onready var content_box: VBoxContainer = $CenterContainer/Panel/Margin/VBox/Content
@onready var key_guide: Label = $CenterContainer/Panel/Margin/VBox/Content/DisplayBox/KeyGuide
@onready var panel: PanelContainer = $CenterContainer/Panel

var _input_mode_option: OptionButton
var _key_list: VBoxContainer
var _advanced_box: VBoxContainer
var _advanced_button: Button
var _advanced_hint: Label
var _portrait_layout := false
var _awaiting_action: String = ""
var _awaiting_button: Button = null
var _camera_box: VBoxContainer
var _camera_mode_option: OptionButton
var _camera_angle_slider: HSlider
var _camera_direction_slider: HSlider
var _camera_distance_slider: HSlider
var _camera_angle_value: Label
var _camera_direction_value: Label
var _camera_distance_value: Label
var _camera_reset_button: Button
var _camera_settings_changed := false
var _updating_camera_controls := false
var _hud_layout_button: Button
var _hud_layout_hint: Label
var _hud_layout_editor_overlay: Control
var _hud_layout_editor_hud: Node
var _pause_shade_was_visible := false
var _pause_center_was_visible := false
var _language_option: OptionButton
var _language_label: Label

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	panel.add_theme_stylebox_override("panel", UiStyle.modal_panel_style(UiStyle.RUST, Vector2(2, 2)))
	$Backdrop.color = UiStyle.SCRIM
	var viewport_size := get_viewport().get_visible_rect().size
	var portrait := viewport_size.y >= viewport_size.x
	_portrait_layout = portrait
	panel.custom_minimum_size = Vector2(
		minf(viewport_size.x - 32.0, 660.0) if portrait else 660.0,
		minf(viewport_size.y - 48.0, 700.0) if portrait else 760.0
	)
	var margin := get_node_or_null("CenterContainer/Panel/Margin") as MarginContainer
	if margin and portrait:
		for side in ["margin_left", "margin_right"]:
			margin.add_theme_constant_override(side, 16)
		for side in ["margin_top", "margin_bottom"]:
			margin.add_theme_constant_override(side, 18)
	_style_audio_slider(master_slider, "Master")
	_style_audio_slider(bgm_slider, "BGM")
	_style_audio_slider(sfx_slider, "SFX")
	_build_language_section()
	_build_controls_section()
	_build_hud_layout_section()
	_build_camera_section()
	if portrait:
		fullscreen_check.visible = false
	var close_btn := get_node_or_null("CenterContainer/Panel/Margin/VBox/Header/CloseBtn") as Button
	if close_btn:
		close_btn.text = "✕"
		close_btn.custom_minimum_size = Vector2(52, 48)
		UiStyle.apply_button(close_btn)
	var confirm_btn := get_node_or_null("CenterContainer/Panel/Margin/VBox/BottomRow/ConfirmBtn") as Button
	if confirm_btn:
		UiStyle.apply_button(confirm_btn, true)
		confirm_btn.text = "완료"
	var reset_btn := get_node_or_null("CenterContainer/Panel/Margin/VBox/BottomRow/ResetSaveBtn") as Button
	if reset_btn:
		UiStyle.apply_button(reset_btn)
		UiStyle.skin_button(reset_btn, UiStyle.DANGER, UiStyle.DANGER_EDGE, UiStyle.IVORY)
		reset_btn.get_parent().remove_child(reset_btn)
		var data_separator := HSeparator.new()
		content_box.add_child(data_separator)
		var data_title := UiStyle.make_label(tr("UI_SAVE_DATA"), 18, UiStyle.IVORY)
		data_title.name = "SettingsDataTitle"
		content_box.add_child(data_title)
		var data_hint := UiStyle.make_label(tr("UI_RESET_SAVE_HINT"), 13, UiStyle.MUTED)
		data_hint.name = "SettingsDataHint"
		data_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		content_box.add_child(data_hint)
		content_box.add_child(reset_btn)
		reset_btn.custom_minimum_size = Vector2(0, 48)
		reset_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		reset_btn.text = tr("UI_RESET_SAVE_DATA")
	if confirm_btn:
		confirm_btn.custom_minimum_size = Vector2(0, 56 if portrait else 46)
		confirm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		confirm_btn.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(20))
	var title := $CenterContainer/Panel/Margin/VBox/Header/TitleLabel as Label
	title.text = tr("UI_SETTINGS_TITLE")
	title.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(32))
	title.add_theme_color_override("font_color", UiStyle.IVORY)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiStyle.ink_outline(title, 2)
	var header := title.get_parent()
	var settings_icon := UiStyle.icon_view("settings", 28)
	header.add_child(settings_icon)
	header.move_child(settings_icon, 0)
	var header_parent := header.get_parent()
	var banner := UiStyle.notice_board()
	header_parent.add_child(banner)
	header_parent.move_child(banner, header.get_index())
	header.reparent(banner, false)
	var layout := content_box.get_parent()
	var content_index := content_box.get_index()
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(scroll)
	layout.move_child(scroll, content_index)
	content_box.reparent(scroll, false)
	content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	get_viewport().size_changed.connect(_fit_panel)
	_fit_panel()
	_set_advanced_open(false)
	_advanced_button.visible = false
	_advanced_button.disabled = true
	_advanced_button.text = tr("UI_CONTROL_SETTINGS")
	_advanced_button.tooltip_text = tr("UI_MANUAL_LANDSCAPE_ONLY")
	_advanced_hint = UiStyle.make_label(tr("UI_CONTROL_SETTINGS_LANDSCAPE_HINT"), 13, UiStyle.MUTED)
	_advanced_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_advanced_hint.visible = portrait
	content_box.add_child(_advanced_hint)
	content_box.move_child(_advanced_hint, _advanced_button.get_index())
	_advanced_button.visible = false
	_refresh_hud_layout_controls()
	GameActions.bindings_changed.connect(_refresh_key_list)
	GameActions.input_mode_changed.connect(_refresh_input_mode)
	LocalizationManager.locale_changed.connect(_on_locale_changed)
	_refresh_language_section()
	_apply_localized_static_text()

func _build_language_section() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_language_label = UiStyle.make_label(tr("UI_LANGUAGE"), 18, UiStyle.IVORY)
	_language_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_language_label)
	_language_option = OptionButton.new()
	_language_option.custom_minimum_size = Vector2(150, 44)
	_language_option.add_item("한국어")
	_language_option.set_item_metadata(0, "ko")
	_language_option.add_item("English")
	_language_option.set_item_metadata(1, "en")
	_language_option.add_item("简体中文")
	_language_option.set_item_metadata(2, "zh_CN")
	_language_option.item_selected.connect(_on_language_selected)
	row.add_child(_language_option)
	content_box.add_child(row)
	content_box.move_child(row, 0)

func _on_language_selected(index: int) -> void:
	LocalizationManager.set_locale(str(_language_option.get_item_metadata(index)))

func _on_locale_changed(_locale: String) -> void:
	_refresh_language_section()
	_apply_localized_static_text()
	if is_instance_valid(_advanced_button):
		_advanced_button.text = tr("UI_CONTROL_SETTINGS")
		_advanced_button.tooltip_text = tr("UI_MANUAL_LANDSCAPE_ONLY")
	if is_instance_valid(_advanced_hint):
		_advanced_hint.text = tr("UI_CONTROL_SETTINGS_LANDSCAPE_HINT")
	if is_instance_valid(_key_list):
		_refresh_key_list()
	_refresh_input_mode_labels()
	_refresh_camera_texts()
	_refresh_hud_layout_controls()
	var title := $CenterContainer/Panel/Margin/VBox/Header/TitleLabel as Label
	if title:
		title.text = tr("UI_SETTINGS_TITLE")
	var confirm_btn := get_node_or_null("CenterContainer/Panel/Margin/VBox/BottomRow/ConfirmBtn") as Button
	if is_instance_valid(confirm_btn):
		confirm_btn.text = tr("UI_DONE")
	if _language_label:
		_language_label.text = tr("UI_LANGUAGE")

func _refresh_language_section() -> void:
	if not is_instance_valid(_language_option):
		return
	for index in _language_option.item_count:
		if str(_language_option.get_item_metadata(index)) == LocalizationManager.current_locale:
			_language_option.select(index)
			return


func _apply_localized_static_text() -> void:
	var text_by_path := {
		"CenterContainer/Panel/Margin/VBox/Content/VolumeBox/VolTitle": "UI_AUDIO_VOLUME",
		"CenterContainer/Panel/Margin/VBox/Content/VolumeBox/MasterRow/Lbl": "UI_MASTER_VOLUME",
		"CenterContainer/Panel/Margin/VBox/Content/VolumeBox/BGMRow/Lbl": "UI_BGM_VOLUME",
		"CenterContainer/Panel/Margin/VBox/Content/VolumeBox/SFXRow/Lbl": "UI_SFX_VOLUME",
		"CenterContainer/Panel/Margin/VBox/Content/DisplayBox/DispTitle": "UI_CONTROL_GUIDE",
		"CenterContainer/Panel/Margin/VBox/Content/DisplayBox/FullscreenCheck": "UI_FULLSCREEN",
		"CenterContainer/Panel/Margin/VBox/BottomRow/ConfirmBtn": "UI_DONE",
		"CenterContainer/Panel/Margin/VBox/BottomRow/ResetSaveBtn": "UI_RESET_SAVE_DATA"
	}
	for node_path in text_by_path:
		var control := get_node_or_null(node_path)
		if control is Control:
			control.set("text", tr(str(text_by_path[node_path])))
	var data_title := content_box.find_child("SettingsDataTitle", true, false) as Label
	var data_hint := content_box.find_child("SettingsDataHint", true, false) as Label
	if is_instance_valid(data_title):
		data_title.text = tr("UI_SAVE_DATA")
	if is_instance_valid(data_hint):
		data_hint.text = tr("UI_RESET_SAVE_HINT")
	var reset_save_button := content_box.find_child("ResetSaveBtn", true, false) as Button
	if is_instance_valid(reset_save_button):
		reset_save_button.text = tr("UI_RESET_SAVE_DATA")

func _fit_panel() -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	var safe := UiStyle.safe_insets(get_viewport())
	_portrait_layout = viewport_size.y >= viewport_size.x
	var center := $CenterContainer as CenterContainer
	UiStyle.center_modal(center, Vector2(20, 20))
	panel.custom_minimum_size = Vector2(
		minf(660, viewport_size.x - safe.x - safe.z - 40),
		minf(760, viewport_size.y - safe.y - safe.w - 40)
	)
	var margin := get_node_or_null("CenterContainer/Panel/Margin") as MarginContainer
	if margin:
		margin.add_theme_constant_override("margin_left", 16 if _portrait_layout else 32)
		margin.add_theme_constant_override("margin_right", 16 if _portrait_layout else 32)
		margin.add_theme_constant_override("margin_top", 18 if _portrait_layout else 28)
		margin.add_theme_constant_override("margin_bottom", 18 if _portrait_layout else 28)
	if fullscreen_check:
		fullscreen_check.visible = not _portrait_layout
	if key_guide:
		key_guide.visible = not _portrait_layout
		key_guide.text = tr("UI_TOUCH_CONTROLS_HINT") if _portrait_layout else tr("UI_KEYBOARD_CONTROLS_HINT")
	if _advanced_hint:
		_advanced_hint.visible = _portrait_layout
	var confirm_btn := get_node_or_null("CenterContainer/Panel/Margin/VBox/BottomRow/ConfirmBtn") as Button
	if confirm_btn:
		confirm_btn.custom_minimum_size.y = 56 if _portrait_layout else 46

func _style_audio_slider(slider: HSlider, bus: String) -> void:
	var row := slider.get_parent() as HBoxContainer
	var bus_index := AudioServer.get_bus_index(bus)
	if bus_index < 0:
		row.hide()
		return
	row.custom_minimum_size.y = 52
	row.add_theme_constant_override("separation", 12)
	var caption := row.get_node("Lbl") as Label
	caption.text = tr("UI_MASTER_VOLUME" if bus == "Master" else ("UI_BGM_VOLUME" if bus == "BGM" else "UI_SFX_VOLUME"))
	caption.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(20))
	var icon := UiStyle.icon_view("skill" if bus == "BGM" else "settings", 22)
	row.add_child(icon)
	row.move_child(icon, 0)
	var track := StyleBoxFlat.new()
	track.bg_color = UiStyle.STEEL_DARK
	track.set_corner_radius_all(5)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	var fill := track.duplicate() as StyleBoxFlat
	fill.bg_color = UiStyle.AMBER
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill)
	slider.set_value_no_signal(GameAudio.get_volume_percent(bus))
	var amount := UiStyle.make_label("%d%%" % int(slider.value), 16, UiStyle.MUTED)
	amount.name = "VolumePercent"
	amount.custom_minimum_size.x = 52
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	amount.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(amount)
	slider.value_changed.connect(func(value: float):
		amount.text = "%d%%" % int(value)
		GameAudio.set_volume_percent(bus, value)
	)

func _build_controls_section():
	if key_guide:
		key_guide.visible = not _portrait_layout
	key_guide.text = tr("UI_TOUCH_CONTROLS_HINT") if _portrait_layout else tr("UI_KEYBOARD_CONTROLS_HINT")

	var sep := HSeparator.new()
	content_box.add_child(sep)

	_advanced_button = UiStyle.make_button(tr("UI_CONTROL_SETTINGS"), Vector2(0, 54))
	UiStyle.button_icon(_advanced_button, "compass")
	_advanced_button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(19))
	_advanced_button.pressed.connect(func(): _set_advanced_open(not _advanced_box.visible))
	content_box.add_child(_advanced_button)

	var input_box := VBoxContainer.new()
	_advanced_box = input_box
	input_box.add_theme_constant_override("separation", 10)
	content_box.add_child(input_box)

	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 10)
	input_box.add_child(mode_row)
	var mode_label := UiStyle.make_label(tr("UI_INPUT_MODE"), 14)
	mode_label.custom_minimum_size.x = 34
	mode_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mode_row.add_child(mode_label)
	var mode_controls := HBoxContainer.new()
	mode_controls.add_theme_constant_override("separation", 8)
	mode_controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mode_row.add_child(mode_controls)
	_input_mode_option = OptionButton.new()
	_input_mode_option.custom_minimum_size = Vector2(0, 38)
	_input_mode_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input_mode_option.add_item(tr("UI_INPUT_AUTO"))
	_input_mode_option.add_item(tr("UI_INPUT_PC"))
	_input_mode_option.add_item(tr("UI_INPUT_MOBILE"))
	mode_controls.add_child(_input_mode_option)
	_input_mode_option.item_selected.connect(_on_input_mode_selected)
	var reset_keys := UiStyle.make_button(tr("UI_RESET"), Vector2(82, 38))
	reset_keys.custom_minimum_size.x = 0.0
	reset_keys.size_flags_horizontal = Control.SIZE_SHRINK_END
	reset_keys.pressed.connect(func():
		GameActions.reset_bindings()
		UiFeedback.show_success(tr("UI_KEYS_RESET"))
	)
	mode_controls.add_child(reset_keys)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 250)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	input_box.add_child(scroll)

	_key_list = VBoxContainer.new()
	_key_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_key_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_key_list)

	_refresh_input_mode()
	_refresh_key_list()
	_refresh_input_mode_labels()

func _refresh_input_mode_labels() -> void:
	if not is_instance_valid(_input_mode_option):
		return
	var selected := _input_mode_option.selected
	_input_mode_option.clear()
	_input_mode_option.add_item(tr("UI_INPUT_AUTO"))
	_input_mode_option.add_item(tr("UI_INPUT_PC"))
	_input_mode_option.add_item(tr("UI_INPUT_MOBILE"))
	_input_mode_option.select(clampi(selected, 0, 2))

func _build_hud_layout_section() -> void:
	var separator := HSeparator.new()
	content_box.add_child(separator)
	var section := VBoxContainer.new()
	section.add_theme_constant_override("separation", 8)
	content_box.add_child(section)
	section.add_child(UiStyle.make_label(tr("UI_BATTLE_HUD_LAYOUT"), 16, UiStyle.IVORY))
	_hud_layout_hint = UiStyle.make_label(tr("UI_HUD_LAYOUT_AVAILABLE_HINT"), 12, UiStyle.MUTED)
	_hud_layout_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	section.add_child(_hud_layout_hint)
	_hud_layout_button = UiStyle.make_button(tr("UI_EDIT_LANDSCAPE_HUD"), Vector2(0, 50))
	_hud_layout_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hud_layout_button.pressed.connect(_open_hud_layout_editor)
	section.add_child(_hud_layout_button)

func _find_battle_hud() -> Node:
	var scene := get_tree().current_scene
	if scene == null:
		return null
	return scene.find_child("HUD", true, false)

func _refresh_hud_layout_controls() -> void:
	if not is_instance_valid(_hud_layout_button):
		return
	var hud := _find_battle_hud()
	var viewport_size := get_viewport().get_visible_rect().size
	var available := hud != null and GameManager.current_location == GameManager.Location.BATTLE and viewport_size.x > viewport_size.y
	_hud_layout_button.disabled = not available
	_hud_layout_button.text = tr("UI_EDIT_LANDSCAPE_HUD") if available else tr("UI_AVAILABLE_IN_LANDSCAPE")
	_hud_layout_hint.text = tr("UI_HUD_LAYOUT_AVAILABLE_HINT") if available else tr("UI_HUD_LAYOUT_UNAVAILABLE_HINT")

func _open_hud_layout_editor() -> void:
	var hud := _find_battle_hud()
	if hud == null or not hud.has_method("set_layout_edit_mode"):
		UiFeedback.show_info(tr("UI_HUD_EDIT_LANDSCAPE_ONLY"))
		return
	_hud_layout_editor_hud = hud
	_hud_layout_editor_overlay = Control.new()
	_hud_layout_editor_overlay.name = "HudLayoutEditorOverlay"
	_hud_layout_editor_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud_layout_editor_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud_layout_editor_overlay)
	var toolbar := PanelContainer.new()
	toolbar.name = "Toolbar"
	toolbar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	toolbar.offset_left = 120.0
	toolbar.offset_right = -120.0
	toolbar.offset_top = 16.0
	toolbar.offset_bottom = 112.0
	toolbar.mouse_filter = Control.MOUSE_FILTER_STOP
	toolbar.add_theme_stylebox_override("panel", UiStyle.modal_panel_style(UiStyle.RUST, Vector2(2, 2)))
	_hud_layout_editor_overlay.add_child(toolbar)
	var margin := UiStyle.make_margin(toolbar, 12)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)
	var title := UiStyle.make_label(tr("UI_EDIT_LANDSCAPE_HUD"), 16, UiStyle.IVORY)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var hint := UiStyle.make_label(tr("UI_DRAG_HUD_BUTTONS"), 12, UiStyle.MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(hint)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(actions)
	var save_button := UiStyle.make_button(tr("UI_SAVE"), Vector2(96, 36), true)
	save_button.pressed.connect(func(): _finish_hud_layout_editor(true))
	actions.add_child(save_button)
	var reset_button := UiStyle.make_button(tr("UI_DEFAULTS"), Vector2(96, 36))
	reset_button.pressed.connect(func():
		if is_instance_valid(_hud_layout_editor_hud) and _hud_layout_editor_hud.has_method("reset_layout_edit"):
			_hud_layout_editor_hud.call("reset_layout_edit")
	)
	actions.add_child(reset_button)
	var cancel_button := UiStyle.make_button(tr("UI_CANCEL"), Vector2(96, 36))
	cancel_button.pressed.connect(func(): _finish_hud_layout_editor(false))
	actions.add_child(cancel_button)
	_hide_pause_surface_for_layout_editor()
	$Backdrop.hide()
	$CenterContainer.hide()
	hud.call("set_layout_edit_mode", true)

func _hide_pause_surface_for_layout_editor() -> void:
	var pause_menu := get_parent()
	if pause_menu == null:
		return
	var shade := pause_menu.get_node_or_null("ColorRect") as Control
	var center := pause_menu.get_node_or_null("CenterContainer") as Control
	_pause_shade_was_visible = shade != null and shade.visible
	_pause_center_was_visible = center != null and center.visible
	if shade:
		shade.hide()
	if center:
		center.hide()

func _finish_hud_layout_editor(save: bool) -> void:
	if is_instance_valid(_hud_layout_editor_hud):
		if save and _hud_layout_editor_hud.has_method("save_layout_edit"):
			_hud_layout_editor_hud.call("save_layout_edit")
		elif not save and _hud_layout_editor_hud.has_method("cancel_layout_edit"):
			_hud_layout_editor_hud.call("cancel_layout_edit")
	if is_instance_valid(_hud_layout_editor_overlay):
		_hud_layout_editor_overlay.queue_free()
	_hud_layout_editor_overlay = null
	_hud_layout_editor_hud = null
	$Backdrop.show()
	$CenterContainer.show()
	var pause_menu := get_parent()
	if pause_menu:
		var shade := pause_menu.get_node_or_null("ColorRect") as Control
		var center := pause_menu.get_node_or_null("CenterContainer") as Control
		if shade:
			shade.visible = _pause_shade_was_visible
		if center:
			center.visible = _pause_center_was_visible
	_refresh_hud_layout_controls()

func _build_camera_section():
	var separator := HSeparator.new()
	content_box.add_child(separator)
	_camera_box = VBoxContainer.new()
	_camera_box.add_theme_constant_override("separation", 8)
	content_box.add_child(_camera_box)
	var camera_header := HBoxContainer.new()
	camera_header.add_theme_constant_override("separation", 8)
	_camera_box.add_child(camera_header)
	var camera_title := UiStyle.make_label(tr("UI_CAMERA_VIEW"), 16, UiStyle.IVORY)
	camera_title.name = "CameraTitle"
	camera_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	camera_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	camera_header.add_child(camera_title)
	_camera_reset_button = UiStyle.make_button(tr("UI_RESET"), Vector2(78, 34))
	_camera_reset_button.pressed.connect(_on_camera_reset_pressed)
	camera_header.add_child(_camera_reset_button)
	var mode_row := HBoxContainer.new()
	_camera_box.add_child(mode_row)
	var camera_mode_label := UiStyle.make_label(tr("UI_CAMERA_MODE"), 14)
	camera_mode_label.name = "CameraModeLabel"
	mode_row.add_child(camera_mode_label)
	_camera_mode_option = OptionButton.new()
	_camera_mode_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_camera_mode_option.custom_minimum_size.y = 40
	_camera_mode_option.add_item(tr("UI_CAMERA_QUARTER_VIEW"), 0)
	_camera_mode_option.add_item(tr("UI_CAMERA_SHOULDER_VIEW"), 1)
	_camera_mode_option.item_selected.connect(_on_camera_settings_changed)
	mode_row.add_child(_camera_mode_option)
	_camera_angle_slider = _add_camera_slider("UI_CAMERA_ANGLE", 20.0, 75.0, 1.0)
	_camera_direction_slider = _add_camera_slider("UI_CAMERA_DIRECTION", -180.0, 180.0, 5.0)
	_camera_distance_slider = _add_camera_slider("UI_CAMERA_DISTANCE_ZOOM", 4.0, 24.0, 0.5)
	_refresh_camera_controls()

func _add_camera_slider(title: String, min_value: float, max_value: float, step: float) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_camera_box.add_child(row)
	var title_label := UiStyle.make_label(tr(title), 13)
	title_label.name = title
	title_label.custom_minimum_size.x = 90.0
	row.add_child(title_label)
	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size.y = 32.0
	slider.value_changed.connect(_on_camera_slider_changed)
	row.add_child(slider)
	var value_label := UiStyle.make_label("", 13, Color(1.0, 0.86, 0.45))
	value_label.custom_minimum_size.x = 54.0
	row.add_child(value_label)
	match title:
		"UI_CAMERA_ANGLE":
			_camera_angle_value = value_label
		"UI_CAMERA_DIRECTION":
			_camera_direction_value = value_label
		"UI_CAMERA_DISTANCE_ZOOM":
			_camera_distance_value = value_label
	return slider

func _refresh_camera_texts() -> void:
	if not is_instance_valid(_camera_box):
		return
	var camera_title := _camera_box.find_child("CameraTitle", true, false) as Label
	var camera_mode_label := _camera_box.find_child("CameraModeLabel", true, false) as Label
	if is_instance_valid(camera_title):
		camera_title.text = tr("UI_CAMERA_VIEW")
	if is_instance_valid(camera_mode_label):
		camera_mode_label.text = tr("UI_CAMERA_MODE")
	if is_instance_valid(_camera_reset_button):
		_camera_reset_button.text = tr("UI_RESET")
	if is_instance_valid(_camera_mode_option):
		var selected := _camera_mode_option.selected
		_camera_mode_option.clear()
		_camera_mode_option.add_item(tr("UI_CAMERA_QUARTER_VIEW"), 0)
		_camera_mode_option.add_item(tr("UI_CAMERA_SHOULDER_VIEW"), 1)
		_camera_mode_option.select(clampi(selected, 0, 1))
	for key in ["UI_CAMERA_ANGLE", "UI_CAMERA_DIRECTION", "UI_CAMERA_DISTANCE_ZOOM"]:
		var label := _camera_box.find_child(key, true, false) as Label
		if is_instance_valid(label):
			label.text = tr(key)

func _refresh_camera_controls():
	var player := _get_camera_player()
	if _camera_box == null:
		return
	_camera_box.visible = player != null
	if player == null:
		return
	_camera_mode_option.select(1 if GameData.camera_view_mode == "shoulder" else 0)
	_sync_camera_controls()

func _get_camera_player() -> Node:
	var scene := get_tree().current_scene
	return scene.find_child("Player", true, false) if scene else null

func _on_camera_settings_changed(index: int):
	GameData.camera_view_mode = "shoulder" if _camera_mode_option.get_item_id(index) == 1 else "quarter"
	_sync_camera_controls()
	_apply_camera_settings()

func _on_camera_slider_changed(_value: float):
	if _updating_camera_controls:
		return
	_update_camera_value_labels()
	_apply_camera_settings()

func _on_camera_reset_pressed() -> void:
	GameData.reset_camera_view_settings()
	_sync_camera_controls()
	_apply_camera_settings()
	UiFeedback.show_success(tr("UI_CAMERA_RESET_SUCCESS"))

func _sync_camera_controls():
	var shoulder_view := GameData.camera_view_mode == "shoulder"
	_updating_camera_controls = true
	_camera_angle_slider.min_value = 25.0 if shoulder_view else 20.0
	_camera_angle_slider.max_value = 55.0 if shoulder_view else 75.0
	_camera_distance_slider.min_value = 4.0 if shoulder_view else 8.0
	_camera_distance_slider.max_value = 12.0 if shoulder_view else 24.0
	_camera_angle_slider.set_value_no_signal(
		GameData.camera_shoulder_elevation_degrees if shoulder_view else GameData.camera_elevation_degrees
	)
	_camera_direction_slider.set_value_no_signal(
		GameData.camera_shoulder_azimuth_degrees if shoulder_view else GameData.camera_azimuth_degrees
	)
	_camera_distance_slider.set_value_no_signal(
		GameData.camera_shoulder_distance if shoulder_view else GameData.camera_distance
	)
	_updating_camera_controls = false
	_update_camera_value_labels()

func _update_camera_value_labels():
	if _camera_angle_value: _camera_angle_value.text = "%d°" % roundi(_camera_angle_slider.value)
	if _camera_direction_value: _camera_direction_value.text = "%d°" % roundi(_camera_direction_slider.value)
	if _camera_distance_value: _camera_distance_value.text = "%.1fm" % _camera_distance_slider.value

func _apply_camera_settings():
	var player := _get_camera_player()
	if player == null:
		return
	var camera := player.get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D
	if camera == null:
		return
	var shoulder_view := GameData.camera_view_mode == "shoulder"
	if shoulder_view:
		GameData.camera_shoulder_elevation_degrees = _camera_angle_slider.value
		GameData.camera_shoulder_azimuth_degrees = _camera_direction_slider.value
		GameData.camera_shoulder_distance = _camera_distance_slider.value
	else:
		GameData.camera_elevation_degrees = _camera_angle_slider.value
		GameData.camera_azimuth_degrees = _camera_direction_slider.value
		GameData.camera_distance = _camera_distance_slider.value
	camera.set("quarter_view_enabled", not shoulder_view)
	camera.set("back_view_enabled", shoulder_view)
	camera.set("quarter_elevation_degrees", GameData.camera_elevation_degrees)
	camera.set("quarter_azimuth_degrees", GameData.camera_azimuth_degrees)
	camera.set("quarter_distance", GameData.camera_distance)
	camera.set("back_elevation_degrees", GameData.camera_shoulder_elevation_degrees)
	camera.set("back_yaw_offset_degrees", GameData.camera_shoulder_azimuth_degrees)
	camera.set("back_distance", GameData.camera_shoulder_distance)
	camera.set("min_back_distance", 4.0)
	camera.set("max_back_distance", 12.0)
	camera.call("snap_to_target")
	_camera_settings_changed = true

func _set_advanced_open(_is_open: bool):
	if _advanced_box == null:
		return
	_advanced_box.hide()
	if _advanced_button:
		_advanced_button.disabled = true
		_advanced_button.text = tr("UI_CONTROL_SETTINGS_DISABLED")
	if _portrait_layout:
		var viewport_height := get_viewport().get_visible_rect().size.y
		panel.custom_minimum_size.y = minf(viewport_height - 48.0, 700.0)

func _refresh_input_mode():
	if _input_mode_option == null:
		return
	var idx := 0
	match GameData.input_mode:
		"pc": idx = 1
		"mobile": idx = 2
	_input_mode_option.select(idx)

func _on_input_mode_selected(index: int):
	var mode := "auto"
	if index == 1:
		mode = "pc"
	elif index == 2:
		mode = "mobile"
	GameActions.set_input_mode(mode)
	UiFeedback.show_info(tr("UI_INPUT_MODE_CHANGED"))

func _refresh_key_list():
	if _key_list == null:
		return
	for child in _key_list.get_children():
		child.queue_free()
	_key_list.add_child(UiStyle.make_label(tr("UI_REBIND_INSTRUCTIONS"), 12, UiStyle.MUTED))
	for action_id in GameActions.get_rebindable_actions():
		var def := GameActions.get_action(action_id)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_key_list.add_child(row)

		var name_label := UiStyle.make_label("%s %s" % [def.get("icon", ""), def.get("label", action_id)], 14)
		name_label.custom_minimum_size = Vector2(190, 0)
		row.add_child(name_label)

		var key_label := UiStyle.make_label(GameActions.get_key_name(action_id), 14, Color(1.0, 0.86, 0.45))
		key_label.custom_minimum_size = Vector2(90, 0)
		row.add_child(key_label)

		var change := UiStyle.make_button(tr("UI_CHANGE_KEY"), Vector2(90, 34))
		var capture_id: String = action_id
		change.pressed.connect(func(): _start_capture(capture_id, change))
		row.add_child(change)

func _start_capture(action_id: String, button: Button):
	if _awaiting_button and is_instance_valid(_awaiting_button):
		_awaiting_button.text = tr("UI_CHANGE_KEY")
	_awaiting_action = action_id
	_awaiting_button = button
	button.text = tr("UI_PRESS_NEW_KEY")
	GameActions.begin_capture(action_id)
	UiFeedback.show_info(tr("UI_PRESS_NEW_KEY_HINT"))

func _input(event: InputEvent):
	if not visible or _awaiting_action == "":
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	get_viewport().set_input_as_handled()
	var keycode := int(event.physical_keycode)
	if keycode == KEY_ESCAPE:
		_end_capture()
		UiFeedback.show_info(tr("UI_REBIND_CANCELLED"))
		return
	if GameActions.rebind(_awaiting_action, keycode):
		UiFeedback.show_success(tr("UI_REBIND_SUCCESS").format([GameActions.keycode_to_text(keycode)]))
	else:
		UiFeedback.show_error(tr("UI_KEY_ALREADY_USED"))
	_end_capture()

func _end_capture():
	if _awaiting_button and is_instance_valid(_awaiting_button):
		_awaiting_button.text = tr("UI_CHANGE_KEY")
	_awaiting_action = ""
	_awaiting_button = null
	GameActions.end_capture()
	_refresh_key_list()

func open():
	var sliders := {"Master": master_slider, "BGM": bgm_slider, "SFX": sfx_slider}
	for bus in sliders:
		var slider: HSlider = sliders[bus]
		slider.set_value_no_signal(GameAudio.get_volume_percent(bus))
		var amount := slider.get_parent().get_node_or_null("VolumePercent") as Label
		if amount != null:
			amount.text = "%d%%" % int(slider.value)
	add_to_group("settings_window")
	visible = true
	GameManager._apply_battle_screen_mode()
	_refresh_hud_layout_controls()
	_refresh_camera_controls()
	if _portrait_layout:
		_set_advanced_open(false)
	_refresh_key_list()
	_refresh_input_mode()
	$CenterContainer.show()
	UiStyle.center_popup_control(panel, Vector2(20, 20))


func close():
	if is_instance_valid(_hud_layout_editor_overlay):
		_finish_hud_layout_editor(false)
	if _awaiting_action != "":
		_end_capture()
	visible = false
	GameManager._apply_battle_screen_mode()
	GameAudio.flush_volume_settings()
	if _camera_settings_changed:
		GameData.save_to_disk()
		_camera_settings_changed = false
	closed.emit()

func _on_close_button_pressed():
	close()

func _on_fullscreen_toggled(button_pressed: bool):
	if button_pressed:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


func _on_reset_save_pressed():
	UiFeedback.confirm(
		tr("UI_RESET_SAVE_DATA"),
		tr("UI_RESET_SAVE_CONFIRM"),
		func():
			if not GameData.reset_save():
				UiFeedback.show_error(tr("UI_RESET_SAVE_FAILED"))
				return
			UiFeedback.show_success(tr("UI_RESET_SAVE_SUCCESS"))
			close()
			GameManager.go_to_title()
	)

func _unhandled_input(event: InputEvent):
	if visible and _awaiting_action == "" and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
