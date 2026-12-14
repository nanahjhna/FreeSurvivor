extends CanvasLayer
## Global feedback layer: toast messages, tooltips and confirmation dialogs.

const UI_CLICK_SOUND_PATH := "res://assets/audio/UI/click1.ogg"

var _ui_click_stream: AudioStream
var _toast_panel: PanelContainer
var _toast_container: CenterContainer
var _toast_label: Label
var _toast_timer: Timer
var _toast_tween: Tween
var _toast_base_top: float
var _toast_base_bottom: float

var _tooltip_panel: PanelContainer
var _tooltip_title: Label
var _tooltip_body: Label

var _confirm_root: Control
var _confirm_center: CenterContainer
var _confirm_panel: PanelContainer
var _confirm_callback: Callable
var _confirm_cancel_callback: Callable
var _confirm_icon: Label
var _confirm_title: Label
var _confirm_subtitle: Label
var _confirm_body: Label
var _confirm_cancel_button: Button
var _confirm_accept_button: Button
var _detail_root: Control
var _detail_center: CenterContainer
var _detail_panel: PanelContainer
var _detail_scroll: ScrollContainer
var _detail_icon: Label
var _detail_title: Label
var _detail_subtitle: Label
var _detail_body: Label
var _detail_rows: VBoxContainer
var _detail_content: VBoxContainer
var _save_label: Label
var _save_timer: Timer
var _augment_fx_root: Control
var _augment_fx_flash: ColorRect
var _augment_fx_label: Label
var _augment_fx_tween: Tween

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100
	var tree := get_tree()
	tree.node_added.connect(_on_ui_node_added)
	_bind_existing_button_sounds(tree.root)
	_build_toast()
	_build_tooltip()
	_build_confirm()
	_build_detail_popup()
	_build_save_status()
	_build_augment_selection_fx()
	GameData.save_status_changed.connect(_on_save_status_changed)
	LocalizationManager.locale_changed.connect(_on_locale_changed)
	get_viewport().size_changed.connect(_fit_feedback_layout)
	var ad_service := UiStyle.ad_service()
	if ad_service != null and ad_service.has_signal("banner_inset_changed"):
		ad_service.banner_inset_changed.connect(_fit_feedback_layout)
	_fit_feedback_layout()


func _on_locale_changed(_locale: String) -> void:
	if is_instance_valid(_confirm_cancel_button):
		_confirm_cancel_button.text = tr("UI_CANCEL")
	if is_instance_valid(_confirm_accept_button):
		_confirm_accept_button.text = tr("UI_CONFIRM")

func _on_ui_node_added(node: Node) -> void:
	_bind_button_sound(node)

func _bind_existing_button_sounds(node: Node) -> void:
	_bind_button_sound(node)
	for child in node.get_children():
		_bind_existing_button_sounds(child)

func _bind_button_sound(node: Node) -> void:
	if not node is BaseButton:
		return
	var button := node as BaseButton
	if button.has_meta("_sfx_click_bound"):
		return
	button.pressed.connect(play_button_click)
	button.set_meta("_sfx_click_bound", true)

func play_button_click() -> void:
	if _ui_click_stream == null:
		if not ResourceLoader.exists(UI_CLICK_SOUND_PATH):
			push_warning("UI 클릭 사운드 리소스를 찾을 수 없습니다: %s" % UI_CLICK_SOUND_PATH)
			return
		_ui_click_stream = ResourceLoader.load(UI_CLICK_SOUND_PATH) as AudioStream
		if _ui_click_stream == null:
			push_warning("UI 클릭 사운드 리소스를 불러오지 못했습니다: %s" % UI_CLICK_SOUND_PATH)
			return
	var player := AudioStreamPlayer.new()
	player.stream = _ui_click_stream
	player.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()

