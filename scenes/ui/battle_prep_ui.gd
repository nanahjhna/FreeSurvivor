extends CanvasLayer

signal closed()

const STAGE_TAB_NAMES := {
	"stage_1": "초원 1",
	"stage_2": "초원 2",
	"stage_3": "초원 3",
	"stage_4": "초원 4",
	"stage_5": "초원 5",
	"stage_6": "초원 6",
	"stage_7": "초원 7",
	"stage_8": "초원 8",
	"stage_9": "초원 9",
	"stage_10": "초원 10"
}
const CHAPTER_TAB_NAME := "제1장 · 초원"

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
var play_coin_timer_label: Label
var rewarded_ad_count_label: Label
var rewarded_ad_status_label: Label
var rewarded_coin_button: Button
var rewarded_diamond_button: Button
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
	heading.add_child(UiStyle.make_title("던전 선택", 31))
	var close_button := UiStyle.make_button("×", Vector2(56, 62))
	close_button.tooltip_text = "닫기"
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
	var chapter_tab := UiStyle.make_button(CHAPTER_TAB_NAME, Vector2(0, 42), true)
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
	report.add_child(MobileChrome.section_label("입장 조건 · 목표 · 보상"))
	objective = _briefing_row(report, "목표")
	enemies = _briefing_row(report, "등장 적")
	rewards = _briefing_row(report, "보상")
	record = _briefing_row(report, "최고 기록")
	start_button = UiStyle.make_button("던전 입장", Vector2(280, 58), true)
	MobileChrome.style_screen_primary_action(start_button)
	start_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(21))
	start_button.pressed.connect(_on_start_battle_pressed)
	layout.add_child(start_button)


func _build_standalone_layout() -> void:
	chrome_root = MobileChrome.mount(self)
	var column := MobileChrome.column_of(chrome_root)
	var hud := MobileChrome.add_hud(column, "뒤로", close)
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
	var chapter_tab := MobileChrome.filter_chip(CHAPTER_TAB_NAME, true)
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
	objective = _briefing_row(report, "목표")
	enemies = _briefing_row(report, "등장 적")
	rewards = _briefing_row(report, "보상")
	record = _briefing_row(report, "최고 기록")

	var footer := MobileChrome.add_footer(column)
	growth_button = MobileChrome.screen_secondary_button("영웅 강화", Vector2(0, 52))
	growth_button.pressed.connect(_on_growth_pressed)
	footer.add_child(growth_button)
	start_button = MobileChrome.screen_primary_button("던전 입장", Vector2(0, 52))
	start_button.pressed.connect(_on_start_battle_pressed)
	footer.add_child(start_button)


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
	for stage_id in stage_buttons:
		var button := stage_buttons[stage_id] as Button
		if button == null:
			continue
		var unlocked := GameData.is_stage_unlocked(stage_id)
		button.button_pressed = stage_id == current_stage_id
		if (not not (button.get_meta("mobile_style", false))):
			MobileChrome.apply_chip(button, stage_id == current_stage_id)
		button.modulate = Color.WHITE if unlocked else Color(0.58, 0.58, 0.58, 1.0)
		button.tooltip_text = (
			str(GameData.stages.get(stage_id, {}).get("name", stage_id))
			+ ("" if unlocked else " · " + GameData.get_stage_lock_reason(stage_id))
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
		wallet_label.text = "골드 %s  ·  젬 %s" % [
			String.num_int64(GameData.player_gold),
			String.num_int64(GameData.player_gems)
		]

func _on_currency_changed(_gold: int, _gems: int) -> void:
	_refresh_wallet()


func _refresh_growth_attention() -> void:
	if growth_button == null:
		return
	var leader_id := GameData.get_leader_id()
	var has_growth_target := not leader_id.is_empty() and GameData.characters.has(leader_id)
	var ad_info := GameData.get_character_experience_ad_info()
	var ads_remaining := int(ad_info.get("ads_remaining", 0))
	var should_attention := has_growth_target and ads_remaining > 0
	var tooltip := "영웅 경험치 광고 가능 횟수 %d회 남음 · 눌러서 강화" % ads_remaining
	UiStyle.set_attention(growth_button, should_attention, "!", tooltip)

func _build_play_coin_controls(parent: Control, mobile_style: bool) -> void:
	var panel := PanelContainer.new()
	panel.name = "PlayCoinWallet"
	panel.add_theme_stylebox_override(
		"panel", MobileChrome.surface() if mobile_style else UiStyle.art_panel()
	)
	parent.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 5)
	panel.add_child(content)
	var top_row := HBoxContainer.new()
	content.add_child(top_row)
	play_coin_label = UiStyle.make_label("", 15, UiStyle.GOLD_BRIGHT)
	play_coin_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(play_coin_label)
	play_coin_timer_label = UiStyle.make_label("", 13, UiStyle.MUTED)
	top_row.add_child(play_coin_timer_label)
	rewarded_ad_count_label = UiStyle.make_label("", 12, UiStyle.IVORY)
	content.add_child(rewarded_ad_count_label)
	rewarded_ad_status_label = UiStyle.make_label("", 12, UiStyle.MUTED)
	content.add_child(rewarded_ad_status_label)
	var ad_actions := HBoxContainer.new()
	ad_actions.add_theme_constant_override("separation", 6)
	content.add_child(ad_actions)
	if mobile_style:
		rewarded_coin_button = MobileChrome.screen_secondary_button("광고 +3 🪙", Vector2(0, 40))
		rewarded_diamond_button = MobileChrome.screen_secondary_button("광고 +5 💎", Vector2(0, 40))
	else:
		rewarded_coin_button = UiStyle.make_button("광고 +3 🪙", Vector2(0, 40))
		rewarded_diamond_button = UiStyle.make_button("광고 +5 💎", Vector2(0, 40))
		rewarded_coin_button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(13))
		rewarded_diamond_button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(13))
	rewarded_coin_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rewarded_diamond_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rewarded_coin_button.tooltip_text = "보상 광고를 완료하면 플레이 코인 3개를 받습니다."
	rewarded_diamond_button.tooltip_text = "보상 광고를 완료하면 다이아 5개를 받습니다."
	rewarded_coin_button.pressed.connect(_on_rewarded_coin_pressed)
	rewarded_diamond_button.pressed.connect(_on_rewarded_diamonds_pressed)
	ad_actions.add_child(rewarded_coin_button)
	ad_actions.add_child(rewarded_diamond_button)

