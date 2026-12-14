extends CanvasLayer

signal closed()

var current_stage_id := ""
var stage_preview: SubViewportContainer
var stage_preview_root: Node3D
var stage_name: Label
var chapter: Label
var record: Label
var briefing: PanelContainer
var objective: Label
var enemies: Label
var rewards: Label
var start_button: Button
var hero_container: Control
var legacy_frame: PanelContainer
var wallet_label: Label
var chrome_root: Control
var chrome_wallet: HBoxContainer
var stage_buttons: Dictionary = {}
var play_coin_label: Label
var action_margin: MarginContainer
var growth_button: Button
var _wallet_refresh_elapsed := 0.0
var standalone_mode := false
var _awaiting_rewarded_ad := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	standalone_mode = get_tree().current_scene == self
	if standalone_mode:
		_build_standalone_layout()
	else:
		_build_legacy_layout()
	GameData.play_coin_wallet_changed.connect(_refresh_play_coin_panel)
	GameData.play_coin_wallet_changed.connect(_refresh_wallet)
	GameData.data_updated.connect(_refresh_growth_attention)
	GameData.currency_changed.connect(_on_currency_changed)
	RewardedAdService.state_changed.connect(_on_rewarded_ad_state_changed)
	RewardedAdService.reward_completed.connect(_on_rewarded_ad_completed)
	RewardedAdService.reward_cancelled.connect(_on_rewarded_ad_cancelled)
	RewardedAdService.request_failed.connect(_on_rewarded_ad_failed)
	LocalizationManager.locale_changed.connect(_on_locale_changed)
	get_viewport().size_changed.connect(_fit_layout)
	_fit_layout()
	_fit_art_slot.call_deferred()
	if standalone_mode:
		call_deferred("open")

func _process(delta: float) -> void:
	if not visible:
		return
	_wallet_refresh_elapsed += delta
	if _wallet_refresh_elapsed >= 1.0:
		_wallet_refresh_elapsed = 0.0
		_refresh_play_coin_panel()


func _on_locale_changed(_locale: String) -> void:
	if not is_node_ready():
		return
	_select_stage(current_stage_id if not current_stage_id.is_empty() else GameData.current_selected_stage_id)
	_refresh_play_coin_panel()


func _build_legacy_layout() -> void:
	$Backdrop.color = UiStyle.SCRIM
	var layout := UiStyle.dialog_layout(self, "")
	var frame := layout.get_parent().get_parent() as PanelContainer
	legacy_frame = frame
	frame.clip_contents = true
	var header := HBoxContainer.new()
	layout.add_child(header)
	var heading := UiStyle.notice_board()
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	heading.add_child(UiStyle.make_title(tr("UI_DUNGEON_SELECT"), 31))
	var close_button := UiStyle.make_button("×", Vector2(56, 62))
	close_button.tooltip_text = tr("UI_CLOSE")
	close_button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(28))
	close_button.pressed.connect(close)
	header.add_child(close_button)
	UiStyle.divider(layout)
	wallet_label = UiStyle.make_label("", 16, UiStyle.GOLD_BRIGHT)
	wallet_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	layout.add_child(wallet_label)

	var selector := VBoxContainer.new()
	selector.add_theme_constant_override("separation", 5)
	selector.custom_minimum_size.y = 46
	layout.add_child(selector)
	var chapter_tab := UiStyle.make_button(tr("UI_CHAPTER_GRASSLAND"), Vector2(0, 42), true)
	chapter_tab.disabled = true
	chapter_tab.focus_mode = Control.FOCUS_NONE
	selector.add_child(chapter_tab)
	_build_stage_selector(selector, false)

	var hero := Control.new()
	hero_container = hero
	hero.custom_minimum_size.y = clampf(get_viewport().get_visible_rect().size.y * 0.28, 210, 460)
	hero.clip_contents = true
	hero.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(hero)
	_build_stage_preview(hero)
	hero.resized.connect(_fit_art_slot)
	var shade := TextureRect.new()
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(UiStyle.ASPHALT, 0.0), UiStyle.ASPHALT])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0, 0.48)
	texture.fill_to = Vector2(0, 1)
	shade.texture = texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hero.add_child(shade)
	var caption := VBoxContainer.new()
	caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	caption.offset_left = 18
	caption.offset_right = -18
	caption.offset_bottom = -16
	caption.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hero.add_child(caption)
	chapter = UiStyle.make_label("", 17, UiStyle.GOLD_BRIGHT)
	chapter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiStyle.ink_outline(chapter)
	caption.add_child(chapter)
	stage_name = UiStyle.make_title("", 36)
	stage_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiStyle.ink_outline(stage_name, 6)
	stage_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.add_child(stage_name)
	briefing = PanelContainer.new()
	briefing.add_theme_stylebox_override("panel", UiStyle.art_panel())
	layout.add_child(briefing)
	var report := VBoxContainer.new()
	report.add_theme_constant_override("separation", 6)
	briefing.add_child(report)
	report.add_child(MobileChrome.section_label(tr("UI_ENTRY_OBJECTIVE_REWARDS")))
	objective = _briefing_row(report, tr("UI_OBJECTIVE"))
	enemies = _briefing_row(report, tr("UI_ENEMIES"))
	rewards = _briefing_row(report, tr("UI_REWARDS"))
	record = _briefing_row(report, tr("UI_BEST_RECORD"))
	start_button = UiStyle.make_button(tr("UI_ENTER_DUNGEON"), Vector2(280, 58), true)
	MobileChrome.style_screen_primary_action(start_button)
	start_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(21))
	start_button.pressed.connect(_on_start_battle_pressed)
	_build_play_coin_controls(layout)


