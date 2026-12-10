extends Control

const TITLE_BACKGROUND_FRAME_PATTERN := "res://assets/ui/title_screen_background_frames/frame_%02d.png"
const TITLE_BACKGROUND_FRAME_COUNT := 30
const TITLE_BACKGROUND_FRAME_DURATION := 0.1
const TITLE_BACKGROUND_INITIAL_LAST_FRAME := 27
const TITLE_BACKGROUND_LOOP_START_FRAME := 28
const TITLE_BACKGROUND_FRAME_TEXTURES := [
 preload("res://assets/ui/title_screen_background_frames/frame_00.png"),
 preload("res://assets/ui/title_screen_background_frames/frame_01.png"),
 preload("res://assets/ui/title_screen_background_frames/frame_02.png"),
 preload("res://assets/ui/title_screen_background_frames/frame_03.png"),
 preload("res://assets/ui/title_screen_background_frames/frame_04.png"),
 preload("res://assets/ui/title_screen_background_frames/frame_05.png"),
 preload("res://assets/ui/title_screen_background_frames/frame_06.png"),
 preload("res://assets/ui/title_screen_background_frames/frame_07.png"),
 preload("res://assets/ui/title_screen_background_frames/frame_08.png"),
 preload("res://assets/ui/title_screen_background_frames/frame_09.png"),
 preload("res://assets/ui/title_screen_background_frames/frame_10.png"),
 preload("res://assets/ui/title_screen_background_frames/frame_11.png"),
 preload("res://assets/ui/title_screen_background_frames/frame_12.png"),
 preload("res://assets/ui/title_screen_background_frames/frame_13.png"),
 preload("res://assets/ui/title_screen_background_frames/frame_14.png"),
 preload("res://assets/ui/title_screen_background_frames/frame_15.png"),
 preload("res://assets/ui/title_screen_background_frames/frame_16.png"),
 preload("res://assets/ui/title_screen_background_frames/frame_17.png"),
 preload("res://assets/ui/title_screen_background_frames/frame_18.png"),
 preload("res://assets/ui/title_screen_background_frames/frame_19.png"),
 preload("res://assets/ui/title_screen_background_frames/frame_20.png"),
 preload("res://assets/ui/title_screen_background_frames/frame_21.png"),
 preload("res://assets/ui/title_screen_background_frames/frame_22.png"),
 preload("res://assets/ui/title_screen_background_frames/frame_23.png"),
 preload("res://assets/ui/title_screen_background_frames/frame_24.png"),
 preload("res://assets/ui/title_screen_background_frames/frame_25.png"),
 preload("res://assets/ui/title_screen_background_frames/frame_26.png"),
 preload("res://assets/ui/title_screen_background_frames/frame_27.png"),
 preload("res://assets/ui/title_screen_background_frames/frame_28.png"),
 preload("res://assets/ui/title_screen_background_frames/frame_29.png"),
]
const TITLE_MOTION_SHADER := preload("res://scenes/ui/title_background_motion.gdshader")
const OTHER_APPS_URL := "https://play.google.com/store/apps/developer?id=H+H"
const TITLE_ACTION_RAISE_RATIO := 0.20

@onready var start_button: Button = $Center/VBox/Buttons/StartBtn
@onready var settings_button: Button = $Center/VBox/Buttons/SettingsBtn
@onready var quit_button: Button = $Center/VBox/Buttons/QuitBtn
@onready var settings_ui: CanvasLayer = $SettingsUI
@onready var version_label: Label = $BottomLeft/VersionLabel

var title_action_root: Control
var title_background_art: TextureRect
var _title_background_frames: Array[Texture2D] = []
var _title_background_frame_index: int = 0
var _title_background_frame_time: float = 0.0
var _title_motion_time: float = 0.0
var title_footer: VBoxContainer
var title_footer_margin: MarginContainer
var title_action_row: VBoxContainer
var title_camera_mode_picker: HBoxContainer
var title_camera_mode_group: ButtonGroup
var title_quarter_radio: Button
var title_shoulder_radio: Button
var title_screen_orientation_option: OptionButton

