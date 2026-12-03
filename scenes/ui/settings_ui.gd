extends CanvasLayer

const REFERENCE_SCREEN := preload("res://scripts/reference_screen.gd")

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
var _camera_settings_changed := false
var _updating_camera_controls := false
var _approved_settings: REFERENCE_SCREEN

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
	_style_audio_slider(master_slider, "Master", false)
	_style_audio_slider(bgm_slider, "BGM")
	_style_audio_slider(sfx_slider, "SFX")
	_build_controls_section()
	_build_camera_section()
	_build_hud_section()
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
		var data_title := UiStyle.make_label("저장 데이터", 18, UiStyle.IVORY)
		content_box.add_child(data_title)
		var data_hint := UiStyle.make_label("캐릭터 성장·장비·퀘스트·스테이지 진행을 처음부터 다시 시작합니다.", 13, UiStyle.MUTED)
		data_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		content_box.add_child(data_hint)
		content_box.add_child(reset_btn)
		reset_btn.custom_minimum_size = Vector2(0, 48)
		reset_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		reset_btn.text = "저장 데이터 초기화"
	if confirm_btn:
		confirm_btn.custom_minimum_size = Vector2(0, 56 if portrait else 46)
		confirm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		confirm_btn.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(20))
	var title := $CenterContainer/Panel/Margin/VBox/Header/TitleLabel as Label
	title.text = "환경 설정"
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
	_advanced_button.visible = portrait
	_advanced_button.disabled = true
	_advanced_button.text = "조작 설정 (비활성)"
	_advanced_button.tooltip_text = "현재 버전에서는 조작 설정을 변경할 수 없습니다."
	GameActions.bindings_changed.connect(_refresh_key_list)
	GameActions.input_mode_changed.connect(_refresh_input_mode)

func _fit_panel() -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	var safe := UiStyle.safe_insets(get_viewport())
	var center := $CenterContainer as CenterContainer
	UiStyle.center_modal(center, Vector2(20, 20))
	panel.custom_minimum_size = Vector2(
		minf(660, viewport_size.x - safe.x - safe.z - 40),
		minf(760, viewport_size.y - safe.y - safe.w - 40)
	)

func _style_audio_slider(slider: HSlider, bus: String, connect_change: bool = true) -> void:
	var row := slider.get_parent() as HBoxContainer
	var bus_index := AudioServer.get_bus_index(bus)
	if bus_index < 0:
		row.hide()
		return
	row.custom_minimum_size.y = 52
	row.add_theme_constant_override("separation", 12)
	var caption := row.get_node("Lbl") as Label
	caption.text = {"Master": "전체 음량", "BGM": "음악", "SFX": "효과음"}.get(bus, bus)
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
	slider.set_value_no_signal(db_to_linear(AudioServer.get_bus_volume_db(bus_index)) * 100)
	var amount := UiStyle.make_label("%d%%" % int(slider.value), 16, UiStyle.MUTED)
	amount.custom_minimum_size.x = 52
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	amount.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(amount)
	slider.value_changed.connect(func(value: float):
		amount.text = "%d%%" % int(value)
		if connect_change:
			AudioServer.set_bus_volume_db(bus_index, linear_to_db(value / 100.0))
	)

