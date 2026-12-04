extends Control

const TITLE_BACKGROUND_PATH := "res://assets/ui/title_screen_background_generated.png"

@onready var start_button: Button = $Center/VBox/Buttons/StartBtn
@onready var settings_button: Button = $Center/VBox/Buttons/SettingsBtn
@onready var quit_button: Button = $Center/VBox/Buttons/QuitBtn
@onready var settings_ui: CanvasLayer = $SettingsUI
@onready var version_label: Label = $BottomLeft/VersionLabel

var title_action_root: Control
var title_footer: VBoxContainer
var title_footer_margin: MarginContainer
var title_footer_shade: TextureRect
var title_action_row: HBoxContainer
var settings_top_button: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameManager.current_location = GameManager.Location.TITLE
	if is_instance_valid(RewardedAdService):
		RewardedAdService.call_deferred("sync_banner_visibility")
	start_button.text = "게임 시작"
	settings_button.text = "환경 설정"
	quit_button.text = "종료"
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
	quit_button.accessibility_name = "종료"
	_build_title_actions()
	get_viewport().size_changed.connect(_layout)
	var ad_service := UiStyle.ad_service()
	if ad_service != null and ad_service.has_signal("banner_inset_changed"):
		ad_service.banner_inset_changed.connect(_layout)
		tree_exiting.connect(func() -> void:
			if is_instance_valid(ad_service) and ad_service.banner_inset_changed.is_connected(_layout):
				ad_service.banner_inset_changed.disconnect(_layout)
		, CONNECT_ONE_SHOT)
	var title_background := TextureRect.new()
	title_background.name = "TitleBackgroundArt"
	var title_background_texture := load(TITLE_BACKGROUND_PATH) as Texture2D
	if title_background_texture == null:
		# Keep the title screen usable if an export has not reimported the new
		# generated texture yet.
		title_background_texture = load("res://assets/ui/title_citadel_v2.png") as Texture2D
	title_background.texture = title_background_texture
	title_background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title_background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	title_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(title_background)
	move_child(title_background, 0)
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


func _build_title_actions() -> void:
	var old_buttons := $Center/VBox/Buttons as VBoxContainer
	for button in [start_button, settings_button, quit_button]:
		old_buttons.remove_child(button)
	title_action_root = Control.new()
	title_action_root.name = "TitleActions"
	title_action_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_action_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title_action_root)
	title_footer_shade = TextureRect.new()
	title_footer_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_footer_shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title_footer_shade.stretch_mode = TextureRect.STRETCH_SCALE
	title_footer_shade.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	title_footer_shade.offset_top = -184
	title_footer_shade.offset_bottom = 0
	title_footer_shade.texture = UiStyle.tint_gradient(Color(UiStyle.ASPHALT, 0.0), UiStyle.ASPHALT)
	title_action_root.add_child(title_footer_shade)

	title_footer_margin = MarginContainer.new()
	title_footer_margin.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	title_footer_margin.offset_top = -142
	title_footer_margin.offset_bottom = 0
	title_action_root.add_child(title_footer_margin)
	title_footer = VBoxContainer.new()
	title_footer.alignment = BoxContainer.ALIGNMENT_END
	title_footer.add_theme_constant_override("separation", 8)
	title_footer_margin.add_child(title_footer)
	var action_row := HBoxContainer.new()
	action_row.name = "ActionRow"
	title_action_row = action_row
	action_row.alignment = BoxContainer.ALIGNMENT_CENTER
	action_row.add_theme_constant_override("separation", 8)
	title_footer.add_child(action_row)
	for button in [start_button, settings_button, quit_button]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 62
		button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(14))
		_use_compact_button_padding(button)
		action_row.add_child(button)
	settings_top_button = Button.new()
	settings_top_button.name = "SettingsTopButton"
	settings_top_button.tooltip_text = "환경 설정"
	settings_top_button.accessibility_name = "환경 설정"
	settings_top_button.custom_minimum_size = Vector2(68, 68)
	settings_top_button.mouse_filter = Control.MOUSE_FILTER_STOP
	settings_top_button.visible = false
	settings_top_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	settings_top_button.pressed.connect(_on_settings_btn_pressed)
	UiStyle.skin_button(settings_top_button, MobileChrome.SCREEN_ACTION_FACE, MobileChrome.SCREEN_ACTION_EDGE, UiStyle.IVORY)
	UiStyle.button_icon(settings_top_button, "settings", 32)
	title_action_root.add_child(settings_top_button)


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
	$Center/VBox/TitleGroup/MainTitle.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(int(clampf(viewport_size.x * 0.086, 25, 37))))
	$Center/VBox/TitleGroup/SecondTitle.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(int(clampf(viewport_size.x * 0.075, 24, 32))))
	for label in [$Center/VBox/TitleGroup/MainTitle, $Center/VBox/TitleGroup/SecondTitle]:
		label.add_theme_constant_override("outline_size", 5 if portrait else 2)
		label.add_theme_constant_override("shadow_offset_y", 4 if portrait else 3)
	var content_width := minf(viewport_size.x - safe.x - safe.z, 430.0)
	title_action_root.offset_left = (viewport_size.x - content_width) * 0.5
	title_action_root.offset_right = title_action_root.offset_left + content_width - viewport_size.x
	if portrait:
		if start_button.get_parent() != title_footer:
			start_button.reparent(title_footer)
		title_footer.move_child(start_button, 0)
		title_action_row.visible = false
		settings_button.visible = false
		quit_button.visible = false
		start_button.custom_minimum_size = Vector2(0, 70)
		start_button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(18))
		settings_top_button.visible = true
		settings_top_button.offset_left = -safe.z - 82
		settings_top_button.offset_right = -safe.z - 14
		settings_top_button.offset_top = safe.y + 14
		settings_top_button.offset_bottom = safe.y + 82
	else:
		if start_button.get_parent() != title_action_row:
			start_button.reparent(title_action_row)
		title_action_row.visible = true
		settings_button.visible = true
		quit_button.visible = true
		settings_top_button.visible = false
		var action_width := maxf(60.0, (content_width - 28.0 - 16.0) / 3.0)
		var start_font := int(clampf((action_width - 12.0) / maxf(1.0, float(start_button.text.length())), 11.0, 18.0))
		start_button.add_theme_font_size_override("font_size", start_font)
	title_footer_margin.add_theme_constant_override("margin_left", 14)
	title_footer_margin.add_theme_constant_override("margin_right", 14)
	title_footer_margin.add_theme_constant_override("margin_bottom", 14 + ceili(safe.w + banner_inset))
	title_footer_margin.offset_top = (-96 if portrait else -142) - safe.w - banner_inset
	title_footer_shade.offset_top = (-170 if portrait else -184) - safe.w - banner_inset
	$BottomLeft.anchor_top = 0.0
	$BottomLeft.anchor_bottom = 0.0
	$BottomLeft.offset_left = 16 + safe.x
	$BottomLeft.offset_top = safe.y + 8
	$BottomLeft.offset_bottom = safe.y + 36

func _unhandled_input(event: InputEvent) -> void:
	if settings_ui.visible:
		return
	if event.is_action_pressed("ui_cancel"):
		_on_settings_btn_pressed()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept"):
		_on_start_btn_pressed()
		get_viewport().set_input_as_handled()


func _on_start_btn_pressed() -> void:
	GameManager.go_to_character_select()


func _on_settings_btn_pressed() -> void:
	settings_ui.call("open")


func _on_quit_btn_pressed() -> void:
	get_tree().quit()
