extends CanvasLayer

const GOLD := Color("#ebc47a")

var _slot := "q"
var _selected := "1"
var _nodes := {}
var _available := {}
var _tabs := {}
var _diagram: Control
var _points: Label
var _skill_title: Label
var _detail: Label
var _detail_panel: PanelContainer
var _detail_icon: Label
var _detail_title: Label
var _detail_effect: Label
var _detail_points: Label
var _buttons := {}
var _opened_for_reward := false
var _preview_branch := ""
var _recommendation := {}
var _recommend_button: Button
var _popup: PanelContainer
var _center: CenterContainer
var _confirm: Button
var _tab_row: HBoxContainer
var _auto_selected_unlock_slot := ""
var _title_label: Label
var _dismiss_button: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	add_to_group("battle_skill_tree")
	_build()
	hide()
	GameManager.state_changed.connect(_on_state_changed)
	GameData.skill_points_changed.connect(_on_points_changed)
	if LocalizationManager.locale_changed.is_connected(_on_locale_changed) == false:
		LocalizationManager.locale_changed.connect(_on_locale_changed)


func open() -> void:
	if GameManager.current_location == GameManager.Location.BATTLE:
		GameManager.enter_level_up(
			GameManager.current_state == GameManager.GameState.PAUSED,
			GameManager.LevelUpView.SKILL_TREE
		)


func open_level_reward(points: int) -> void:
	if points <= 0:
		return
	if not visible and GameManager.current_state == GameManager.GameState.PLAYING:
		_opened_for_reward = true
		_auto_selected_unlock_slot = _find_newly_unlocked_slot()
		open()


func close() -> void:
	if visible:
		GameManager.exit_level_up()


func _on_state_changed(state: int) -> void:
	visible = (
		state == GameManager.GameState.LEVEL_UP
		and GameManager.current_location == GameManager.Location.BATTLE
		and GameManager.level_up_view == GameManager.LevelUpView.SKILL_TREE
	)
	if visible:
		_fit_popup()
		_refresh_recommendation()
		var preferred_slot := _auto_selected_unlock_slot
		_auto_selected_unlock_slot = ""
		if preferred_slot != "":
			_select_slot(preferred_slot)
		elif not _recommendation.is_empty() and (_opened_for_reward or SurvivalCardDatabase._get_slot_evolution_offers(_slot).is_empty()):
			_show_recommendation()
		else:
			_select_slot(_slot)
	else:
		_opened_for_reward = false
		_auto_selected_unlock_slot = ""


