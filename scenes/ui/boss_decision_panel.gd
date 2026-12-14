extends CanvasLayer

var _scrim: ColorRect
var _panel: PanelContainer
var _emblem: Label
var _title: Label
var _subtitle: Label
var _streak_value: Label
var _multiplier_value: Label
var _interval_value: Label
var _gold_value: Label
var _return_button: Button
var _continue_button: Button
var _continue_hint: Label
var _busy := false
var _intro_tweens: Array[Tween] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build_ui()
	GameManager.state_changed.connect(_on_state_changed)
	LocalizationManager.locale_changed.connect(_on_locale_changed)
	get_viewport().size_changed.connect(_layout)
	_layout()
	if GameManager.current_state == GameManager.GameState.BOSS_DECISION:
		_show_decision()

func _build_ui() -> void:
	_scrim = ColorRect.new()
	_scrim.name = "Scrim"
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim.color = UiStyle.SCRIM
	_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_scrim)
	var center := CenterContainer.new()
	center.name = "CenterContainer"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_panel = PanelContainer.new()
	_panel.name = "DecisionPanel"
	_panel.add_theme_stylebox_override("panel", UiStyle.modal_panel_style(UiStyle.GOLD, Vector2(12, 12)))
	_panel.custom_minimum_size = Vector2(0, 0)
	center.add_child(_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	_panel.add_child(margin)
	var content := VBoxContainer.new()
	content.name = "Content"
	content.add_theme_constant_override("separation", 8)
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(content)
	_emblem = UiStyle.make_label("👑", 64, UiStyle.GOLD_BRIGHT)
	_emblem.custom_minimum_size = Vector2(0, 68)
	_emblem.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(_emblem)
	var caption := UiStyle.make_label(tr("UI_BOSS_DOWN"), 13, UiStyle.MUTED)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(caption)
	_title = UiStyle.make_label(tr("UI_BOSS_DEFEATED_EXCLAIM"), 32, UiStyle.GOLD_BRIGHT)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(32))
	UiStyle.ink_outline(_title, 4)
	content.add_child(_title)
	_subtitle = UiStyle.make_label(tr("UI_BOSS_STREAK_NEXT_REWARD"), 17, UiStyle.IVORY)
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(_subtitle)
	content.add_child(HSeparator.new())
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 8)
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(stats)
	_streak_value = _make_stat(stats, tr("UI_BOSS_STREAK"))
	_multiplier_value = _make_stat(stats, tr("UI_NEXT_REWARD"))
	_interval_value = _make_stat(stats, tr("UI_NEXT_BOSS"))
	content.add_child(HSeparator.new())
	var gold_row := HBoxContainer.new()
	gold_row.alignment = BoxContainer.ALIGNMENT_CENTER
	gold_row.add_theme_constant_override("separation", 6)
	content.add_child(gold_row)
	gold_row.add_child(UiStyle.make_label(tr("UI_GOLD_SECURED_ON_RETURN"), 16, UiStyle.IVORY))
	_gold_value = UiStyle.make_label("🪙 0", 19, UiStyle.GOLD_BRIGHT)
	gold_row.add_child(_gold_value)
	content.add_child(HSeparator.new())
	_return_button = UiStyle.make_button(tr("UI_RETURN_WITH_LOOT"), Vector2(0, 52))
	_return_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_return_button.pressed.connect(_on_return_pressed)
	content.add_child(_return_button)
	_continue_button = UiStyle.make_button(tr("UI_CONTINUE_CHALLENGE"), Vector2(0, 56))
	_continue_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MobileChrome.style_screen_primary_action(_continue_button)
	_continue_button.pressed.connect(_on_continue_pressed)
	content.add_child(_continue_button)
	_continue_hint = UiStyle.make_label(tr("UI_BOSS_CONTINUE_HINT"), 11, UiStyle.MUTED)
	_continue_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_continue_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_continue_hint)


func _on_locale_changed(_locale: String) -> void:
	if not is_node_ready():
		return
	_title.text = tr("UI_BOSS_DEFEATED_EXCLAIM")
	_subtitle.text = tr("UI_BOSS_STREAK_NEXT_REWARD")
	_continue_hint.text = tr("UI_BOSS_CONTINUE_HINT")
	_return_button.text = tr("UI_RETURN_WITH_LOOT")
	_continue_button.text = tr("UI_CONTINUE_CHALLENGE")
	if visible:
		_refresh_decision_text()

