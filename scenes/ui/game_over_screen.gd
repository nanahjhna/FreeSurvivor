extends CanvasLayer

const RESULT_CREST := preload("res://scenes/ui/result_crest.gd")
const REFERENCE_SCREEN := preload("res://scripts/reference_screen.gd")

var body: VBoxContainer
var approved: REFERENCE_SCREEN
var legacy_layout: Control
var current_result: Dictionary = {}
var combat_log_popup: Control
var character_select_button: Button
var growth_button: Button
var retry_button: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	$ColorRect.hide()
	var chrome_root := MobileChrome.mount(self)
	legacy_layout = chrome_root
	var column := MobileChrome.column_of(chrome_root)
	body = MobileChrome.add_body(column)
	body.add_child(MobileChrome.heading("전투 결과"))
	var footer := MobileChrome.add_footer(column)
	character_select_button = MobileChrome.screen_secondary_button("영웅 선택", Vector2(0, 52))
	character_select_button.pressed.connect(GameManager.go_to_character_select)
	footer.add_child(character_select_button)
	growth_button = MobileChrome.screen_secondary_button("영웅 강화", Vector2(0, 52))
	growth_button.pressed.connect(func(): GameManager.go_to_growth("result"))
	footer.add_child(growth_button)
	retry_button = MobileChrome.screen_primary_button("다시 도전", Vector2(0, 52))
	UiStyle.button_icon(retry_button, "restart", 25)
	retry_button.pressed.connect(GameManager.restart)
	footer.add_child(retry_button)
	GameManager.state_changed.connect(_on_state_changed)


func _result_state() -> int:
	return GameManager.GameState.GAME_OVER


func _on_state_changed(state: int) -> void:
	if combat_log_popup:
		combat_log_popup.queue_free()
		combat_log_popup = null
	visible = state == _result_state()
	if visible:
		_render_result(GameData.last_battle_result)
		UiStyle.polish_screen_in(legacy_layout)


func _render_result(result: Dictionary) -> void:
	current_result = result.duplicate(true)
	_refresh_result_attention()
	if combat_log_popup:
		combat_log_popup.queue_free()
		combat_log_popup = null
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	body.add_child(MobileChrome.heading("전투 결과"))
	var won: bool = (not not (result.get("won", false)))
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
	# 보상 카드는 제거하고, 결과 화면 상단에서 이번 전투의 핵심 기록과
	# 누적 피해를 먼저 확인할 수 있도록 배치합니다.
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
	var captions := {"basic": "기본 공격", "card_effect": "카드 효과", "other": "기타"}
	for source in sources:
		var amount := float(damage[source])
		_stat_row(breakdown, _damage_source_label(source, captions), "%.0f  ·  %.1f%%" % [amount, 100.0 * amount / maxf(total, 0.001)])
	if sources.is_empty():
		var empty_detail := UiStyle.make_label("기록된 전투 피해가 없습니다.", 17, UiStyle.MUTED)
		empty_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		breakdown.add_child(empty_detail)
	_add_hero_experience_result(result)
	_add_result_character_details(hero_id, result)
	legacy_layout.show()


func _refresh_result_attention() -> void:
	if growth_button == null or retry_button == null:
		return
	var hero_id := GameData.get_leader_id()
	var ad_info := GameData.get_character_experience_ad_info()
	var ad_available := int(ad_info.get("ads_remaining", 0)) > 0
	var gold_cost := GameData.get_character_experience_purchase_cost(hero_id)
	var gold_available := gold_cost > 0 and GameData.player_gold >= gold_cost
	var growth_available := GameData.characters.has(hero_id) and (ad_available or gold_available)
	UiStyle.set_attention(
		growth_button,
		growth_available,
		"➤",
		"영웅 경험치 강화가 가능합니다. 광고 또는 골드로 레벨을 올릴 수 있습니다."
	)
	UiStyle.set_attention(
		retry_button,
		GameData.can_enter_dungeon(),
		"➤",
		"플레이 코인이 있어 바로 다시 도전할 수 있습니다."
	)
	# 영웅 선택은 항상 가능한 일반 이동이므로 주의 표시를 사용하지 않습니다.
	UiStyle.set_attention(character_select_button, false)