func _build_standalone_layout() -> void:
	chrome_root = MobileChrome.mount(self)
	var column := MobileChrome.column_of(chrome_root)
	var hud := MobileChrome.add_hud(column, tr("UI_BACK"), close)
	chrome_wallet = MobileChrome.wallet_in(hud)
	MobileChrome.style_large_hud(hud)
	var body := MobileChrome.add_body(column)
	var body_margin := body.get_parent() as MarginContainer
	if body_margin != null:
		body_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var tabs_frame := PanelContainer.new()
	tabs_frame.add_theme_stylebox_override("panel", MobileChrome.surface())
	body.add_child(tabs_frame)
	var tabs_column := VBoxContainer.new()
	tabs_column.add_theme_constant_override("separation", 4)
	tabs_frame.add_child(tabs_column)
	var chapter_tab := MobileChrome.filter_chip(tr("UI_CHAPTER_GRASSLAND"), true)
	chapter_tab.disabled = true
	chapter_tab.focus_mode = Control.FOCUS_NONE
	tabs_column.add_child(chapter_tab)
	_build_stage_selector(tabs_column, true)

	var art_frame := PanelContainer.new()
	art_frame.add_theme_stylebox_override("panel", MobileChrome.surface())
	art_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(art_frame)
	hero_container = Control.new()
	hero_container.clip_contents = true
	hero_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	art_frame.add_child(hero_container)
	_build_stage_preview(hero_container)
	hero_container.resized.connect(_fit_art_slot)
	var shade := TextureRect.new()
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(UiStyle.ASPHALT, 0.0), UiStyle.ASPHALT])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0, 0.48)
	texture.fill_to = Vector2(0, 1)
	shade.texture = texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hero_container.add_child(shade)
	var caption := VBoxContainer.new()
	caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	caption.offset_left = 18
	caption.offset_right = -18
	caption.offset_bottom = -16
	caption.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hero_container.add_child(caption)
	chapter = UiStyle.make_label("", 15, UiStyle.GOLD_BRIGHT)
	chapter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiStyle.ink_outline(chapter)
	caption.add_child(chapter)
	stage_name = UiStyle.make_label("", 27, UiStyle.IVORY)
	stage_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stage_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiStyle.ink_outline(stage_name, 6)
	caption.add_child(stage_name)
	briefing = PanelContainer.new()
	briefing.add_theme_stylebox_override("panel", MobileChrome.surface())
	body.add_child(briefing)
	var report := VBoxContainer.new()
	report.add_theme_constant_override("separation", 6)
	briefing.add_child(report)
	objective = _briefing_row(report, tr("UI_OBJECTIVE"))
	enemies = _briefing_row(report, tr("UI_ENEMIES"))
	rewards = _briefing_row(report, tr("UI_REWARDS"))
	record = _briefing_row(report, tr("UI_BEST_RECORD"))

	action_margin = MarginContainer.new()
	column.add_child(action_margin)
	growth_button = MobileChrome.screen_secondary_button(tr("UI_HERO_GROWTH"), Vector2(0, 52))
	growth_button.pressed.connect(_on_growth_pressed)
	start_button = MobileChrome.screen_primary_button(tr("UI_ENTER_DUNGEON"), Vector2(0, 52))
	start_button.pressed.connect(_on_start_battle_pressed)
	_build_play_coin_controls(action_margin)


