extends CanvasLayer

const ROLLS := preload("res://scripts/augment_effect_rolls.gd")
const AUGMENT_PREVIEW := preload("res://scripts/augment_preview.gd")
@onready var cards_container: GridContainer = $CenterContainer/VBoxContainer/CardsContainer
@onready var title_label: Label = $CenterContainer/VBoxContainer/TitleLabel

@onready var subtitle: Label = $CenterContainer/VBoxContainer/Subtitle

var cards_scroll: ScrollContainer
var card_width := 200.0
var pack_card_scale := 1.0

var current_upgrades: Array[Dictionary] = []
var last_level: int = 1
var rerolls_left: int = 0
var reroll_button: Button
var next_card_page: Button
var card_page := 0
var card_page_level := 0

func _augment_branch_tint(branch: String) -> Color:
	match branch:
		"area": return Color("#ffbe64")
		"focus": return Color("#82caff")
		"utility": return Color("#8ae2a5")
	return Color.WHITE

func _augment_branch_title(branch: String) -> String:
	var key := str({"area": "UI_AUGMENT_BRANCH_AREA", "focus": "UI_AUGMENT_BRANCH_FOCUS", "utility": "UI_AUGMENT_BRANCH_UTILITY"}.get(branch, ""))
	return tr(key) if not key.is_empty() else ""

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
	reroll_button = Button.new()
	reroll_button.text = "↻  " + tr("UI_REROLL")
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
	next_card_page = Button.new()
	next_card_page.custom_minimum_size.y = 42.0
	UiStyle.apply_button(next_card_page)
	next_card_page.hide()
	next_card_page.pressed.connect(func():
		card_page += 1
		_show_pack_offers())
	action_row.add_child(next_card_page)
	$CenterContainer/VBoxContainer.add_child(action_row)
	GameManager.state_changed.connect(_on_game_state_changed)
	_apply_layout()
	get_viewport().size_changed.connect(_apply_layout)
func _on_game_state_changed(new_state):
	visible = (
		new_state == GameManager.GameState.LEVEL_UP
		and GameManager.level_up_view == GameManager.LevelUpView.AUGMENT_CARDS
	)
	if visible:
		show_upgrades()

func show_upgrades():
	if GameData.has_augment_pack():
		_show_pack_offers()
		return
	visible = true
	$ColorRect.color = Color.TRANSPARENT
	next_card_page.hide()
	reroll_button.get_parent().show()
	var learned := PackedStringArray()
	for level in range(last_level + 1, GameData.player_level + 1):
		for slot in CharacterSkillDatabase.COMBAT_SLOTS:
			var skill_id := GameData.get_equipped_skill(slot)
			if not skill_id.is_empty() and GameData.get_skill_unlock_level(skill_id) == level:
				learned.append(str(GameData.skill_meta.get(skill_id, {}).get("name", skill_id)))
	last_level = GameData.player_level
	title_label.text = tr("UI_AUGMENT_SELECT")
	subtitle.text = tr("UI_PICK_ONE_CARD")
	if GameManager.level_card_picks > 1:
		title_label.text += " · " + tr("UI_CHOICES_REMAINING").format([GameManager.level_card_picks])
	if not learned.is_empty():
		subtitle.text += " · " + tr("UI_LEARNED_SKILLS").format([" · ".join(learned)])
	rerolls_left = int(GameData.get_survival_bonus("free_reroll"))
	reroll_button.visible = rerolls_left > 0
	reroll_button.text = "↻  " + tr("UI_REROLL_TIMES").format([rerolls_left])
	current_upgrades = GameData.get_random_upgrades(3)
	if current_upgrades.is_empty():
		_finish_without_upgrades()
		return
	_render_cards()