func _fit_feedback_layout() -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	var safe := UiStyle.safe_insets(get_viewport())
	if _toast_container:
		var banner_inset := UiStyle.banner_bottom_inset(get_viewport())
		_toast_container.offset_left = safe.x + 12.0
		_toast_container.offset_right = -safe.z - 12.0
		_toast_base_top = -safe.w - banner_inset - 122.0
		_toast_base_bottom = -safe.w - banner_inset - 84.0
		_toast_container.offset_top = _toast_base_top
		_toast_container.offset_bottom = _toast_base_bottom
		var toast_width := minf(620.0, viewport_size.x - safe.x - safe.z - 52.0)
		_toast_label.custom_maximum_size.x = maxf(1.0, toast_width)
	if _tooltip_panel:
		var tooltip_width := minf(300.0, viewport_size.x - safe.x - safe.z - 24.0)
		_tooltip_panel.custom_minimum_size.x = maxf(220.0, tooltip_width)
		_tooltip_body.custom_minimum_size.x = 0.0
	if _confirm_panel:
		var confirm_width := minf(520.0, viewport_size.x - safe.x - safe.z - 28.0)
		_confirm_panel.custom_minimum_size.x = maxf(1.0, confirm_width)
	if _confirm_center:
		UiStyle.center_modal(_confirm_center, Vector2(12, 12))
	if _detail_panel:
		var detail_width := minf(520.0, viewport_size.x - safe.x - safe.z - 28.0)
		var minimum_detail_width := minf(280.0, maxf(1.0, viewport_size.x - 24.0))
		_detail_panel.custom_minimum_size.x = maxf(minimum_detail_width, detail_width)
		_detail_panel.custom_maximum_size.y = maxf(1.0, viewport_size.y - safe.y - safe.w - 24.0)
	_fit_detail_scroll()
	if _detail_root and _detail_center:
		_detail_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		UiStyle.center_modal(_detail_center, Vector2(12, 12))
	if _save_label:
		var save_width := maxf(1.0, minf(210.0, viewport_size.x - safe.x - safe.z - 24.0))
		_save_label.offset_left = -12.0 - safe.z - save_width
		_save_label.offset_right = -12.0 - safe.z
		var top := 144.0
		if viewport_size.x > viewport_size.y:
			top = maxf(80.0, viewport_size.y * 0.15)
		_save_label.offset_top = safe.y + top
		_save_label.offset_bottom = _save_label.offset_top + 30.0

func _fit_detail_scroll() -> void:
	if not is_instance_valid(_detail_content) or not _detail_root.visible:
		return
	var box := _detail_scroll.get_parent() as VBoxContainer
	var safe := UiStyle.safe_insets(get_viewport())
	var padding := _detail_panel.get_minimum_size().y - box.get_combined_minimum_size().y
	var available := get_viewport().get_visible_rect().size.y - safe.y - safe.w - 24.0 - maxf(0.0, padding)
	var gap := float(box.get_theme_constant("separation"))
	for child in box.get_children():
		var control := child as Control
		if control != _detail_scroll and control.visible:
			available -= control.get_combined_minimum_size().y + gap
	var limit := maxf(1.0, floorf(available))
	var content_height := ceilf(_detail_content.get_combined_minimum_size().y)
	_detail_scroll.custom_minimum_size.y = minf(content_height, limit)
	_detail_scroll.custom_maximum_size.y = limit


func _build_save_status():
	_save_label = UiStyle.make_label("", 13, UiStyle.MUTED)
	_save_label.anchor_left = 1.0
	_save_label.anchor_right = 1.0
	_save_label.offset_left = -210.0
	_save_label.offset_right = -24.0
	_save_label.offset_top = 24.0
	_save_label.offset_bottom = 54.0
	_save_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_save_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiStyle.ink_outline(_save_label, 3)
	_save_label.visible = false
	add_child(_save_label)
	_save_timer = Timer.new()
	_save_timer.one_shot = true
	_save_timer.timeout.connect(func(): _save_label.visible = false)
	add_child(_save_timer)

func _on_save_status_changed(status: String):
	_save_label.visible = true
	match status:
		"saving": _save_label.text = tr("UI_SAVING")
		"saved":
			_save_label.text = tr("UI_SAVED")
			_save_timer.start(1.4)
		"failed":
			_save_label.text = tr("UI_SAVE_FAILED")
			_save_timer.start(4.0)
			show_error(tr("UI_SAVE_FAILED_WITH_BACKUP"))

# ------------------------------------------------------------
# TOASTS
# ------------------------------------------------------------