func _on_growth_pressed() -> void:
	get_tree().paused = false
	GameManager.go_to_growth("deploy")


func _briefing_row(parent: Control, caption: String) -> Label:
	if parent.get_child_count() > 0:
		UiStyle.divider(parent)
	var compact := get_viewport().get_visible_rect().size.x < 600.0
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	var title := UiStyle.make_label(caption, 16 if compact else 19, UiStyle.MUTED)
	title.custom_minimum_size.x = 76 if compact else 94
	row.add_child(title)
	var label := UiStyle.make_label("", 18 if compact else 20, UiStyle.IVORY)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(label)
	return label


func _fit_layout() -> void:
	if action_margin != null:
		var safe := UiStyle.safe_insets(get_viewport())
		action_margin.add_theme_constant_override("margin_left", 14 + ceili(safe.x))
		action_margin.add_theme_constant_override("margin_right", 14 + ceili(safe.z))
		action_margin.add_theme_constant_override("margin_top", 6)
		action_margin.add_theme_constant_override("margin_bottom", 10 + ceili(safe.w))
	if hero_container == null:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var compact := viewport_size.x < 600.0
	hero_container.custom_minimum_size.y = clampf(viewport_size.y * (0.24 if compact else 0.28), 190.0, 460.0)
	_fit_art_slot.call_deferred()
	if stage_name:
		stage_name.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(27 if compact else 32))


func _fit_art_slot() -> void:
	if hero_container == null or stage_preview == null:
		return
	# Keep the future illustration slot at the documented 16:9 ratio on both
	# portrait and landscape viewports instead of stretching the drawn preview.
	var hero_size := hero_container.size
	if hero_size.x <= 1.0 or hero_size.y <= 1.0:
		return
	var target_size := hero_size
	if target_size.x / target_size.y > 16.0 / 9.0:
		target_size.x = target_size.y * 16.0 / 9.0
	else:
		target_size.y = target_size.x * 9.0 / 16.0
	stage_preview.position = (hero_size - target_size) * 0.5
	stage_preview.size = target_size


func _build_stage_preview(parent: Control) -> void:
	stage_preview = SubViewportContainer.new()
	stage_preview.name = "ActualStagePreview"
	stage_preview.stretch = true
	stage_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(stage_preview)
	var viewport := SubViewport.new()
	viewport.name = "StagePreviewViewport"
	viewport.size = Vector2i(480, 270)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.handle_input_locally = false
	stage_preview.add_child(viewport)
	var preview_config: Dictionary = GameData.stages.get(GameData.current_selected_stage_id, GameData.stages.get("stage_1", {}))
	var stage_path := str(preview_config.get("preview_scene", "res://scenes/stages/stage_grassland.tscn"))
	var packed := load(stage_path) as PackedScene
	if packed != null:
		stage_preview_root = packed.instantiate() as Node3D
		if stage_preview_root != null:
			stage_preview_root.set("preview_only", true)
			for child in stage_preview_root.get_children():
				if child.name in ["Player", "MonsterSpawner", "HUD", "LevelUpPanel", "PauseMenu", "GameOverScreen", "VictoryScreen"]:
					stage_preview_root.remove_child(child)
					child.free()
			viewport.add_child(stage_preview_root)
	var camera := Camera3D.new()
	camera.name = "StagePreviewCamera"
	camera.position = Vector3(0.0, 19.0, 25.0)
	camera.fov = 58.0
	viewport.add_child(camera)
	camera.look_at(Vector3(0.0, 0.0, -18.0), Vector3.UP)
	camera.make_current()