func _build() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.015, 0.02, 0.03, 0.70)
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_center = CenterContainer.new()
	_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_child(_center)
	_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_popup = PanelContainer.new()
	_popup.name = "SkillTreePopup"
	_center.add_child(_popup)
	_popup.add_theme_stylebox_override("panel", UiStyle.modal_panel_style(UiStyle.RUST, Vector2(2, 2)))
	var outer := MarginContainer.new()
	_popup.add_child(outer)
	for side in ["left", "right", "top", "bottom"]:
		outer.add_theme_constant_override("margin_" + side, 14)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	outer.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	_title_label = UiStyle.make_title(tr("UI_SKILL_TREE_TITLE"), 23)
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title_label)
	_points = UiStyle.make_label("", 17, GOLD)
	_points.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(_points)
	_recommend_button = UiStyle.make_button(tr("UI_SKILL_TREE_RECOMMEND"), Vector2(0, 38))
	_recommend_button.pressed.connect(_show_recommendation)
	column.add_child(_recommend_button)
	var tabs := HBoxContainer.new()
	_tab_row = tabs
	column.add_child(tabs)
	for slot in CharacterSkillDatabase.COMBAT_SLOTS:
		var button := UiStyle.make_button(slot.to_upper(), Vector2(0, 44))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_select_slot.bind(slot))
		tabs.add_child(button)
		_tabs[slot] = button

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	scroll.add_child(body)
	_skill_title = UiStyle.make_title("", 22)
	_skill_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(_skill_title)
	_diagram = Control.new()
	_diagram.custom_minimum_size.y = 400
	_diagram.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_diagram.draw.connect(_draw_links)
	_diagram.resized.connect(_diagram.queue_redraw)
	body.add_child(_diagram)
	_detail_panel = PanelContainer.new()
	_detail_panel.name = "SkillDetailDrawer"
	_detail_panel.add_theme_stylebox_override("panel", UiStyle.hud_panel(UiStyle.RUST, Vector2(10, 8), 0.98))
	body.add_child(_detail_panel)
	var detail_outer := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		detail_outer.add_theme_constant_override("margin_" + side, 8)
	_detail_panel.add_child(detail_outer)
	var detail_column := VBoxContainer.new()
	detail_column.add_theme_constant_override("separation", 5)
	detail_outer.add_child(detail_column)
	var detail_header := HBoxContainer.new()
	detail_header.add_theme_constant_override("separation", 8)
	detail_column.add_child(detail_header)
	_detail_icon = UiStyle.make_label("✦", 30, GOLD)
	_detail_icon.custom_minimum_size = Vector2(42, 42)
	_detail_icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail_icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	detail_header.add_child(_detail_icon)
	_detail_title = UiStyle.make_title(tr("UI_SKILL_TREE_SELECT_NODE"), 17)
	_detail_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	detail_header.add_child(_detail_title)
	_detail = UiStyle.make_label(tr("UI_SKILL_TREE_HINT"), 13, UiStyle.IVORY)
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.custom_minimum_size.y = 28
	detail_column.add_child(_detail)
	_detail_effect = UiStyle.make_label("", 12, Color("#9dd6ff"))
	_detail_effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_column.add_child(_detail_effect)
	var detail_footer := HBoxContainer.new()
	detail_footer.add_theme_constant_override("separation", 8)
	detail_column.add_child(detail_footer)
	_detail_points = UiStyle.make_label(tr("UI_SKILL_POINTS_COUNT").format([0]), 14, GOLD)
	_detail_points.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_points.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	detail_footer.add_child(_detail_points)
	_confirm = UiStyle.make_button(tr("UI_CONFIRM"), Vector2(0, 42), true)
	_confirm.custom_minimum_size.x = 150
	_confirm.pressed.connect(_confirm_selection)
	detail_footer.add_child(_confirm)
	var actions := HBoxContainer.new()
	column.add_child(actions)
	_dismiss_button = UiStyle.make_button(tr("UI_CLOSE"), Vector2(0, 42))
	_dismiss_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dismiss_button.pressed.connect(close)
	actions.add_child(_dismiss_button)
	_fit_popup()


func _on_locale_changed(_locale: String) -> void:
	if is_instance_valid(_title_label):
		_title_label.text = tr("UI_SKILL_TREE_TITLE")
	if is_instance_valid(_recommend_button):
		_recommend_button.text = tr("UI_SKILL_TREE_RECOMMEND")
	if is_instance_valid(_dismiss_button):
		_dismiss_button.text = tr("UI_CLOSE")
	if is_instance_valid(_confirm):
		_confirm.text = tr("UI_CONFIRM")
	if visible:
		_render()


func _fit_popup() -> void:
	if not is_instance_valid(_center) or not is_instance_valid(_popup):
		return
	var viewport_size := _center.size
	if viewport_size == Vector2.ZERO:
		viewport_size = get_viewport().get_visible_rect().size
	var safe := UiStyle.safe_insets(get_viewport())
	var max_w := minf(620.0, viewport_size.x - safe.x - safe.z - 24.0)
	var max_h := minf(860.0, viewport_size.y - safe.y - safe.w - 24.0)
	_popup.custom_minimum_size = Vector2(maxf(320.0, max_w), maxf(420.0, max_h))


func _select_slot(slot: String) -> void:
	_slot = slot
	_preview_branch = ""
	_selected = "1"
	_nodes = SurvivalCardDatabase.get_skill_tree_nodes(slot, _preview_branch)
	_refresh_available()
	if not _available.is_empty():
		_selected = str(_available.keys()[0])
	_render()


func _refresh_available() -> void:
	_available.clear()
	for node in SurvivalCardDatabase._get_slot_evolution_offers(_slot):
		_available[str(node.tree_step)] = true