func _refresh_play_coin_panel() -> void:
	var wallet := GameData.get_play_coin_wallet_info()
	var balance := int(wallet["balance"])
	var cap := int(wallet["cap"])
	var seconds_to_next := int(wallet["seconds_to_next"])
	if play_coin_label != null:
		play_coin_label.text = "🪙 플레이 코인 %d / %d · 입장 비용 1개" % [balance, cap]
	if play_coin_timer_label != null:
		play_coin_timer_label.text = (
			"가득 참" if balance >= cap else "다음 회복 %s" % _format_countdown(seconds_to_next)
		)
	var provider_available := RewardedAdService.supports_rewarded_ads()
	var service_busy := RewardedAdService.is_busy()
	if rewarded_ad_count_label != null:
		rewarded_ad_count_label.text = "광고 보상 제한 없음"
	if rewarded_coin_button != null:
		rewarded_coin_button.visible = provider_available
		rewarded_coin_button.disabled = (
			not provider_available or service_busy or balance >= cap
		)
	if rewarded_diamond_button != null:
		rewarded_diamond_button.disabled = (
			not provider_available or service_busy
		)
	if rewarded_ad_status_label != null:
		if RewardedAdService.is_pc_editor_mock_enabled():
			rewarded_ad_status_label.text = (
				"PC 개발용 모의 광고 · 확인 시 보상 완료 처리 · 실제 광고 아님"
			)
		elif not provider_available:
			rewarded_ad_status_label.text = RewardedAdService.get_unavailable_reason()
		elif service_busy:
			rewarded_ad_status_label.text = (
				"광고를 재생 중입니다." if RewardedAdService.get_state() == "showing"
				else "광고를 준비하고 있습니다."
			)
		elif (
			not RewardedAdService.is_rewarded_ad_ready("play_coin")
			or not RewardedAdService.is_rewarded_ad_ready("diamonds")
		):
			rewarded_ad_status_label.text = "광고를 준비하고 있습니다. 누르면 준비 후 자동으로 재생됩니다."
		else:
			rewarded_ad_status_label.text = "광고 완료 시 선택 보상 지급 · 일일 제한 없음"
	if start_button != null:
		var stage_unlocked := GameData.is_stage_unlocked(current_stage_id)
		start_button.disabled = (
			not stage_unlocked or (
				balance <= 0 and (
					not provider_available or service_busy
				)
			)
		)
		if not stage_unlocked:
			start_button.text = "잠긴 던전"
		elif balance <= 0:
			if not provider_available:
				start_button.text = (
					"Android 빌드에서 충전" if OS.get_name() != "Android"
					else "AdMob 플러그인 확인"
				)
			elif service_busy:
				start_button.text = (
					"모의 광고 확인 중..." if RewardedAdService.is_pc_editor_mock_enabled()
					else "광고 준비 중..."
				)
			else:
				start_button.text = "광고 보고 코인 +3 충전"
		else:
			start_button.text = "던전 입장 · 1 🪙"
		UiStyle.set_attention(
			start_button,
			stage_unlocked and GameData.can_enter_dungeon(),
			"➤",
			"플레이 코인이 있어 바로 던전에 입장할 수 있습니다."
		)
		UiStyle.set_attention(
			rewarded_coin_button,
			stage_unlocked and balance <= 0 and provider_available and not service_busy,
			"➤",
			"플레이 코인이 부족합니다. 광고를 완료해 1개를 충전하세요."
		)

