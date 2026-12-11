extends CanvasLayer

var body: VBoxContainer
var body_scroll: ScrollContainer
var footer_margin: MarginContainer
var legacy_layout: Control
var character_select_button: Button
var growth_button: Button
var retry_button: Button
var retry_info: Label
var retry_refresh_remaining := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	$ColorRect.hide()
	var chrome_root := MobileChrome.mount(self)
	legacy_layout = chrome_root
	var column := MobileChrome.column_of(chrome_root)
	body = MobileChrome.add_body(column, true, self)
	var body_margin := body.get_parent() as MarginContainer
	if body_margin != null:
		body_scroll = body_margin.get_parent() as ScrollContainer
	body.add_child(MobileChrome.heading("전투 결과"))
	footer_margin = MarginContainer.new()
	column.add_child(footer_margin)
	_fit_footer_margin()
	get_viewport().size_changed.connect(_on_viewport_resized)
	var actions := VBoxContainer.new()
	actions.add_theme_constant_override("separation", 6)
	footer_margin.add_child(actions)
	retry_info = UiStyle.make_label("", 13, UiStyle.IVORY)
	retry_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	retry_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	actions.add_child(retry_info)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 6)
	actions.add_child(footer)
	character_select_button = MobileChrome.screen_secondary_button("영웅 선택", Vector2(0, 52))
	character_select_button.pressed.connect(GameManager.go_to_character_select)
	footer.add_child(character_select_button)
	growth_button = MobileChrome.screen_secondary_button("영웅 강화", Vector2(0, 52))
	growth_button.pressed.connect(func(): GameManager.go_to_growth("result"))
	footer.add_child(growth_button)
	retry_button = MobileChrome.screen_primary_button("다시 도전", Vector2(0, 52))
	retry_button.pressed.connect(GameManager.restart)
	footer.add_child(retry_button)
	GameManager.state_changed.connect(_on_state_changed)


func _process(delta: float) -> void:
	if not visible:
		return
	retry_refresh_remaining -= delta
	if retry_refresh_remaining > 0.0:
		return
	retry_refresh_remaining = 1.0
	_refresh_result_actions()


func _refresh_result_actions() -> void:
	MobileChrome.update_hero_growth_attention(growth_button, GameData.get_leader_id())
	var wallet := GameData.get_play_coin_wallet_info()
	var balance := int(wallet["balance"])
	var cap := int(wallet["cap"])
	var free_retry := GameManager.is_intro_retry_free()
	retry_button.text = "무료 재도전" if free_retry else "다시 도전"
	retry_button.disabled = not free_retry and balance == 0
	retry_info.text = "플레이 코인 %d/%d" % [balance, cap]
	if not free_retry:
		retry_info.text += " · 비용 1개"
	if balance < cap:
		retry_info.text += " · 다음 코인 %s" % UiStyle.format_time(float(wallet["seconds_to_next"]))


func _result_state() -> int:
	return GameManager.GameState.GAME_OVER


func _on_viewport_resized() -> void:
	_fit_footer_margin()
	if visible and is_instance_valid(body_scroll):
		body_scroll.scroll_vertical = 0


func _fit_footer_margin() -> void:
	if not is_instance_valid(footer_margin):
		return
	var safe := UiStyle.safe_insets(get_viewport())
	footer_margin.add_theme_constant_override("margin_left", 14 + ceili(safe.x))
	footer_margin.add_theme_constant_override("margin_right", 14 + ceili(safe.z))
	footer_margin.add_theme_constant_override("margin_top", 6)
	footer_margin.add_theme_constant_override("margin_bottom", 10 + ceili(safe.w))


func _on_state_changed(state: int) -> void:
	visible = state == _result_state()
	if visible:
		retry_refresh_remaining = 0.0
		if is_instance_valid(body_scroll):
			body_scroll.scroll_vertical = 0
		_render_result(GameData.last_battle_result)
		if is_instance_valid(body_scroll):
			body_scroll.set_deferred("scroll_vertical", 0)
		UiStyle.polish_screen_in(legacy_layout)