func _show_pack_offers() -> void:
	current_upgrades = GameData.get_augment_offers()
	if current_upgrades.is_empty():
		_finish_without_upgrades()
		return
	visible = true
	$ColorRect.color = Color(0.025, 0.035, 0.065, 0.80)
	var first := current_upgrades[0]
	var level := int(first["level"])
	if card_page_level != level:
		card_page_level = level
		card_page = 0
		rerolls_left = int(GameData.get_survival_bonus("free_reroll"))
	var page_count := ceili(current_upgrades.size() / 3.0)
	card_page %= page_count
	reroll_button.visible = rerolls_left > 0 and first.has("instance_id")
	reroll_button.text = "↻ " + tr("UI_REROLL_TIMES").format([rerolls_left])
	reroll_button.get_parent().visible = page_count > 1 or reroll_button.visible
	next_card_page.visible = page_count > 1
	next_card_page.text = tr("UI_NEXT_CARD_PAGE").format([card_page + 1, page_count])
	title_label.text = "Lv.%d · %s" % [first["level"], tr("UI_BRANCH_SELECT") if first["tier"] == 1 else tr("UI_SKILL_EVOLUTION")]
	subtitle.text = "%s %s" % [str(first["slot"]).to_upper(), first["skill_name"]] if first["tier"] == 1 else tr("UI_PICK_ONE_CARD")
	for child in cards_container.get_children():
		cards_container.remove_child(child)
		child.queue_free()
	_apply_layout()
	for index in range(card_page * 3, mini(current_upgrades.size(), (card_page + 1) * 3)):
		cards_container.add_child(_create_pack_card(current_upgrades[index]))
	cards_scroll.scroll_vertical = 0
	_fit_card_scroll.call_deferred()


func _create_pack_card(card: Dictionary) -> Control:
	var branch := str(card["branch"])
	var color: Color = _augment_branch_tint(branch)
	var frame := MarginContainer.new()
	frame.custom_minimum_size = Vector2(card_width, 148)
	var button := Button.new()
	frame.add_child(button)
	var grade := int(card.get("grade", -1))
	var border: Color = ROLLS.GRADE_COLORS[grade] if grade >= 0 else color
	UiStyle.skin_button(button, UiStyle.INK_SOFT, border, UiStyle.IVORY)
	var margin := UiStyle.make_margin(frame, 12)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var body := VBoxContainer.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_constant_override("separation", 4)
	margin.add_child(body)
	var tier := int(card["tier"])
	var max_tier := int(card.get("max_tier", 4))
	var progress := "%s%s  %d/%d" % ["■".repeat(tier), "□".repeat(max_tier - tier), tier, max_tier] if tier < 5 else tr("UI_LIMIT_BREAKTHROUGH").format([card["overflow"]])
	_card_label(body, "%s  %s %s" % [card["icon"], str(card["slot"]).to_upper(), card["skill_name"]], 17, color, true)
	var branch_label := str(card.get("branch_label", _augment_branch_title(branch)))
	_card_label(body, progress if branch_label == card["name"] else "%s · %s" % [branch_label, progress], 15, color, true)
	_card_label(body, card["name"], 23, UiStyle.IVORY, true)
	var details := _pack_effect_text(card)
	var full_description := str(card.get("roll_description", ""))
	if full_description.is_empty():
		full_description = str(card["description"])
	var description := _pack_display_description(card)
	if grade >= 0:
		_card_label(body, tr("UI_STAR_GRADE").format(["★".repeat(grade + 1) + "☆".repeat(4 - grade)]), 17, border, true)
	elif card.has("instance_id"):
		_card_label(body, tr("UI_FIXED_EFFECT"), 15, UiStyle.MUTED, true)
	if not description.is_empty():
		_card_label(body, description, 15, UiStyle.MUTED, true)
	if not details.is_empty():
		_card_label(body, details, 17, UiStyle.IVORY, true)
	_card_label(body, tr("UI_COOLDOWN_CHANGE").format([String.num(float(card["before_cd"]), 1), String.num(float(card["cooldown"]), 1)]), 15, UiStyle.MUTED, true)
	frame.minimum_size_changed.connect(_fit_card_scroll, CONNECT_DEFERRED)
	button.tooltip_text = full_description if details.is_empty() else full_description + "\n" + details
	button.accessibility_name = "%s · %s" % [card["name"], button.tooltip_text]
	button.pressed.connect(_choose_pack_card.bind(card))
	return frame


func _pack_display_description(card: Dictionary) -> String:
	var description := str(card.get("description", ""))
	if description.is_empty():
		return tr("UI_CORE_EFFECT_HINT")
	# The card body is a quick decision surface. Keep the authored short copy
	# when it fits and retain only the first clause when it does not.
	if description.length() > 38:
		var first_clause := description.split(" · ")[0].strip_edges()
		if first_clause.length() < description.length():
			description = first_clause
	if description.length() > 42:
		description = description.substr(0, 39).strip_edges() + "…"
	return description.trim_suffix(".")