var daily_login_root: Control
var daily_login_panel: PanelContainer
var daily_login_claim_button: Button
var daily_login_status_label: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameManager.current_location = GameManager.Location.TITLE
	if is_instance_valid(GameData):
		GameData.call_deferred("apply_screen_orientation_for_title")
	if is_instance_valid(RewardedAdService):
		RewardedAdService.call_deferred("sync_banner_visibility")
	start_button.text = "게임 시작"
	settings_button.text = "환경 설정"
	quit_button.text = "다른 앱 보기"
	version_label.text = "v1.0.0"
	MobileChrome.style_screen_primary_action(start_button)
	start_button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(18))
	$Center/VBox/TitleGroup/MainTitle.add_theme_color_override("font_color", UiStyle.GOLD_BRIGHT)
	$Center/VBox/TitleGroup/SecondTitle.add_theme_color_override("font_color", UiStyle.IVORY)
	$Center/VBox/TitleGroup.add_theme_constant_override("separation", 0)
	for label in [$Center/VBox/TitleGroup/MainTitle, $Center/VBox/TitleGroup/SecondTitle]:
		label.add_theme_color_override("font_outline_color", UiStyle.ASPHALT)
		label.add_theme_color_override("font_shadow_color", UiStyle.ASPHALT)
		label.add_theme_constant_override("outline_size", 0)
		label.add_theme_constant_override("shadow_offset_y", 3)
	for button in [settings_button, quit_button]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		MobileChrome.style_screen_secondary_action(button)
		button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(13))
	start_button.accessibility_name = "게임 시작"
	settings_button.accessibility_name = "환경 설정"
	quit_button.accessibility_name = "다른 앱 보기"
	_build_title_actions()
	get_viewport().size_changed.connect(_layout)
	var ad_service := UiStyle.ad_service()
	if ad_service != null and ad_service.has_signal("banner_inset_changed"):
		ad_service.banner_inset_changed.connect(_layout)
		tree_exiting.connect(func() -> void:
			if is_instance_valid(ad_service) and ad_service.banner_inset_changed.is_connected(_layout):
				ad_service.banner_inset_changed.disconnect(_layout)
		, CONNECT_ONE_SHOT)
	title_background_art = TextureRect.new()
	title_background_art.name = "TitleBackgroundArt"
	_title_background_frames = _load_title_background_frames()
	if not _title_background_frames.is_empty():
		title_background_art.texture = _title_background_frames[0]
	var motion_material := ShaderMaterial.new()
	motion_material.shader = TITLE_MOTION_SHADER
	title_background_art.material = motion_material
	title_background_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title_background_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	title_background_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_background_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(title_background_art)
	move_child(title_background_art, 0)
	var shade := ColorRect.new()
	shade.color = Color(UiStyle.ASPHALT, 0.40)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	move_child(shade, 1)
	$Center.show()
	$BottomLeft.show()
	UiStyle.polish_screen_in(self)
	_layout()
	call_deferred("_maybe_show_daily_login_reward")


func _load_title_background_frames() -> Array[Texture2D]:
	# Keep the source GIF in the project. Godot does not import GIF files as
	# runtime textures here, so preload and play its extracted frames directly.
	var frames: Array[Texture2D] = []
	for frame in TITLE_BACKGROUND_FRAME_TEXTURES:
		if frame is Texture2D:
			frames.append(frame)
	if not frames.is_empty():
		return frames
	push_warning("타이틀 GIF 프레임을 불러오지 못했습니다: %s" % TITLE_BACKGROUND_FRAME_PATTERN)
	return frames