func _add_hero_experience_result(result: Dictionary) -> void:
	body.add_child(MobileChrome.section_label("영웅 경험치"))
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", MobileChrome.surface())
	card.custom_minimum_size.y = 124
	body.add_child(card)
	var margin := UiStyle.make_margin(card, 12)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	margin.add_child(column)
	var level_before := int(result.get("hero_level_before", GameData.get_character_total_level()))
	var level_after := int(result.get("hero_level_after", level_before))
	var xp_before := int(result.get("hero_xp_before", 0))
	var xp_after := int(result.get("hero_xp_after", xp_before))
	var xp_need_before := maxi(1, int(result.get("hero_xp_to_next_before", 1)))
	var xp_need_after := maxi(1, int(result.get("hero_xp_to_next_after", xp_need_before)))
	var earned := maxi(0, int(result.get("hero_xp_earned", 0)))
	var level_ups := maxi(0, int(result.get("hero_level_ups", 0)))
	var result_hero_id := str(result.get("hero_id", GameData.get_leader_id()))
	var survival_level_before := int(result.get("survival_level_before", 1))
	var survival_level_after := maxi(survival_level_before, int(result.get("survival_level", survival_level_before)))
	var actual_level_after := GameData.get_character_total_level(result_hero_id)
	level_after = maxi(level_after, actual_level_after)
	var level_label := UiStyle.make_label("영웅 레벨  Lv.%d  →  Lv.%d" % [level_before, level_after], 16, UiStyle.IVORY)
	level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var contribution := int(result.get("hero_xp_contribution", earned))
	var clear_bonus := int(result.get("hero_xp_clear_bonus", 0))
	var earned_text := "+%d EXP  ·  기여 %d" % [earned, contribution]
	if clear_bonus > 0:
		earned_text += " + 클리어 보너스 %d" % clear_bonus
	var earned_label := UiStyle.make_label(earned_text, 14, UiStyle.GOLD_BRIGHT)
	var header := HBoxContainer.new()
	header.add_child(level_label)
	header.add_child(earned_label)
	column.add_child(header)
	var stage_level_label := UiStyle.make_label(
		"스테이지 레벨  Lv.%d  →  Lv.%d" % [survival_level_before, survival_level_after],
		13, UiStyle.MUTED)
	column.add_child(stage_level_label)
	var level_up_badge := UiStyle.make_label("LEVEL UP!", 13, UiStyle.GOLD_BRIGHT)
	level_up_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	level_up_badge.visible = false
	column.add_child(level_up_badge)
	var bar := ProgressBar.new()
	bar.custom_minimum_size.y = 16
	bar.max_value = xp_need_before if level_ups > 0 else xp_need_after
	bar.value = clampi(xp_before, 0, int(bar.max_value))
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background", UiStyle.panel_style(UiStyle.ASPHALT, UiStyle.STEEL_DARK, 1))
	bar.add_theme_stylebox_override("fill", UiStyle.panel_style(UiStyle.AMBER, UiStyle.GOLD_BRIGHT, 1))
	column.add_child(bar)
	var progress_label := UiStyle.make_label("%d / %d EXP" % [xp_before, xp_need_before], 13, UiStyle.MUTED)
	progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	column.add_child(progress_label)
	bar.process_mode = Node.PROCESS_MODE_ALWAYS
	var tween := bar.create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if level_ups > 0:
		tween.tween_property(bar, "value", xp_need_before, 0.38)
		tween.tween_callback(func():
			bar.max_value = xp_need_after
			bar.value = 0
			progress_label.text = "0 / %d EXP" % xp_need_after
			level_up_badge.visible = true
			level_label.add_theme_color_override("font_color", UiStyle.GOLD_BRIGHT)
			var badge_tween := level_up_badge.create_tween()
			badge_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			badge_tween.tween_property(level_up_badge, "modulate:a", 0.35, 0.18)
			badge_tween.tween_property(level_up_badge, "modulate:a", 1.0, 0.18)
		)
		tween.tween_property(bar, "value", clampi(xp_after, 0, xp_need_after), 0.62)
		tween.parallel().tween_method(func(value: float):
			progress_label.text = "%d / %d EXP" % [roundi(value), xp_need_after], 0.0, float(clampi(xp_after, 0, xp_need_after)), 0.62)
	else:
		tween.tween_property(bar, "value", clampi(xp_after, 0, xp_need_after), 0.9)
		tween.parallel().tween_method(func(value: float):
			progress_label.text = "%d / %d EXP" % [roundi(value), xp_need_after], float(clampi(xp_before, 0, xp_need_after)), float(clampi(xp_after, 0, xp_need_after)), 0.9)