func _render_result(result: Dictionary) -> void:
	_refresh_result_actions()
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	var won := bool(result.get("won", false))
	var heading := "생존 실패"
	if won:
		heading = "생존 귀환" if result.get("returned", false) else "생존 성공"
	var title := MobileChrome.heading(heading)
	title.add_theme_color_override("font_color", UiStyle.GOLD_BRIGHT if won else UiStyle.DANGER_EDGE)
	body.add_child(title)
	var hero_id := str(result.get("hero_id", GameData.get_leader_id()))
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
	var rewards := HBoxContainer.new()
	rewards.add_theme_constant_override("separation", 8)
	UiStyle.metric_card(rewards, "획득 골드", String.num_int64(int(result.get("gold_earned", 0))))
	UiStyle.metric_card(rewards, "영웅 EXP", String.num_int64(int(result.get("hero_xp_earned", 0))))
	body.add_child(rewards)
	body.add_child(MobileChrome.section_label("전투 기록"))
	var metrics := HBoxContainer.new()
	metrics.add_theme_constant_override("separation", 8)
	var time_record := bool(result.get("new_best_time", false)) or bool(result.get("new_stage_record", false))
	var time_caption := "생존 시간 · 신기록" if time_record else "생존 시간"
	var level_caption := "전투 레벨 · 신기록" if result.get("new_best_level", false) else "전투 레벨"
	UiStyle.metric_card(metrics, time_caption, UiStyle.format_time(float(result.get("time", 0))))
	UiStyle.metric_card(metrics, "처치 수", str(result.get("kills", 0)))
	UiStyle.metric_card(metrics, level_caption, str(result.get("survival_level", 1)))
	body.add_child(metrics)
	_add_damage_record(result.get("damage_by_source", {}))
	_add_hero_experience_result(body, result)
	_add_result_character_details(body, hero_id, result)
	legacy_layout.show()


func _add_hero_experience_result(target: Control, result: Dictionary) -> void:
	target.add_child(MobileChrome.section_label("영웅 경험치"))
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", MobileChrome.surface())
	card.custom_minimum_size.y = 124
	target.add_child(card)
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


func _add_result_character_details(target: Control, hero_id: String, result: Dictionary) -> void:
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
	target.add_child(MobileChrome.section_label("기본 능력치"))
	target.add_child(UiStyle.make_label("전투 전  →  전투 후", 11, UiStyle.MUTED))
	var stat_grid := GridContainer.new()
	stat_grid.columns = 3
	stat_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stat_grid.add_theme_constant_override("h_separation", 5)
	stat_grid.add_theme_constant_override("v_separation", 5)
	target.add_child(stat_grid)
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
	target.add_child(derived)


func _add_damage_record(damage: Dictionary) -> void:
	body.add_child(MobileChrome.section_label("누적 피해"))
	var total := 0.0
	for amount in damage.values():
		total += float(amount)
	_stat_row(body, "총 피해량", String.num_int64(roundi(total)))
	var captions := {"basic": "기본 공격", "card_effect": "카드 효과", "other": "기타"}
	var sources := damage.keys()
	sources.sort_custom(func(a, b): return float(damage[a]) > float(damage[b]))
	for source in sources:
		var amount := float(damage[source])
		if amount > 0.0:
			var source_id := str(source)
			var meta: Dictionary = GameData.skill_meta.get(source_id, {})
			var caption := str(captions.get(source_id, meta.get("name", source_id)))
			_stat_row(body, caption, "%s · %.1f%%" % [String.num_int64(roundi(amount)), amount * 100.0 / maxf(total, 0.001)])


func _stat_row(parent: Control, caption: String, value: String) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 34
	parent.add_child(row)
	var label := UiStyle.make_label(caption, 20, UiStyle.MUTED)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(label)
	row.add_child(UiStyle.make_label(value, 22))