func _advance_title_background_frame() -> void:
	if _title_background_frames.size() <= 1:
		return
	var last_frame := _title_background_frames.size() - 1
	var initial_last := mini(TITLE_BACKGROUND_INITIAL_LAST_FRAME, last_frame)
	var loop_start := mini(TITLE_BACKGROUND_LOOP_START_FRAME, last_frame)
	if _title_background_frame_index < initial_last:
		_title_background_frame_index += 1
	elif _title_background_frame_index < last_frame:
		_title_background_frame_index += 1
	else:
		_title_background_frame_index = loop_start
	title_background_art.texture = _title_background_frames[_title_background_frame_index]


func _update_title_background_frame(delta: float) -> void:
	if not is_instance_valid(title_background_art) or _title_background_frames.size() <= 1:
		return
	_title_background_frame_time += delta
	while _title_background_frame_time >= TITLE_BACKGROUND_FRAME_DURATION:
		_title_background_frame_time -= TITLE_BACKGROUND_FRAME_DURATION
		_advance_title_background_frame()


func _process(delta: float) -> void:
	if not is_instance_valid(title_background_art):
		return
	_update_title_background_frame(delta)
	_title_motion_time = fmod(_title_motion_time + delta, 1000.0)
	var time := _title_motion_time
	var viewport_size := get_viewport_rect().size
	var drift := Vector2(sin(time * 0.18) * 4.0, cos(time * 0.14) * 2.5)
	var zoom := 1.035 + sin(time * 0.12) * 0.008
	title_background_art.pivot_offset = viewport_size * 0.5
	title_background_art.position = drift
	title_background_art.scale = Vector2.ONE * zoom


func _build_title_actions() -> void:
	var old_buttons := $Center/VBox/Buttons as VBoxContainer
	for button in [start_button, settings_button, quit_button]:
		old_buttons.remove_child(button)
	title_action_root = Control.new()
	title_action_root.name = "TitleActions"
	title_action_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_action_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title_action_root)

	title_footer_margin = MarginContainer.new()
	title_footer_margin.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	title_footer_margin.offset_top = -142
	title_footer_margin.offset_bottom = 0
	title_action_root.add_child(title_footer_margin)
	title_footer = VBoxContainer.new()
	title_footer.alignment = BoxContainer.ALIGNMENT_END
	title_footer.add_theme_constant_override("separation", 14)
	title_footer_margin.add_child(title_footer)
	title_camera_mode_picker = HBoxContainer.new()
	title_camera_mode_picker.name = "CameraModePicker"
	title_camera_mode_picker.alignment = BoxContainer.ALIGNMENT_CENTER
	title_camera_mode_picker.add_theme_constant_override("separation", 8)
	title_camera_mode_picker.custom_minimum_size = Vector2(420, 44)
	title_camera_mode_picker.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	title_camera_mode_group = ButtonGroup.new()
	title_camera_mode_group.allow_unpress = false
	var quarter_selected := not is_instance_valid(GameData) or GameData.camera_view_mode != "shoulder"
	title_quarter_radio = _make_title_camera_radio("쿼터뷰", quarter_selected)
	title_shoulder_radio = _make_title_camera_radio("숄더뷰", not quarter_selected)
	for radio in [title_quarter_radio, title_shoulder_radio]:
		radio.toggle_mode = true
		radio.button_group = title_camera_mode_group
		radio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_camera_mode_picker.add_child(radio)
		radio.button_pressed = radio == title_quarter_radio and quarter_selected or radio == title_shoulder_radio and not quarter_selected
		radio.toggled.connect(_on_title_camera_mode_toggled.bind(radio))
	title_screen_orientation_option = OptionButton.new()
	title_screen_orientation_option.name = "ScreenOrientationOption"
	title_screen_orientation_option.custom_minimum_size = Vector2(132, 44)
	title_screen_orientation_option.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	title_screen_orientation_option.focus_mode = Control.FOCUS_NONE
	title_screen_orientation_option.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(15))
	title_screen_orientation_option.add_item("세로모드", 0)
	title_screen_orientation_option.add_item("가로모드", 1)
	var landscape_selected := is_instance_valid(GameData) and GameData.get_screen_orientation_mode() == "landscape"
	title_screen_orientation_option.select(1 if landscape_selected else 0)
	title_screen_orientation_option.item_selected.connect(_on_title_screen_orientation_selected)
	title_camera_mode_picker.add_child(title_screen_orientation_option)
	var action_row := VBoxContainer.new()
	action_row.name = "ActionRow"
	title_action_row = action_row
	action_row.alignment = BoxContainer.ALIGNMENT_CENTER
	action_row.add_theme_constant_override("separation", 14)
	title_footer.add_child(action_row)
	for button in [start_button, settings_button, quit_button]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 72
		button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(17))
		_use_compact_button_padding(button)
		action_row.add_child(button)
		if button == start_button:
			action_row.add_child(title_camera_mode_picker)


