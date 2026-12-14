extends CanvasLayer

signal closed()

const CHARACTER_PORTRAIT := preload("res://scenes/ui/character_portrait.gd")
const LINKED_STATS := {
	"STR": ["", "%.1f"],
	"AGI": ["", "%.2f m/s"],
	"VIT": ["", "%.0f"],
	"INT": ["", "%.1f"],
	"DEX": ["", "%.0f%%"],
	"LUK": ["", "%.0f%%"],
}
const BONUS_COLOR := Color("#9ae9a7")

@onready var detail_panel: PanelContainer = $Panel/Margin/VBox/Body/RightDetail
@onready var detail_content: VBoxContainer = $Panel/Margin/VBox/Body/RightDetail/Content
@onready var name_label: Label = detail_content.get_node("Header/TextInfo/TopRow/NameLabel")
@onready var title_label: Label = detail_content.get_node("Header/TextInfo/TitleLabel")
@onready var portrait_panel: Panel = detail_content.get_node("Header/Portrait")
@onready var icon_label: Label = portrait_panel.get_node("IconLabel")

var selected_char_id := GameData.FIGHTER_ID
var growth_enabled := false
var gold_label: Label
var feedback_label: Label
var portrait: CHARACTER_PORTRAIT
var stat_rows: Dictionary = {}
var experience_ad_button: Button
var experience_gold_button: Button
var total_level_label: Label
var character_exp_bar: ProgressBar
var character_exp_label: Label
var stat_table: Control
var growth_preview: PanelContainer
var growth_footer: VBoxContainer
var standalone_mode := false
var chrome_root: Control
var chrome_wallet: HBoxContainer
var chrome_level_label: Label
var chrome_exp_label: Label
var chrome_bar: ProgressBar
var chrome_compare_rows: Dictionary = {}
var chrome_feedback: Label
var chrome_ad_button: Button
var chrome_gold_button: Button
var growth_action_hint: Label
var chrome_action_hint: Label
var growth_compare_box: GridContainer
var growth_skill_box: GridContainer
var growth_animation_running := false
var _awaiting_experience_ad := false
var _experience_ad_char_id := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	standalone_mode = get_tree().current_scene == self
	if standalone_mode:
		_build_standalone_layout()
	else:
		_build_legacy_layout()
	GameData.data_updated.connect(_refresh_ui)
	RewardedAdService.reward_completed.connect(_on_rewarded_ad_completed)
	RewardedAdService.reward_cancelled.connect(_on_rewarded_ad_cancelled)
	RewardedAdService.request_failed.connect(_on_rewarded_ad_failed)
	RewardedAdService.state_changed.connect(func(_state: String): _refresh_ui())
	if standalone_mode:
		GameData.currency_changed.connect(_on_currency_changed)
		GameData.play_coin_wallet_changed.connect(_on_play_coin_wallet_changed)
		call_deferred("open", true)
	LocalizationManager.locale_changed.connect(_on_locale_changed)


func _on_locale_changed(_locale: String) -> void:
	if is_node_ready():
		_refresh_ui()


func _on_currency_changed(_gold: int, _gems: int) -> void:
	if chrome_wallet != null:
		MobileChrome.update_wallet(chrome_wallet)

func _on_play_coin_wallet_changed() -> void:
	if chrome_wallet != null:
		MobileChrome.update_wallet(chrome_wallet)


func _build_legacy_layout() -> void:
	var backdrop := $Backdrop as ColorRect
	backdrop.color = UiStyle.SCRIM
	backdrop.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			close()
	)
	$Panel.add_theme_stylebox_override("panel", UiStyle.modal_panel_style(UiStyle.RUST, Vector2(4, 4)))
	$Panel/Margin/VBox/Header/Title.add_theme_color_override("font_color", UiStyle.GOLD_BRIGHT)
	detail_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	portrait_panel.add_theme_stylebox_override("panel", UiStyle.art_panel())
	var margin := $Panel/Margin as MarginContainer
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 14)
	var close_button := $Panel/Margin/VBox/Header/CloseBtn as Button
	UiStyle.apply_button(close_button)
	close_button.custom_minimum_size = Vector2(52, 48)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.custom_minimum_size.x = 160.0
	title_label.add_theme_color_override("font_color", UiStyle.MUTED)
	name_label.get_parent().get_node("GradeBadge").hide()
	gold_label = UiStyle.make_label("", 17, UiStyle.GOLD_BRIGHT)
	gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	gold_label.size_flags_horizontal = Control.SIZE_SHRINK_END
	name_label.get_parent().add_child(gold_label)

	_wrap_detail_in_scroll()
	_build_stats()
	_build_growth_footer()
	_fit_screen()
	get_viewport().size_changed.connect(_fit_screen)


