extends CanvasLayer

var body: VBoxContainer
var body_scroll: ScrollContainer
var footer_margin: MarginContainer
var legacy_layout: Control
var character_select_button: Button
var retry_button: Button
var retry_info: Label
var retry_refresh_remaining := 0.0
var _waiting_for_retry_ad := false
var _retry_ad_reward_received := false
var _retry_ad_request_id := 0
var _waiting_for_continue_ad := false
var _continue_ad_reward_received := false
var _continue_ad_request_id := 0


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
	body.add_child(MobileChrome.heading(tr("UI_BATTLE_RESULT")))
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
	character_select_button = MobileChrome.screen_secondary_button(tr("UI_SELECT_HERO"), Vector2(0, 52))
	character_select_button.pressed.connect(GameManager.go_to_character_select)
	footer.add_child(character_select_button)
	retry_button = MobileChrome.screen_primary_button(tr("UI_RETRY"), Vector2(0, 52))
	retry_button.pressed.connect(_on_retry_pressed)
	footer.add_child(retry_button)
	GameManager.state_changed.connect(_on_state_changed)
	RewardedAdService.state_changed.connect(_on_rewarded_ad_state_changed)
	RewardedAdService.reward_completed.connect(_on_rewarded_ad_completed)
	RewardedAdService.reward_cancelled.connect(_on_rewarded_ad_cancelled)
	RewardedAdService.request_failed.connect(_on_rewarded_ad_failed)
	LocalizationManager.locale_changed.connect(_on_locale_changed)


func _on_locale_changed(_locale: String) -> void:
	if not is_node_ready():
		return
	if is_instance_valid(character_select_button):
		character_select_button.text = tr("UI_SELECT_HERO")
	if visible and GameManager.awaiting_death_continue:
		if _waiting_for_continue_ad:
			_render_continue_ad_waiting()
		else:
			_show_death_continue_prompt()
	elif visible:
		_render_result(GameData.last_battle_result)


func _process(delta: float) -> void:
	if not visible:
		return
	retry_refresh_remaining -= delta
	if retry_refresh_remaining > 0.0:
		return
	retry_refresh_remaining = 1.0
	_refresh_result_actions()


func _refresh_result_actions() -> void:
	var wallet := GameData.get_play_coin_wallet_info()
	var balance := int(wallet["balance"])
	var cap := int(wallet["cap"])
	var ads_supported := RewardedAdService.supports_rewarded_ads()
	var ad_busy := RewardedAdService.is_busy()
	if balance > 0:
		retry_button.text = tr("UI_RETRY_COIN")
		retry_button.disabled = _waiting_for_retry_ad
	else:
		retry_button.text = (
			tr("UI_AD_IN_PROGRESS")
			if _waiting_for_retry_ad or ad_busy
			else tr("UI_WATCH_AD")
		)
		retry_button.disabled = not ads_supported or _waiting_for_retry_ad or ad_busy
	retry_info.text = tr("UI_RETRY_COINS").format([balance, cap])
	if balance < cap:
		retry_info.text += " · " + tr("UI_NEXT_COIN_IN").format([UiStyle.format_time(float(wallet["seconds_to_next"]))])
	if balance == 0:
		retry_info.text += (
			" · " + tr("UI_PLAY_COIN_PLUS_3")
			if ads_supported
			else " · " + tr("UI_RETRY_AD_UNAVAILABLE")
		)


func _on_retry_pressed() -> void:
	if _waiting_for_retry_ad:
		return
	if GameData.can_enter_dungeon():
		GameManager.restart()
		return
	_request_retry_ad()


func _request_retry_ad() -> void:
	if _waiting_for_retry_ad:
		return
	if RewardedAdService.is_busy():
		UiFeedback.show_error(tr("UI_AD_IN_PROGRESS"))
		return
	if not RewardedAdService.supports_rewarded_ads():
		UiFeedback.show_error(tr("UI_RETRY_AD_UNAVAILABLE"))
		return
	_waiting_for_retry_ad = true
	_retry_ad_reward_received = false
	_retry_ad_request_id = 0
	if not RewardedAdService.request_rewarded_ad("play_coin"):
		if _waiting_for_retry_ad:
			_waiting_for_retry_ad = false
			UiFeedback.show_error(tr("UI_AD_PREPARE_FAILED"))
		_refresh_result_actions()
		return
	_refresh_result_actions()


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
		if GameManager.awaiting_death_continue:
			if _waiting_for_continue_ad:
				_render_continue_ad_waiting()
			else:
				_show_death_continue_prompt()
			return
		if is_instance_valid(body_scroll):
			body_scroll.scroll_vertical = 0
		_render_result(GameData.last_battle_result)
		if is_instance_valid(body_scroll):
			body_scroll.set_deferred("scroll_vertical", 0)
		UiStyle.polish_screen_in(legacy_layout)