func _build_stage_selector(parent: Control, mobile_style: bool) -> void:
	var grid := GridContainer.new()
	grid.name = "StageSelector"
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	parent.add_child(grid)
	for stage_number in range(1, 11):
		var stage_id := "stage_%d" % stage_number
		var button: Button
		if mobile_style:
			button = MobileChrome.filter_chip("%02d" % stage_number, false)
		else:
			button = UiStyle.make_button("%02d" % stage_number, Vector2(0, 38))
		button.name = "StageButton_%02d" % stage_number
		button.toggle_mode = true
		button.set_meta("mobile_style", mobile_style)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.tooltip_text = str(GameData.stages.get(stage_id, {}).get("name", stage_id))
		button.pressed.connect(_select_stage.bind(stage_id))
		grid.add_child(button)
		stage_buttons[stage_id] = button


func _refresh_stage_buttons() -> void:
	var next_stage := ""
	for stage_id in stage_buttons:
		if GameData.is_stage_unlocked(stage_id) and not bool(GameData.stages[stage_id].get("cleared", false)):
			next_stage = stage_id
			break
	for stage_id in stage_buttons:
		var button := stage_buttons[stage_id] as Button
		if button == null:
			continue
		var unlocked := GameData.is_stage_unlocked(stage_id)
		button.disabled = not unlocked
		button.button_pressed = stage_id == current_stage_id
		if (not not (button.get_meta("mobile_style", false))):
			MobileChrome.apply_chip(button, stage_id == current_stage_id)
		var stage: Dictionary = GameData.stages[stage_id]
		var cleared := bool(stage.get("cleared", false))
		var marker := "✓" if cleared else ("🔒" if not unlocked else ("›" if stage_id == next_stage else ""))
		button.text = "%02d%s" % [int(stage.get("stage_number", 0)), marker]
		button.modulate = UiStyle.GOLD_BRIGHT if stage_id == next_stage else (Color.WHITE if unlocked else Color(0.72, 0.72, 0.72))
		var state_text := tr("UI_CLEARED") if cleared else (tr("UI_NEXT_CHALLENGE") if stage_id == next_stage else (tr("UI_ENTRY_AVAILABLE") if unlocked else tr("UI_LOCKED")))
		button.accessibility_name = "%s · %s" % [_localized_stage_value(stage_id, "NAME"), state_text]
		button.tooltip_text = (
			_localized_stage_value(stage_id, "NAME")
			+ ("" if unlocked else " · " + _localized_stage_lock_reason(stage_id))
		)


func open(stage_id: String = "") -> void:
	current_stage_id = GameData.normalize_stage_id(stage_id)
	get_tree().paused = true
	show()
	GameManager.show_tutorial_hint("battle_prep", "battle_prep")
	_refresh_wallet()
	_refresh_play_coin_panel()
	_refresh_growth_attention()
	_select_stage(current_stage_id)
	if standalone_mode and chrome_root != null:
		UiStyle.polish_screen_in(chrome_root)
	elif legacy_frame != null:
		legacy_frame.show()
		UiStyle.polish_popup_in(legacy_frame, $Backdrop)


func close() -> void:
	_awaiting_rewarded_ad = false
	if standalone_mode:
		get_tree().paused = false
		GameManager.go_to_character_select()
		return
	hide()
	get_tree().paused = false
	closed.emit()


func _refresh_wallet() -> void:
	if chrome_wallet != null:
		MobileChrome.update_wallet(chrome_wallet)
	if wallet_label != null:
		wallet_label.text = tr("UI_WALLET").format([
			String.num_int64(GameData.player_gold),
			String.num_int64(GameData.player_gems)
		])

func _on_currency_changed(_gold: int, _gems: int) -> void:
	_refresh_wallet()
	_refresh_growth_attention()


func _refresh_growth_attention() -> void:
	if growth_button == null:
		return
	MobileChrome.update_hero_growth_attention(growth_button, GameData.get_leader_id())

