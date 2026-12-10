extends CanvasLayer

const AUGMENT_PREVIEW := preload("res://scripts/augment_preview.gd")

@onready var cards_container: GridContainer = $CenterContainer/VBoxContainer/CardsContainer
@onready var title_label: Label = $CenterContainer/VBoxContainer/TitleLabel

@onready var subtitle: Label = $CenterContainer/VBoxContainer/Subtitle

var cards_scroll: ScrollContainer
var card_width := 200.0

var current_upgrades: Array[Dictionary] = []
var last_level: int = 1
var rerolls_left: int = 0
var reroll_button: Button

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var content := $CenterContainer/VBoxContainer as VBoxContainer
	content.add_theme_constant_override("separation", 10)
	title_label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(40))
	title_label.add_theme_color_override("font_color", UiStyle.IVORY)
	UiStyle.ink_outline(title_label, 4)
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_label.max_lines_visible = 2
	subtitle.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(20))
	subtitle.add_theme_color_override("font_color", UiStyle.MUTED)
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.max_lines_visible = 2
	cards_scroll = ScrollContainer.new()
	cards_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(cards_scroll)
	cards_container.reparent(cards_scroll, false)
	cards_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards_container.add_theme_constant_override("h_separation", 10)
	cards_container.add_theme_constant_override("v_separation", 10)
	cards_container.minimum_size_changed.connect(func(): _fit_card_scroll.call_deferred())
	subtitle.minimum_size_changed.connect(func(): _fit_card_scroll.call_deferred())
	# 카드 뒤의 남색 스크림은 제거하고 게임 월드를 그대로 보이게 합니다.
	$ColorRect.visible = false
	reroll_button = Button.new()
	reroll_button.text = "↻  다시 뽑기"
	reroll_button.custom_minimum_size = Vector2(0, 42)
	reroll_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiStyle.apply_button(reroll_button)
	reroll_button.pressed.connect(_on_reroll_pressed)
	var action_row := HBoxContainer.new()
	action_row.name = "CardActionRow"
	action_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_row.alignment = BoxContainer.ALIGNMENT_CENTER
	action_row.add_theme_constant_override("separation", 8)
	action_row.add_child(reroll_button)
	$CenterContainer/VBoxContainer.add_child(action_row)
	GameManager.state_changed.connect(_on_game_state_changed)
	_apply_layout()
	get_viewport().size_changed.connect(_apply_layout)
func _on_game_state_changed(new_state):
	if new_state == GameManager.GameState.LEVEL_UP:
		show_upgrades()
	else:
		visible = false

func show_upgrades():
	visible = true
	var learned := PackedStringArray()
	for level in range(last_level + 1, GameData.player_level + 1):
		for skill in GameData.skill_meta.values():
			if int(skill.unlock_level) == level:
				learned.append(str(skill.name))
	last_level = GameData.player_level
	title_label.text = "홀수 레벨 증강 선택"
	subtitle.text = "카드 한 장을 고르세요"
	if GameManager.level_card_picks > 1:
		title_label.text += " · 남은 선택 %d회" % GameManager.level_card_picks
	if not learned.is_empty():
		subtitle.text += " · 습득 %s" % " · ".join(learned)
	rerolls_left = int(GameData.get_survival_bonus("free_reroll"))
	reroll_button.visible = rerolls_left > 0
	reroll_button.text = "↻  다시 뽑기 · %d회" % rerolls_left
	current_upgrades = GameData.get_random_upgrades(3)
	if current_upgrades.is_empty():
		_finish_without_upgrades()
		return
	_render_cards()