func _show_death_continue_prompt() -> void:
	legacy_layout.hide()
	var wallet := GameData.get_play_coin_wallet_info()
	var has_coin := int(wallet["balance"]) > 0
	var can_watch_ad := RewardedAdService.supports_rewarded_ads()
	var title := tr("UI_CONTINUE_AFTER_DEATH")
	var body := tr("UI_CONTINUE_DEATH_COIN_PROMPT")
	if not has_coin:
		body = tr("UI_CONTINUE_DEATH_AD_PROMPT") if can_watch_ad else tr("UI_CONTINUE_AD_UNAVAILABLE")
	var accept_text := tr("UI_CONTINUE_WITH_COIN") if has_coin else tr("UI_WATCH_AD")
	UiFeedback.confirm_with_buttons(
		title,
		body,
		accept_text,
		tr("UI_NO"),
		_on_continue_accepted,
		GameManager.finalize_game_over,
		not has_coin and not can_watch_ad
	)

func _on_continue_accepted() -> void:
	var wallet := GameData.get_play_coin_wallet_info()
	if int(wallet["balance"]) > 0:
		if GameManager.continue_after_death(true):
			return
		UiFeedback.show_error(tr("UI_CONTINUE_FAILED"))
		_show_death_continue_prompt()
		return
	_request_continue_ad()

func _request_continue_ad() -> void:
	if RewardedAdService.is_busy():
		UiFeedback.show_error(tr("UI_AD_IN_PROGRESS"))
		_show_death_continue_prompt()
		return
	_waiting_for_continue_ad = true
	_continue_ad_reward_received = false
	_continue_ad_request_id = 0
	if not RewardedAdService.request_rewarded_ad(GameData.REWARDED_AD_BATTLE_CONTINUE):
		if _waiting_for_continue_ad:
			_waiting_for_continue_ad = false
			UiFeedback.show_error(tr("UI_AD_PREPARE_FAILED"))
			GameManager.finalize_game_over()
		return
	_render_continue_ad_waiting()

func _on_rewarded_ad_completed(reward_type: String, request_id: int) -> void:
	if _waiting_for_continue_ad and reward_type == GameData.REWARDED_AD_BATTLE_CONTINUE:
		_continue_ad_reward_received = true
		_continue_ad_request_id = request_id
		_finish_continue_after_ad_if_closed()
	elif _waiting_for_retry_ad and reward_type == "play_coin":
		_retry_ad_reward_received = true
		_retry_ad_request_id = request_id
		_finish_retry_after_ad_if_closed()

func _on_rewarded_ad_state_changed(_state: String) -> void:
	_finish_continue_after_ad_if_closed()
	_finish_retry_after_ad_if_closed()
	if visible:
		_refresh_result_actions()

func _finish_continue_after_ad_if_closed() -> void:
	if not _waiting_for_continue_ad or not _continue_ad_reward_received or RewardedAdService.is_busy():
		return
	_waiting_for_continue_ad = false
	_continue_ad_reward_received = false
	var request_id := _continue_ad_request_id
	_continue_ad_request_id = 0
	if not GameData.grant_rewarded_ad_reward(GameData.REWARDED_AD_BATTLE_CONTINUE, request_id):
		UiFeedback.show_error(tr("UI_AD_REWARD_SAVE_FAILED"))
		GameManager.finalize_game_over()
		return
	if not GameManager.continue_after_death(false):
		UiFeedback.show_error(tr("UI_CONTINUE_FAILED"))
		GameManager.finalize_game_over()

func _finish_retry_after_ad_if_closed() -> void:
	if not _waiting_for_retry_ad or not _retry_ad_reward_received or RewardedAdService.is_busy():
		return
	_waiting_for_retry_ad = false
	_retry_ad_reward_received = false
	var request_id := _retry_ad_request_id
	_retry_ad_request_id = 0
	if not GameData.grant_rewarded_ad_reward("play_coin", request_id):
		UiFeedback.show_error(tr("UI_AD_REWARD_SAVE_FAILED"))
		_refresh_result_actions()
		return
	_refresh_result_actions()
	GameManager.restart()

func _on_rewarded_ad_cancelled(_request_id: int) -> void:
	if _waiting_for_retry_ad:
		_waiting_for_retry_ad = false
		_retry_ad_reward_received = false
		_retry_ad_request_id = 0
		UiFeedback.show_error(tr("UI_AD_NOT_COMPLETED"))
		_refresh_result_actions()
		return
	if not _waiting_for_continue_ad:
		return
	_waiting_for_continue_ad = false
	_continue_ad_reward_received = false
	_continue_ad_request_id = 0
	UiFeedback.show_error(tr("UI_AD_NOT_COMPLETED"))
	GameManager.finalize_game_over()