func _make_title_camera_radio(label_text: String, selected: bool) -> Button:
	var radio := UiStyle.make_clean_button("", Vector2(140, 48), false)
	radio.custom_minimum_size = Vector2(140, 48)
	radio.focus_mode = Control.FOCUS_NONE
	radio.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(16))
	_style_title_camera_radio(radio, label_text, selected)
	return radio


func _style_title_camera_radio(radio: Button, label_text: String, selected: bool) -> void:
	radio.text = ("●  " if selected else "○  ") + label_text
	radio.add_theme_color_override("font_color", UiStyle.GOLD_BRIGHT if selected else UiStyle.IVORY)
	radio.add_theme_color_override("font_hover_color", UiStyle.GOLD_BRIGHT)
	radio.add_theme_color_override("font_pressed_color", UiStyle.GOLD_BRIGHT)
	radio.add_theme_color_override("font_focus_color", UiStyle.GOLD_BRIGHT)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		radio.add_theme_stylebox_override(state, StyleBoxEmpty.new())


func _use_compact_button_padding(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style := button.get_theme_stylebox(state)
		if style == null:
			continue
		style.content_margin_left = 6
		style.content_margin_right = 6


func prepare_transition(report_progress: Callable) -> void:
	await report_progress.call(77.0, "타이틀 화면 준비 중…")


func _layout() -> void:
	var viewport_size := get_viewport_rect().size
	var safe := UiStyle.safe_insets(get_viewport())
	var banner_inset := UiStyle.banner_bottom_inset(get_viewport())
	var portrait := viewport_size.y >= viewport_size.x
	var title_action_raise := viewport_size.y * TITLE_ACTION_RAISE_RATIO if portrait else 0.0
	var title_box := $Center/VBox as VBoxContainer
	var top_spacer := title_box.get_node_or_null("TopSpacer") as Control
	title_box.alignment = BoxContainer.ALIGNMENT_BEGIN if portrait else BoxContainer.ALIGNMENT_CENTER
	var spacer := $Center/VBox/Spacer as Control
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.custom_minimum_size.y = viewport_size.y * 0.12 if portrait else 12.0
	if title_box.get_node_or_null("TopSpacer") == null:
		var generated_top_spacer := Control.new()
		generated_top_spacer.name = "TopSpacer"
		generated_top_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		title_box.add_child(generated_top_spacer)
		title_box.move_child(generated_top_spacer, 0)
		top_spacer = generated_top_spacer
	top_spacer.visible = not portrait
	UiStyle.apply_safe_margins($Center, 24)
	$Center.add_theme_constant_override("margin_top", ceili(safe.y + viewport_size.y * (0.16 if portrait else 0.053)))
	$Center.add_theme_constant_override("margin_bottom", ceili(safe.w + banner_inset + viewport_size.y * 0.065))
	$Center/VBox/TitleGroup/MainTitle.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(int(clampf(viewport_size.x * 0.10, 30, 46))))
	$Center/VBox/TitleGroup/SecondTitle.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(int(clampf(viewport_size.x * 0.088, 28, 40))))
	for label in [$Center/VBox/TitleGroup/MainTitle, $Center/VBox/TitleGroup/SecondTitle]:
		label.add_theme_constant_override("outline_size", 5 if portrait else 2)
		label.add_theme_constant_override("shadow_offset_y", 4 if portrait else 3)
	var content_width := minf(viewport_size.x - safe.x - safe.z, 430.0)
	title_action_root.offset_left = (viewport_size.x - content_width) * 0.5
	title_action_root.offset_right = title_action_root.offset_left + content_width - viewport_size.x
	if portrait:
		title_camera_mode_picker.visible = true
		title_action_row.visible = true
		for button in [start_button, settings_button, quit_button]:
			button.visible = true
			button.custom_minimum_size = Vector2(0, 72)
		start_button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(18))
	else:
		title_camera_mode_picker.visible = false
		title_action_row.visible = true
		settings_button.visible = true
		quit_button.visible = true
		for button in [start_button, settings_button, quit_button]:
			button.custom_minimum_size = Vector2(0, 72)
		start_button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(18))
	title_footer_margin.add_theme_constant_override("margin_left", 14)
	title_footer_margin.add_theme_constant_override("margin_right", 14)
	title_footer_margin.add_theme_constant_override("margin_bottom", 14 + ceili(safe.w + banner_inset + title_action_raise))
	title_footer_margin.offset_top = -270 - safe.w - banner_inset - title_action_raise
	$BottomLeft.anchor_top = 0.0
	$BottomLeft.anchor_bottom = 0.0
	$BottomLeft.offset_left = 16 + safe.x
	$BottomLeft.offset_top = safe.y + 8
	$BottomLeft.offset_bottom = safe.y + 36
	_layout_daily_login_popup(viewport_size, safe, banner_inset)