func _pack_effect_text(card: Dictionary) -> String:
	var lines := PackedStringArray()
	var values: Dictionary = card.get("effective_min", {})
	for key in values:
		var final_value := ROLLS.format_value(key, card["effects"][key])
		var previous = card["before_effects"].get(key)
		if previous != null and previous != card["effects"][key]:
			final_value = ROLLS.format_value(key, previous) + " → " + final_value
		var line := "%s  %s" % [ROLLS.LABELS[key], final_value]
		var maximum: Variant = card["effective_max"][key]
		if values[key] != maximum:
			line += " · " + tr("UI_MAX_VALUE").format([ROLLS.format_value(key, maximum)])
		lines.append(line)
	return "\n".join(lines)


func _choose_pack_card(card: Dictionary) -> void:
	if not visible or GameManager.current_state != GameManager.GameState.LEVEL_UP:
		return
	var run = GameData.augment_run
	if run.pending_levels.is_empty() or run.pending_levels[0] != card["level"]:
		return
	if not run.choose(card["id"], GameData.skill_loadout, card.get("instance_id", "")):
		return
	var player := get_tree().get_first_node_in_group("player") as PlayerCharacter
	if player != null:
		var manager := player.get_node_or_null("SkillManager")
		if manager != null:
			manager.rescale_augment_cooldown(card["slot"], card["before_cd"])
		var grade := int(card.get("grade", -1))
		var tint: Color = ROLLS.GRADE_COLORS[grade] if grade >= 0 else _augment_branch_tint(str(card["branch"]))
		player.show_combat_subtitle(card["name"], tint)
		if run.all_evolved():
			var gold := Color("#ffd378")
			UiFeedback.show_augment_selection_fx(tr("UI_ALL_SKILLS_EVOLVED"), gold)
			player.show_combat_subtitle(tr("UI_ALL_SKILLS_EVOLVED"), gold)
			for slot in CharacterSkillDatabase.COMBAT_SLOTS:
				GameData.augment_changed.emit(slot, 3)
			player.try_augment_awakening()
	GameAudio.play_assigned_feedback()
	GameData.augment_changed.emit(card["slot"], card["tier"])
	show_upgrades()