func _on_rewarded_ad_failed(message: String) -> void:
	if _waiting_for_retry_ad:
		_waiting_for_retry_ad = false
		_retry_ad_reward_received = false
		_retry_ad_request_id = 0
		UiFeedback.show_error(message)
		_refresh_result_actions()
		return
	if not _waiting_for_continue_ad:
		return
	_waiting_for_continue_ad = false
	_continue_ad_reward_received = false
	_continue_ad_request_id = 0
	UiFeedback.show_error(message)
	GameManager.finalize_game_over()

func _render_continue_ad_waiting() -> void:
	legacy_layout.show()
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	body.add_child(MobileChrome.heading(tr("UI_CONTINUE_AFTER_DEATH")))
	var status := UiStyle.make_label(tr("UI_AD_PREPARING"), 15, UiStyle.MUTED)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(status)
	footer_margin.hide()


func _render_result(result: Dictionary) -> void:
	legacy_layout.show()
	footer_margin.show()
	_refresh_result_actions()
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	var won := bool(result.get("won", false))
	var heading := tr("UI_SURVIVAL_FAILED")
	if won:
		heading = tr("UI_SURVIVAL_RETURNED") if result.get("returned", false) else tr("UI_SURVIVAL_SUCCESS")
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
	UiStyle.metric_card(rewards, tr("UI_GOLD_EARNED"), String.num_int64(int(result.get("gold_earned", 0))))
	UiStyle.metric_card(rewards, tr("UI_HERO_EXP"), String.num_int64(int(result.get("hero_xp_earned", 0))))
	body.add_child(rewards)
	body.add_child(MobileChrome.section_label(tr("UI_BATTLE_RECORD")))
	var metrics := HBoxContainer.new()
	metrics.add_theme_constant_override("separation", 8)
	var time_record := bool(result.get("new_best_time", false)) or bool(result.get("new_stage_record", false))
	var time_caption := tr("UI_SURVIVAL_TIME_RECORD") if time_record else tr("UI_SURVIVAL_TIME")
	var level_caption := tr("UI_BATTLE_LEVEL_RECORD") if result.get("new_best_level", false) else tr("UI_BATTLE_LEVEL")
	UiStyle.metric_card(metrics, time_caption, UiStyle.format_time(float(result.get("time", 0))))
	UiStyle.metric_card(metrics, tr("UI_KILL_COUNT"), str(result.get("kills", 0)))
	UiStyle.metric_card(metrics, level_caption, str(result.get("survival_level", 1)))
	body.add_child(metrics)
	_add_damage_record(result.get("damage_by_source", {}))
	_add_hero_experience_result(body, result)
	_add_result_character_details(body, hero_id, result)
	legacy_layout.show()


func _add_hero_experience_result(target: Control, result: Dictionary) -> void:
	target.add_child(MobileChrome.section_label(tr("UI_HERO_EXPERIENCE")))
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
	var level_label := UiStyle.make_label(tr("UI_HERO_LEVEL_CHANGE").format([level_before, level_after]), 16, UiStyle.IVORY)
	level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var contribution := int(result.get("hero_xp_contribution", earned))
	var clear_bonus := int(result.get("hero_xp_clear_bonus", 0))
	var earned_text := tr("UI_EXP_CONTRIBUTION").format([earned, contribution])
	if clear_bonus > 0:
		earned_text += " · " + tr("UI_CLEAR_BONUS").format([clear_bonus])
	var earned_label := UiStyle.make_label(earned_text, 14, UiStyle.GOLD_BRIGHT)
	var header := HBoxContainer.new()
	header.add_child(level_label)
	header.add_child(earned_label)
	column.add_child(header)
	var stage_level_label := UiStyle.make_label(
		tr("UI_STAGE_LEVEL_CHANGE").format([survival_level_before, survival_level_after]),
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
	target.add_child(MobileChrome.section_label(tr("UI_BASE_STATS")))
	target.add_child(UiStyle.make_label(tr("UI_BEFORE_AFTER_BATTLE"), 11, UiStyle.MUTED))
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
		tr("UI_DERIVED_STATS_CHANGE").format([
			stats_before.max_hp(), stats_after.max_hp(), stats_before.phys_atk(), stats_after.phys_atk(),
			stats_before.move_speed_multiplier(), stats_after.move_speed_multiplier(),
			stats_before.crit_rate(), stats_after.crit_rate()]),
		14, UiStyle.MUTED)
	derived.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	target.add_child(derived)


func _add_damage_record(damage: Dictionary) -> void:
	body.add_child(MobileChrome.section_label(tr("UI_DAMAGE_TOTAL")))
	var total := 0.0
	for amount in damage.values():
		total += float(amount)
	_stat_row(body, tr("UI_TOTAL_DAMAGE"), String.num_int64(roundi(total)))
	var captions := {"basic": tr("UI_BASIC_ATTACK"), "card_effect": tr("UI_CARD_EFFECT"), "other": tr("UI_OTHER")}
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