func _render() -> void:
	_confirm.text = tr("UI_CONFIRM")
	_update_points_and_tabs(GameData.run_skill_points)
	_recommend_button.visible = not _recommendation.is_empty()
	if _recommend_button.visible:
		_recommend_button.text = tr("UI_SKILL_TREE_RECOMMENDED_PATH").format([str(_recommendation.get("slot", "")).to_upper(), str(_recommendation.get("branch_label", ""))])
	var skill_id := GameData.get_equipped_skill(_slot)
	var meta: Dictionary = GameData.skill_meta.get(skill_id, {})
	_skill_title.text = LocalizationManager.translate_content("UI_SKILL", skill_id, "NAME", str(meta.get("name", tr("UI_UNEQUIPPED_SKILL"))))
	for slot in _tabs:
		UiStyle.apply_button(_tabs[slot], slot == _slot)
	for child in _diagram.get_children():
		_diagram.remove_child(child)
		child.queue_free()
	_buttons.clear()
	var unlocked := GameData.is_survival_skill_unlocked(skill_id)
	if not unlocked:
		_diagram.hide()
		_detail_panel.show()
		_confirm.disabled = true
		_detail_points.text = tr("UI_SKILL_POINTS_COUNT").format([GameData.run_skill_points])
		_detail_icon.text = "🔒"
		_detail_title.text = tr("UI_SKILL_LOCKED_TITLE").format([LocalizationManager.translate_content("UI_SKILL", skill_id, "NAME", str(meta.get("name", _slot.to_upper())))])
		_detail.text = tr("UI_SKILL_TREE_UNLOCK_LEVEL_CURRENT").format([GameData.get_skill_unlock_level_for_slot(_slot), GameData.player_level])
		_detail_effect.text = tr("UI_SKILL_TREE_UNLOCK_HINT")
		return
	_diagram.show()
	_detail_panel.show()
	for key in _nodes:
		var node: Dictionary = _nodes[key]
		var area: Rect2 = _node_rect(str(key), _nodes)
		var button := UiStyle.make_button("", Vector2.ZERO)
		button.name = "Node_" + str(key).replace("-", "_")
		_diagram.add_child(button)
		button.set_anchor(SIDE_LEFT, area.position.x)
		button.set_anchor(SIDE_TOP, area.position.y)
		button.set_anchor(SIDE_RIGHT, area.end.x)
		button.set_anchor(SIDE_BOTTOM, area.end.y)
		button.offset_left = 0
		button.offset_top = 0
		button.offset_right = 0
		button.offset_bottom = 0
		button.clip_contents = true
		var content := VBoxContainer.new()
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_theme_constant_override("separation", 0)
		button.add_child(content)
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 2)
		var icon_label := UiStyle.make_label(_node_icon(node), 25, UiStyle.IVORY)
		icon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icon_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		icon_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(icon_label)
		var label := UiStyle.make_label(str(node.get("branch_label", "")), 11, UiStyle.IVORY)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(label)
		var state_label := UiStyle.make_label("", 9, Color("#9dd6ff"))
		state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		state_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(state_label)
		button.pressed.connect(_on_node_pressed.bind(str(key)))
		_buttons[str(key)] = [button, label, node, icon_label, state_label]
	_select_node(_selected)
	_diagram.queue_redraw()


func _node_rect(key: String, nodes: Dictionary) -> Rect2:
	var style_count := 0
	for node_key in nodes.keys():
		var s := str(node_key)
		if s.begins_with("1-") and s.count("-") == 1:
			style_count += 1
	style_count = maxi(style_count, 2)
	if key == "1":
		return Rect2(0.30, 0.01, 0.40, 0.15)
	var parts := str(key).split("-")
	if parts.size() == 2:
		var style_index := int(parts[1]) - 1
		var gap := 0.02
		var total_gap := gap * float(style_count - 1)
		var width := (1.0 - total_gap) / float(style_count)
		return Rect2(float(style_index) * (width + gap), 0.24, width, 0.17)
	if parts.size() == 3:
		var style_index2 := int(parts[1]) - 1
		var spec_index := int(parts[2]) - 1
		var gap2 := 0.02
		var total_gap2 := gap2 * float(style_count - 1)
		var width2 := (1.0 - total_gap2) / float(style_count)
		var left := float(style_index2) * (width2 + gap2)
		var top := 0.50 + float(spec_index) * 0.15
		return Rect2(left, top, width2, 0.13)
	return Rect2(0.0, 0.0, 1.0, 0.1)


