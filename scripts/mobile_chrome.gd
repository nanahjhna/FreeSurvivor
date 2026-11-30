class_name MobileChrome
extends RefCounted
## Layout chrome shared by the non-battle screens that follow survivor_mobile_ui_v5.html.
## Placement follows the prototype; every color resolves to the game's brown/brass system.
## Game values still stay on GameData.

const BG := UiStyle.ASPHALT
const PANEL := UiStyle.TEXT_SURFACE
const PANEL_HI := UiStyle.SELECTED
const BORDER := UiStyle.STEEL
const TEXT := UiStyle.IVORY
const MUTED := UiStyle.MUTED
const ACCENT := UiStyle.GOLD_BRIGHT
const MINT := UiStyle.RECOVERY
const GOLD := UiStyle.GOLD_BRIGHT
const GEM := UiStyle.GOLD
const INK := UiStyle.PAPER_INK


static func mount(parent: Node) -> Control:
	var root := Control.new()
	root.name = "MobileChrome"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(root)
	var background := ColorRect.new()
	background.color = BG
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(background)
	var column := VBoxContainer.new()
	column.name = "Column"
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.add_theme_constant_override("separation", 0)
	root.add_child(column)
	return root


static func column_of(root: Control) -> VBoxContainer:
	return root.get_node("Column") as VBoxContainer


static func add_hud(column: VBoxContainer, nav_text: String, nav_action: Callable) -> HBoxContainer:
	var hud := HBoxContainer.new()
	hud.name = "Hud"
	hud.add_theme_constant_override("separation", 8)
	hud.custom_minimum_size.y = 49
	var safe := UiStyle.safe_insets(column.get_viewport())
	hud.add_theme_constant_override("separation", 8)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", 14 + ceili(safe.x))
	pad.add_theme_constant_override("margin_right", 14 + ceili(safe.z))
	pad.add_theme_constant_override("margin_top", 6 + ceili(safe.y))
	pad.add_theme_constant_override("margin_bottom", 2)
	pad.add_child(hud)
	column.add_child(pad)
	if not nav_text.is_empty():
		var nav := ghost_button(nav_text, Vector2(72, 44))
		nav.pressed.connect(nav_action)
		hud.add_child(nav)
	var wallet := make_wallet()
	hud.add_child(wallet)
	update_wallet(wallet)
	return hud


static func add_body(column: VBoxContainer) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	column.add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var safe := UiStyle.safe_insets(column.get_viewport())
	margin.add_theme_constant_override("margin_left", 14 + ceili(safe.x))
	margin.add_theme_constant_override("margin_right", 14 + ceili(safe.z))
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 12)
	scroll.add_child(margin)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	margin.add_child(body)
	return body


static func add_footer(column: VBoxContainer) -> HBoxContainer:
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	var pad := MarginContainer.new()
	var safe := UiStyle.safe_insets(column.get_viewport())
	pad.add_theme_constant_override("margin_left", 14 + ceili(safe.x))
	pad.add_theme_constant_override("margin_right", 14 + ceili(safe.z))
	pad.add_theme_constant_override("margin_top", 8)
	pad.add_theme_constant_override("margin_bottom", 14 + ceili(safe.w))
	pad.add_child(footer)
	column.add_child(pad)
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
	button.add_theme_font_size_override("font_size", 16)
	UiStyle.skin_button(button, UiStyle.CTA, UiStyle.CTA_EDGE, UiStyle.IVORY)
	_bind_click(button)
	return button


static func ghost_button(text: String, min_size: Vector2 = Vector2(0, 52)) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = min_size
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 15)
	UiStyle.skin_button(button, UiStyle.INK_SOFT, UiStyle.RUST, UiStyle.IVORY)
	_bind_click(button)
	return button


static func filter_chip(text: String, active: bool) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 40)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 13)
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
	button.add_theme_font_size_override("font_size", 16)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var face := PANEL_HI if selected else PANEL
	var edge := ACCENT if selected else BORDER
	UiStyle.skin_button(button, face, edge, TEXT)
	_bind_click(button)
	return button


static func surface() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_HI
	style.border_color = BORDER
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	return style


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
	row.add_child(_currency_chip("growth", MINT))
	return row


static func wallet_in(hud: HBoxContainer) -> HBoxContainer:
	return hud.get_node("Wallet") as HBoxContainer


static func update_wallet(wallet: HBoxContainer) -> void:
	if wallet == null:
		return
	_set_chip(wallet, "gold", "%s G" % String.num_int64(GameData.player_gold))
	_set_chip(wallet, "gems", "💎 %s" % String.num_int64(GameData.player_gems))
	_set_chip(wallet, "growth", "✦ %s" % String.num_int64(GameData.player_growth_currency))


static func _currency_chip(chip_name: String, color: Color) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.name = chip_name
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(UiStyle.WOOD, 0.82)
	style.border_color = Color(UiStyle.RUST, 0.5)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	chip.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.name = "Value"
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", color)
	chip.add_child(label)
	return chip


static func _set_chip(wallet: HBoxContainer, chip_name: String, text: String) -> void:
	var label := wallet.get_node_or_null("%s/Value" % chip_name) as Label
	if label:
		label.text = text


static func _bind_click(button: Button) -> void:
	if button == null:
		return
	if button.has_meta("_sfx_click_bound"):
		return
	button.pressed.connect(func(): UiStyle.play_sfx("ui_click"))
	button.set_meta("_sfx_click_bound", true)