func _add_result_character_details(hero_id: String, result: Dictionary) -> void:
	var profile := GameData.get_character_profile(hero_id)
	var stats_after := GameData.get_profile_stat_manager(profile)
	if stats_after == null:
		return
	var before_stats_raw: Variant = result.get("hero_stats_before", {})
	var before_stats: Dictionary = before_stats_raw if before_stats_raw is Dictionary else {}
	var after_stats_raw: Variant = result.get("hero_stats_after", {})
	var after_stats: Dictionary = after_stats_raw if after_stats_raw is Dictionary else {}
	var stats_before := GameData.get_profile_stat_manager(profile)
	for stat_key in StatManager.STAT_KEYS:
		var stat_name := str(stat_key)
		stats_before.set_stat(stat_name, int(before_stats.get(stat_name, stats_after.get_stat(stat_name))))
	body.add_child(MobileChrome.section_label("기본 능력치"))
	body.add_child(UiStyle.make_label("전투 전  →  전투 후", 11, UiStyle.MUTED))
	var stat_grid := GridContainer.new()
	stat_grid.columns = 3
	stat_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stat_grid.add_theme_constant_override("h_separation", 5)
	stat_grid.add_theme_constant_override("v_separation", 5)
	body.add_child(stat_grid)
	var stat_icons := {"STR": "💪", "AGI": "⚡", "VIT": "❤️", "INT": "📘", "DEX": "🎯", "LUK": "🍀"}
	for stat_key in StatManager.STAT_KEYS:
		var stat_name := str(stat_key)
		var before_value := int(before_stats.get(stat_name, stats_before.get_stat(stat_name)))
		var after_value := int(after_stats.get(stat_name, stats_after.get_stat(stat_name)))
		var stat_card := UiStyle.make_button(
			"%s %s\n%d  →  %d" % [str(stat_icons.get(stat_name, "*")), stat_name, before_value, after_value],
			Vector2(0, 54))
		stat_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stat_card.focus_mode = Control.FOCUS_NONE
		UiStyle.skin_button(stat_card, UiStyle.TEXT_SURFACE_DARK, UiStyle.STEEL_DARK, UiStyle.IVORY)
		stat_card.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(13))
		stat_grid.add_child(stat_card)
	var derived := UiStyle.make_label(
		"HP %.0f → %.0f · 공격 %.1f → %.1f · 이속 x%.2f → x%.2f · 치명타 %.1f%% → %.1f%%" % [
			stats_before.max_hp(), stats_after.max_hp(), stats_before.phys_atk(), stats_after.phys_atk(),
			stats_before.move_speed_multiplier(), stats_after.move_speed_multiplier(),
			stats_before.crit_rate(), stats_after.crit_rate()],
		14, UiStyle.MUTED)
	derived.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(derived)

	body.add_child(MobileChrome.section_label("보유 스킬"))
	body.add_child(UiStyle.make_label("전투 전  →  전투 후", 11, UiStyle.MUTED))
	var skill_grid := GridContainer.new()
	skill_grid.columns = 2
	skill_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skill_grid.add_theme_constant_override("h_separation", 5)
	skill_grid.add_theme_constant_override("v_separation", 5)
	body.add_child(skill_grid)
	var class_id := str(profile.get("class_id", hero_id))
	var before_skills_raw: Variant = result.get("hero_skills_before", {})
	var before_skills: Dictionary = before_skills_raw if before_skills_raw is Dictionary else {}
	var after_skills_raw: Variant = result.get("hero_skills_after", {})
	var after_skills: Dictionary = after_skills_raw if after_skills_raw is Dictionary else GameData.get_profile_skill_loadout(hero_id)
	var defaults := CharacterSkillDatabase.get_default_loadout(class_id)
	for slot_key in CharacterSkillDatabase.COMBAT_SLOTS:
		var slot := str(slot_key)
		var before_id := str(before_skills.get(slot, ""))
		var after_id := str(after_skills.get(slot, ""))
		var before_preview_id := before_id if not before_id.is_empty() else (str(defaults.get(slot, "")) if slot in ["d", "f"] else "")
		var after_preview_id := after_id if not after_id.is_empty() else (str(defaults.get(slot, "")) if slot in ["d", "f"] else "")
		var before_skill = _result_skill_for(class_id, before_preview_id)
		var after_skill = _result_skill_for(class_id, after_preview_id)
		var before_name := _result_skill_name(before_skill)
		var after_name := _result_skill_name(after_skill)
		var skill_desc := _result_skill_summary(after_skill)
		var after_locked := after_id.is_empty() and slot in ["d", "f"]
		var transition := "%s (유지)" % after_name if before_name == after_name else "%s → %s" % [before_name, after_name]
		if after_locked:
			skill_desc = "잠금"
		var skill_card := UiStyle.make_button(
			"%s  %s\n%s\n%s" % [slot.to_upper(), after_skill.icon if after_skill != null else "-", transition, skill_desc],
			Vector2(0, 66))
		skill_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		skill_card.focus_mode = Control.FOCUS_NONE
		skill_card.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		UiStyle.skin_button(skill_card, UiStyle.TEXT_SURFACE_DARK if after_skill != null else UiStyle.WOOD, UiStyle.STEEL_DARK, UiStyle.IVORY)
		skill_card.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(12))
		skill_grid.add_child(skill_card)


