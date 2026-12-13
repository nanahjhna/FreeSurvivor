class_name MobileChrome
extends RefCounted
## Screen chrome follows the polished mobile reference while data surfaces keep UiStyle colors.
## Game values still stay on GameData.

const BG := UiStyle.ASPHALT
const PANEL := UiStyle.TEXT_SURFACE
const PANEL_HI := UiStyle.SELECTED
const BORDER := UiStyle.STEEL
const TEXT := UiStyle.IVORY
const MUTED := UiStyle.MUTED
const ACCENT := UiStyle.GOLD_BRIGHT
const GOLD := UiStyle.GOLD_BRIGHT
const GEM := UiStyle.GOLD
const INK := UiStyle.PAPER_INK
const SCREEN_NAV_FACE := Color("#20262d")
const SCREEN_ACTION_FACE := Color("#20262d")
const SCREEN_ACTION_EDGE := Color("#52606b")
const SCREEN_BACKGROUND_TOP := Color("#20262d")
const SCREEN_PRIMARY_FACE := Color("#f0b84b")
const SCREEN_PRIMARY_EDGE := Color("#fff2c4")
const SCREEN_PRIMARY_INK := Color("#111418")
static var _screen_background_texture: GradientTexture2D


static func mount(parent: Node) -> Control:
	var root := Control.new()
	root.name = "MobileChrome"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(root)
	var background := TextureRect.new()
	background.texture = _screen_background()
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_SCALE
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(background)
	var column := VBoxContainer.new()
	column.name = "Column"
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.add_theme_constant_override("separation", 0)
	root.add_child(column)
	_bind_banner_inset(column, parent)
	UiStyle.polish_screen_in(root)
	return root


static func _bind_banner_inset(column: Control, host: Node) -> void:
	var refresh := func() -> void:
		if not is_instance_valid(column):
			return
		var viewport := column.get_viewport()
		column.offset_bottom = -UiStyle.banner_bottom_inset(viewport)
	var viewport := column.get_viewport()
	if viewport != null:
		viewport.size_changed.connect(refresh)
	var service := UiStyle.ad_service()
	if service != null and service.has_signal("banner_inset_changed"):
		service.banner_inset_changed.connect(refresh)
	if is_instance_valid(host) and host.has_signal("visibility_changed"):
		host.visibility_changed.connect(refresh)
	column.tree_exiting.connect(func() -> void:
		if is_instance_valid(viewport) and viewport.size_changed.is_connected(refresh):
			viewport.size_changed.disconnect(refresh)
		if is_instance_valid(service) and service.has_signal("banner_inset_changed") and service.banner_inset_changed.is_connected(refresh):
			service.banner_inset_changed.disconnect(refresh)
		if is_instance_valid(host) and host.has_signal("visibility_changed") and host.visibility_changed.is_connected(refresh):
			host.visibility_changed.disconnect(refresh)
	, CONNECT_ONE_SHOT)
	refresh.call()


static func _bind_safe_margins(
	margin: MarginContainer,
	top_base: int,
	bottom_base: int,
	include_top_safe: bool,
	include_bottom_safe: bool,
	host: Node = null,
	footer_root: Control = null
) -> void:
	var refresh := func() -> void:
		if not is_instance_valid(margin):
			return
		var safe := UiStyle.safe_insets(margin.get_viewport())
		apply_margins_for_safe_area(
			margin,
			safe,
			top_base,
			bottom_base,
			include_top_safe,
			include_bottom_safe
		)
		if is_instance_valid(footer_root):
			footer_root.custom_minimum_size.y = 74 + safe.w
	var viewport := margin.get_viewport()
	if viewport != null:
		viewport.size_changed.connect(refresh)
	var service := UiStyle.ad_service()
	if service != null and service.has_signal("banner_inset_changed"):
		service.banner_inset_changed.connect(refresh)
	if is_instance_valid(host) and host.has_signal("visibility_changed"):
		host.visibility_changed.connect(refresh)
	margin.tree_exiting.connect(func() -> void:
		if is_instance_valid(viewport) and viewport.size_changed.is_connected(refresh):
			viewport.size_changed.disconnect(refresh)
		if is_instance_valid(service) and service.has_signal("banner_inset_changed") and service.banner_inset_changed.is_connected(refresh):
			service.banner_inset_changed.disconnect(refresh)
		if is_instance_valid(host) and host.has_signal("visibility_changed") and host.visibility_changed.is_connected(refresh):
			host.visibility_changed.disconnect(refresh)
	, CONNECT_ONE_SHOT)
	refresh.call()


