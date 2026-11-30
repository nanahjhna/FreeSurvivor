extends CanvasLayer

signal closed()

const STAGE_TAB_NAMES := {"stage_1": "초원 외곽", "stage_2": "안개 숲", "stage_3": "지하 묘지"}

var current_stage_id := ""
var stage_buttons := {}
var art: TextureRect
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
var standalone_mode := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	standalone_mode = get_tree().current_scene == self
	if standalone_mode:
		_build_standalone_layout()
	else:
		_build_legacy_layout()
	get_viewport().size_changed.connect(_fit_layout)
	_fit_layout()
	_fit_art_slot.call_deferred()
	if standalone_mode:
		call_deferred("open")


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
	close_button.add_theme_font_size_override("font_size", 28)
	close_button.pressed.connect(close)
	header.add_child(close_button)
	UiStyle.divider(layout)
	wallet_label = UiStyle.make_label("", 16, UiStyle.GOLD_BRIGHT)
	wallet_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	layout.add_child(wallet_label)

	var selector := ScrollContainer.new()
	selector.custom_minimum_size.y = 61
	selector.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	selector.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(selector)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	selector.add_child(tabs)
	for id in GameData.stages:
		var stage: Dictionary = GameData.stages[id]
		var button := UiStyle.make_button(str(STAGE_TAB_NAMES.get(id, stage.get("name", id))), Vector2(0, 58))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.pressed.connect(_select_stage.bind(str(id)))
		tabs.add_child(button)
		stage_buttons[id] = button

	var hero := Control.new()
	hero_container = hero
	hero.custom_minimum_size.y = clampf(get_viewport().get_visible_rect().size.y * 0.28, 210, 460)
	hero.clip_contents = true
	hero.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(hero)
	art = TextureRect.new()
	art.texture = UiStyle.stage_art_texture("grassland", 1024, 576)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.tooltip_text = "던전 배경 · 1024×576"
	hero.add_child(art)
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
	objective = _briefing_row(report, "목표")
	enemies = _briefing_row(report, "등장 적")
	rewards = _briefing_row(report, "보상")
	record = _briefing_row(report, "최고 기록")
	start_button = UiStyle.make_button("던전 입장", Vector2(280, 58), true)
	start_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_button.add_theme_font_size_override("font_size", 21)
	start_button.pressed.connect(_on_start_battle_pressed)
	layout.add_child(start_button)


func _build_standalone_layout() -> void:
	chrome_root = MobileChrome.mount(self)
	var column := MobileChrome.column_of(chrome_root)
	var hud := MobileChrome.add_hud(column, "뒤로", close)
	chrome_wallet = MobileChrome.wallet_in(hud)
	var body := MobileChrome.add_body(column)

	var tabs_frame := PanelContainer.new()
	tabs_frame.add_theme_stylebox_override("panel", MobileChrome.surface())
	body.add_child(tabs_frame)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs_frame.add_child(tabs)
	for id in GameData.stages:
		var stage: Dictionary = GameData.stages[id]
		var button := MobileChrome.filter_chip(str(STAGE_TAB_NAMES.get(id, stage.get("name", id))), false)
		button.pressed.connect(_select_stage.bind(str(id)))
		tabs.add_child(button)
		stage_buttons[id] = button

	var art_frame := PanelContainer.new()
	art_frame.add_theme_stylebox_override("panel", MobileChrome.surface())
	art_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(art_frame)
	hero_container = Control.new()
	hero_container.clip_contents = true
	hero_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	art_frame.add_child(hero_container)
	art = TextureRect.new()
	art.texture = UiStyle.stage_art_texture("grassland", 1024, 576)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.tooltip_text = "던전 배경 · 1024×576"
	hero_container.add_child(art)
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
	var growth_button := MobileChrome.ghost_button("영구 강화", Vector2(0, 52))
	growth_button.pressed.connect(_on_growth_pressed)
	footer.add_child(growth_button)
	start_button = MobileChrome.primary_button("던전 입장", Vector2(0, 52))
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
		stage_name.add_theme_font_size_override("font_size", 27 if compact else 32)


func _fit_art_slot() -> void:
	if hero_container == null or art == null:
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
	art.position = (hero_size - target_size) * 0.5
	art.size = target_size


func open(stage_id: String = "") -> void:
	current_stage_id = stage_id if GameData.stages.has(stage_id) else str(GameData.stages.keys().front())
	get_tree().paused = true
	show()
	_refresh_wallet()
	_select_stage(current_stage_id)
	if not standalone_mode and legacy_frame != null:
		legacy_frame.show()


func close() -> void:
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
	if wallet_label == null:
		return
	wallet_label.text = "골드 %s  ·  젬 %s  ·  성장 재화 %s" % [
		String.num_int64(GameData.player_gold),
		String.num_int64(GameData.player_gems),
		String.num_int64(GameData.player_growth_currency)
	]


func _select_stage(stage_id: String) -> void:
	current_stage_id = stage_id
	var stage: Dictionary = GameData.stages[stage_id]
	var unlocked := GameData.is_stage_unlocked(stage_id)
	briefing.visible = unlocked
	var art_kind := str(stage.get("art_key", "grassland"))
	art.texture = UiStyle.stage_art_texture(art_kind, 1024, 576)
	art.tooltip_text = "던전 배경 · %s · 1024×576" % str(stage.get("name", stage_id))
	if not unlocked:
		art.visible = false
		stage_name.text = str(stage.get("name", stage_id))
		chapter.text = GameData.get_stage_lock_reason(stage_id)
		start_button.disabled = true
		start_button.text = "잠긴 던전"
	else:
		art.show()
		stage_name.text = str(stage.get("name", stage_id))
		chapter.text = "%s  ·  %s" % [stage.get("chapter", ""), stage.get("difficulty", "")]
		objective.text = "무한 생존 · 첫 보스 %s" % UiStyle.format_time(GameManager.FIRST_BOSS_TIME)
		enemies.text = ", ".join(stage.get("monster_types", []))
		rewards.text = "보스 장비 · 처치 골드 · 포탈 귀환 100% / 사망 50%"
		var best := GameData.get_stage_best_survival(stage_id)
		record.text = "%s  ·  %s" % [
			UiStyle.format_time(best) if best > 0.0 else "—",
			"클리어" if stage.get("cleared", false) else "미클리어"
		]
		start_button.disabled = false
		start_button.text = "던전 입장"
		GameData.current_selected_stage_id = stage_id
	for id in stage_buttons:
		var button: Button = stage_buttons[id]
		var entry: Dictionary = GameData.stages[id]
		button.text = str(STAGE_TAB_NAMES.get(id, entry.get("name", id)))
		if not GameData.is_stage_unlocked(id):
			button.text = "🔒 " + button.text
			button.tooltip_text = UiStyle.single_line_text(GameData.get_stage_lock_reason(id))
		else:
			button.tooltip_text = UiStyle.single_line_text(str(entry.get("name", id)))
		var chosen: bool = id == stage_id
		UiStyle.apply_tab_state(button, chosen, 17)


func _on_start_battle_pressed() -> void:
	if GameData.is_stage_unlocked(current_stage_id):
		if standalone_mode:
			get_tree().paused = false
		else:
			close()
		GameManager.go_to_battle(current_stage_id)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or GameActions.is_capturing():
		return
	if event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
	elif GameActions.get_action_for_event(event) == "battle_start":
		_on_start_battle_pressed()
		get_viewport().set_input_as_handled()