func _render_cards():
	for child in cards_container.get_children():
		cards_container.remove_child(child)
		child.queue_free()
	_apply_layout()
	cards_scroll.scroll_vertical = 0
	var player := get_tree().get_first_node_in_group("player") as PlayerCharacter
	var hp_ratio := player.current_hp / maxf(1.0, player.max_hp) if player != null else 1.0
	var recommendations: Array[Dictionary] = []
	var best_index := -1
	var best_score := 0.0
	var branch_choices_by_slot := {}
	for upgrade in current_upgrades:
		if (str(upgrade.get("type", "")) == "skill_branch_evolution" and int(upgrade.get("stage", 1)) >= 2) or (str(upgrade.get("type", "")) == "skill_augment" and str(upgrade.get("effect_kind", "")) == "branch"):
			var slot := str(upgrade.get("slot", ""))
			branch_choices_by_slot[slot] = int(branch_choices_by_slot.get(slot, 0)) + 1
		var evaluation := AUGMENT_PREVIEW.recommendation(upgrade, hp_ratio)
		var score := float(evaluation["score"])
		if score > best_score:
			best_score = score
			best_index = recommendations.size()
		recommendations.append(evaluation)
	var display_order := range(current_upgrades.size())
	if best_index > 0:
		display_order.remove_at(best_index)
		display_order.push_front(best_index)
	for i in display_order:
		var up = current_upgrades[i]
		var is_branch_choice := int(branch_choices_by_slot.get(str(up.get("slot", "")), 0)) >= 2 and ((str(up.get("type", "")) == "skill_branch_evolution" and int(up.get("stage", 1)) >= 2) or (str(up.get("type", "")) == "skill_augment" and str(up.get("effect_kind", "")) == "branch"))
		var card = _create_card(up, i, i == best_index or is_branch_choice, str(recommendations[i]["reason"]))
		cards_container.add_child(card)
		card.modulate.a = 0.0
		card.scale = Vector2(0.94, 0.94)
		card.pivot_offset = Vector2(card_width * 0.5, 80.0)
		var entry_tween := card.create_tween()
		entry_tween.tween_interval(float(i) * 0.06)
		entry_tween.set_parallel(true)
		entry_tween.tween_property(card, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		entry_tween.tween_property(card, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_fit_card_scroll.call_deferred()

func _on_reroll_pressed():
	if not visible or rerolls_left <= 0:
		return
	rerolls_left -= 1
	if GameData.has_augment_pack():
		GameData.augment_run.reroll_offers(GameData.skill_loadout, GameData.COMBAT_SKILL_UNLOCK_LEVELS, GameData.skill_meta)
		_show_pack_offers()
		return
	reroll_button.visible = rerolls_left > 0
	reroll_button.text = "↻ " + tr("UI_REROLL_TIMES").format([rerolls_left])
	current_upgrades = GameData.get_random_upgrades(3)
	if current_upgrades.is_empty():
		_finish_without_upgrades()
		return
	_render_cards()

func _finish_without_upgrades() -> void:
	GameManager.level_card_picks = 0
	hide()
	GameManager.exit_level_up.call_deferred()

func _create_card(upgrade_data: Dictionary, index: int, recommended: bool, recommendation_reason: String) -> Control:
	var viewport_size := get_viewport().get_visible_rect().size
	var landscape := viewport_size.x > viewport_size.y
	var base_card_height := 150.0 if landscape else 122.0
	var recommended_card_height := 176.0 if landscape else 148.0
	var title_size := 28 if landscape else 23
	var desc_size := 20 if landscape else 17
	var application_size := 22 if landscape else 18
	var badge_size := 18 if landscape else 15
	var grade_size := 16 if landscape else 14
	var icon_size := 56.0 if landscape else 48.0
	var card_padding := 14 if landscape else 12

	var card := MarginContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(card_width, base_card_height)
	var button := Button.new()
	card.add_child(button)
	var grade := str(upgrade_data.get("grade", "common"))
	var grade_key := "UI_GRADE_COMMON"
	match grade:
		"희귀", "rare": grade_key = "UI_GRADE_RARE"
		"영웅", "epic": grade_key = "UI_GRADE_HEROIC"
	var grade_label := tr(grade_key)
	var category := SurvivalCardDatabase.get_category(str(upgrade_data.get("stat", "")))
	var color := UiStyle.category_tint(category)
	card.set_meta("recommended", recommended)
	UiStyle.apply_button(button)
	if recommended:
		UiStyle.skin_button(button, Color("#2d281e"), UiStyle.GOLD_BRIGHT, UiStyle.IVORY)
		card.custom_minimum_size.y = recommended_card_height
	else:
		UiStyle.skin_button(button, UiStyle.INK_SOFT, color, UiStyle.IVORY)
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
		var banner_style := UiStyle.frame(Color("#e8b34d"), UiStyle.GOLD_BRIGHT, 7, 2)
		banner_style.content_margin_left = 10
		banner_style.content_margin_right = 10
		banner_style.content_margin_top = 6 if landscape else 5
		banner_style.content_margin_bottom = 6 if landscape else 5
		recommendation_banner.add_theme_stylebox_override("panel", banner_style)
		var banner_title := "★ " + tr("UI_RECOMMENDED")
		if (str(upgrade_data.get("type", "")) == "skill_branch_evolution" and int(upgrade_data.get("stage", 1)) >= 2) or (str(upgrade_data.get("type", "")) == "skill_augment" and str(upgrade_data.get("effect_kind", "")) == "branch"):
			banner_title = "★ " + tr("UI_BRANCH_CHOICE")
		var banner_label := UiStyle.make_label("%s\n%s" % [banner_title, recommendation_reason], badge_size, Color("#22170a"))
		banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		banner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
	art_slot.tooltip_text = tr("UI_CARD_IMAGE_SIZE").format([str(upgrade_data.get("name", tr("UI_SKILL_CARD")))])
	emblem.add_child(art_slot)
	var category_label := _card_label(emblem, SurvivalCardDatabase.get_category_name(str(upgrade_data.get("stat", ""))), badge_size, color)
	category_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var copy := VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.alignment = BoxContainer.ALIGNMENT_CENTER
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading.add_child(copy)
	_card_label(copy, str(upgrade_data.get("description", "")), title_size, UiStyle.IVORY)
	_card_label(copy, str(upgrade_data.get("name", tr("UI_UPGRADE"))), desc_size, UiStyle.MUTED)
	var chevron := _card_label(heading, "›", 30 if landscape else 28, UiStyle.RUST)
	chevron.autowrap_mode = TextServer.AUTOWRAP_OFF
	chevron.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if grade not in ["일반", "common"]:
		_card_label(copy, grade_label, grade_size, UiStyle.GOLD_BRIGHT)
	var application := AUGMENT_PREVIEW.describe(upgrade_data)
	button.tooltip_text = application
	button.accessibility_name = str(upgrade_data.get("name", tr("UI_UPGRADE"))) + " · " + str(upgrade_data.get("description", ""))
	if not application.is_empty():
		UiStyle.divider(column)
		_card_label(column, application, application_size, UiStyle.IVORY)
	card.minimum_size_changed.connect(_fit_card_scroll, CONNECT_DEFERRED)
	button.pressed.connect(_apply_upgrade_at.bind(index))
	return card


func _card_label(parent: Control, caption: String, font_size: int, color: Color, is_pack_card: bool = false) -> Label:
	var label := UiStyle.make_label(caption, font_size, color)
	if is_pack_card:
		label.set_meta("pack_font_size", font_size)
		label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(font_size * pack_card_scale))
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
	# In landscape canvas expansion can keep a tall logical viewport. Scale the
	# pack to its visible height so its text does not shrink with the window.
	var landscape_pack := landscape and GameData.has_augment_pack()
	var layout_scale := clampf(viewport_size.y / 600.0, 1.0, 2.15) if landscape_pack else 1.0
	var width_limit := 1240.0 if landscape else 650.0
	if landscape_pack:
		width_limit = maxf(width_limit, 1080.0 * layout_scale)
	var target_width := minf(width_limit, available_width)
	var card_gap := roundf(10.0 * layout_scale)
	cards_container.add_theme_constant_override("h_separation", int(card_gap))
	cards_container.add_theme_constant_override("v_separation", int(card_gap))
	var columns := 1
	if landscape and current_upgrades.size() >= 2:
		# Keep cards readable on narrow landscape phones. Three cards fit on
		# normal landscape tablets/phones; two columns are used when the
		# available width cannot give each card at least 260 logical pixels.
		if target_width >= 3.0 * 260.0 * layout_scale + 2.0 * card_gap and current_upgrades.size() >= 3:
			columns = 3
		elif target_width >= 2.0 * 255.0 * layout_scale + card_gap:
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
	if not is_equal_approx(layout_scale, pack_card_scale):
		pack_card_scale = layout_scale
		title_label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(40.0 * pack_card_scale))
		subtitle.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(20.0 * pack_card_scale))
		next_card_page.custom_minimum_size.y = 42.0 * pack_card_scale
		next_card_page.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(18.0 * pack_card_scale))
		for node in cards_container.find_children("*", "Label", true, false):
			if node.has_meta("pack_font_size"):
				(node as Label).add_theme_font_size_override("font_size", UiStyle.scaled_font_size(float(node.get_meta("pack_font_size")) * pack_card_scale))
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
	var selected_name := str(selected_upgrade.get("name", tr("UI_UPGRADE")))
	var category := SurvivalCardDatabase.get_category(str(selected_upgrade.get("stat", "")))
	UiFeedback.show_augment_selection_fx(
		selected_name,
		UiStyle.category_tint(category)
	)
	GameAudio.play_assigned_feedback()
	GameData.apply_upgrade(selected_upgrade)
	var player := get_tree().get_first_node_in_group("player") as PlayerCharacter
	if player != null:
		player.show_combat_subtitle(tr("UI_UPGRADE_SELECTED_TOAST").format([selected_name]), Color(1.0, 0.82, 0.22))
	if GameManager.level_card_picks > 0:
		GameManager.level_card_picks -= 1
	if GameManager.level_card_picks > 0:
		show_upgrades()
		return

	visible = false
	GameManager.exit_level_up()