static func apply_margins_for_safe_area(
	margin: MarginContainer,
	safe: Vector4,
	top_base: int,
	bottom_base: int,
	include_top_safe: bool,
	include_bottom_safe: bool
) -> void:
	if not is_instance_valid(margin):
		return
	margin.add_theme_constant_override("margin_left", 14 + ceili(safe.x))
	margin.add_theme_constant_override("margin_right", 14 + ceili(safe.z))
	margin.add_theme_constant_override("margin_top", top_base + (ceili(safe.y) if include_top_safe else 0))
	margin.add_theme_constant_override("margin_bottom", bottom_base + (ceili(safe.w) if include_bottom_safe else 0))


static func _screen_background() -> GradientTexture2D:
	if _screen_background_texture != null:
		return _screen_background_texture
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([SCREEN_BACKGROUND_TOP, BG])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.16)
	texture.fill_to = Vector2(0.5, 1.0)
	texture.width = 512
	texture.height = 1024
	_screen_background_texture = texture
	return texture


static func column_of(root: Control) -> VBoxContainer:
	return root.get_node("Column") as VBoxContainer


static func add_hud(column: VBoxContainer, nav_text: String, nav_action: Callable) -> HBoxContainer:
	var hud := HBoxContainer.new()
	hud.name = "Hud"
	hud.add_theme_constant_override("separation", 8)
	hud.custom_minimum_size.y = 49
	hud.add_theme_constant_override("separation", 8)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_child(hud)
	column.add_child(pad)
	_bind_safe_margins(pad, 6, 2, true, false)
	if not nav_text.is_empty():
		var nav_kind := "home" if nav_text in ["홈", "타이틀 화면"] else "back"
		var nav := screen_nav_button(nav_text, nav_kind)
		nav.pressed.connect(nav_action)
		hud.add_child(nav)
	var wallet := make_wallet()
	hud.add_child(wallet)
	update_wallet(wallet)
	return hud


static func add_body(column: VBoxContainer, include_top_safe: bool = false, host: Node = null) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus = true
	scroll.scroll_deadzone = 12
	UiStyle.hide_scrollbars(scroll)
	column.add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(margin)
	_bind_safe_margins(margin, 10, 12, include_top_safe, false, host)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	margin.add_child(body)
	return body


static func add_footer(column: VBoxContainer) -> HBoxContainer:
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	var footer_root := Control.new()
	footer_root.name = "ScreenActions"
	footer_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_root.custom_minimum_size.y = 74
	footer_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shade := TextureRect.new()
	shade.texture = UiStyle.tint_gradient(Color(UiStyle.ASPHALT, 0.0), UiStyle.ASPHALT)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	footer_root.add_child(shade)
	var pad := MarginContainer.new()
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad.add_child(footer)
	footer_root.add_child(pad)
	column.add_child(footer_root)
	_bind_safe_margins(pad, 8, 14, false, true, null, footer_root)
	return footer


static func heading(text: String) -> Label:
	var label := UiStyle.make_label(text, 23, TEXT)
	label.add_theme_constant_override("outline_size", 0)
	return label


static func section_label(text: String) -> Label:
	var label := UiStyle.make_label(text, 14, ACCENT)
	return label


static func primary_button(text: String, min_size: Vector2 = Vector2(0, 52)) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = min_size
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(16))
	UiStyle.skin_button(button, UiStyle.CTA, UiStyle.CTA_EDGE, UiStyle.IVORY)
	_bind_click(button)
	return button

static func screen_primary_button(text: String, min_size: Vector2 = Vector2(0, 52)) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = min_size
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(14))
	style_screen_primary_action(button)
	_bind_click(button)
	return button

static func screen_secondary_button(text: String, min_size: Vector2 = Vector2(0, 52)) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = min_size
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(14))
	style_screen_secondary_action(button)
	_bind_click(button)
	return button