func _format_countdown(total_seconds: int) -> String:
	var minutes := int(total_seconds / 60)
	var seconds := total_seconds % 60
	return "%02d:%02d" % [minutes, seconds]

func _on_rewarded_coin_pressed() -> void:
	if RewardedAdService.request_rewarded_ad("play_coin"):
		_awaiting_rewarded_ad = true
	_refresh_play_coin_panel()

func _on_rewarded_diamonds_pressed() -> void:
	if RewardedAdService.request_rewarded_ad("diamonds"):
		_awaiting_rewarded_ad = true
	_refresh_play_coin_panel()

func _on_rewarded_ad_completed(reward_type: String, request_id: int) -> void:
	if not _awaiting_rewarded_ad:
		return
	_awaiting_rewarded_ad = false
	if not GameData.grant_rewarded_ad_reward(reward_type, request_id):
		UiFeedback.show_error("광고 보상을 저장하지 못했습니다. 다시 시도해 주세요.")
		_refresh_play_coin_panel()
		return
	if reward_type == "play_coin":
		UiFeedback.show_reward("광고 보상 획득!", ["플레이 코인 +3"])
	else:
		UiFeedback.show_reward("광고 보상 획득!", ["다이아 +5"])
	_refresh_wallet()
	_refresh_play_coin_panel()

func _on_rewarded_ad_cancelled(_request_id: int) -> void:
	if not _awaiting_rewarded_ad:
		return
	_awaiting_rewarded_ad = false
	UiFeedback.show_error("광고 시청이 완료되지 않아 보상을 지급하지 않았습니다.")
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
		stage_preview.tooltip_text = "실제 스테이지 미리보기 · %s" % str(stage.get("name", stage_id))
	if not unlocked:
		stage_preview.visible = false
		stage_name.text = "%s  %s" % [STAGE_TAB_NAMES.get(stage_id, stage_id), str(stage.get("name", stage_id))]
		chapter.text = GameData.get_stage_lock_reason(stage_id)
		start_button.disabled = true
		start_button.text = "잠긴 던전"
	else:
		stage_preview.show()
		stage_name.text = "%s  %s" % [STAGE_TAB_NAMES.get(stage_id, stage_id), str(stage.get("name", stage_id))]
		chapter.text = "%s  ·  %s" % [stage.get("chapter", ""), stage.get("difficulty", "")]
		objective.text = "생존 · 첫 보스 %s · 권장 Lv.%d" % [
			UiStyle.format_time(float(stage.get("first_boss_time", GameManager.FIRST_BOSS_TIME))),
			int(stage.get("level_req", 1))
		]
		enemies.text = ", ".join(stage.get("monster_types", []))
		var first_clear_xp := GameData.get_stage_clear_experience(stage_id)
		var repeat_clear_xp := GameData.get_stage_repeat_clear_experience(stage_id)
		rewards.text = "첫 클리어 EXP %d · 반복 클리어 EXP %d" % [first_clear_xp, repeat_clear_xp]
		rewards.text += "\n사망/귀환: 기여 EXP 50% · 클리어 보너스 없음"
		var best := GameData.get_stage_best_survival(stage_id)
		record.text = "%s  ·  %s" % [
			UiStyle.format_time(best) if best > 0.0 else "—",
			"클리어" if stage.get("cleared", false) else "미클리어"
		]
		start_button.disabled = false
		GameData.current_selected_stage_id = stage_id
	_refresh_stage_buttons()
	_refresh_play_coin_panel()


func _on_start_battle_pressed() -> void:
	if not GameData.is_stage_unlocked(current_stage_id):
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
