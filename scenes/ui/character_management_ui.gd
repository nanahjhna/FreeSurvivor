extends CanvasLayer

const REFERENCE_SCREEN := preload("res://scripts/reference_screen.gd")

signal closed()

const CHARACTER_PORTRAIT := preload("res://scenes/ui/character_portrait.gd")
const ATTRIBUTE_NAMES := {
	"STR": "힘", "AGI": "민첩", "VIT": "체력", "INT": "지능", "DEX": "손재주", "LUK": "행운",
}
const LINKED_STATS := {
	"STR": ["물리 공격력", "%.1f"],
	"AGI": ["이동 속도", "%.2f m/s"],
	"VIT": ["최대 체력", "%.0f"],
	"INT": ["마법 공격력", "%.1f"],
	"DEX": ["시전 속도", "%.0f%%"],
	"LUK": ["치명타 확률", "%.0f%%"],
}
const STAT_EXPLANATIONS := {
	"STR": "힘은 물리 공격력을 높입니다. 장비·증강 효과가 실제 공격력에 함께 반영됩니다.",
	"AGI": "민첩은 이동 속도를 높입니다. 전투에서 이동과 회피에 영향을 줍니다.",
	"VIT": "체력은 최대 HP를 높여 생존력을 높입니다.",
	"INT": "지능은 마법 공격력을 높이며 마법 계열 스킬 피해에 사용됩니다.",
	"DEX": "손재주는 스킬 시전 속도를 높입니다. 쿨다운 감소와는 별도 능력치입니다.",
	"LUK": "행운은 치명타 확률을 높입니다. 치명타가 발생하면 피해가 증가합니다."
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
var total_level_label: Label
var character_exp_bar: ProgressBar
var character_exp_label: Label
var stat_table: Control
var growth_preview: PanelContainer
var growth_footer: VBoxContainer
var approved_profile: REFERENCE_SCREEN
var approved_growth: REFERENCE_SCREEN
var standalone_mode := false
var chrome_root: Control
var chrome_wallet: HBoxContainer
var chrome_level_label: Label
var chrome_exp_label: Label
var chrome_bar: ProgressBar
var chrome_compare_rows: Dictionary = {}
var chrome_feedback: Label
var chrome_ad_button: Button
var chrome_stage_button: Button
var stage_select_button: Button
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
	title_label.add_theme_color_override("font_color", UiStyle.MUTED)
	name_label.get_parent().get_node("GradeBadge").hide()
	gold_label = UiStyle.make_label("", 17, UiStyle.GOLD_BRIGHT)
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
	var back_text := "출격으로" if GameManager.growth_return == "deploy" else "뒤로"
	var hud := MobileChrome.add_hud(column, back_text, close)
	chrome_wallet = MobileChrome.wallet_in(hud)
	var body := MobileChrome.add_body(column)
	body.add_child(MobileChrome.heading("영웅 강화"))

	var exp_card := PanelContainer.new()
	exp_card.add_theme_stylebox_override("panel", MobileChrome.surface())
	var exp_box := VBoxContainer.new()
	exp_box.add_theme_constant_override("separation", 8)
	exp_card.add_child(exp_box)
	var exp_row := HBoxContainer.new()
	exp_box.add_child(exp_row)
	chrome_level_label = UiStyle.make_label("성장 Lv.1", 22, UiStyle.GOLD_BRIGHT)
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

	body.add_child(MobileChrome.section_label("다음 성장 레벨 능력치"))
	var compare_card := PanelContainer.new()
	compare_card.add_theme_stylebox_override("panel", MobileChrome.surface())
	var compare_box := VBoxContainer.new()
	compare_card.add_child(compare_box)
	for entry in [["hp", "최대 체력"], ["atk", "공격력"], ["spd", "이동속도"]]:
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
	chrome_ad_button = MobileChrome.screen_secondary_button("광고 시청 (+50% EXP)", Vector2(0, 52))
	chrome_ad_button.pressed.connect(_on_experience_ad_pressed)
	footer.add_child(chrome_ad_button)
	chrome_stage_button = MobileChrome.screen_primary_button("스테이지 선택", Vector2(0, 52))
	chrome_stage_button.pressed.connect(_on_stage_select_pressed)
	footer.add_child(chrome_stage_button)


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
	experience_ad_button = UiStyle.make_button("광고 시청 (+50% EXP)", Vector2(0, 54), true)
	experience_ad_button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(20))
	experience_ad_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	experience_ad_button.pressed.connect(_on_experience_ad_pressed)
	growth_footer.add_child(experience_ad_button)
	stage_select_button = UiStyle.make_button("스테이지 선택", Vector2(0, 54), true)
	stage_select_button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(20))
	stage_select_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_select_button.pressed.connect(_on_stage_select_pressed)
	growth_footer.add_child(stage_select_button)
	growth_footer.add_child(feedback_label)