func _build_standalone_layout() -> void:
	$Panel.hide()
	$Backdrop.hide()
	chrome_root = MobileChrome.mount(self)
	var column := MobileChrome.column_of(chrome_root)
	var back_text := tr("UI_BACK_TO_DEPLOY") if GameManager.growth_return == "deploy" else tr("UI_BACK")
	var hud := MobileChrome.add_hud(column, back_text, close)
	chrome_wallet = MobileChrome.wallet_in(hud)
	var body := MobileChrome.add_body(column)
	body.add_child(MobileChrome.heading(tr("UI_HERO_GROWTH")))

	var exp_card := PanelContainer.new()
	exp_card.add_theme_stylebox_override("panel", MobileChrome.surface())
	var exp_box := VBoxContainer.new()
	exp_box.add_theme_constant_override("separation", 8)
	exp_card.add_child(exp_box)
	var exp_row := HBoxContainer.new()
	exp_box.add_child(exp_row)
	chrome_level_label = UiStyle.make_label(tr("UI_GROWTH_LEVEL").format([1]), 22, UiStyle.GOLD_BRIGHT)
	chrome_level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	exp_row.add_child(chrome_level_label)
	chrome_exp_label = UiStyle.make_label("", 13, UiStyle.MUTED)
	chrome_exp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	exp_row.add_child(chrome_exp_label)
	chrome_bar = ProgressBar.new()
	chrome_bar.custom_minimum_size.y = 12
	chrome_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chrome_bar.show_percentage = false
	chrome_bar.add_theme_stylebox_override("background", UiStyle.panel_style(UiStyle.ASPHALT, UiStyle.STEEL, 1))
	chrome_bar.add_theme_stylebox_override("fill", UiStyle.panel_style(UiStyle.AMBER, UiStyle.GOLD_BRIGHT, 1))
	exp_box.add_child(chrome_bar)
	body.add_child(exp_card)

	body.add_child(MobileChrome.section_label(tr("UI_NEXT_LEVEL_STATS")))
	var compare_card := PanelContainer.new()
	compare_card.add_theme_stylebox_override("panel", MobileChrome.surface())
	var compare_box := VBoxContainer.new()
	compare_card.add_child(compare_box)
	for entry in [["hp", tr("UI_MAX_HP")], ["atk", tr("UI_ATTACK")], ["spd", tr("UI_MOVE_SPEED")]]:
		var row := HBoxContainer.new()
		compare_box.add_child(row)
		var caption_label := UiStyle.make_label(str(entry[1]), 14, UiStyle.IVORY)
		caption_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(caption_label)
		var value_label := UiStyle.make_label("—", 14, UiStyle.GOLD_BRIGHT)
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(value_label)
		chrome_compare_rows[str(entry[0])] = value_label
	body.add_child(compare_card)
	_build_growth_detail_sections(body)

	chrome_feedback = UiStyle.make_label("", 13, UiStyle.GOLD_BRIGHT)
	chrome_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(chrome_feedback)
	var footer := MobileChrome.add_footer(column)
	_build_growth_actions(footer, true)


func _fit_screen() -> void:
	var safe := UiStyle.safe_insets(get_viewport())
	UiStyle.fit_modal($Panel, Vector2(680, 920), Vector2(16 + maxf(safe.x, safe.z), 16 + maxf(safe.y, safe.w)))


func _build_growth_footer() -> void:
	growth_footer = VBoxContainer.new()
	growth_footer.name = "GrowthFooter"
	growth_footer.add_theme_constant_override("separation", 8)
	growth_footer.visible = false
	detail_content.remove_child(feedback_label)
	var outer := $Panel/Margin/VBox as VBoxContainer
	UiStyle.divider(outer)
	outer.add_child(growth_footer)
	_build_growth_actions(growth_footer, false)
	growth_footer.add_child(feedback_label)