func _unhandled_input(event: InputEvent) -> void:
	if settings_ui.visible:
		return
	if is_instance_valid(daily_login_root) and daily_login_root.visible:
		if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		_on_settings_btn_pressed()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept"):
		_on_start_btn_pressed()
		get_viewport().set_input_as_handled()


func _on_start_btn_pressed() -> void:
	GameManager.go_to_character_select()


func _on_title_camera_mode_toggled(button_pressed: bool, radio: Button) -> void:
	_style_title_camera_radio(radio, "쿼터뷰" if radio == title_quarter_radio else "숄더뷰", button_pressed)
	if not button_pressed or not is_instance_valid(GameData):
		return
	GameData.camera_view_mode = "shoulder" if radio == title_shoulder_radio else "quarter"


func _on_title_screen_orientation_selected(index: int) -> void:
	if not is_instance_valid(GameData):
		return
	GameData.screen_orientation_mode = "landscape" if index == 1 else "portrait"


func _on_settings_btn_pressed() -> void:
	settings_ui.call("open")


func _on_other_apps_btn_pressed() -> void:
	OS.shell_open(OTHER_APPS_URL)


func _maybe_show_daily_login_reward() -> void:
	if not is_instance_valid(GameData):
		return
	var info: Dictionary = GameData.get_daily_login_reward_info()
	if not (not not (info.get("claimable", false))):
		return
	_build_daily_login_popup(info)
	_layout()