func _render_cards():
	for child in cards_container.get_children():
		cards_container.remove_child(child)
		child.queue_free()
	_apply_layout()
	cards_scroll.scroll_vertical = 0
	for i in range(current_upgrades.size()):
		var up = current_upgrades[i]
		var card = _create_card(up, i)
		cards_container.add_child(card)
		card.modulate.a = 0.0
		card.scale = Vector2(0.94, 0.94)
		card.pivot_offset = Vector2(card_width * 0.5, 80.0)
		var entry_tween := card.create_tween()
		entry_tween.tween_interval(float(i) * 0.06)
		entry_tween.set_parallel(true)
		entry_tween.tween_property(card, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		entry_tween.tween_property(card, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	call_deferred("_fit_card_heights")
	_fit_card_scroll.call_deferred()

func _top_recommendation_index() -> int:
	var best_score := -1
	var best_index := 0
	for index in range(current_upgrades.size()):
		var recommendation := SurvivalCardDatabase.get_recommendation(current_upgrades[index], GameData.get_leader_id())
		var score := int(recommendation.get("score", 0))
		if score > best_score:
			best_score = score
			best_index = index
	return best_index


func _on_reroll_pressed():
	if not visible or rerolls_left <= 0:
		return
	rerolls_left -= 1
	reroll_button.visible = rerolls_left > 0
	reroll_button.text = "↻  다시 뽑기 · %d회" % rerolls_left
	current_upgrades = GameData.get_random_upgrades(3)
	if current_upgrades.is_empty():
		_finish_without_upgrades()
		return
	_render_cards()

func _finish_without_upgrades() -> void:
	GameManager.level_card_picks = 0
	hide()
	GameManager.exit_level_up.call_deferred()

func _create_card(upgrade_data: Dictionary, index: int) -> Button:
	var viewport_size := get_viewport().get_visible_rect().size
	var landscape := viewport_size.x > viewport_size.y
	var base_card_height := 150.0 if landscape else 122.0
	var recommended_card_height := 176.0 if landscape else 148.0
	var title_size := 28 if landscape else 25
	var desc_size := 20 if landscape else 18
	var application_size := 22 if landscape else 20
	var badge_size := 18 if landscape else 16
	var grade_size := 16 if landscape else 15
	var icon_size := 56.0 if landscape else 48.0
	var card_padding := 14 if landscape else 12

	var card := Button.new()
	card.custom_minimum_size = Vector2(card_width, base_card_height)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var grade := str(upgrade_data.get("grade", "일반"))
	var category := SurvivalCardDatabase.get_category(str(upgrade_data.get("stat", "")))
	var color := UiStyle.category_tint(category)
	var recommendation := SurvivalCardDatabase.get_recommendation(upgrade_data, GameData.get_leader_id())
	var recommended := index == _top_recommendation_index()
	card.set_meta("recommended", recommended)
	UiStyle.apply_button(card)
	if recommended:
		UiStyle.skin_button(card, Color("#2d281e"), UiStyle.GOLD_BRIGHT, UiStyle.IVORY)
		card.custom_minimum_size.y = recommended_card_height
	else:
		UiStyle.skin_button(card, UiStyle.INK_SOFT, color, UiStyle.IVORY)
	var recommendation_reason := str(recommendation.get("reason", ""))
	card.tooltip_text = UiStyle.single_line_text(recommendation_reason)
	var margin := UiStyle.make_margin(card, card_padding)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 8 if landscape else 6)
	margin.add_child(column)
	if recommended:
		var recommendation_banner := PanelContainer.new()
		recommendation_banner.name = "RecommendationBanner"
		recommendation_banner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		recommendation_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var banner_style := UiStyle.frame(Color("#59431c"), UiStyle.GOLD_BRIGHT, 7, 2)
		banner_style.content_margin_left = 10
		banner_style.content_margin_right = 10
		banner_style.content_margin_top = 6 if landscape else 5
		banner_style.content_margin_bottom = 6 if landscape else 5
		recommendation_banner.add_theme_stylebox_override("panel", banner_style)
		var banner_label := UiStyle.make_label("★ 가장 추천  ·  %s" % recommendation_reason, badge_size, UiStyle.GOLD_BRIGHT)
		banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		banner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		banner_label.max_lines_visible = 2
		banner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		recommendation_banner.add_child(banner_label)
		column.add_child(recommendation_banner)
	var heading := HBoxContainer.new()
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading.add_theme_constant_override("separation", 8 if landscape else 7)
	column.add_child(heading)
	var emblem := VBoxContainer.new()
	emblem.custom_minimum_size.x = 72 if landscape else 66
	emblem.alignment = BoxContainer.ALIGNMENT_CENTER
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading.add_child(emblem)
	var art_slot := UiStyle.icon_view(UiStyle.category_icon(category), icon_size, color)
	art_slot.tooltip_text = "%s · 그림 크기 512×512" % str(upgrade_data.get("name", "스킬 카드"))
	emblem.add_child(art_slot)
	var category_label := _card_label(emblem, SurvivalCardDatabase.get_category_name(str(upgrade_data.get("stat", ""))), badge_size, color)
	category_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.alignment = BoxContainer.ALIGNMENT_CENTER
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading.add_child(copy)
	_card_label(copy, str(upgrade_data.get("name", "강화")), title_size, UiStyle.IVORY)
	var description := _card_label(copy, str(upgrade_data.get("description", "")), desc_size, UiStyle.MUTED)
	description.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	description.max_lines_visible = 3
	var chevron := _card_label(heading, "›", 30 if landscape else 28, UiStyle.RUST)
	chevron.autowrap_mode = TextServer.AUTOWRAP_OFF
	chevron.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if grade != "일반":
		_card_label(copy, grade, grade_size, UiStyle.GOLD_BRIGHT)
	var application := AUGMENT_PREVIEW.describe(upgrade_data)
	if not application.is_empty():
		UiStyle.divider(column)
		var application_label := _card_label(column, application, application_size, UiStyle.IVORY)
		application_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		# Header plus three paired skill rows keeps Q/W/E/R/D/F visible.
		application_label.max_lines_visible = 4
	margin.minimum_size_changed.connect(func():
		card.custom_minimum_size.y = maxf(base_card_height, margin.get_combined_minimum_size().y)
	)
	card.pressed.connect(_apply_upgrade_at.bind(index))
	return card


func _fit_card_heights() -> void:
	if cards_container == null or cards_container.get_child_count() == 0:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var landscape := viewport_size.x > viewport_size.y
	var fixed_height := 150.0 if landscape else 122.0
	for child in cards_container.get_children():
		var card := child as Control
		if card:
			fixed_height = maxf(fixed_height, card.get_combined_minimum_size().y)
	for child in cards_container.get_children():
		var card := child as Control
		if card:
			card.custom_minimum_size.y = fixed_height

func _card_label(parent: Control, caption: String, font_size: int, color: Color) -> Label:
	var label := UiStyle.make_label(caption, font_size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _apply_layout():
	var viewport_size := get_viewport().get_visible_rect().size
	var safe := UiStyle.safe_insets(get_viewport())
	var landscape := viewport_size.x > viewport_size.y
	var center := $CenterContainer as CenterContainer
	center.offset_left = safe.x + 18
	center.offset_right = -safe.z - 18
	center.offset_top = safe.y + 18
	center.offset_bottom = -safe.w - 18
	var available_width := maxf(1.0, viewport_size.x - safe.x - safe.z - (48.0 if landscape else 32.0))
	var target_width := minf(1240.0 if landscape else 650.0, available_width)
	var card_gap := 10.0
	var columns := 1
	if landscape and current_upgrades.size() >= 2:
		# Keep cards readable on narrow landscape phones. Three cards fit on
		# normal landscape tablets/phones; two columns are used when the
		# available width cannot give each card at least 260 logical pixels.
		if target_width >= 3.0 * 260.0 + 2.0 * card_gap and current_upgrades.size() >= 3:
			columns = 3
		elif target_width >= 2.0 * 260.0 + card_gap:
			columns = 2
	cards_container.columns = columns
	card_width = floorf((target_width - float(columns - 1) * card_gap) / float(columns))
	cards_scroll.custom_minimum_size.x = target_width
	if reroll_button != null:
		reroll_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if landscape else Control.SIZE_EXPAND_FILL
		reroll_button.custom_minimum_size.x = minf(target_width, 420.0) if landscape else target_width
		reroll_button.custom_minimum_size.y = 54.0 if landscape else 42.0
		reroll_button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(22 if landscape else 18))
	for child in cards_container.get_children():
		(child as Control).custom_minimum_size.x = card_width
	_fit_card_heights.call_deferred()
	_fit_card_scroll.call_deferred()


func _fit_card_scroll() -> void:
	var content := cards_scroll.get_parent() as VBoxContainer
	var available := ($CenterContainer as Control).size.y
	for child in content.get_children():
		if child != cards_scroll and (child as Control).visible:
			available -= (child as Control).get_combined_minimum_size().y + content.get_theme_constant("separation")
	var cards_height := cards_container.get_combined_minimum_size().y
	cards_scroll.custom_minimum_size.y = minf(cards_height, maxf(1.0, available))


func _apply_upgrade_at(index: int):
	if not visible or GameManager.current_state != GameManager.GameState.LEVEL_UP:
		return
	if index < 0 or index >= current_upgrades.size():
		return
	var selected_upgrade: Dictionary = current_upgrades[index]
	var selected_name := str(selected_upgrade.get("name", "강화"))
	var category := SurvivalCardDatabase.get_category(str(selected_upgrade.get("stat", "")))
	UiFeedback.show_augment_selection_fx(
		selected_name,
		UiStyle.category_tint(category)
	)
	GameAudio.play_assigned_feedback()
	GameData.apply_upgrade(selected_upgrade)
	var player := get_tree().get_first_node_in_group("player") as PlayerCharacter
	if player != null:
		player.show_combat_subtitle("%s 강화!" % selected_name, Color(1.0, 0.82, 0.22))
	if GameManager.level_card_picks > 0:
		GameManager.level_card_picks -= 1
	if GameManager.level_card_picks > 0:
		show_upgrades()
		return
	
	visible = false
	GameManager.exit_level_up()