func _build_growth_actions(parent: Control, standalone: bool) -> void:
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(actions)
	if standalone:
		chrome_ad_button = MobileChrome.screen_secondary_button(tr("UI_AD_EXP"), Vector2(0, 52))
		chrome_gold_button = MobileChrome.screen_primary_button(tr("UI_GOLD_EXP"), Vector2(0, 52))
	else:
		experience_ad_button = UiStyle.make_button(tr("UI_AD_EXP"), Vector2(0, 54), true)
		experience_ad_button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(20))
		experience_gold_button = UiStyle.make_button(tr("UI_GOLD_EXP"), Vector2(0, 54))
		experience_gold_button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(20))
	var ad_button: Button = chrome_ad_button if standalone else experience_ad_button
	var gold_button: Button = chrome_gold_button if standalone else experience_gold_button
	ad_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gold_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ad_button.pressed.connect(_on_experience_ad_pressed)
	gold_button.pressed.connect(_on_purchase_experience)
	actions.add_child(ad_button)
	actions.add_child(gold_button)
	var hint := UiStyle.make_label(tr("UI_GROWTH_EXP_HINT"), 11, UiStyle.MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(hint)
	if standalone:
		chrome_action_hint = hint
	else:
		growth_action_hint = hint


func open(show_growth: bool = false) -> void:
	if chrome_root != null:
		growth_enabled = true
		show()
		chrome_root.show()
		UiStyle.polish_screen_in(chrome_root)
		_refresh_ui()
		return
	growth_enabled = show_growth
	$Panel/Margin/VBox/Header/Title.text = tr("UI_CHARACTER_GROWTH") if show_growth else tr("UI_CHARACTER_INFO")
	feedback_label.hide()
	show()
	if not show_growth and portrait == null:
		portrait = CHARACTER_PORTRAIT.new()
		portrait_panel.add_child(portrait)
		portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon_label.visible = show_growth
	if portrait:
		portrait.visible = not show_growth
		portrait.set_portrait_active(not show_growth)
		if not show_growth:
			portrait.show_character(GameData.get_leader_id())
	_refresh_ui()
	$Panel.show()
	UiStyle.polish_popup_in($Panel, $Backdrop)
	if not standalone_mode:
		($Panel/Margin/VBox/Header/CloseBtn as Button).grab_focus()


func close() -> void:
	if growth_animation_running:
		return
	if standalone_mode:
		get_tree().paused = false
		# The overlay is owned by GameManager even when it is displayed as a
		# standalone scene. Emit the close signal before navigating so the stale
		# overlay reference cannot block the next growth screen.
		closed.emit()
		if GameManager.growth_return == "deploy":
			GameManager.go_to_deploy(GameData.current_selected_stage_id)
		else:
			GameManager.go_to_character_select()
		return
	if portrait:
		portrait.set_portrait_active(false)
	hide()
	closed.emit()


func _build_stats() -> void:
	var level_panel := PanelContainer.new()
	level_panel.add_theme_stylebox_override("panel", UiStyle.art_panel())
	level_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var level_margin := UiStyle.make_margin(level_panel, 12)
	var level_box := VBoxContainer.new()
	level_box.add_theme_constant_override("separation", 4)
	level_margin.add_child(level_box)
	var level_row := HBoxContainer.new()
	level_row.add_theme_constant_override("separation", 10)
	level_box.add_child(level_row)
	total_level_label = UiStyle.make_label(tr("UI_EXPERIENCE"), 21)
	total_level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	level_row.add_child(total_level_label)
	character_exp_label = UiStyle.make_label("", 18, UiStyle.MUTED)
	character_exp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	level_row.add_child(character_exp_label)
	character_exp_bar = ProgressBar.new()
	character_exp_bar.custom_minimum_size = Vector2(0, 14)
	character_exp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	character_exp_bar.show_percentage = false
	character_exp_bar.add_theme_stylebox_override("background", UiStyle.panel_style(UiStyle.ASPHALT, UiStyle.STEEL, 1))
	character_exp_bar.add_theme_stylebox_override("fill", UiStyle.panel_style(UiStyle.AMBER, UiStyle.GOLD_BRIGHT, 1))
	level_box.add_child(character_exp_bar)
	detail_content.add_child(level_panel)

	# Ability stats stay on one horizontal, scrollable strip instead of a
	# two-column table so the character detail keeps more vertical space.
	var stat_scroll := ScrollContainer.new()
	stat_table = stat_scroll
	stat_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	stat_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	stat_scroll.custom_minimum_size = Vector2(0, 108)
	detail_content.add_child(stat_scroll)
	var table := HBoxContainer.new()
	table.add_theme_constant_override("separation", 8)
	table.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stat_scroll.add_child(table)
	for stat_name in StatManager.STAT_KEYS:
		var linked: Array = LINKED_STATS[stat_name]
		var cells := _stat_cell(table, _attribute_name(stat_name), stat_name, tr("UI_LINKED_STAT_" + stat_name))
		stat_rows[stat_name] = cells

	growth_preview = UiStyle.make_panel(UiStyle.INK_SOFT)
	detail_content.add_child(growth_preview)
	var growth_column := VBoxContainer.new()
	growth_column.add_theme_constant_override("separation", 11)
	UiStyle.make_margin(growth_preview, 22).add_child(growth_column)
	_build_growth_detail_sections(growth_column)

	feedback_label = UiStyle.make_label("", 16, BONUS_COLOR)
	feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_content.add_child(feedback_label)


func _stat_cell(
	parent: Container,
	caption: String,
	stat_name: String = "",
	linked_caption: String = ""
) -> Dictionary:
	var chip := UiStyle.make_panel(UiStyle.INK_SOFT)
	chip.custom_minimum_size.x = 92
	chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(chip)
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 2)
	UiStyle.make_margin(chip, 8).add_child(cell)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 4)
	cell.add_child(heading)
	var heading_label := UiStyle.make_label(caption, 13, UiStyle.MUTED)
	heading_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	heading.add_child(heading_label)
	if not stat_name.is_empty():
		var info := UiStyle.attention_button(28)
		info.tooltip_text = tr("UI_STAT_DETAILS").format([_attribute_name(stat_name)])
		info.pressed.connect(_show_profile_stat_info.bind(stat_name))
		heading.add_child(info)
	var value := UiStyle.make_label("", 20)
	cell.add_child(value)
	if not linked_caption.is_empty():
		var linked_label := UiStyle.make_label(linked_caption, 12, UiStyle.MUTED)
		linked_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		cell.add_child(linked_label)
	var detail := UiStyle.make_label("", 14)
	detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	cell.add_child(detail)
	return {"basic": value, "detail": detail}