static func update_hero_growth_attention(button: Button, hero_id: String) -> void:
	var gold_cost := GameData.get_character_experience_purchase_cost(hero_id) if not hero_id.is_empty() else 0
	var can_pay_gold := gold_cost > 0 and GameData.player_gold >= gold_cost
	var can_use_ad := not hero_id.is_empty() and RewardedAdService.supports_rewarded_ads() \
		and int(GameData.get_character_experience_ad_info().get("ads_remaining", 0)) > 0
	var tooltip := "%sG로 1레벨 강화 가능" % String.num_int64(gold_cost) if can_pay_gold else (
		"광고로 1레벨 강화 가능" if can_use_ad else ""
	)
	UiStyle.set_attention(button, can_pay_gold or can_use_ad, "!", tooltip)


static func screen_nav_button(text: String, icon_name: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(56, 44)
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(12))
	UiStyle.skin_button(button, SCREEN_NAV_FACE, Color(UiStyle.IVORY, 0.10), UiStyle.IVORY)
	_refine_screen_button(button, SCREEN_NAV_FACE, 7, false)
	UiStyle.button_icon(button, icon_name, 18)
	_set_button_icon_color(button, UiStyle.GOLD_BRIGHT)
	_bind_click(button)
	return button

static func style_screen_primary_action(button: Button) -> void:
	UiStyle.skin_button(button, SCREEN_PRIMARY_FACE, SCREEN_PRIMARY_EDGE, SCREEN_PRIMARY_INK)
	_refine_screen_button(button, SCREEN_PRIMARY_FACE, 12, true)
	_set_button_icon_color(button, SCREEN_PRIMARY_INK)

static func style_screen_secondary_action(button: Button) -> void:
	UiStyle.skin_button(button, SCREEN_ACTION_FACE, SCREEN_ACTION_EDGE, UiStyle.IVORY)
	_refine_screen_button(button, SCREEN_ACTION_FACE, 12, false)
	_set_button_icon_color(button, UiStyle.IVORY)

static func _refine_screen_button(button: Button, face: Color, horizontal_padding: int, primary: bool) -> void:
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var style := button.get_theme_stylebox(state)
		if style == null:
			continue
		style.content_margin_left = horizontal_padding
		style.content_margin_right = horizontal_padding
		style.content_margin_top = 8
		style.content_margin_bottom = 8
		if style is StyleBoxFlat:
			style.set_corner_radius_all(10)
			style.border_width_bottom = 1
			style.shadow_color = Color("#8f7048") if primary else Color.TRANSPARENT
			style.shadow_offset = Vector2(0, 2) if primary else Vector2.ZERO
			style.shadow_size = 2 if primary and state != "pressed" else 0
			if state == "pressed":
				style.bg_color = face

static func _set_button_icon_color(button: Button, color: Color) -> void:
	for state in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		button.add_theme_color_override(state, color)

static func ghost_button(text: String, min_size: Vector2 = Vector2(0, 52)) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = min_size
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(15))
	UiStyle.skin_button(button, UiStyle.INK_SOFT, UiStyle.RUST, UiStyle.IVORY)
	_bind_click(button)
	return button


static func filter_chip(text: String, active: bool) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 40)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(13))
	apply_chip(button, active)
	_bind_click(button)
	return button


static func apply_chip(button: Button, active: bool) -> void:
	if active:
		UiStyle.skin_button(button, ACCENT, ACCENT, INK)
	else:
		UiStyle.skin_button(button, UiStyle.WOOD, Color(UiStyle.STEEL, 0.22), MUTED)


static func hero_card(icon: String, name: String, subtitle: String, selected: bool) -> Button:
	var button := Button.new()
	button.text = "%s\n%s\n%s" % [icon, name, subtitle]
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.custom_minimum_size = Vector2(0, 168)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(16))
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var face := PANEL_HI if selected else PANEL
	var edge := ACCENT if selected else BORDER
	UiStyle.skin_button(button, face, edge, TEXT)
	_bind_click(button)
	return button


static func surface() -> StyleBox:
	return UiStyle.art_panel(BORDER, Vector2(12, 12), 0.95)


static func metric_card(caption: String, value: String, value_color: Color = TEXT) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size.y = 84
	card.add_theme_stylebox_override("panel", surface())
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)
	var caption_label := UiStyle.make_label(caption, 12, MUTED)
	caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(caption_label)
	var value_label := UiStyle.make_label(value, 18, value_color)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value_label.name = "Value"
	box.add_child(value_label)
	return card