func open(show_growth: bool = false) -> void:
	if chrome_root != null:
		growth_enabled = true
		show()
		chrome_root.show()
		UiStyle.polish_screen_in(chrome_root)
		_refresh_ui()
		return
	growth_enabled = show_growth
	$Panel/Margin/VBox/Header/Title.text = "캐릭터 성장" if show_growth else "캐릭터 정보"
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


func _build_approved_profile() -> void:
	approved_profile = REFERENCE_SCREEN.new()
	var screen := approved_profile
	screen.build(self, "profile")
	screen.hit(Rect2(483, 28, 55, 52), "닫기", close)
	screen.mask(Rect2(39, 116, 186, 198), Rect2(44, 340, 99, 10))
	screen.native(portrait, Rect2(49, 126, 165, 176))
	portrait.stretch_shrink = 1
	portrait.set_framing(1.45, 2.09, 0.78)
	screen.show_label(name_label, Rect2(312, 145, 220, 56), 33)
	screen.bar(Rect2(263, 229, 248, 14), func(): return character_exp_bar.ratio, Color("#ecac48"))
	screen.show_label(character_exp_label, Rect2(254, 254, 267, 36), 24, HORIZONTAL_ALIGNMENT_CENTER, UiStyle.TEXT_SURFACE_DARK)
	for index in range(StatManager.STAT_KEYS.size()):
		var data: Dictionary = stat_rows[StatManager.STAT_KEYS[index]]
		var stat_name: String = StatManager.STAT_KEYS[index]
		var y := 348 + 52 * index
		screen.mask(Rect2(408, y, 105, 42), Rect2(276, y, 105, 42))
		screen.text(Rect2(265, y, 101, 42), ATTRIBUTE_NAMES[stat_name], 23)
		screen.live_text(Rect2(408, y, 87, 42), func(): return data.basic.text, 35, HORIZONTAL_ALIGNMENT_RIGHT)
		var info_button := UiStyle.attention_button(32)
		info_button.text = "?"
		info_button.tooltip_text = "%s 상세 능력치" % ATTRIBUTE_NAMES[stat_name]
		info_button.pressed.connect(_show_profile_stat_info.bind(stat_name))
		screen.page.add_child(info_button)
		screen.place(info_button, Rect2(370, y + 5, 32, 32))
	for index in range(3):
		var stat_name: String = ["STR", "VIT", "DEX"][index]
		var data: Dictionary = stat_rows[stat_name]
		var y := 702 + 61 * index
		screen.mask(Rect2(379, y, 136, 48), Rect2(276, y, 91, 48))
		screen.text(Rect2(255, y, 118, 48), str(LINKED_STATS[stat_name][0]), 20)
		screen.live_text(Rect2(382, y, 118, 48), func(): return data.detail.text, 30, HORIZONTAL_ALIGNMENT_RIGHT)