func _refresh_ui() -> void:
	if not visible:
		return
	if chrome_root != null:
		_refresh_chrome_ui()
		return
	selected_char_id = GameData.get_leader_id()
	if not GameData.characters.has(selected_char_id):
		return
	var character: Dictionary = GameData.characters[selected_char_id]
	var stats := GameData.get_character_stat_manager(selected_char_id)
	var current_level := GameData.get_character_total_level(selected_char_id)
	var registered_character := CharacterRegistry.get_by_id(selected_char_id)
	var fallback_name := registered_character.display_name if registered_character != null and not registered_character.display_name.is_empty() else str(character.get("name", character.get("role", "")))
	var character_name := _localized_character_value(selected_char_id, "NAME", fallback_name)
	name_label.text = UiStyle.character_identity_text(character_name, current_level)
	title_label.text = ""
	icon_label.text = character.get("icon", "⚔️")
	gold_label.text = "%s G" % String.num_int64(GameData.player_gold)
	gold_label.visible = growth_enabled
	var total_level := GameData.get_character_total_level(selected_char_id)
	var current_xp := GameData.get_character_current_xp(selected_char_id)
	var xp_to_next := GameData.get_character_xp_to_next(selected_char_id)
	total_level_label.text = tr("UI_EXPERIENCE")
	character_exp_label.text = "%d / %d EXP" % [current_xp, xp_to_next]
	if not growth_animation_running:
		character_exp_bar.max_value = xp_to_next
		character_exp_bar.value = current_xp

	for stat_name in StatManager.STAT_KEYS:
		var row: Dictionary = stat_rows[stat_name]
		var before := _linked_value_text(stats, stat_name)
		var recommended := GameData.is_recommended_growth_stat(selected_char_id, stat_name)
		var detail: Label = row.detail
		row.basic.text = "%d" % stats.get_stat(stat_name)
		detail.text = before
		detail.add_theme_color_override("font_color", UiStyle.IVORY)
		if growth_enabled and recommended:
			detail.add_theme_color_override("font_color", BONUS_COLOR)

	stat_table.visible = not growth_enabled
	growth_preview.visible = growth_enabled
	growth_footer.visible = growth_enabled
	var ad_info := GameData.get_character_experience_ad_info()
	var ad_remaining := int(ad_info.get("ads_remaining", 0))
	var xp_reward := GameData.get_character_experience_upgrade_xp(selected_char_id)
	var gold_cost := GameData.get_character_experience_purchase_cost(selected_char_id)
	experience_ad_button.visible = growth_enabled
	experience_ad_button.disabled = growth_animation_running or _awaiting_experience_ad or not growth_enabled or ad_remaining <= 0 or RewardedAdService.is_busy()
	if _awaiting_experience_ad:
		experience_ad_button.text = tr("UI_AD_PLAYING") if RewardedAdService.get_state() == "showing" else tr("UI_AD_PREPARING")
	elif not RewardedAdService.is_rewarded_ad_ready("character_experience"):
		experience_ad_button.text = tr("UI_AD_PREPARING_XP").format([String.num_int64(xp_reward)])
	else:
		experience_ad_button.text = tr("UI_AD_XP_COUNT").format([
		String.num_int64(xp_reward),
			int(ad_info.get("ads_used", 0)),
			int(ad_info.get("ads_limit", GameData.CHARACTER_EXPERIENCE_AD_DAILY_LIMIT))
		]) if ad_remaining > 0 else tr("UI_AD_GROWTH_LIMIT_REACHED")
	UiStyle.set_attention(
		experience_ad_button,
		growth_enabled and not experience_ad_button.disabled,
		"!",
		tr("UI_FULL_LEVEL_EXP_TOOLTIP").format([String.num_int64(xp_reward)])
	)
	if experience_gold_button != null:
		experience_gold_button.visible = growth_enabled
		experience_gold_button.disabled = growth_animation_running or _awaiting_experience_ad or not growth_enabled or gold_cost <= 0 or GameData.player_gold < gold_cost
		experience_gold_button.text = tr("UI_GOLD_XP_COST").format([String.num_int64(xp_reward), String.num_int64(gold_cost)])
		UiStyle.set_attention(
			experience_gold_button,
			growth_enabled and not experience_gold_button.disabled,
			"!",
			tr("UI_GOLD_FULL_LEVEL_EXP_TOOLTIP").format([String.num_int64(xp_reward)])
		)
	_set_growth_action_hint(growth_action_hint, ad_info, gold_cost, xp_reward)
	_refresh_growth_detail_sections(stats, _projected_stats_for_ad(selected_char_id, stats))