func _build_toast():
	_toast_container = CenterContainer.new()
	_toast_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_toast_container.anchor_top = 1.0
	_toast_container.anchor_bottom = 1.0
	_toast_container.offset_top = -122.0
	_toast_container.offset_bottom = -84.0
	_toast_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_container.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	_toast_container.visible = false
	add_child(_toast_container)

	_toast_panel = PanelContainer.new()
	_toast_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	var toast_style := StyleBoxFlat.new()
	toast_style.bg_color = UiStyle.TEXT_SURFACE
	toast_style.border_color = UiStyle.RUST
	toast_style.set_border_width_all(1)
	toast_style.set_corner_radius_all(999)
	toast_style.shadow_color = Color(0, 0, 0, 0.38)
	toast_style.shadow_size = 8
	toast_style.shadow_offset = Vector2(0, 4)
	_toast_panel.add_theme_stylebox_override("panel", toast_style)
	_toast_container.add_child(_toast_panel)

	var margin := UiStyle.make_margin(_toast_panel, 8)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(vbox)
	_toast_label = UiStyle.make_label("", 13, UiStyle.IVORY)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_toast_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	vbox.add_child(_toast_label)

	_toast_timer = Timer.new()
	_toast_timer.one_shot = true
	_toast_timer.wait_time = 1.8
	_toast_timer.timeout.connect(_hide_toast)
	add_child(_toast_timer)