func _node_icon(node: Dictionary) -> String:
	var stage := int(node.get("stage", 1))
	if stage == 1:
		var skill_id := str(node.get("skill_id", ""))
		var meta: Dictionary = GameData.skill_meta.get(skill_id, {})
		return str(meta.get("icon", "✦"))
	var icons := {
		"repel": "↗", "longkick": "➤", "shockstep": "⚡",
		"focuscut": "✕", "crosscut": "⚔", "spiralcut": "🌀",
		"trailcut": "➶", "arrivalcut": "✦", "piercedash": "➤",
		"crush": "💥", "shockring": "◎", "quake": "◉",
		"chase": "↗", "clearway": "➤", "ambush": "⚡",
		"moving": "🌀", "center": "◎", "spread": "✦",
		"edge": "◒", "backsweep": "↶", "crescent": "☾",
		"entry": "➶", "focus": "✕", "landing": "◉",
	}
	return str(icons.get(str(node.get("branch", "")), "✦"))


func _node_effect_text(node: Dictionary) -> String:
	var stage := int(node.get("stage", 1))
	if stage == 1:
		return tr("UI_SKILL_TREE_EFFECT_STAGE1")
	if stage == 2:
		return tr("UI_SKILL_TREE_EFFECT_STAGE2")
	return tr("UI_SKILL_TREE_EFFECT_STAGE3")


func _update_points_and_tabs(points: int) -> void:
	_points.text = tr("UI_SKILL_POINTS_COUNT").format([points])
	for slot in _tabs:
		var label := str(slot).to_upper()
		var skill_id := GameData.get_equipped_skill(slot)
		var unlock_level := GameData.get_skill_unlock_level_for_slot(slot)
		var unlocked := GameData.is_survival_skill_unlocked(skill_id)
		if not unlocked:
			label += " · Lv.%d" % unlock_level
		elif points > 0 and not SurvivalCardDatabase._get_slot_evolution_offers(slot).is_empty():
			label += " · +"
		elif GameData.get_skill_evolution_level(skill_id) >= 3:
			label += " · MAX"
		_tabs[slot].text = label
		if not unlocked:
			_tabs[slot].tooltip_text = tr("UI_SKILL_TREE_UNLOCK_LEVEL").format([unlock_level])
		elif label.ends_with("+"):
			_tabs[slot].tooltip_text = tr("UI_SKILL_TREE_CAN_INVEST")
		else:
			_tabs[slot].tooltip_text = ""


func _on_points_changed(points: int) -> void:
	if visible:
		_update_points_and_tabs(points)
		_select_node(_selected)


func _is_learned(node: Dictionary) -> bool:
	var skill_id := str(node.get("skill_id", ""))
	var stage := int(node.get("stage", 0))
	if GameData.get_skill_evolution_level(skill_id) < stage:
		return false
	if stage >= 2 and GameData.get_skill_evolution_branch(skill_id) != str(node.get("branch", "")):
		return false
	return stage < 3 or int(GameData.skill_evolution_specializations.get(skill_id, 0)) == int(node.get("specialization", 0))


func _is_blocked(node: Dictionary) -> bool:
	if node.is_empty():
		return true
	var skill_id := str(node.get("skill_id", ""))
	if not GameData.is_survival_skill_unlocked(skill_id):
		return true
	if _is_learned(node):
		return false
	var stage := int(node.get("stage", 0))
	var branch := str(node.get("branch", ""))
	var current_stage := GameData.get_skill_evolution_level(skill_id)
	var current_branch := GameData.get_skill_evolution_branch(skill_id)
	if stage == 1:
		return current_stage != 0
	if stage == 2:
		return current_stage != 1
	if stage == 3:
		if current_stage != 2:
			return true
		return current_branch != branch
	return true