func _refresh_chrome_ui() -> void:
	selected_char_id = GameData.get_leader_id()
	if not GameData.characters.has(selected_char_id) or chrome_bar == null:
		return
	var total_level := GameData.get_character_total_level(selected_char_id)
	var current_xp := GameData.get_character_current_xp(selected_char_id)
	var xp_to_next := GameData.get_character_xp_to_next(selected_char_id)
	var ad_info := GameData.get_character_experience_ad_info()
	var ad_remaining := int(ad_info.get("ads_remaining", 0))
	var xp_reward := GameData.get_character_experience_upgrade_xp(selected_char_id)
	var xp_gain := xp_reward if ad_remaining > 0 else 0
	var gold_cost := GameData.get_character_experience_purchase_cost(selected_char_id)
	chrome_level_label.text = tr("UI_GROWTH_LEVEL").format([total_level])
	chrome_exp_label.text = "%d / %d EXP" % [current_xp, xp_to_next]
	if not growth_animation_running:
		chrome_bar.max_value = xp_to_next
		chrome_bar.value = current_xp
	if _awaiting_experience_ad:
		chrome_ad_button.text = tr("UI_AD_PLAYING") if RewardedAdService.get_state() == "showing" else tr("UI_AD_PREPARING")
	elif not RewardedAdService.is_rewarded_ad_ready("character_experience"):
		chrome_ad_button.text = tr("UI_AD_PREPARING_XP").format([String.num_int64(xp_reward)])
	else:
		chrome_ad_button.text = tr("UI_AD_XP_COUNT").format([
			String.num_int64(xp_reward),
			int(ad_info.get("ads_used", 0)),
			int(ad_info.get("ads_limit", GameData.CHARACTER_EXPERIENCE_AD_DAILY_LIMIT))
		]) if ad_remaining > 0 else tr("UI_AD_GROWTH_LIMIT_REACHED")
	chrome_ad_button.disabled = growth_animation_running or _awaiting_experience_ad or ad_remaining <= 0 or RewardedAdService.is_busy()
	UiStyle.set_attention(
		chrome_ad_button,
		not chrome_ad_button.disabled,
		"!",
		tr("UI_FULL_LEVEL_EXP_TOOLTIP").format([String.num_int64(xp_reward)])
	)
	if chrome_gold_button != null:
		chrome_gold_button.disabled = growth_animation_running or _awaiting_experience_ad or gold_cost <= 0 or GameData.player_gold < gold_cost
		chrome_gold_button.text = tr("UI_GOLD_XP_COST").format([String.num_int64(xp_reward), String.num_int64(gold_cost)])
		UiStyle.set_attention(
			chrome_gold_button,
			not chrome_gold_button.disabled,
			"!",
			tr("UI_GOLD_FULL_LEVEL_EXP_TOOLTIP").format([String.num_int64(xp_reward)])
		)
	_set_growth_action_hint(chrome_action_hint, ad_info, gold_cost, xp_reward)

	var current_stats := GameData.get_character_stat_manager(selected_char_id)
	var projected := GameData.get_character_stat_manager(selected_char_id)
	var remaining_xp := current_xp + xp_gain
	var next_requirement := xp_to_next
	var level_ups := 0
	var projected_level := GameData.get_character_total_level(selected_char_id)
	while ad_remaining > 0 and remaining_xp >= next_requirement:
		remaining_xp -= next_requirement
		projected_level += 1
		next_requirement = maxi(1, int(GameData.get_hero_xp_for_level(projected_level)))
		level_ups += 1
	for _level in range(level_ups):
		var growth_profile := GameData.get_character_growth_profile(selected_char_id)
		for stat_name in growth_profile.keys():
			var gain := maxi(0, int(growth_profile.get(stat_name, 0)))
			projected.set_stat(stat_name, projected.get_stat(stat_name) + gain)
	var hp_label: Label = chrome_compare_rows.get("hp")
	var atk_label: Label = chrome_compare_rows.get("atk")
	var spd_label: Label = chrome_compare_rows.get("spd")
	if hp_label != null:
		hp_label.text = "%.0f → %.0f" % [current_stats.max_hp(), projected.max_hp()]
	if atk_label != null:
		var current_atk := maxf(current_stats.phys_atk(), current_stats.mag_atk())
		var projected_atk := maxf(projected.phys_atk(), projected.mag_atk())
		atk_label.text = "%.0f → %.0f" % [current_atk, projected_atk]
	if spd_label != null:
		var current_spd := current_stats.base_spd * current_stats.move_speed_multiplier()
		var projected_spd := projected.base_spd * projected.move_speed_multiplier()
		spd_label.text = "%.2f → %.2f" % [current_spd, projected_spd]
	_refresh_growth_detail_sections(current_stats, projected)


func _set_growth_action_hint(hint: Label, ad_info: Dictionary, gold_cost: int, xp_reward: int) -> void:
	if hint == null:
		return
	hint.text = tr("UI_GROWTH_ACTION_HINT").format([
		String.num_int64(xp_reward),
		int(ad_info.get("ads_used", 0)),
		int(ad_info.get("ads_limit", GameData.CHARACTER_EXPERIENCE_AD_DAILY_LIMIT)),
		String.num_int64(gold_cost)
	])


func _build_growth_detail_sections(parent: Control) -> void:
	var stats_title := MobileChrome.section_label(tr("UI_STATS_BEFORE_AFTER"))
	parent.add_child(stats_title)
	var stats_card := PanelContainer.new()
	stats_card.add_theme_stylebox_override("panel", MobileChrome.surface())
	growth_compare_box = GridContainer.new()
	growth_compare_box.columns = 3
	growth_compare_box.add_theme_constant_override("h_separation", 5)
	growth_compare_box.add_theme_constant_override("v_separation", 5)
	growth_compare_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_card.add_child(growth_compare_box)
	parent.add_child(stats_card)
	var skills_title := MobileChrome.section_label(tr("UI_SKILLS_DAMAGE_COMPARE"))
	parent.add_child(skills_title)
	var skills_card := PanelContainer.new()
	skills_card.add_theme_stylebox_override("panel", MobileChrome.surface())
	growth_skill_box = GridContainer.new()
	growth_skill_box.columns = 3
	growth_skill_box.add_theme_constant_override("h_separation", 5)
	growth_skill_box.add_theme_constant_override("v_separation", 5)
	growth_skill_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skills_card.add_child(growth_skill_box)
	parent.add_child(skills_card)


func _projected_stats_for_ad(char_id: String, _current: StatManager) -> StatManager:
	var projected := GameData.get_character_stat_manager(char_id)
	var ad_info := GameData.get_character_experience_ad_info()
	var xp := GameData.get_character_current_xp(char_id) + GameData.get_character_experience_ad_xp(char_id)
	var requirement := GameData.get_character_xp_to_next(char_id)
	var level_ups := 0
	var projected_level := GameData.get_character_total_level(char_id)
	while int(ad_info.get("ads_remaining", 0)) > 0 and xp >= requirement:
		xp -= requirement
		projected_level += 1
		requirement = maxi(1, int(GameData.get_hero_xp_for_level(projected_level)))
		level_ups += 1
	for _level in range(level_ups):
		var growth_profile := GameData.get_character_growth_profile(char_id)
		for stat_name in growth_profile.keys():
			var gain := maxi(0, int(growth_profile.get(stat_name, 0)))
			projected.set_stat(stat_name, projected.get_stat(stat_name) + gain)
	return projected


