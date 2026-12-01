extends CanvasLayer

const ITEM_DETAIL := preload("res://scenes/ui/item_detail.gd")
const RESULT_CREST := preload("res://scenes/ui/result_crest.gd")
const REFERENCE_SCREEN := preload("res://scripts/reference_screen.gd")

var body: VBoxContainer
var detail: ITEM_DETAIL
var approved: REFERENCE_SCREEN
var legacy_layout: Control
var current_result: Dictionary = {}
var combat_log_popup: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	$ColorRect.hide()
	var chrome_root := MobileChrome.mount(self)
	legacy_layout = chrome_root
	var column := MobileChrome.column_of(chrome_root)
	var hud := MobileChrome.add_hud(column, "홈", GameManager.go_to_title)
	MobileChrome.wallet_in(hud).hide()
	body = MobileChrome.add_body(column)
	body.add_child(MobileChrome.heading("전투 결과"))
	var footer := MobileChrome.add_footer(column)
	var growth := MobileChrome.screen_secondary_button("영구 강화", Vector2(0, 52))
	growth.pressed.connect(func(): GameManager.go_to_growth("result"))
	footer.add_child(growth)
	var retry := MobileChrome.screen_primary_button("다시 도전", Vector2(0, 52))
	UiStyle.button_icon(retry, "restart", 25)
	retry.pressed.connect(GameManager.restart)
	footer.add_child(retry)
	detail = ITEM_DETAIL.new()
	add_child(detail)
	GameManager.state_changed.connect(_on_state_changed)


func _result_state() -> int:
	return GameManager.GameState.GAME_OVER


func _on_state_changed(state: int) -> void:
	detail.hide()
	if combat_log_popup:
		combat_log_popup.queue_free()
		combat_log_popup = null
	visible = state == _result_state()
	if visible:
		_render_result(GameData.last_battle_result)
		UiStyle.polish_screen_in(legacy_layout)


func _render_result(result: Dictionary) -> void:
	current_result = result.duplicate(true)
	if combat_log_popup:
		combat_log_popup.queue_free()
		combat_log_popup = null
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	body.add_child(MobileChrome.heading("전투 결과"))
	var won := bool(result.get("won", false))
	var heading := "생존 실패"
	if won:
		heading = "생존 귀환" if result.get("returned", false) else "생존 성공"
	var hero_id := GameData.get_leader_id()
	var hero_data := CharacterRegistry.get_by_id(hero_id)
	var hero_name := hero_data.display_name if hero_data != null else hero_id
	var hero_icon := hero_data.icon if hero_data != null else "◆"
	var hero_row := HBoxContainer.new()
	hero_row.add_theme_constant_override("separation", 10)
	body.add_child(hero_row)
	var portrait := PanelContainer.new()
	portrait.custom_minimum_size = Vector2(58, 58)
	portrait.add_theme_stylebox_override("panel", MobileChrome.surface())
	hero_row.add_child(portrait)
	var portrait_icon := UiStyle.make_label(hero_icon, 30, UiStyle.GOLD_BRIGHT)
	portrait_icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	portrait_icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	portrait.add_child(portrait_icon)
	var identity := VBoxContainer.new()
	identity.alignment = BoxContainer.ALIGNMENT_CENTER
	identity.add_theme_constant_override("separation", 3)
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_row.add_child(identity)
	identity.add_child(UiStyle.make_label(hero_name, 16, UiStyle.IVORY))
	identity.add_child(UiStyle.make_label("%s  ·  %s" % [result.get("stage_name", ""), result.get("difficulty", "")], 12, UiStyle.MUTED))
	identity.add_child(UiStyle.make_label(heading, 13, UiStyle.GOLD_BRIGHT if won else UiStyle.DANGER_EDGE))

	if result.get("new_stage_record", false) or result.get("new_best_time", false) or result.get("new_best_level", false):
		var record := UiStyle.make_label("신규 기록", 19, UiStyle.GOLD_BRIGHT)
		record.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		body.add_child(record)
	var damage: Dictionary = result.get("damage_by_source", {})
	var total := 0.0
	for amount in damage.values():
		total += float(amount)
	body.add_child(MobileChrome.section_label("획득 보상"))
	var growth := int(result.get("growth_currency_earned", 0))
	if growth > 0:
		_stat_row(body, "경험치", "+%d" % growth)
	_add_reward_items(result)
	body.add_child(MobileChrome.section_label("전투 기록"))
	var metrics := HBoxContainer.new()
	metrics.add_theme_constant_override("separation", 10)
	UiStyle.metric_card(metrics, "생존 시간", UiStyle.format_time(float(result.get("time", 0))))
	UiStyle.metric_card(metrics, "처치 수", str(result.get("kills", 0)))
	UiStyle.metric_card(metrics, "총 피해량", "%.0f" % total)
	body.add_child(metrics)
	body.add_child(MobileChrome.section_label("누적 피해 상세"))
	var breakdown := VBoxContainer.new()
	breakdown.add_theme_constant_override("separation", 8)
	body.add_child(breakdown)
	var sources := damage.keys()
	sources.sort_custom(func(a: String, b: String): return float(damage[a]) > float(damage[b]))
	var captions := {"basic": "기본 공격", "card_effect": "카드 효과", "item": "전투 아이템", "other": "기타"}
	for source in sources:
		var amount := float(damage[source])
		_stat_row(breakdown, _damage_source_label(source, captions), "%.0f  ·  %.1f%%" % [amount, 100.0 * amount / maxf(total, 0.001)])
	if sources.is_empty():
		var empty_detail := UiStyle.make_label("기록된 전투 피해가 없습니다.", 17, UiStyle.MUTED)
		empty_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		breakdown.add_child(empty_detail)
	legacy_layout.show()