func _build_play_coin_controls(parent: Control) -> void:
	var wallet := VBoxContainer.new()
	wallet.add_theme_constant_override("separation", 6)
	parent.add_child(wallet)
	play_coin_label = UiStyle.make_label("", 14, UiStyle.GOLD_BRIGHT)
	play_coin_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	play_coin_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	wallet.add_child(play_coin_label)
	if growth_button != null:
		var actions := HBoxContainer.new()
		actions.add_theme_constant_override("separation", 8)
		wallet.add_child(actions)
		actions.add_child(growth_button)
		actions.add_child(start_button)
	else:
		wallet.add_child(start_button)


func _refresh_play_coin_panel() -> void:
	var wallet := GameData.get_play_coin_wallet_info()
	var balance := int(wallet["balance"])
	var cap := int(wallet["cap"])
	var stage_unlocked := GameData.is_stage_unlocked(current_stage_id)
	var service_busy := RewardedAdService.is_busy()
	play_coin_label.text = tr("UI_PLAY_COINS").format([balance, cap])
	if balance < cap:
		play_coin_label.text += " · " + tr("UI_NEXT_COIN_IN").format([_format_countdown(int(wallet["seconds_to_next"]))])
	start_button.disabled = not stage_unlocked or _awaiting_rewarded_ad or (balance == 0 and service_busy)
	if not stage_unlocked:
		start_button.text = tr("UI_DUNGEON_LOCKED")
	elif _awaiting_rewarded_ad:
		start_button.text = tr("UI_AD_IN_PROGRESS")
	elif balance == 0:
		start_button.text = tr("UI_WATCH_AD")
	else:
		start_button.text = tr("UI_ENTER_DUNGEON_COIN")

func _format_countdown(total_seconds: int) -> String:
	var minutes := int(total_seconds / 60)
	var seconds := total_seconds % 60
	return "%02d:%02d" % [minutes, seconds]

func _on_rewarded_coin_pressed() -> void:
	if _awaiting_rewarded_ad or RewardedAdService.is_busy():
		return
	_awaiting_rewarded_ad = true
	if not RewardedAdService.request_rewarded_ad("play_coin"):
		_awaiting_rewarded_ad = false
	_refresh_play_coin_panel()

func _on_rewarded_ad_completed(reward_type: String, request_id: int) -> void:
	if not _awaiting_rewarded_ad or reward_type != "play_coin":
		return
	_awaiting_rewarded_ad = false
	if not GameData.grant_rewarded_ad_reward(reward_type, request_id):
		UiFeedback.show_error(tr("UI_AD_REWARD_SAVE_FAILED"))
		_refresh_play_coin_panel()
		return
	UiFeedback.show_reward(tr("UI_AD_REWARD_RECEIVED"), [tr("UI_PLAY_COIN_PLUS_3")])
	_refresh_wallet()
	_refresh_play_coin_panel()

func _on_rewarded_ad_cancelled(_request_id: int) -> void:
	if not _awaiting_rewarded_ad:
		return
	_awaiting_rewarded_ad = false
	UiFeedback.show_error(tr("UI_AD_NOT_COMPLETED"))
	_refresh_play_coin_panel()

func _on_rewarded_ad_failed(message: String) -> void:
	if not _awaiting_rewarded_ad:
		return
	_awaiting_rewarded_ad = false
	UiFeedback.show_error(message)
	_refresh_play_coin_panel()

func _on_rewarded_ad_state_changed(_state: String) -> void:
	_refresh_play_coin_panel()