func toast(text: String, color: Color = UiStyle.IVORY, duration: float = 1.8):
	if _toast_panel == null:
		return
	if _toast_tween and _toast_tween.is_running():
		_toast_tween.kill()
	_toast_label.text = UiStyle.single_line_text(text)
	_toast_label.add_theme_color_override("font_color", color)
	_fit_feedback_layout()
	_toast_container.visible = true
	_toast_container.modulate.a = 0.0
	_toast_container.offset_top = _toast_base_top + 10.0
	_toast_container.offset_bottom = _toast_base_bottom + 10.0
	_toast_tween = create_tween()
	_toast_tween.set_parallel(true)
	_toast_tween.tween_property(_toast_container, "modulate:a", 1.0, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_toast_tween.tween_property(_toast_container, "offset_top", _toast_base_top, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_toast_tween.tween_property(_toast_container, "offset_bottom", _toast_base_bottom, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_toast_timer.wait_time = duration
	_toast_timer.start()

func show_success(text: String):
	UiStyle.play_sfx("ui_confirm", -3.0)
	toast("✅ " + text, Color(0.55, 1.0, 0.62))

func show_error(text: String):
	UiStyle.play_sfx("ui_error", -2.0)
	toast("⛔ " + text, Color(1.0, 0.55, 0.5), 3.2)

func show_info(text: String):
	toast("💡 " + text, UiStyle.MUTED, 3.2)

func show_reward(title: String, lines: Array = []):
	UiStyle.play_sfx("reward", -2.0)
	var body := title
	if not lines.is_empty():
		body += " · " + " · ".join(PackedStringArray(lines))
	toast("🎁 " + body, Color(1.0, 0.88, 0.4), 4.0)

func _build_augment_selection_fx() -> void:
	_augment_fx_root = Control.new()
	_augment_fx_root.name = "AugmentSelectionFX"
	_augment_fx_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_augment_fx_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_augment_fx_root.z_index = 80
	_augment_fx_root.visible = false
	add_child(_augment_fx_root)

	_augment_fx_flash = ColorRect.new()
	_augment_fx_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_augment_fx_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_augment_fx_flash.color = Color(1.0, 0.8, 0.3, 0.0)
	_augment_fx_root.add_child(_augment_fx_flash)

	_augment_fx_label = UiStyle.make_title(tr("UI_UPGRADE_COMPLETE"), 42)
	_augment_fx_label.set_anchors_preset(Control.PRESET_CENTER)
	_augment_fx_label.offset_left = -190.0
	_augment_fx_label.offset_top = -65.0
	_augment_fx_label.offset_right = 190.0
	_augment_fx_label.offset_bottom = 65.0
	_augment_fx_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_augment_fx_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_augment_fx_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_augment_fx_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_augment_fx_label.add_theme_color_override("font_color", UiStyle.IVORY)
	UiStyle.ink_outline(_augment_fx_label, 8)
	_augment_fx_root.add_child(_augment_fx_label)

func show_augment_selection_fx(upgrade_name: String, tint: Color = UiStyle.GOLD_BRIGHT) -> void:
	if _augment_fx_root == null:
		return
	if _augment_fx_tween != null and _augment_fx_tween.is_valid():
		_augment_fx_tween.kill()
	_augment_fx_label.text = tr("UI_UPGRADE_COMPLETE_NAME").format([upgrade_name])
	_augment_fx_label.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_augment_fx_label.scale = Vector2(0.76, 0.76)
	_augment_fx_label.pivot_offset = Vector2(190.0, 65.0)
	_augment_fx_flash.color = Color(tint.r, tint.g, tint.b, 0.0)
	_augment_fx_root.visible = true
	_augment_fx_tween = _augment_fx_root.create_tween()
	_augment_fx_tween.set_parallel(true)
	_augment_fx_tween.tween_property(_augment_fx_flash, "color", Color(tint.r, tint.g, tint.b, 0.18), 0.07)
	_augment_fx_tween.tween_property(_augment_fx_label, "modulate:a", 1.0, 0.08)
	_augment_fx_tween.tween_property(_augment_fx_label, "scale", Vector2(1.10, 1.10), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_augment_fx_tween.chain().tween_property(_augment_fx_flash, "color", Color(tint.r, tint.g, tint.b, 0.0), 0.26)
	_augment_fx_tween.parallel().tween_property(_augment_fx_label, "scale", Vector2.ONE, 0.18)
	_augment_fx_tween.parallel().tween_property(_augment_fx_label, "modulate:a", 0.0, 0.20).set_delay(0.12)
	_augment_fx_tween.chain().tween_callback(func(): _augment_fx_root.visible = false)

func _hide_toast():
	if _toast_panel == null:
		return
	if _toast_tween and _toast_tween.is_running():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.set_parallel(true)
	_toast_tween.tween_property(_toast_container, "modulate:a", 0.0, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_toast_tween.tween_property(_toast_container, "offset_top", _toast_base_top + 10.0, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_toast_tween.tween_property(_toast_container, "offset_bottom", _toast_base_bottom + 10.0, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_toast_tween.chain().tween_callback(func(): _toast_container.visible = false)

func show_detail_popup(title: String, body: String, icon_text: String = "i", subtitle: String = "", details: Array = []) -> void:
	if _detail_root == null:
		return
	_detail_icon.text = icon_text
	_detail_title.text = title
	_detail_subtitle.text = subtitle
	_detail_subtitle.visible = not subtitle.is_empty()
	# Keep the explanation visible even on narrow mobile layouts. A Label with
	# autowrap can otherwise report a zero-height minimum while its parent VBox
	# is measuring the popup, making the description look like it was omitted.
	var normalized_body := body.replace("\r\n", "\n").replace("\r", "\n").strip_edges()
	_detail_body.text = normalized_body if not normalized_body.is_empty() else tr("UI_DESCRIPTION_NOT_AVAILABLE")
	_detail_body.visible = true
	for child in _detail_rows.get_children():
		_detail_rows.remove_child(child)
		child.queue_free()
	for entry in details:
		if not entry is Dictionary:
			continue
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 1)
		var label := UiStyle.make_label(str(entry.get("label", "")), 16, UiStyle.IVORY)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(label)
		var value := UiStyle.make_label(str(entry.get("value", "")), 13, UiStyle.GOLD_BRIGHT)
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		value.max_lines_visible = 3
		value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(value)
		_detail_rows.add_child(row)
	_detail_rows.visible = not details.is_empty()
	_detail_scroll.scroll_vertical = 0
	_detail_root.visible = true
	_detail_root.move_to_front()
	_fit_feedback_layout()
	await get_tree().process_frame
	if not is_instance_valid(_detail_root) or not _detail_root.visible:
		return
	UiStyle.polish_popup_in(_detail_panel, _detail_root.get_child(0) as Control)
	UiStyle.play_sfx("ui_confirm", -3.0)
func _build_detail_popup() -> void:
	_detail_root = Control.new()
	_detail_root.name = "DetailPopup"
	_detail_root.visible = false
	_detail_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_detail_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_detail_root)

	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = UiStyle.SCRIM
	backdrop.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_close_detail_popup()
	)
	_detail_root.add_child(backdrop)

	_detail_center = CenterContainer.new()
	_detail_center.name = "Center"
	_detail_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_detail_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_root.add_child(_detail_center)

	_detail_panel = PanelContainer.new()
	var detail_style := UiStyle.modal_panel_style(UiStyle.STEEL, Vector2(10, 10))
	_detail_panel.add_theme_stylebox_override("panel", detail_style)
	_detail_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_detail_center.add_child(_detail_panel)
	var margin := UiStyle.make_margin(_detail_panel, 12)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	box.add_child(header)
	var icon_panel := UiStyle.make_panel(UiStyle.INK_SOFT)
	icon_panel.custom_minimum_size = Vector2(48, 48)
	icon_panel.add_theme_stylebox_override("panel", UiStyle.sub_panel_style())
	header.add_child(icon_panel)
	_detail_icon = UiStyle.make_label("i", 24, UiStyle.GOLD_BRIGHT)
	_detail_icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail_icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	icon_panel.add_child(_detail_icon)
	var title_column := VBoxContainer.new()
	title_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_column.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_child(title_column)
	_detail_title = UiStyle.make_title(tr("UI_STAT_DESCRIPTION"), 22)
	_detail_title.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(26))
	_detail_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_title.max_lines_visible = 2
	_detail_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_column.add_child(_detail_title)
	_detail_subtitle = UiStyle.make_label("", 16, UiStyle.GOLD_BRIGHT)
	_detail_subtitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_subtitle.max_lines_visible = 2
	_detail_subtitle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_column.add_child(_detail_subtitle)
	UiStyle.divider(box)
	_detail_scroll = ScrollContainer.new()
	_detail_scroll.name = "DetailContentScroll"
	_detail_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_detail_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	box.add_child(_detail_scroll)
	_detail_content = VBoxContainer.new()
	_detail_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_content.add_theme_constant_override("separation", 6)
	_detail_scroll.add_child(_detail_content)
	_detail_content.minimum_size_changed.connect(_fit_detail_scroll, CONNECT_DEFERRED)
	var description_heading := UiStyle.make_label(tr("UI_DESCRIPTION"), 14, UiStyle.GOLD_BRIGHT)
	description_heading.name = "DetailDescriptionHeading"
	description_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_content.add_child(description_heading)
	_detail_body = UiStyle.make_label("", 17, UiStyle.IVORY)
	_detail_body.name = "DetailDescription"
	_detail_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_body.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_detail_body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_detail_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_body.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_detail_body.custom_minimum_size.y = 44.0
	_detail_content.add_child(_detail_body)
	_detail_rows = VBoxContainer.new()
	_detail_rows.add_theme_constant_override("separation", 2)
	_detail_content.add_child(_detail_rows)
	UiStyle.divider(box)
	var confirm := UiStyle.make_button(tr("UI_CLOSE"), Vector2(0, 52), true)
	confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	confirm.pressed.connect(_close_detail_popup)
	box.add_child(confirm)

func _close_detail_popup() -> void:
	if _detail_root:
		_detail_root.visible = false

# ------------------------------------------------------------
# TOOLTIPS
# ------------------------------------------------------------

func _build_tooltip():
	_tooltip_panel = PanelContainer.new()
	_tooltip_panel.visible = false
	_tooltip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_panel.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	_tooltip_panel.custom_minimum_size = Vector2(280, 0)
	_tooltip_panel.add_theme_stylebox_override("panel", UiStyle.text_panel_style(UiStyle.RUST, 1))
	add_child(_tooltip_panel)

	var margin := UiStyle.make_margin(_tooltip_panel, 14)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	margin.add_child(vbox)

	_tooltip_title = UiStyle.make_label("", 16, UiStyle.GOLD_BRIGHT)
	vbox.add_child(_tooltip_title)

	_tooltip_body = UiStyle.make_label("", 13, UiStyle.MUTED)
	_tooltip_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tooltip_body.custom_minimum_size = Vector2(280, 0)
	vbox.add_child(_tooltip_body)

func show_tooltip(title: String, body: String, screen_position: Vector2):
	if _tooltip_panel == null:
		return
	_tooltip_title.text = title
	_tooltip_body.text = UiStyle.single_line_text(body)
	_tooltip_panel.visible = true
	_tooltip_panel.reset_size()
	await get_tree().process_frame
	if not is_instance_valid(_tooltip_panel) or not _tooltip_panel.visible:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var panel_size := _tooltip_panel.size
	var pos := screen_position + Vector2(14, 14)
	pos.x = clampf(pos.x, 12.0, maxf(12.0, viewport_size.x - panel_size.x - 12.0))
	pos.y = clampf(pos.y, 12.0, maxf(12.0, viewport_size.y - panel_size.y - 12.0))
	_tooltip_panel.global_position = pos

func hide_tooltip():
	if _tooltip_panel:
		_tooltip_panel.visible = false

# ------------------------------------------------------------
# CONFIRMATION DIALOG
# ------------------------------------------------------------

func _build_confirm():
	_confirm_root = Control.new()
	_confirm_root.visible = false
	_confirm_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirm_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_confirm_root)

	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = UiStyle.SCRIM
	_confirm_root.add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirm_center = center
	_confirm_root.add_child(center)
	UiStyle.center_modal(center, Vector2(12, 12))

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(0, 0)
	panel.add_theme_stylebox_override("panel", UiStyle.modal_panel_style(UiStyle.RUST, Vector2(4, 4)))
	_confirm_panel = panel
	center.add_child(panel)

	var margin := UiStyle.make_margin(panel, 18)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 13)
	margin.add_child(vbox)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	vbox.add_child(header)
	var icon_panel := UiStyle.make_panel(UiStyle.INK_SOFT)
	icon_panel.custom_minimum_size = Vector2(48, 48)
	icon_panel.add_theme_stylebox_override("panel", UiStyle.sub_panel_style())
	header.add_child(icon_panel)
	_confirm_icon = UiStyle.make_label("!", 24, UiStyle.AMBER)
	_confirm_icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	icon_panel.add_child(_confirm_icon)
	var title_column := VBoxContainer.new()
	title_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_column.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_child(title_column)
	_confirm_title = UiStyle.make_title(tr("UI_CONFIRM"), 18)
	title_column.add_child(_confirm_title)
	_confirm_subtitle = UiStyle.make_label(tr("UI_CONFIRM_ACTION"), 12, UiStyle.MUTED)
	title_column.add_child(_confirm_subtitle)
	UiStyle.divider(vbox)

	_confirm_body = UiStyle.make_label("", 13, UiStyle.MUTED)
	_confirm_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_body.custom_minimum_size = Vector2(220, 42)
	_confirm_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_child(_confirm_body)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	vbox.add_child(buttons)

	var cancel := UiStyle.make_button(tr("UI_CANCEL"), Vector2(0, 46))
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel.pressed.connect(_cancel_confirm)
	_confirm_cancel_button = cancel
	buttons.add_child(cancel)

	var ok := UiStyle.make_button(tr("UI_CONFIRM"), Vector2(0, 46), true)
	ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ok.pressed.connect(_accept_confirm)
	_confirm_accept_button = ok
	buttons.add_child(ok)

func confirm(title: String, body: String, on_confirm: Callable):
	confirm_with_cancel(title, body, on_confirm, Callable())

func confirm_with_cancel(title: String, body: String, on_confirm: Callable, on_cancel: Callable):
	_confirm_cancel_button.text = tr("UI_CANCEL")
	_confirm_accept_button.text = tr("UI_CONFIRM")
	_confirm_accept_button.disabled = false
	_confirm_title.text = title
	_confirm_body.text = body.replace("\r\n", "\n").replace("\r", "\n").strip_edges()
	_confirm_callback = on_confirm
	_confirm_cancel_callback = on_cancel
	_fit_feedback_layout()
	_confirm_root.visible = true
	_confirm_root.move_to_front()
	UiStyle.polish_popup_in(_confirm_panel, _confirm_root.get_child(0) as Control)

func confirm_yes_no(title: String, body: String, on_yes: Callable, on_no: Callable = Callable()):
	confirm_with_cancel(title, body, on_yes, on_no)
	_confirm_cancel_button.text = tr("UI_NO")
	_confirm_accept_button.text = tr("UI_YES")


func confirm_with_buttons(
	title: String,
	body: String,
	accept_text: String,
	cancel_text: String,
	on_accept: Callable,
	on_cancel: Callable = Callable(),
	accept_disabled: bool = false
):
	confirm_with_cancel(title, body, on_accept, on_cancel)
	_confirm_cancel_button.text = cancel_text
	_confirm_accept_button.text = accept_text
	_confirm_accept_button.disabled = accept_disabled

## Handles the highest-priority transient modal for a system back request.
## Returning true prevents the request from changing the underlying game state.
func handle_back_request() -> bool:
	if _confirm_root and _confirm_root.visible:
		_cancel_confirm()
		return true
	if _detail_root and _detail_root.visible:
		_close_detail_popup()
		return true
	return false

func _accept_confirm():
	_confirm_root.visible = false
	var cb := _confirm_callback
	_confirm_callback = Callable()
	_confirm_cancel_callback = Callable()
	if cb.is_valid():
		cb.call()

func _cancel_confirm():
	_confirm_root.visible = false
	var cb := _confirm_cancel_callback
	_confirm_callback = Callable()
	_confirm_cancel_callback = Callable()
	if cb.is_valid():
		cb.call()

func _unhandled_input(event: InputEvent):
	if _detail_root and _detail_root.visible and event.is_action_pressed("ui_cancel"):
		_close_detail_popup()
		get_viewport().set_input_as_handled()
		return
	if _confirm_root and _confirm_root.visible and event.is_action_pressed("ui_cancel"):
		_cancel_confirm()
		get_viewport().set_input_as_handled()