func _build_controls_section():
	if key_guide:
		key_guide.visible = not _portrait_layout
		key_guide.text = "이동과 스킬은 게임 화면의 터치 버튼을 사용합니다." if _portrait_layout else "• 이동: 방향키 (PC)\n• 스킬: Q, W, E, R\n• 아이템: 1, 2, 3\n• 메뉴: C, P, I, K, J, B, O, M\n• 상호작용: E / 일시정지: ESC"

	var sep := HSeparator.new()
	content_box.add_child(sep)

	_advanced_button = UiStyle.make_button("조작 설정   ›", Vector2(0, 54))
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
	var mode_label := UiStyle.make_label("모드", 14)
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
	_input_mode_option.add_item("자동 감지")
	_input_mode_option.add_item("PC (키보드/마우스)")
	_input_mode_option.add_item("모바일 (터치)")
	mode_controls.add_child(_input_mode_option)
	_input_mode_option.item_selected.connect(_on_input_mode_selected)
	var reset_keys := UiStyle.make_button("초기화", Vector2(82, 38))
	reset_keys.custom_minimum_size.x = 0.0
	reset_keys.size_flags_horizontal = Control.SIZE_SHRINK_END
	reset_keys.pressed.connect(func():
		GameActions.reset_bindings()
		UiFeedback.show_success("단축키를 기본값으로 되돌렸습니다.")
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

func _build_hud_section():
	var sep := HSeparator.new()
	content_box.add_child(sep)
	var title := UiStyle.make_label("전투 HUD 배치", 16, UiStyle.IVORY)
	content_box.add_child(title)
	var edit_button := UiStyle.make_button("HUD 위치·크기 편집", Vector2(0, 48))
	edit_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit_button.pressed.connect(_open_hud_editor)
	content_box.add_child(edit_button)

func _build_camera_section():
	var separator := HSeparator.new()
	content_box.add_child(separator)
	_camera_box = VBoxContainer.new()
	_camera_box.add_theme_constant_override("separation", 8)
	content_box.add_child(_camera_box)
	_camera_box.add_child(UiStyle.make_label("🎥 카메라 시점", 16, UiStyle.IVORY))
	var mode_row := HBoxContainer.new()
	_camera_box.add_child(mode_row)
	mode_row.add_child(UiStyle.make_label("시점 방식", 14))
	_camera_mode_option = OptionButton.new()
	_camera_mode_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_camera_mode_option.custom_minimum_size.y = 40
	_camera_mode_option.add_item("고정 쿼터뷰", 0)
	_camera_mode_option.add_item("캐릭터 추적 숄더뷰", 1)
	_camera_mode_option.item_selected.connect(_on_camera_settings_changed)
	mode_row.add_child(_camera_mode_option)
	_camera_angle_slider = _add_camera_slider("기울기", 20.0, 75.0, 1.0)
	_camera_direction_slider = _add_camera_slider("좌우 방향", -180.0, 180.0, 5.0)
	_camera_distance_slider = _add_camera_slider("거리 / 줌", 4.0, 24.0, 0.5)
	_refresh_camera_controls()

func _add_camera_slider(title: String, min_value: float, max_value: float, step: float) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_camera_box.add_child(row)
	var title_label := UiStyle.make_label(title, 13)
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
		"기울기":
			_camera_angle_value = value_label
		"좌우 방향":
			_camera_direction_value = value_label
		"거리 / 줌":
			_camera_distance_value = value_label
	return slider

func _refresh_camera_controls():
	var player := _get_camera_player()
	if _camera_box == null:
		return
	# The village uses its own shoulder camera; these controls apply to stages.
	_camera_box.visible = player != null and GameManager.current_location != GameManager.Location.LOBBY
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
	if GameManager.current_location == GameManager.Location.LOBBY:
		camera.set("quarter_view_enabled", false)
		camera.set("back_view_enabled", false)
		camera.set("first_person_enabled", true)
		camera.set("first_person_fov", 72.0)
		camera.call("snap_to_target")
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
	camera.set("first_person_enabled", false)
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

func _open_hud_editor():
	var hud := get_tree().current_scene.find_child("HUD", true, false)
	if hud and hud.has_method("begin_hud_edit"):
		close()
		hud.begin_hud_edit()
	else:
		UiFeedback.show_info("전투 중 일시정지 메뉴에서 HUD 편집을 열어주세요.")


func _set_advanced_open(_is_open: bool):
	if _advanced_box == null:
		return
	_advanced_box.hide()
	if _advanced_button:
		_advanced_button.disabled = true
		_advanced_button.text = "조작 설정 (비활성)"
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
	UiFeedback.show_info("입력 모드를 변경했습니다. 화면을 다시 열면 적용됩니다.")

func _refresh_key_list():
	if _key_list == null:
		return
	for child in _key_list.get_children():
		child.queue_free()
	_key_list.add_child(UiStyle.make_label("변경할 기능의 [변경]을 누른 뒤 새 키를 누르세요.", 12, UiStyle.MUTED))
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

		var change := UiStyle.make_button("변경", Vector2(90, 34))
		var capture_id: String = action_id
		change.pressed.connect(func(): _start_capture(capture_id, change))
		row.add_child(change)

func _start_capture(action_id: String, button: Button):
	if _awaiting_button and is_instance_valid(_awaiting_button):
		_awaiting_button.text = "변경"
	_awaiting_action = action_id
	_awaiting_button = button
	button.text = "키 입력..."
	GameActions.begin_capture(action_id)
	UiFeedback.show_info("새로 사용할 키를 누르세요. (ESC: 취소)")

func _input(event: InputEvent):
	if not visible or _awaiting_action == "":
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	get_viewport().set_input_as_handled()
	var keycode := int(event.physical_keycode)
	if keycode == KEY_ESCAPE:
		_end_capture()
		UiFeedback.show_info("단축키 변경을 취소했습니다.")
		return
	if GameActions.rebind(_awaiting_action, keycode):
		UiFeedback.show_success("단축키를 %s(으)로 변경했습니다." % GameActions.keycode_to_text(keycode))
	else:
		UiFeedback.show_error("이미 다른 기능에서 사용 중인 키입니다.")
	_end_capture()

func _end_capture():
	if _awaiting_button and is_instance_valid(_awaiting_button):
		_awaiting_button.text = "변경"
	_awaiting_action = ""
	_awaiting_button = null
	GameActions.end_capture()
	_refresh_key_list()

func open():
	visible = true
	_refresh_camera_controls()
	if _portrait_layout:
		_set_advanced_open(false)
	_refresh_key_list()
	_refresh_input_mode()
	$CenterContainer.show()
	UiStyle.center_popup_control(panel, Vector2(20, 20))


func _build_approved_settings() -> void:
	_approved_settings = REFERENCE_SCREEN.new()
	var screen := _approved_settings
	screen.build(self, "settings")
	screen.hit(Rect2(482, 30, 55, 57), "닫기", close)
	screen.hit(Rect2(23, 794, 506, 91), "완료", close)
	_approved_audio(screen, 0, "BGM", bgm_slider)
	_approved_audio(screen, 1, "SFX", sfx_slider)
	screen.text(Rect2(34, 151, 192, 45), "음악", 26)
	screen.text(Rect2(34, 287, 192, 45), "효과음", 26)
	screen.mask(Rect2(397, 419, 128, 68), Rect2(272, 419, 105, 68))
	screen.text(Rect2(34, 430, 220, 47), "진동", 25)
	screen.live_text(Rect2(410, 429, 108, 57), func(): return "미지원", 22, HORIZONTAL_ALIGNMENT_RIGHT)
	screen.mask(Rect2(344, 520, 181, 65), Rect2(272, 419, 105, 68))
	screen.text(Rect2(34, 529, 275, 48), "그래픽 품질", 25)
	screen.live_text(Rect2(351, 528, 172, 53), func(): return "기본", 24, HORIZONTAL_ALIGNMENT_CENTER)
	var controls_button := screen.hit(Rect2(22, 613, 508, 88), "조작 설정", func():
		screen.hide()
		$CenterContainer.show()
		_set_advanced_open(true)
	)
	controls_button.disabled = true


func _approved_audio(screen: REFERENCE_SCREEN, index: int, bus: String, slider: HSlider) -> void:
	var y := 136 + index * 136
	var source := slider
	screen.mask(Rect2(116, y + 69, 405, 51), Rect2(89, y + 69, 25, 51))
	if AudioServer.get_bus_index(bus) < 0:
		screen.field(Rect2(403, y + 21, 118, 46), func(): return "꺼짐", 22, HORIZONTAL_ALIGNMENT_RIGHT)
		return
	screen.field(Rect2(412, y + 21, 107, 46), func(): return "%d%%" % roundi(source.value), 29, HORIZONTAL_ALIGNMENT_RIGHT)
	# Share the value and signal with the original audio control used by advanced settings.
	var live := HSlider.new()
	live.min_value = source.min_value
	live.max_value = source.max_value
	live.step = source.step
	live.set_value_no_signal(source.value)
	for key in ["slider", "grabber_area", "grabber_area_highlight"]:
		live.add_theme_stylebox_override(key, source.get_theme_stylebox(key))
	live.value_changed.connect(func(value: float): source.value = value)
	source.value_changed.connect(live.set_value_no_signal)
	screen.page.add_child(live)
	screen.place(live, Rect2(121, y + 74, 392, 43))

func close():
	if _awaiting_action != "":
		_end_capture()
	visible = false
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

func _on_master_slider_value_changed(value: float):
	var bus_idx = AudioServer.get_bus_index("Master")
	if bus_idx != -1:
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(value / 100.0))

func _on_reset_save_pressed():
	UiFeedback.confirm(
		"저장 데이터 초기화",
		"모든 캐릭터 성장, 장비, 재화, 퀘스트와 스테이지 진행이 삭제됩니다. 이 작업은 되돌릴 수 없습니다. 계속하시겠습니까?",
		func():
			if not GameData.reset_save():
				UiFeedback.show_error("저장 데이터를 초기화하지 못했습니다.")
				return
			UiFeedback.show_success("저장 데이터를 초기화했습니다.")
			close()
			GameManager.go_to_title()
	)

func _unhandled_input(event: InputEvent):
	if visible and _awaiting_action == "" and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