func _select_stage(stage_id: String) -> void:
	stage_id = GameData.normalize_stage_id(stage_id)
	current_stage_id = stage_id
	var stage: Dictionary = GameData.stages[stage_id]
	var unlocked := GameData.is_stage_unlocked(stage_id)
	briefing.visible = unlocked
	if stage_preview != null:
		stage_preview.tooltip_text = tr("UI_STAGE_PREVIEW").format([_localized_stage_value(stage_id, "NAME")])
	if not unlocked:
		stage_preview.visible = false
		stage_name.text = _localized_stage_value(stage_id, "NAME")
		chapter.text = _localized_stage_lock_reason(stage_id)
		start_button.disabled = true
		start_button.text = tr("UI_DUNGEON_LOCKED")
	else:
		stage_preview.show()
		stage_name.text = _localized_stage_value(stage_id, "NAME")
		chapter.text = "%s  ·  %s" % [_localized_stage_value(stage_id, "CHAPTER"), str(stage.get("difficulty", ""))]
		objective.text = tr("UI_SURVIVE_FIRST_BOSS_RECOMMENDED").format([
			UiStyle.format_time(float(stage.get("first_boss_time", GameManager.FIRST_BOSS_TIME))),
			int(stage.get("level_req", 1))
		])
		var localized_enemies: Array[String] = []
		for monster_name in stage.get("monster_types", []):
			localized_enemies.append(_localized_monster_name(str(monster_name)))
		enemies.text = " · ".join(localized_enemies)
		var first_clear_xp := GameData.get_stage_clear_experience(stage_id)
		var repeat_clear_xp := GameData.get_stage_repeat_clear_experience(stage_id)
		var cleared := bool(stage.get("cleared", false))
		rewards.text = tr("UI_REPEAT_CLEAR_EXP").format([repeat_clear_xp]) if cleared else tr("UI_FIRST_CLEAR_EXP").format([first_clear_xp])
		if not cleared:
			rewards.text += " · " + tr("UI_LATER_REPEAT_EXP").format([repeat_clear_xp])
		rewards.text += "\n" + tr("UI_DEATH_RETURN_EXP_HALF")
		var director: Dictionary = stage.get("director", {})
		var highlight := _localized_stage_value(stage_id, "HINT", str(stage.get("briefing_hint", "")))
		if highlight.is_empty():
			highlight = tr("UI_ELITE_HINT").format([int(director.get("first_elite_time", 0))])
		objective.text = highlight + "\n" + objective.text
		var best := GameData.get_stage_best_survival(stage_id)
		record.text = "%s  ·  %s" % [
			UiStyle.format_time(best) if best > 0.0 else "—",
			tr("UI_CLEARED") if stage.get("cleared", false) else tr("UI_NOT_CLEARED")
		]
		start_button.disabled = false
		GameData.current_selected_stage_id = stage_id
	_refresh_stage_buttons()
	_refresh_play_coin_panel()


func _localized_stage_value(stage_id: String, content_field: String, fallback: String = "") -> String:
	var key := "UI_STAGE_%s_%s" % [stage_id.to_upper(), content_field]
	var translated := tr(key)
	return fallback if translated == key else translated


func _localized_stage_lock_reason(stage_id: String) -> String:
	var stage: Dictionary = GameData.stages.get(stage_id, {})
	var required_level := int(stage.get("level_req", 1))
	if GameData.get_character_total_level() < required_level:
		return tr("UI_STAGE_LOCK_LEVEL").format([required_level])
	var required_stage := str(stage.get("requires_clear", ""))
	if not required_stage.is_empty() and not bool(GameData.stages.get(required_stage, {}).get("cleared", false)):
		return tr("UI_STAGE_LOCK_CLEAR").format([_localized_stage_value(required_stage, "NAME")])
	return tr("UI_ENTRY_AVAILABLE")


func _localized_monster_name(monster_name: String) -> String:
	var keys := {
		"감염자": "UI_MONSTER_INFECTED",
		"창 투척자": "UI_MONSTER_SPEAR_THROWER",
		"광폭형 정예": "UI_MONSTER_RAGING_ELITE",
		"바이킹 정복자 (보스)": "UI_MONSTER_VIKING_CONQUEROR",
		"거대 감염자 (보스)": "UI_MONSTER_GIANT_INFECTED",
	}
	var key := str(keys.get(monster_name, ""))
	return tr(key) if not key.is_empty() else monster_name


func _on_start_battle_pressed() -> void:
	if not GameData.is_stage_unlocked(current_stage_id):
		return
	if start_button.disabled:
		return
	if not GameData.can_enter_dungeon():
		_on_rewarded_coin_pressed()
		return
	GameManager.go_to_battle(current_stage_id)
	_refresh_play_coin_panel()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or GameActions.is_capturing():
		return
	if event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
	elif GameActions.get_action_for_event(event) == "battle_start":
		_on_start_battle_pressed()
		get_viewport().set_input_as_handled()