func _build_approved_result(result: Dictionary, heading: String) -> void:
	if approved:
		remove_child(approved)
		approved.queue_free()
	approved = REFERENCE_SCREEN.new()
	var screen := approved
	screen.build(self, "result")
	if not bool(result.get("won", false)):
		screen.solid(Rect2(0, 83, 552, 270), UiStyle.TEXT_SURFACE_DARK)
		var crest := RESULT_CREST.new()
		crest.successful = false
		crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
		screen.page.add_child(crest)
		screen.place(crest, Rect2(83, 106, 386, 214))
		screen.text(Rect2(79, 183, 394, 78), heading, 45, HORIZONTAL_ALIGNMENT_CENTER)
	elif bool(result.get("returned", false)):
		screen.mask(Rect2(122, 238, 313, 62), Rect2(350, 241, 78, 56))
		screen.text(Rect2(105, 237, 342, 64), heading, 47, HORIZONTAL_ALIGNMENT_CENTER)
	screen.field(Rect2(370, 370, 141, 48), func(): return UiStyle.format_time(float(result.get("time", 0))), 35, HORIZONTAL_ALIGNMENT_RIGHT)
	screen.text(Rect2(65, 370, 260, 48), "생존 시간", 25, HORIZONTAL_ALIGNMENT_LEFT, UiStyle.GOLD_BRIGHT)
	screen.field(Rect2(372, 431, 141, 50), func(): return str(result.get("kills", 0)), 35, HORIZONTAL_ALIGNMENT_RIGHT)
	screen.text(Rect2(65, 431, 260, 50), "처치한 적", 25, HORIZONTAL_ALIGNMENT_LEFT, UiStyle.GOLD_BRIGHT)
	screen.text(Rect2(65, 650, 190, 28), "획득 골드", 20, HORIZONTAL_ALIGNMENT_CENTER, UiStyle.MUTED)
	screen.field(Rect2(87, 684, 169, 51), func(): return "%d G" % int(result.get("gold_earned", 0)), 31, HORIZONTAL_ALIGNMENT_CENTER)
	var extra := PackedStringArray()
	for item in result.get("items_earned", []):
		extra.append(str(item))
	screen.solid(Rect2(301, 590, 171, 141), UiStyle.TEXT_SURFACE)
	screen.text(Rect2(303, 600, 169, 75), "◆" if not extra.is_empty() else "—", 53, HORIZONTAL_ALIGNMENT_CENTER, REFERENCE_SCREEN.AMBER)
	var reward_title := "추가 보상 없음"
	if extra.size() == 1:
		reward_title = extra[0]
	elif extra.size() > 1:
		reward_title = "추가 보상 %d종" % extra.size()
	screen.text(Rect2(295, 683, 188, 56), reward_title, 23, HORIZONTAL_ALIGNMENT_CENTER)
	screen.hit(Rect2(69, 576, 423, 173), "획득 보상 상세", _show_result_details)
	var detail_button := screen.styled_button(Rect2(124, 746, 304, 48), "상세 전투 기록", _show_result_details)
	detail_button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(21))
	screen.hit(Rect2(19, 797, 236, 102), "영웅 선택", GameManager.go_to_character_select)
	screen.hit(Rect2(269, 797, 264, 102), "다시 도전", GameManager.restart)
	_show_approved_summary()


func _show_approved_summary() -> void:
	detail.hide()
	legacy_layout.show()
	if combat_log_popup:
		combat_log_popup.queue_free()
		combat_log_popup = null
	if approved:
		approved.hide()


func _show_result_details() -> void:
	legacy_layout.show()
	_build_combat_log_popup()