func _build_approved_growth() -> void:
	approved_growth = REFERENCE_SCREEN.new()
	var screen := approved_growth
	screen.build(self, "growth")
	screen.hit(Rect2(482, 28, 55, 55), "닫기", close)
	screen.show_label(name_label, Rect2(91, 118, 222, 57), 33)
	screen.show_label(gold_label, Rect2(390, 116, 139, 61), 29, HORIZONTAL_ALIGNMENT_RIGHT)
	screen.bar(Rect2(36, 199, 475, 16), func(): return character_exp_bar.ratio, Color("#eaa443"))
	screen.live_text(Rect2(27, 189, 493, 37), func(): return character_exp_label.text, 24, HORIZONTAL_ALIGNMENT_CENTER)
	screen.solid(Rect2(28, 347, 496, 349), UiStyle.TEXT_SURFACE_DARK)
	var growth_card := PanelContainer.new()
	growth_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	growth_card.add_theme_stylebox_override("panel", UiStyle.frame(UiStyle.TEXT_SURFACE, UiStyle.RUST, 2))
	screen.page.add_child(growth_card)
	screen.place(growth_card, Rect2(28, 347, 496, 349))
	screen.mask(Rect2(52, 823, 448, 57), Rect2(38, 823, 57, 57))
	screen.live_text(Rect2(46, 825, 460, 53), func(): return experience_ad_button.text, 30, HORIZONTAL_ALIGNMENT_CENTER)
	screen.relay(Rect2(18, 807, 518, 93), experience_ad_button)
	screen.live_text(Rect2(25, 900, 501, 33), func(): return feedback_label.text if feedback_label.visible else "", 16, HORIZONTAL_ALIGNMENT_CENTER)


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
	total_level_label = UiStyle.make_label("경험치", 21)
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
		var cells := _stat_cell(table, ATTRIBUTE_NAMES[stat_name], stat_name, str(linked[0]))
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
		info.tooltip_text = "%s 상세 능력치" % ATTRIBUTE_NAMES[stat_name]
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
	var character_name := str(character.get("name", character.get("role", "")))
	name_label.text = UiStyle.character_identity_text(character_name, current_level)
	title_label.text = ""
	icon_label.text = character.get("icon", "⚔️")
	gold_label.text = "%s G" % String.num_int64(GameData.player_gold)
	gold_label.visible = growth_enabled
	var total_level := GameData.get_character_total_level(selected_char_id)
	var current_xp := GameData.get_character_current_xp(selected_char_id)
	var xp_to_next := GameData.get_character_xp_to_next(selected_char_id)
	total_level_label.text = "경험치"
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
	experience_ad_button.visible = growth_enabled
	experience_ad_button.disabled = growth_animation_running or _awaiting_experience_ad or not growth_enabled or ad_remaining <= 0 or RewardedAdService.is_busy()
	experience_ad_button.text = "광고 시청 (+%d EXP) · 오늘 %d/%d" % [
		GameData.get_character_experience_ad_xp(selected_char_id),
		int(ad_info.get("ads_used", 0)),
		int(ad_info.get("ads_limit", GameData.CHARACTER_EXPERIENCE_AD_DAILY_LIMIT))
	] if ad_remaining > 0 else "오늘 광고 강화 한도 소진"
	UiStyle.set_attention(
		experience_ad_button,
		growth_enabled and not experience_ad_button.disabled,
		"!",
		"광고를 보면 현재 레벨 요구 EXP의 50%를 얻습니다."
	)
	stage_select_button.visible = growth_enabled
	stage_select_button.disabled = growth_animation_running or _awaiting_experience_ad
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
	var xp_gain := GameData.get_character_experience_ad_xp(selected_char_id) if ad_remaining > 0 else 0
	chrome_level_label.text = "성장 Lv.%d" % total_level
	chrome_exp_label.text = "%d / %d EXP" % [current_xp, xp_to_next]
	if not growth_animation_running:
		chrome_bar.max_value = xp_to_next
		chrome_bar.value = current_xp
	chrome_ad_button.text = "광고 시청 (+%d EXP) · 오늘 %d/%d" % [
		GameData.get_character_experience_ad_xp(selected_char_id),
		int(ad_info.get("ads_used", 0)),
		int(ad_info.get("ads_limit", GameData.CHARACTER_EXPERIENCE_AD_DAILY_LIMIT))
	] if ad_remaining > 0 else "오늘 광고 강화 한도 소진"
	chrome_ad_button.disabled = growth_animation_running or _awaiting_experience_ad or ad_remaining <= 0 or RewardedAdService.is_busy()
	UiStyle.set_attention(
		chrome_ad_button,
		not chrome_ad_button.disabled,
		"!",
		"광고를 보면 현재 레벨 요구 EXP의 50%를 얻습니다."
	)
	chrome_stage_button.disabled = growth_animation_running or _awaiting_experience_ad

	var current_stats := GameData.get_character_stat_manager(selected_char_id)
	var projected := GameData.get_character_stat_manager(selected_char_id)
	var remaining_xp := current_xp + xp_gain
	var next_requirement := xp_to_next
	var level_ups := 0
	while ad_remaining > 0 and remaining_xp >= next_requirement:
		remaining_xp -= next_requirement
		next_requirement = maxi(1, ceili(float(next_requirement) * float(GameData.EXPERIENCE_PURCHASE_CONFIG.xp_growth_rate)))
		level_ups += 1
	for _level in range(level_ups):
		for stat_name in GameData.get_character_growth_stats(selected_char_id):
			projected.set_stat(stat_name, projected.get_stat(stat_name) + 1)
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