func _block_reason(node: Dictionary) -> String:
	var skill_id := str(node.get("skill_id", ""))
	if not GameData.is_survival_skill_unlocked(skill_id):
		return tr("UI_SKILL_TREE_UNLOCK_LEVEL_FULL").format([GameData.get_skill_unlock_level_for_slot(_slot)])
	if _is_learned(node):
		return tr("UI_SKILL_TREE_ALREADY_LEARNED")
	var stage := int(node.get("stage", 0))
	var branch := str(node.get("branch", ""))
	var current_stage := GameData.get_skill_evolution_level(skill_id)
	var current_branch := GameData.get_skill_evolution_branch(skill_id)
	if stage == 2 and current_stage >= 2 and current_branch != branch:
		return tr("UI_SKILL_TREE_OTHER_STYLE_LOCK")
	if stage == 3 and current_stage >= 3:
		var picked := int(GameData.skill_evolution_specializations.get(skill_id, 0))
		if picked != int(node.get("specialization", 0)):
			return tr("UI_SKILL_TREE_OTHER_SPECIALIZATION_LOCK")
			return tr("UI_SKILL_TREE_ALREADY_LEARNED")
	if stage == 3 and current_stage == 2 and current_branch != branch:
		return tr("UI_SKILL_TREE_OTHER_STYLE_LOCK")
	if stage == 2 and current_stage < 1:
		return tr("UI_SKILL_TREE_NEED_STAGE1")
	if stage == 3 and current_stage < 2:
		return tr("UI_SKILL_TREE_NEED_STAGE2")
	return tr("UI_SKILL_TREE_UNAVAILABLE")


func _select_node(key: String) -> void:
	_selected = key
	var skill_id := GameData.get_equipped_skill(_slot)
	var unlocked := GameData.is_survival_skill_unlocked(skill_id)
	for step in _buttons:
		var entry: Array = _buttons[step]
		var node: Dictionary = entry[2]
		var learned := _is_learned(node)
		var available := _available.has(step)
		var blocked := _is_blocked(node)
		var button: Button = entry[0]
		var label: Label = entry[1]
		var icon_label: Label = entry[3]
		var state_label: Label = entry[4]
		UiStyle.apply_button(button, learned or step == key)
		button.disabled = learned or (blocked and not available)
		button.focus_mode = Control.FOCUS_NONE if button.disabled else Control.FOCUS_ALL
		if button.disabled:
			button.add_theme_stylebox_override("disabled", button.get_theme_stylebox("normal").duplicate())
		label.add_theme_color_override("font_color", Color("#251905") if learned else (Color("#a8b0ba") if button.disabled else UiStyle.IVORY))
		button.modulate = Color.WHITE if step == key or learned or available else Color("#6f7882")
		var recommended: bool = str(node.get("id", "")) == str(_recommendation.get("id", ""))
		var state_text := tr("UI_SKILL_TREE_LEARNED") if learned else (tr("UI_RECOMMENDED") if recommended and available else (tr("UI_LOCKED") if button.disabled else (tr("UI_SELECTED") if step == key else "")))
		label.text = str(node.get("branch_label", ""))
		icon_label.text = _node_icon(node)
		state_label.text = state_text
		state_label.add_theme_color_override("font_color", GOLD if recommended or step == key else Color("#9dd6ff"))
	var node: Dictionary = _nodes.get(key, {})
	_confirm.disabled = node.is_empty() or not _available.has(key) or GameData.run_skill_points <= 0 or not unlocked
	_detail_points.text = tr("UI_SKILL_POINTS_COUNT").format([GameData.run_skill_points])
	if not unlocked:
		var meta: Dictionary = GameData.skill_meta.get(skill_id, {})
		var skill_name: String = LocalizationManager.translate_content("UI_SKILL", skill_id, "NAME", str(meta.get("name", _slot.to_upper())))
		_detail_icon.text = "🔒"
		_detail_title.text = tr("UI_SKILL_LOCKED_TITLE").format([skill_name])
		_detail.text = tr("UI_SKILL_TREE_UNLOCK_LEVEL_CURRENT").format([GameData.get_skill_unlock_level_for_slot(_slot), GameData.player_level])
		_detail_effect.text = tr("UI_SKILL_TREE_UNLOCK_HINT")
		return
	if node.is_empty():
		_detail_icon.text = "✦"
		_detail_title.text = tr("UI_SKILL_TREE_SELECT_NODE")
		_detail.text = tr("UI_SKILL_TREE_NO_NODES")
		_detail_effect.text = ""
		return
	var learned_selected := _is_learned(node)
	var available_selected := _available.has(key)
	var status := tr("UI_SKILL_TREE_LEARNED") if learned_selected else (tr("UI_SKILL_TREE_CAN_INVEST") if available_selected else tr("UI_LOCKED"))
	_detail_icon.text = _node_icon(node)
	_detail_title.text = "%s · %s" % [str(node.get("branch_label", "")), status]
	_detail.text = str(node.get("branch_behavior", ""))
	_detail_effect.text = _node_effect_text(node)
	if available_selected and str(node.get("id", "")) == str(_recommendation.get("id", "")):
		_detail_effect.text += " · " + tr("UI_RECOMMENDED")
	if learned_selected:
		_detail_effect.text += " · " + tr("UI_SKILL_TREE_ALREADY_LEARNED_SHORT")
	elif available_selected:
		if GameData.run_skill_points <= 0:
			_detail_effect.text += " · " + tr("UI_SKILL_TREE_POINTS_INSUFFICIENT")
		else:
			_detail_effect.text += " · " + tr("UI_SKILL_TREE_CONFIRM_COST")
	else:
		_detail_effect.text = _block_reason(node)