func _make_stat(parent: HBoxContainer, caption: String) -> Label:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 2)
	parent.add_child(box)
	var label := UiStyle.make_label(caption, 12, UiStyle.MUTED)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(label)
	var value := UiStyle.make_label("—", 16, UiStyle.GOLD_BRIGHT)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(value)
	return value

func _layout() -> void:
	if not is_instance_valid(_panel):
		return
	var safe := UiStyle.safe_insets(get_viewport())
	var size := get_viewport().get_visible_rect().size
	_panel.custom_minimum_size.x = minf(560.0, size.x - safe.x - safe.z - 28.0)

func _on_state_changed(state: int) -> void:
	if state == GameManager.GameState.BOSS_DECISION:
		_show_decision()
	else:
		_busy = false
		visible = false

func _show_decision() -> void:
	_busy = false
	_refresh_decision_text()
	_return_button.disabled = false
	_continue_button.disabled = false
	visible = true
	_panel.scale = Vector2(0.92, 0.92)
	_panel.modulate.a = 0.0
	_scrim.modulate.a = 0.0
	for tween in _intro_tweens:
		if is_instance_valid(tween) and tween.is_running():
			tween.kill()
	_intro_tweens.clear()
	var popup_tween := create_tween()
	popup_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	popup_tween.set_parallel(true)
	popup_tween.tween_property(_panel, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	popup_tween.tween_property(_panel, "modulate:a", 1.0, 0.2)
	popup_tween.tween_property(_scrim, "modulate:a", 1.0, 0.2)
	_intro_tweens.append(popup_tween)
	_emblem.scale = Vector2(0.6, 0.6)
	_emblem.pivot_offset = Vector2(32, 32)
	var emblem_tween := create_tween()
	emblem_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	emblem_tween.tween_property(_emblem, "scale", Vector2.ONE, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_intro_tweens.append(emblem_tween)
	UiStyle.polish_popup_in(_panel, _scrim)
	GameAudio.play_boss_defeat_feedback()
	_animate_multiplier(GameManager.boss_reward_multiplier)


func _refresh_decision_text() -> void:
	var streak := GameManager.boss_defeated_count
	var multiplier := GameManager.boss_reward_multiplier
	var stage_info: Dictionary = GameData.stages.get(GameData.current_selected_stage_id, {})
	var interval := float(stage_info.get("boss_interval", 60.0))
	_streak_value.text = tr("UI_TIMES_COUNT").format([streak])
	_multiplier_value.text = "×%.1f" % multiplier
	_interval_value.text = tr("UI_SECONDS_FORMAT").format([UiStyle.format_time(interval)])
	_gold_value.text = "🪙 %s" % _format_gold(GameManager.dungeon_gold)
	_subtitle.text = tr("UI_BOSS_STREAK_MULTIPLIER").format([streak, multiplier])
	_continue_hint.text = tr("UI_NEXT_BOSS_MULTIPLIER").format([UiStyle.format_time(interval), multiplier])

func _animate_multiplier(target: float) -> void:
	var count_tween := create_tween()
	count_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	count_tween.tween_method(_set_multiplier_count, 1.0, target, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	count_tween.parallel().tween_property(_multiplier_value, "scale", Vector2(1.16, 1.16), 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	count_tween.tween_property(_multiplier_value, "scale", Vector2.ONE, 0.20)
	_intro_tweens.append(count_tween)

func _set_multiplier_count(value: float) -> void:
	_multiplier_value.text = "×%.1f" % value

func _format_gold(value: int) -> String:
	var digits := str(maxi(0, value))
	var output := ""
	for index in range(digits.length()):
		if index > 0 and (digits.length() - index) % 3 == 0:
			output += ","
		output += digits[index]
	return output

func _on_continue_pressed() -> void:
	if _busy or GameManager.current_state != GameManager.GameState.BOSS_DECISION:
		return
	_busy = true
	_set_buttons_disabled(true)
	GameManager.continue_boss_chain()

func _on_return_pressed() -> void:
	if _busy or GameManager.current_state != GameManager.GameState.BOSS_DECISION:
		return
	_busy = true
	_set_buttons_disabled(true)
	GameManager.decline_boss_chain()

func _set_buttons_disabled(disabled: bool) -> void:
	_return_button.disabled = disabled
	_continue_button.disabled = disabled