func _build_growth_detail_sections(parent: Control) -> void:
	var stats_title := MobileChrome.section_label("기본 능력치 · 강화 전 → 후")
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
	var skills_title := MobileChrome.section_label("보유 스킬 · 예상 피해 비교")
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
	while int(ad_info.get("ads_remaining", 0)) > 0 and xp >= requirement:
		xp -= requirement
		requirement = maxi(1, ceili(float(requirement) * float(GameData.EXPERIENCE_PURCHASE_CONFIG.xp_growth_rate)))
		level_ups += 1
	for _level in range(level_ups):
		for stat_name in GameData.get_character_growth_stats(char_id):
			projected.set_stat(stat_name, projected.get_stat(stat_name) + 1)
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
		var name_label := UiStyle.make_label("%s %s" % [stat_name, ATTRIBUTE_NAMES.get(stat_name, stat_name)], 11, UiStyle.MUTED)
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
		var skill_name := str(meta.get("name", meta.get("display_name", skill_id)))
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
		growth_skill_box.add_child(UiStyle.make_label("장착된 스킬이 없습니다.", 12, UiStyle.MUTED))


func _growth_skill_compare_text(skill_id: String, meta: Dictionary, current: StatManager, projected: StatManager) -> String:
	var cast_type := str(meta.get("cast_type", ""))
	if cast_type == "heal":
		return "회복 스킬"
	if cast_type == "passive":
		return "패시브"
	var uses_magic := bool(meta.get("uses_magic_power", false))
	var before := _growth_skill_damage(skill_id, meta, current)
	var after := _growth_skill_damage(skill_id, meta, projected)
	return "%s %.0f → %.0f" % ["마법" if uses_magic else "물리", before, after]