func _refresh_growth_detail_sections(current: StatManager, projected: StatManager) -> void:
	if growth_compare_box == null or growth_skill_box == null:
		return
	for child in growth_compare_box.get_children():
		child.queue_free()
	for child in growth_skill_box.get_children():
		child.queue_free()
	for stat_name in StatManager.STAT_KEYS:
		var stat_card := PanelContainer.new()
		stat_card.custom_minimum_size = Vector2(0, 56)
		stat_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stat_card.add_theme_stylebox_override("panel", UiStyle.sub_panel_style())
		var stat_content := VBoxContainer.new()
		stat_content.alignment = BoxContainer.ALIGNMENT_CENTER
		stat_content.add_theme_constant_override("separation", 1)
		stat_card.add_child(stat_content)
		var name_label := UiStyle.make_label("%s %s" % [stat_name, _attribute_name(stat_name)], 11, UiStyle.MUTED)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stat_content.add_child(name_label)
		var value_label := UiStyle.make_label("%d → %d" % [current.get_stat(stat_name), projected.get_stat(stat_name)], 14, UiStyle.GOLD_BRIGHT)
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stat_content.add_child(value_label)
		growth_compare_box.add_child(stat_card)

	var shown := 0
	for slot in CharacterSkillDatabase.COMBAT_SLOTS:
		var skill_id := str(GameData.get_equipped_skill(str(slot)))
		if skill_id.is_empty():
			continue
		var meta: Dictionary = GameData.skill_meta.get(skill_id, {})
		if meta.is_empty():
			continue
		var skill_card := PanelContainer.new()
		skill_card.custom_minimum_size = Vector2(0, 72)
		skill_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		skill_card.add_theme_stylebox_override("panel", UiStyle.sub_panel_style())
		var skill_content := VBoxContainer.new()
		skill_content.alignment = BoxContainer.ALIGNMENT_CENTER
		skill_content.add_theme_constant_override("separation", 2)
		skill_card.add_child(skill_content)
		var skill_name: String = LocalizationManager.translate_content("UI_SKILL", skill_id, "NAME", str(meta.get("name", meta.get("display_name", skill_id))))
		var slot_label := UiStyle.make_label("%s  %s" % [str(slot).to_upper(), skill_name], 11, UiStyle.IVORY)
		slot_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		skill_content.add_child(slot_label)
		var result := UiStyle.make_label(_growth_skill_compare_text(skill_id, meta, current, projected), 12, UiStyle.GOLD_BRIGHT)
		result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		skill_content.add_child(result)
		growth_skill_box.add_child(skill_card)
		shown += 1
	if shown == 0:
		growth_skill_box.add_child(UiStyle.make_label(tr("UI_NO_EQUIPPED_SKILLS"), 12, UiStyle.MUTED))


func _growth_skill_compare_text(skill_id: String, meta: Dictionary, current: StatManager, projected: StatManager) -> String:
	var cast_type := str(meta.get("cast_type", ""))
	if cast_type == "heal":
		return tr("UI_HEAL_SKILL")
	if cast_type == "passive":
		return tr("UI_PASSIVE_SKILL_TYPE")
	var uses_magic: bool = (not not (meta.get("uses_magic_power", false)))
	var before := _growth_skill_damage(skill_id, meta, current)
	var after := _growth_skill_damage(skill_id, meta, projected)
	return tr("UI_GROWTH_DAMAGE_COMPARE").format([tr("UI_DAMAGE_TYPE_MAGIC" if uses_magic else "UI_DAMAGE_TYPE_PHYSICAL"), before, after])


func _growth_skill_damage(skill_id: String, meta: Dictionary, stats: StatManager) -> float:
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
		return power * sequence_total * multiplier
	return power * ratio * multiplier


func _set_growth_feedback(text: String) -> void:
	if chrome_feedback != null:
		chrome_feedback.text = text
		return
	if feedback_label != null:
		feedback_label.text = text
		feedback_label.show()


func _show_profile_stat_info(stat_name: String) -> void:
	# selected_char_id is a class id (for example char01), while profile
	# records use the generated character id. Use the active profile first so
	# the popup reads the same live stats that the detail screen displays.
	var profile_id := GameData.active_character_id
	var profile := GameData.get_character_profile(profile_id)
	if profile.is_empty():
		profile = GameData.get_character_profile(selected_char_id)
	var stats := GameData.get_profile_stat_manager(profile)
	if stats == null:
		return
	var value := int(stats.get_stat(stat_name))
	var current_value := _popup_stat_value(stats, stat_name)
	var preview_stats := GameData.get_profile_stat_manager(profile)
	preview_stats.set_stat(stat_name, value + 1)
	var preview_value := _popup_stat_value(preview_stats, stat_name)
	var details: Array[Dictionary] = [
		{"label": tr("UI_CURRENTLY_APPLIED"), "value": _popup_stat_text(stat_name, current_value)},
		{"label": tr("UI_STAT_CALCULATION"), "value": _popup_stat_formula(stats, stat_name)},
		{"label": tr("UI_IF_PLUS_ONE"), "value": tr("UI_STAT_PREVIEW_DELTA").format([_popup_stat_text(stat_name, preview_value), preview_value - current_value])},
	]
	var stat_icon := "i"
	match stat_name:
		"STR": stat_icon = "💪"
		"AGI": stat_icon = "⚡"
		"VIT": stat_icon = "❤️"
		"INT": stat_icon = "📘"
		"DEX": stat_icon = "🎯"
		"LUK": stat_icon = "🍀"
	UiFeedback.show_detail_popup(
		"%s · %s" % [stat_name, _attribute_name(stat_name)],
		tr("UI_STAT_EXPLANATION_" + stat_name),
		stat_icon,
		tr("UI_CURRENT_VALUE_NUMBER").format([value]),
		details
	)


