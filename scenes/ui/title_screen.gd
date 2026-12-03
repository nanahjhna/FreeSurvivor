extends Control

const TITLE_BACKGROUND := preload("res://scenes/ui/title_village_background.gd")

@onready var start_button: Button = $Center/VBox/Buttons/StartBtn
@onready var settings_button: Button = $Center/VBox/Buttons/SettingsBtn
@onready var quit_button: Button = $Center/VBox/Buttons/QuitBtn
@onready var settings_ui: CanvasLayer = $SettingsUI
@onready var version_label: Label = $BottomLeft/VersionLabel

var title_action_root: Control
var title_footer: VBoxContainer
var title_footer_margin: MarginContainer
var title_footer_shade: TextureRect


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameManager.current_location = GameManager.Location.TITLE
	if is_instance_valid(RewardedAdService):
		RewardedAdService.call_deferred("sync_banner_visibility")
	start_button.text = "게스트로 시작"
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
	start_button.accessibility_name = "게스트로 시작"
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
	var village_background := TITLE_BACKGROUND.new()
	village_background.name = "TitleVillageBackground"
	village_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(village_background)
	move_child(village_background, 0)
	var shade := ColorRect.new()
	shade.color = Color(UiStyle.ASPHALT, 0.62)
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
	var secondary_actions := HBoxContainer.new()
	secondary_actions.add_theme_constant_override("separation", 8)
	title_footer.add_child(secondary_actions)
	secondary_actions.add_child(settings_button)
	secondary_actions.add_child(quit_button)
	settings_button.custom_minimum_size.y = 40
	quit_button.custom_minimum_size.y = 40
	start_button.custom_minimum_size.y = 52
	start_button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(14))
	title_footer.add_child(start_button)


func prepare_transition(report_progress: Callable) -> void:
	await report_progress.call(77.0, "타이틀 화면 준비 중…")


func _layout() -> void:
	var viewport_size := get_viewport_rect().size
	var safe := UiStyle.safe_insets(get_viewport())
	var banner_inset := UiStyle.banner_bottom_inset(get_viewport())
	var title_box := $Center/VBox as VBoxContainer
	title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	var spacer := $Center/VBox/Spacer as Control
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.custom_minimum_size.y = 12.0
	if title_box.get_node_or_null("TopSpacer") == null:
		var top_spacer := Control.new()
		top_spacer.name = "TopSpacer"
		top_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		title_box.add_child(top_spacer)
		title_box.move_child(top_spacer, 0)
	UiStyle.apply_safe_margins($Center, 24)
	$Center.add_theme_constant_override("margin_top", ceili(safe.y + viewport_size.y * 0.053))
	$Center.add_theme_constant_override("margin_bottom", ceili(safe.w + banner_inset + viewport_size.y * 0.065))
	$Center/VBox/TitleGroup/MainTitle.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(int(clampf(viewport_size.x * 0.086, 25, 37))))
	$Center/VBox/TitleGroup/SecondTitle.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(int(clampf(viewport_size.x * 0.075, 24, 32))))
	var content_width := minf(viewport_size.x - safe.x - safe.z, 430.0)
	title_action_root.offset_left = (viewport_size.x - content_width) * 0.5
	title_action_root.offset_right = title_action_root.offset_left + content_width - viewport_size.x
	title_footer_margin.add_theme_constant_override("margin_left", 14)
	title_footer_margin.add_theme_constant_override("margin_right", 14)
	title_footer_margin.add_theme_constant_override("margin_bottom", 14 + ceili(safe.w + banner_inset))
	title_footer_margin.offset_top = -142 - safe.w - banner_inset
	title_footer_shade.offset_top = -184 - safe.w - banner_inset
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