func _build_combat_log_popup() -> void:
	if combat_log_popup:
		combat_log_popup.queue_free()
	combat_log_popup = Control.new()
	combat_log_popup.name = "CombatLogPopup"
	combat_log_popup.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	combat_log_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(combat_log_popup)

	var scrim := ColorRect.new()
	scrim.color = UiStyle.SCRIM
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	combat_log_popup.add_child(scrim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	combat_log_popup.add_child(center)
	UiStyle.center_modal(center, Vector2(12, 12))
	var panel := UiStyle.make_panel()
	panel.add_theme_stylebox_override("panel", UiStyle.modal_panel_style(UiStyle.GOLD, Vector2(4, 4)))
	var viewport_size := get_viewport().get_visible_rect().size
	var safe := UiStyle.safe_insets(get_viewport())
	panel.custom_minimum_size = Vector2(
		minf(520.0, viewport_size.x - safe.x - safe.z - 24.0),
		minf(620.0, viewport_size.y - safe.y - safe.w - 24.0)
	)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(panel)
	var margin := UiStyle.make_margin(panel, 18)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)

	var title := UiStyle.make_title("상세 전투 기록", 30)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var context := UiStyle.make_label("이번 전투에서 기록된 피해량", 17, UiStyle.MUTED)
	context.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(context)
	UiStyle.divider(column)

	var damage: Dictionary = current_result.get("damage_by_source", {})
	var total := 0.0
	for amount in damage.values():
		total += float(amount)
	var sources := damage.keys()
	sources.sort_custom(func(a: String, b: String): return float(damage[a]) > float(damage[b]))
	var captions := {"basic": "기본 공격", "card_effect": "카드 효과", "item": "전투 아이템", "other": "기타"}
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	for source in sources:
		var amount := float(damage[source])
		_stat_row(rows, _damage_source_label(source, captions), "%.0f  ·  %.1f%%" % [amount, 100.0 * amount / maxf(total, 0.001)])
	if sources.is_empty():
		var empty := UiStyle.make_label("기록된 전투 피해가 없습니다.", 19, UiStyle.MUTED)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rows.add_child(empty)
	UiStyle.divider(column)
	var total_row := HBoxContainer.new()
	total_row.add_theme_constant_override("separation", 8)
	column.add_child(total_row)
	var total_label := UiStyle.make_label("총 피해량", 21, UiStyle.IVORY)
	total_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	total_row.add_child(total_label)
	total_row.add_child(UiStyle.make_label("%.0f" % total, 24, UiStyle.GOLD_BRIGHT))
	var close := UiStyle.make_button("닫기", Vector2(0, 52), true)
	close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close.pressed.connect(_show_approved_summary)
	column.add_child(close)
	UiStyle.polish_popup_in(panel, scrim)


func _damage_source_label(source: String, captions: Dictionary) -> String:
	var caption := str(captions.get(source, ""))
	if not caption.is_empty():
		return caption
	var skill_name := str(GameData.skill_meta.get(source, {}).get("name", source))
	for slot_key in CharacterSkillDatabase.COMBAT_SLOTS:
		var slot := str(slot_key)
		if str(GameData.skill_loadout.get(slot, "")) == source:
			return "%s  %s" % [slot, skill_name]
	return skill_name


func _stat_row(parent: Control, caption: String, value: String) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 34
	parent.add_child(row)
	var label := UiStyle.make_label(caption, 20, UiStyle.MUTED)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	row.add_child(UiStyle.make_label(value, 22))


func _add_reward_items(result: Dictionary) -> void:
	var rewards: Array[Dictionary] = [{
		"name": "골드", "type": "material", "icon": "🟡", "count": int(result.get("gold_earned", 0))
	}]
	for reward in result.get("items_earned", []):
		var text := str(reward)
		var separator := text.rfind(" x")
		var name := text if separator < 0 else text.substr(0, separator)
		var count := 1 if separator < 0 else maxi(1, int(text.substr(separator + 2)))
		var item := {"name": name, "icon": "◆", "count": count}
		for stored in GameData.inventory:
			if stored.get("name") == name:
				item = stored.duplicate()
				item["count"] = count
				break
		rewards.append(item)
	if rewards.is_empty():
		return
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	body.add_child(grid)
	for item in rewards:
		var button := UiStyle.make_button(
			"%s  %s\n×%d" % [str(item.get("icon", "◆")), str(item.get("name", "보상")), int(item.get("count", 1))],
			Vector2(0, 78)
		)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.tooltip_text = str(item.name)
		button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(14))
		var trim := UiStyle.AMBER if item.name == "골드" else UiStyle.grade_color(str(item.get("grade", "")))
		UiStyle.skin_button(button, UiStyle.INK_SOFT, trim, UiStyle.IVORY)
		button.pressed.connect(func(): detail.show_item(item))
		grid.add_child(button)