func _linked_value_text(stats: StatManager, stat_name: String) -> String:
	var value: float
	match stat_name:
		"STR": value = stats.phys_atk() * GameData.attack_damage_mult
		"AGI": value = stats.base_spd * stats.move_speed_multiplier()
		"VIT": value = stats.max_hp() + GameData.max_hp_bonus
		"INT": value = stats.mag_atk() * GameData.attack_damage_mult
		"DEX": value = stats.cast_speed() * 100.0
		"LUK": value = stats.crit_rate()
	return str(LINKED_STATS[stat_name][1]) % value


func _popup_stat_value(stats: StatManager, stat_name: String) -> float:
	match stat_name:
		"STR": return stats.phys_atk()
		"AGI": return stats.base_spd * stats.move_speed_multiplier()
		"VIT": return stats.max_hp()
		"INT": return stats.mag_atk()
		"DEX": return stats.cast_speed() * 100.0
		"LUK": return stats.crit_rate()
	return 0.0


func _popup_stat_text(stat_name: String, value: float) -> String:
	match stat_name:
		"STR": return tr("UI_STAT_EFFECT_STR").format([value])
		"AGI": return tr("UI_STAT_EFFECT_AGI").format([value])
		"VIT": return tr("UI_STAT_EFFECT_VIT").format([value])
		"INT": return tr("UI_STAT_EFFECT_INT").format([value])
		"DEX": return tr("UI_STAT_EFFECT_DEX").format([value])
		"LUK": return tr("UI_STAT_EFFECT_LUK").format([value])
	return "%.1f" % value


func _attribute_name(stat_name: String) -> String:
	return tr("UI_ATTRIBUTE_" + stat_name)


func _localized_character_value(class_id: String, content_field: String, fallback: String) -> String:
	return LocalizationManager.translate_content("UI_CHARACTER", class_id, content_field, fallback)


func _popup_stat_formula(stats: StatManager, stat_name: String) -> String:
	match stat_name:
		"STR": return tr("UI_STAT_FORMULA_STR").format([stats.base_atk, stats.get_stat("STR"), int(stats.base_stats.STR), StatManager.STR_ATTACK_PER_POINT])
		"AGI": return tr("UI_STAT_FORMULA_AGI").format([stats.base_spd, stats.get_stat("AGI"), int(stats.base_stats.AGI), StatManager.AGI_MOVE_SPEED_PER_POINT])
		"VIT": return tr("UI_STAT_FORMULA_VIT").format([stats.base_hp, stats.get_stat("VIT"), int(stats.base_stats.VIT), StatManager.VIT_HP_PER_POINT])
		"INT": return tr("UI_STAT_FORMULA_INT").format([stats.get_stat("INT"), int(stats.base_stats.INT), StatManager.INT_MAGIC_ATTACK_PER_POINT])
		"DEX": return tr("UI_STAT_FORMULA_DEX").format([stats.get_stat("DEX"), int(stats.base_stats.DEX), StatManager.DEX_CAST_SPEED_PER_POINT])
		"LUK": return tr("UI_STAT_FORMULA_LUK").format([stats.get_stat("LUK"), int(stats.base_stats.LUK), StatManager.LUK_CRIT_PER_POINT])
	return ""

func _on_purchase_experience() -> void:
	if growth_animation_running or _awaiting_experience_ad:
		return
	var class_id := selected_char_id
	var cost: int = int(GameData.get_character_experience_purchase_cost(class_id))
	if cost <= 0 or GameData.player_gold < cost:
		UiFeedback.show_error(tr("UI_ERROR_NOT_ENOUGH_GOLD"))
		_refresh_ui()
		return
	var before_level := GameData.get_character_total_level(class_id)
	var before_xp := GameData.get_character_current_xp(class_id)
	var before_need := GameData.get_character_xp_to_next(class_id)
	var xp_reward := GameData.get_character_experience_upgrade_xp(class_id)
	if not GameData.purchase_character_experience(class_id):
		UiFeedback.show_error(tr("UI_ERROR_GOLD_PURCHASE_FAILED"))
		_refresh_ui()
		return
	var segments := _growth_segments_for_award(before_level, before_xp, before_need, xp_reward)
	_set_growth_feedback(tr("UI_GOLD_HERO_EXP_GRANTED").format([String.num_int64(xp_reward)]))
	growth_animation_running = true
	_animate_growth_segments(segments)


func _on_experience_ad_pressed() -> void:
	if growth_animation_running or _awaiting_experience_ad:
		return
	var class_id := selected_char_id
	var ad_info := GameData.get_character_experience_ad_info()
	if int(ad_info.get("ads_remaining", 0)) <= 0:
		UiFeedback.show_error(tr("UI_HERO_AD_LIMIT_REACHED").format([int(ad_info.get("ads_limit", GameData.CHARACTER_EXPERIENCE_AD_DAILY_LIMIT))]))
		_refresh_ui()
		return
	if RewardedAdService.request_rewarded_ad("character_experience", class_id):
		_awaiting_experience_ad = true
		_experience_ad_char_id = class_id
		_refresh_ui()
	else:
		UiFeedback.show_error(tr("UI_AD_PREPARE_FAILED"))
		_refresh_ui()