func _result_skill_name(skill) -> String:
	if skill == null:
		return "비어 있음"
	return skill.display_name if not skill.display_name.is_empty() else skill.reference_name


func _result_skill_summary(skill) -> String:
	if skill == null:
		return "장착된 스킬 없음"
	if skill.cast_type == "passive":
		return "패시브 효과"
	if skill.damage_ratio > 0.0:
		return "계수 ×%.2f" % skill.damage_ratio
	return skill.description if not skill.description.is_empty() else skill.reference_description


func _result_skill_for(class_id: String, skill_id: String):
	if skill_id.is_empty():
		return null
	var character := CharacterRegistry.get_by_id(class_id)
	if character != null:
		for index in range(character.skills.size()):
			var skill = character.skills[index]
			if skill == null:
				continue
			var runtime_id := CharacterSkillDatabase.get_runtime_skill_id(character, skill, index)
			if skill_id in [runtime_id, skill.id, skill.legacy_id]:
				return skill
	return SkillRegistry.get_by_id(skill_id)


func _build_approved_result(result: Dictionary, heading: String) -> void:
	if approved:
		remove_child(approved)
		approved.queue_free()
	approved = REFERENCE_SCREEN.new()
	var screen := approved
	screen.build(self, "result")
	if not (not not (result.get("won", false))):
		screen.solid(Rect2(0, 83, 552, 270), UiStyle.TEXT_SURFACE_DARK)
		var crest := RESULT_CREST.new()
		crest.successful = false
		crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
		screen.page.add_child(crest)
		screen.place(crest, Rect2(83, 106, 386, 214))
		screen.text(Rect2(79, 183, 394, 78), heading, 45, HORIZONTAL_ALIGNMENT_CENTER)
	elif (not not (result.get("returned", false))):
		screen.mask(Rect2(122, 238, 313, 62), Rect2(350, 241, 78, 56))
		screen.text(Rect2(105, 237, 342, 64), heading, 47, HORIZONTAL_ALIGNMENT_CENTER)
	screen.field(Rect2(370, 370, 141, 48), func(): return UiStyle.format_time(float(result.get("time", 0))), 35, HORIZONTAL_ALIGNMENT_RIGHT)
	screen.text(Rect2(65, 370, 260, 48), "생존 시간", 25, HORIZONTAL_ALIGNMENT_LEFT, UiStyle.GOLD_BRIGHT)
	screen.field(Rect2(372, 431, 141, 50), func(): return str(result.get("kills", 0)), 35, HORIZONTAL_ALIGNMENT_RIGHT)
	screen.text(Rect2(65, 431, 260, 50), "처치한 적", 25, HORIZONTAL_ALIGNMENT_LEFT, UiStyle.GOLD_BRIGHT)
	var damage: Dictionary = result.get("damage_by_source", {})
	var total_damage := 0.0
	for amount in damage.values():
		total_damage += float(amount)
	screen.text(Rect2(65, 650, 190, 28), "총 피해량", 20, HORIZONTAL_ALIGNMENT_CENTER, UiStyle.MUTED)
	screen.field(Rect2(87, 684, 169, 51), func(): return "%.0f" % total_damage, 31, HORIZONTAL_ALIGNMENT_CENTER)
	screen.solid(Rect2(301, 590, 171, 141), UiStyle.TEXT_SURFACE)
	screen.text(Rect2(303, 600, 169, 75), "⚔", 53, HORIZONTAL_ALIGNMENT_CENTER, REFERENCE_SCREEN.AMBER)
	screen.text(Rect2(295, 683, 188, 56), "누적 피해 상세", 20, HORIZONTAL_ALIGNMENT_CENTER)
	screen.hit(Rect2(69, 576, 423, 173), "누적 피해 상세", _show_result_details)
	var detail_button := screen.styled_button(Rect2(124, 746, 304, 48), "상세 전투 기록", _show_result_details)
	detail_button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(21))
	screen.hit(Rect2(19, 797, 236, 102), "영웅 선택", GameManager.go_to_character_select)
	screen.hit(Rect2(269, 797, 264, 102), "다시 도전", GameManager.restart)
	_show_approved_summary()


func _show_approved_summary() -> void:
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
	var captions := {"basic": "기본 공격", "card_effect": "카드 효과", "other": "기타"}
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