func _growth_skill_damage(skill_id: String, meta: Dictionary, stats: StatManager) -> float:
	var uses_magic := bool(meta.get("uses_magic_power", false))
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
	var equipment := _popup_equipment_totals(selected_char_id)
	var current_value := _popup_stat_value(stats, stat_name, equipment)
	var preview_stats := GameData.get_profile_stat_manager(profile)
	preview_stats.set_stat(stat_name, value + 1)
	var preview_value := _popup_stat_value(preview_stats, stat_name, equipment)
	var equipment_text := "공격 +%.0f%% · HP +%.0f · 방어 +%.0f · 이동속도 +%.1f" % [
		float(equipment.get("atk", 0.0)), float(equipment.get("hp", 0.0)),
		float(equipment.get("def", 0.0)), float(equipment.get("spd", 0.0))
	]
	var details: Array[Dictionary] = [
		{"label": "현재 적용", "value": _popup_stat_text(stat_name, current_value)},
		{"label": "능력치 계산", "value": _popup_stat_formula(stats, stat_name)},
		{"label": "장착 장비 합계", "value": equipment_text},
		{"label": "+1 올리면", "value": "%s (+%.2f)" % [_popup_stat_text(stat_name, preview_value), preview_value - current_value]},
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
		"%s · %s" % [stat_name, ATTRIBUTE_NAMES.get(stat_name, stat_name)],
		str(STAT_EXPLANATIONS.get(stat_name, "")),
		stat_icon,
		"현재 수치: %d" % value,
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


func _popup_equipment_totals(character_id: String) -> Dictionary:
	var totals := {"atk": 0.0, "def": 0.0, "hp": 0.0, "spd": 0.0}
	var gear := GameData.get_character_equipped_gear(character_id)
	for item_id in gear.values():
		if item_id == null or str(item_id).is_empty():
			continue
		var item := GameData.get_character_inventory_item(character_id, str(item_id))
		if item.is_empty():
			continue
		for field in ["atk", "def", "hp", "spd"]:
			totals[field] = float(totals.get(field, 0.0)) + float(item.get(field, 0.0))
	return totals


func _popup_stat_value(stats: StatManager, stat_name: String, equipment: Dictionary) -> float:
	var equipment_attack_multiplier := 1.0 + float(equipment.get("atk", 0.0)) / 100.0
	match stat_name:
		"STR": return stats.phys_atk() * equipment_attack_multiplier
		"AGI": return stats.base_spd * stats.move_speed_multiplier()
		"VIT": return stats.max_hp() + float(equipment.get("hp", 0.0))
		"INT": return stats.mag_atk() * equipment_attack_multiplier
		"DEX": return stats.cast_speed() * 100.0
		"LUK": return stats.crit_rate()
	return 0.0


func _popup_stat_text(stat_name: String, value: float) -> String:
	match stat_name:
		"STR": return "물리 공격력 %.1f" % value
		"AGI": return "이동 속도 %.2f m/s" % value
		"VIT": return "최대 HP %.0f" % value
		"INT": return "마법 공격력 %.1f" % value
		"DEX": return "시전 속도 %.0f%%" % value
		"LUK": return "치명타 확률 %.0f%%" % value
	return "%.1f" % value


func _popup_stat_formula(stats: StatManager, stat_name: String) -> String:
	match stat_name:
		"STR": return "기본 공격력 %.1f + (STR %d - 기준 %d) × 2.0" % [stats.base_atk, stats.get_stat("STR"), int(stats.base_stats.STR)]
		"AGI": return "기본 이동속도 %.2f × [1 + (AGI %d - 기준 %d) × 0.01]" % [stats.base_spd, stats.get_stat("AGI"), int(stats.base_stats.AGI)]
		"VIT": return "기본 HP %.0f + (VIT %d - 기준 %d) × 8" % [stats.base_hp, stats.get_stat("VIT"), int(stats.base_stats.VIT)]
		"INT": return "INT %d × 2.5 + 기준 DEX %d × 0.5 + 기준 LUK %d × 0.3" % [stats.get_stat("INT"), int(stats.base_stats.DEX), int(stats.base_stats.LUK)]
		"DEX": return "1.0 + (DEX %d - 기준 %d) × 0.02" % [stats.get_stat("DEX"), int(stats.base_stats.DEX)]
		"LUK": return "LUK %d × 1%% (최대 75%%)" % stats.get_stat("LUK")
	return ""

func _on_purchase_experience() -> void:
	if growth_animation_running:
		return
	var class_id := selected_char_id
	var segments: Array[Dictionary] = []
	var purchase_count := 0
	growth_animation_running = true
	while GameData.player_gold > 0:
		var cost: int = int(GameData.get_character_experience_purchase_cost(class_id))
		if cost <= 0 or GameData.player_gold < cost:
			break
		var before_level := GameData.get_character_total_level(class_id)
		var before_xp := GameData.get_character_current_xp(class_id)
		var before_need := GameData.get_character_xp_to_next(class_id)
		if not GameData.purchase_character_experience(class_id):
			break
		purchase_count += 1
		var remaining: int = int(GameData.get_character_xp_per_purchase())
		var segment_level := before_level
		var segment_xp := before_xp
		var segment_need := before_need
		while remaining > 0:
			var applied := mini(remaining, segment_need - segment_xp)
			segments.append({"level": segment_level, "from": segment_xp, "to": segment_xp + applied, "need": segment_need})
			remaining -= applied
			if remaining > 0:
				segment_level += 1
				segment_xp = 0
				segment_need = maxi(1, ceili(float(segment_need) * float(GameData.EXPERIENCE_PURCHASE_CONFIG.xp_growth_rate)))
			else:
				segment_xp += applied
	if purchase_count == 0:
		growth_animation_running = false
		_refresh_ui()
		return
	_animate_growth_segments(segments)


func _on_experience_ad_pressed() -> void:
	if growth_animation_running or _awaiting_experience_ad:
		return
	var class_id := selected_char_id
	var ad_info := GameData.get_character_experience_ad_info()
	if int(ad_info.get("ads_remaining", 0)) <= 0:
		UiFeedback.show_error("오늘 영웅 강화 광고 한도(10회)를 모두 사용했습니다.")
		_refresh_ui()
		return
	if RewardedAdService.request_rewarded_ad("character_experience", class_id):
		_awaiting_experience_ad = true
		_experience_ad_char_id = class_id
		_refresh_ui()
	else:
		UiFeedback.show_error("광고를 준비할 수 없습니다. 잠시 후 다시 시도해 주세요.")
		_refresh_ui()


func _on_stage_select_pressed() -> void:
	if growth_animation_running or _awaiting_experience_ad:
		return
	GameManager.growth_return = "deploy"
	close()
	if not standalone_mode:
		GameManager.go_to_deploy.call_deferred(GameData.current_selected_stage_id)


func _on_rewarded_ad_completed(reward_type: String, request_id: int) -> void:
	if reward_type != "character_experience" or not _awaiting_experience_ad:
		return
	_awaiting_experience_ad = false
	if not GameData.grant_rewarded_ad_reward(reward_type, request_id):
		_experience_ad_char_id = ""
		UiFeedback.show_error("영웅 강화 경험치를 저장하지 못했습니다. 다시 시도해 주세요.")
		_refresh_ui()
		return
	_experience_ad_char_id = ""
	var result: Dictionary = GameData.last_character_ad_result.duplicate(true)
	var earned := int(result.get("xp_earned", 0))
	UiFeedback.show_reward("광고 보상 획득!", ["영웅 강화 EXP +%d" % earned])
	growth_animation_running = true
	_animate_growth_segments(_growth_segments_from_result(result))


func _on_rewarded_ad_cancelled(_request_id: int) -> void:
	if not _awaiting_experience_ad:
		return
	_awaiting_experience_ad = false
	_experience_ad_char_id = ""
	UiFeedback.show_error("광고 시청이 완료되지 않아 영웅 경험치를 지급하지 않았습니다.")
	_refresh_ui()


func _on_rewarded_ad_failed(message: String) -> void:
	if not _awaiting_experience_ad:
		return
	_awaiting_experience_ad = false
	_experience_ad_char_id = ""
	UiFeedback.show_error(message)
	_refresh_ui()


func _growth_segments_from_result(result: Dictionary) -> Array[Dictionary]:
	var segments: Array[Dictionary] = []
	var remaining := maxi(0, int(result.get("xp_earned", 0)))
	var segment_level := maxi(1, int(result.get("level_before", 1)))
	var segment_xp := maxi(0, int(result.get("xp_before", 0)))
	var segment_need := maxi(1, int(result.get("xp_to_next_before", 1)))
	while remaining > 0:
		var applied: int = mini(remaining, maxi(1, segment_need - segment_xp))
		segments.append({"level": segment_level, "from": segment_xp, "to": segment_xp + applied, "need": segment_need})
		remaining -= applied
		if remaining > 0:
			segment_level += 1
			segment_xp = 0
			segment_need = maxi(1, ceili(float(segment_need) * float(GameData.EXPERIENCE_PURCHASE_CONFIG.xp_growth_rate)))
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
			chrome_level_label.text = "성장 Lv.%d" % level
			chrome_exp_label.text = "%d / %d EXP" % [from_xp, need]
		else:
			total_level_label.text = "경험치"
			character_exp_label.text = "%d / %d EXP" % [from_xp, need]
		var duration := 0.16 if reduce_motion else 0.52
		var tween := create_tween()
		tween.tween_property(bar, "value", to_xp, duration)
		await tween.finished
		if chrome_bar != null:
			chrome_exp_label.text = "%d / %d EXP" % [to_xp, need]
		else:
			character_exp_label.text = "%d / %d EXP" % [to_xp, need]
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