func _build_daily_login_popup(info: Dictionary) -> void:
	if is_instance_valid(daily_login_root):
		return

	daily_login_root = Control.new()
	daily_login_root.name = "DailyLoginReward"
	daily_login_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	daily_login_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(daily_login_root)
	move_child(daily_login_root, get_child_count() - 1)

	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(UiStyle.ASPHALT, 0.58)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	daily_login_root.add_child(dim)

	var center := CenterContainer.new()
	center.name = "Center"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	daily_login_root.add_child(center)

	daily_login_panel = UiStyle.make_panel(UiStyle.INK)
	daily_login_panel.custom_minimum_size = Vector2(320, 0)
	center.add_child(daily_login_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	daily_login_panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)

	var title := UiStyle.make_label("일일 접속 보상", 24, UiStyle.GOLD_BRIGHT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var subtitle := UiStyle.make_label("오늘의 접속 보상을 받아보세요.", 13, UiStyle.IVORY)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(subtitle)

	var rewards := HBoxContainer.new()
	rewards.alignment = BoxContainer.ALIGNMENT_CENTER
	rewards.add_theme_constant_override("separation", 18)
	vbox.add_child(rewards)

	var diamond_reward := _make_reward_chip("💎", "다이아", int(info.get("diamonds", GameData.DAILY_LOGIN_REWARD_DIAMONDS)))
	rewards.add_child(diamond_reward)
	var coin_reward := _make_reward_chip("🪙", "플레이 코인", int(info.get("play_coins", GameData.DAILY_LOGIN_REWARD_PLAY_COINS)))
	rewards.add_child(coin_reward)

	daily_login_status_label = UiStyle.make_label("KST 기준 1일 1회 수령 가능", 11, UiStyle.MUTED)
	daily_login_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	daily_login_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(daily_login_status_label)

	daily_login_claim_button = UiStyle.make_button("받기", Vector2(0, 52), true)
	MobileChrome.style_screen_primary_action(daily_login_claim_button)
	daily_login_claim_button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(17))
	daily_login_claim_button.pressed.connect(_on_daily_login_claim_pressed)
	vbox.add_child(daily_login_claim_button)


func _make_reward_chip(icon: String, label_text: String, amount: int) -> PanelContainer:
	var chip := UiStyle.make_panel(UiStyle.INK_SOFT)
	chip.custom_minimum_size = Vector2(128, 0)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	chip.add_child(margin)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	margin.add_child(vbox)
	var icon_label := UiStyle.make_label(icon, 28, UiStyle.IVORY)
	icon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(icon_label)
	var amount_label := UiStyle.make_label("+%d" % amount, 22, UiStyle.GOLD_BRIGHT)
	amount_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(amount_label)
	var name_label := UiStyle.make_label(label_text, 12, UiStyle.MUTED)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(name_label)
	return chip


func _layout_daily_login_popup(viewport_size: Vector2, safe: Vector4, banner_inset: float) -> void:
	if not is_instance_valid(daily_login_panel):
		return
	var max_width := minf(420.0, viewport_size.x - safe.x - safe.z - 32.0)
	daily_login_panel.custom_minimum_size.x = maxf(280.0, max_width)


func _on_daily_login_claim_pressed() -> void:
	if not is_instance_valid(GameData):
		return
	daily_login_claim_button.disabled = true
	var result: Dictionary = GameData.claim_daily_login_reward()
	if (not not (result.get("success", false))):
		var diamonds := int(result.get("diamonds_granted", 0))
		var coins := int(result.get("play_coins_granted", 0))
		daily_login_status_label.text = "수령 완료! 다이아 +%d, 플레이 코인 +%d" % [diamonds, coins]
		daily_login_status_label.add_theme_color_override("font_color", UiStyle.GOLD_BRIGHT)
		daily_login_claim_button.text = "확인"
		daily_login_claim_button.disabled = false
		if daily_login_claim_button.pressed.is_connected(_on_daily_login_claim_pressed):
			daily_login_claim_button.pressed.disconnect(_on_daily_login_claim_pressed)
		daily_login_claim_button.pressed.connect(_close_daily_login_popup)
	else:
		var reason := str(result.get("reason", ""))
		if reason == "already_claimed":
			daily_login_status_label.text = "오늘 보상은 이미 수령했습니다."
		else:
			daily_login_status_label.text = "보상 수령에 실패했습니다. 다시 시도해 주세요."
			daily_login_claim_button.disabled = false
			return
		daily_login_claim_button.text = "닫기"
		daily_login_claim_button.disabled = false
		if daily_login_claim_button.pressed.is_connected(_on_daily_login_claim_pressed):
			daily_login_claim_button.pressed.disconnect(_on_daily_login_claim_pressed)
		daily_login_claim_button.pressed.connect(_close_daily_login_popup)


func _close_daily_login_popup() -> void:
	if is_instance_valid(daily_login_root):
		daily_login_root.queue_free()
	daily_login_root = null
	daily_login_panel = null
	daily_login_claim_button = null
	daily_login_status_label = null