func _refresh_recommendation() -> void:
	_recommendation = {}
	var leader := str(GameData.get_leader_id())
	var preferred := {
		"q": "repel",
		"w": "crosscut",
		"e": "arrivalcut",
		"r": "crush",
	}
	if leader in ["char02", "mage"]:
		preferred = {"q": "clearway", "w": "moving", "e": "edge", "r": "entry"}
	for slot in ["w", "q", "e", "r"]:
		var choices := SurvivalCardDatabase._get_slot_evolution_offers(slot)
		if choices.is_empty():
			continue
		_recommendation = choices[0].duplicate()
		for choice in choices:
			if int(choice.get("stage", 0)) == 2 and str(choice.get("branch", "")) == str(preferred.get(slot, "")):
				_recommendation = choice.duplicate()
				break
		var stage := int(_recommendation.get("stage", 0))
		_recommendation["reason"] = tr("UI_SKILL_TREE_REASON_MAIN")
		if stage == 1:
			_recommendation["reason"] = tr("UI_SKILL_TREE_REASON_BASE")
		elif stage == 2:
			_recommendation["reason"] = tr("UI_SKILL_TREE_REASON_EASY")
		elif stage == 3:
			_recommendation["reason"] = tr("UI_SKILL_TREE_REASON_FINISH")
		_recommendation["slot"] = slot
		return


func _show_recommendation() -> void:
	if _recommendation.is_empty():
		return
	_select_slot(str(_recommendation.get("slot", _slot)))
	_select_node(str(_recommendation.get("tree_step", _selected)))


func _find_newly_unlocked_slot() -> String:
	for slot in CharacterSkillDatabase.COMBAT_SLOTS:
		var skill_id := GameData.get_equipped_skill(slot)
		if not GameData.is_survival_skill_unlocked(skill_id):
			continue
		if GameData.get_skill_unlock_level_for_slot(slot) == GameData.player_level:
			return slot
	return ""


func _on_node_pressed(key: String) -> void:
	var node: Dictionary = _nodes.get(key, {})
	if not visible or node.is_empty():
		return
	if _is_learned(node):
		_select_node(key)
		return
	if _is_blocked(node):
		return
	if int(node.get("stage", 0)) == 2:
		_preview_branch = str(node.get("branch", ""))
		_selected = key
		_nodes = SurvivalCardDatabase.get_skill_tree_nodes(_slot, _preview_branch)
		_refresh_available()
		_render()
		return
	_select_node(key)


func _confirm_selection() -> void:
	var node: Dictionary = _nodes.get(_selected, {})
	if not visible or _confirm.disabled or node.is_empty():
		return
	if _is_learned(node) or _is_blocked(node):
		return
	if GameData.invest_run_skill_point(_slot, str(node.get("id", ""))):
		GameManager.exit_level_up()


func _draw_links() -> void:
	for key in _nodes:
		if str(key) == "1":
			continue
		var step := str(key)
		var parent := step.left(step.rfind("-"))
		if not _nodes.has(parent):
			continue
		var from: Rect2 = _node_rect(parent, _nodes)
		var to: Rect2 = _node_rect(step, _nodes)
		var a := Vector2(from.get_center().x, from.end.y) * _diagram.size
		var b := Vector2(to.get_center().x, to.position.y) * _diagram.size
		var y := (a.y + b.y) * 0.5
		var active := _is_learned(_nodes[key]) or _available.has(step)
		var blocked := _is_blocked(_nodes[key])
		var color := GOLD if active else (Color("#59616b") if not blocked else Color("#3d454d"))
		_diagram.draw_polyline(PackedVector2Array([a, Vector2(a.x, y), Vector2(b.x, y), b]), color, 2.0, true)