static func compare_row(parent: Control, caption: String, value: String) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 40
	parent.add_child(row)
	var name := UiStyle.make_label(caption, 14, TEXT)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(name)
	var number := UiStyle.make_label(value, 14, ACCENT)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(number)


static func make_wallet() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "Wallet"
	row.alignment = BoxContainer.ALIGNMENT_END
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 4)
	row.add_child(_currency_chip("gold", GOLD))
	row.add_child(_currency_chip("gems", GEM))
	row.add_child(_currency_chip("play_coins", GOLD))
	return row


static func wallet_in(hud: HBoxContainer) -> HBoxContainer:
	return hud.get_node("Wallet") as HBoxContainer


static func style_large_hud(hud: HBoxContainer) -> void:
	# Shared enlarged top bar used by the character roster/detail and stage
	# screens so their HUD heights stay identical across screens.
	var wallet := wallet_in(hud)
	if is_instance_valid(wallet):
		wallet.visible = true
		wallet.custom_minimum_size.y = 58
		wallet.add_theme_constant_override("separation", 8)
		for child in wallet.get_children():
			var chip := child as PanelContainer
			if chip == null:
				continue
			chip.custom_minimum_size = Vector2(96, 56)
			var content := chip.get_node_or_null("Content") as HBoxContainer
			if content:
				content.add_theme_constant_override("separation", 5)
			var icon_label := chip.get_node_or_null("Content/Icon") as Label
			if icon_label:
				icon_label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(13))
			var value_label := chip.get_node_or_null("Content/Value") as Label
			if value_label:
				value_label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(16))
	if hud == null or hud.get_child_count() == 0:
		return
	var navigation_button := hud.get_child(0) as Button
	if navigation_button == null:
		return
	navigation_button.custom_minimum_size = Vector2(88, 56)
	navigation_button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(16))
	navigation_button.add_theme_constant_override("icon_max_width", 26)


static func update_wallet(wallet: HBoxContainer) -> void:
	if wallet == null:
		return
	_set_chip(wallet, "gold", _format_currency(GameData.player_gold))
	_set_chip(wallet, "gems", _format_currency(GameData.player_gems))
	_set_chip(wallet, "play_coins", "%d/%d" % [GameData.play_coins, GameData.PLAY_COIN_CAP])


static func _format_currency(value: int) -> String:
	if value < 10_000:
		return String.num_int64(value)
	var units := ["K", "M", "B", "T", "Qa", "Qi"]
	var scaled := float(value) / 1000.0
	var unit := 0
	while scaled >= 999.95 and unit < units.size() - 1:
		scaled /= 1000.0
		unit += 1
	return String.num(scaled, 1).trim_suffix(".0") + units[unit]


static func _currency_chip(chip_name: String, color: Color) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.name = chip_name
	chip.custom_minimum_size.x = 0
	chip.size_flags_horizontal = Control.SIZE_SHRINK_END
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(UiStyle.INK_SOFT, 0.92)
	style.border_color = Color(UiStyle.STEEL, 0.72)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 3
	style.content_margin_right = 3
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	chip.add_theme_stylebox_override("panel", style)
	var content := HBoxContainer.new()
	content.name = "Content"
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 2)
	chip.add_child(content)
	var icon := Label.new()
	icon.name = "Icon"
	icon.text = "💎" if chip_name == "gems" else "🪙"
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	icon.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(11))
	icon.add_theme_color_override("font_color", color)
	content.add_child(icon)
	var label := Label.new()
	label.name = "Value"
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(11))
	label.add_theme_color_override("font_color", color)
	content.add_child(label)
	return chip


static func _set_chip(wallet: HBoxContainer, chip_name: String, text: String) -> void:
	var label := wallet.get_node_or_null("%s/Content/Value" % chip_name) as Label
	if label:
		label.text = text


static func _bind_click(button: Button) -> void:
	if button == null:
		return
	if button.has_meta("_sfx_click_bound"):
		return
	button.pressed.connect(func(): UiStyle.play_sfx("ui_click"))
	button.set_meta("_sfx_click_bound", true)