func _on_rewarded_ad_completed(reward_type: String, request_id: int) -> void:
	if reward_type != "character_experience" or not _awaiting_experience_ad:
		return
	_awaiting_experience_ad = false
	if not GameData.grant_rewarded_ad_reward(reward_type, request_id):
		_experience_ad_char_id = ""
		UiFeedback.show_error(tr("UI_HERO_EXP_SAVE_FAILED"))
		_refresh_ui()
		return
	_experience_ad_char_id = ""
	var result: Dictionary = GameData.last_character_ad_result.duplicate(true)
	var levels_gained := maxi(1, int(result.get("level_ups", 0)))
	UiFeedback.show_reward(tr("UI_AD_REWARD_RECEIVED"), [tr("UI_HERO_EXP_LEVEL_REWARD").format([String.num_int64(int(result.get("xp_earned", 0))), levels_gained])])
	growth_animation_running = true
	_animate_growth_segments(_growth_segments_from_result(result))


func _on_rewarded_ad_cancelled(_request_id: int) -> void:
	if not _awaiting_experience_ad:
		return
	_awaiting_experience_ad = false
	_experience_ad_char_id = ""
	UiFeedback.show_error(tr("UI_HERO_EXP_AD_NOT_COMPLETED"))
	_refresh_ui()


func _on_rewarded_ad_failed(message: String) -> void:
	if not _awaiting_experience_ad:
		return
	_awaiting_experience_ad = false
	_experience_ad_char_id = ""
	UiFeedback.show_error(message)
	_refresh_ui()


func _growth_segments_from_result(result: Dictionary) -> Array[Dictionary]:
	return _growth_segments_for_award(
		maxi(1, int(result.get("level_before", 1))),
		maxi(0, int(result.get("xp_before", 0))),
		maxi(1, int(result.get("xp_to_next_before", 1))),
		maxi(0, int(result.get("xp_earned", 0)))
	)


func _growth_segments_for_award(level: int, xp: int, need: int, amount: int) -> Array[Dictionary]:
	var segments: Array[Dictionary] = []
	var remaining := maxi(0, amount)
	var segment_level := maxi(1, level)
	var segment_xp := maxi(0, xp)
	var segment_need := maxi(1, need)
	while remaining > 0:
		var applied: int = mini(remaining, maxi(1, segment_need - segment_xp))
		segments.append({"level": segment_level, "from": segment_xp, "to": segment_xp + applied, "need": segment_need})
		remaining -= applied
		if remaining > 0:
			segment_level += 1
			segment_xp = 0
			segment_need = maxi(1, int(GameData.get_hero_xp_for_level(segment_level)))
		else:
			segment_xp += applied
	return segments


func _animate_growth_segments(segments: Array[Dictionary]) -> void:
	var reduce_motion := false
	var bar: ProgressBar = chrome_bar if chrome_bar != null else character_exp_bar
	if bar == null:
		growth_animation_running = false
		_refresh_ui()
		return
	for index in range(segments.size()):
		var segment: Dictionary = segments[index]
		var level := int(segment["level"])
		var from_xp := int(segment["from"])
		var to_xp := int(segment["to"])
		var need := int(segment["need"])
		bar.max_value = need
		bar.value = from_xp
		if chrome_bar != null:
			chrome_level_label.text = tr("UI_GROWTH_LEVEL").format([level])
			chrome_exp_label.text = "%d / %d EXP" % [from_xp, need]
		else:
			total_level_label.text = tr("UI_EXPERIENCE")
			character_exp_label.text = "%d / %d EXP" % [from_xp, need]
		var duration := 0.16 if reduce_motion else 0.52
		var tween := create_tween()
		tween.tween_property(bar, "value", to_xp, duration)
		await tween.finished
		if chrome_bar != null:
			chrome_exp_label.text = "%d / %d EXP" % [to_xp, need]
		else:
			character_exp_label.text = "%d / %d EXP" % [to_xp, need]
		if to_xp >= need:
			GameAudio.play_hero_level_up_feedback()
		if to_xp >= need and index < segments.size() - 1:
			await get_tree().create_timer(0.10 if reduce_motion else 0.20).timeout
			bar.max_value = int(segments[index + 1]["need"])
			bar.value = 0
	growth_animation_running = false
	_refresh_ui()


func _wrap_detail_in_scroll() -> void:
	detail_panel.remove_child(detail_content)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_panel.add_child(scroll)
	scroll.add_child(detail_content)
	detail_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_content.size_flags_vertical = Control.SIZE_SHRINK_BEGIN


func _on_close_pressed() -> void:
	close()


func _unhandled_input(event: InputEvent) -> void:
	if visible and not GameActions.is_capturing() and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	var panel := $Panel as Control
	if standalone_mode or not panel.is_visible_in_tree() or GameActions.is_capturing():
		return
	if not event is InputEventKey:
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo or key_event.keycode != KEY_TAB:
		return
	var focusable: Array[Control] = []
	_collect_modal_focusables($Panel, focusable)
	if focusable.is_empty():
		return
	var current_index := focusable.find(get_viewport().gui_get_focus_owner())
	var next_index := 0
	if current_index < 0:
		next_index = focusable.size() - 1 if key_event.shift_pressed else 0
	elif key_event.shift_pressed:
		next_index = (current_index - 1 + focusable.size()) % focusable.size()
	else:
		next_index = (current_index + 1) % focusable.size()
	focusable[next_index].grab_focus()
	get_viewport().set_input_as_handled()


func _collect_modal_focusables(node: Node, result: Array[Control]) -> void:
	for child in node.get_children():
		if child is Control:
			var control := child as Control
			var enabled := not (control is BaseButton and (control as BaseButton).disabled)
			if control.is_visible_in_tree() and control.focus_mode != Control.FOCUS_NONE and enabled:
				result.append(control)
		_collect_modal_focusables(child, result)
