extends CanvasLayer

@onready var settings_ui = $SettingsUI
@onready var resume_button: Button = $CenterContainer/VBoxContainer/ResumeButton
@onready var restart_button: Button = $CenterContainer/VBoxContainer/RestartButton
@onready var settings_button: Button = $CenterContainer/VBoxContainer/SettingsButton
@onready var character_button: Button = $CenterContainer/VBoxContainer/CharacterButton
var pause_content: VBoxContainer
var pause_panel: PanelContainer
var orientation_button: Button
var orientation_hint: Label
var skill_tree_button: Button

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	GameManager.state_changed.connect(_on_state_changed)
	_style_buttons()
	_build_pause_panel()
	_build_orientation_button()
	_build_skill_tree_button()

func _style_buttons():
	for button in [resume_button, restart_button, settings_button, character_button]:
		UiStyle.apply_button(button, button == resume_button)
		button.custom_minimum_size.y = 60
		button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(21))
		if button == resume_button:
			MobileChrome.style_screen_primary_action(button)
		else:
			MobileChrome.style_screen_secondary_action(button)
	resume_button.text = "전투 계속"
	restart_button.text = "다시 시작 (🪙 1)"
	settings_button.text = "환경 설정"
	character_button.text = "영웅 선택"
	UiStyle.button_icon(resume_button, "play", 27)
	UiStyle.button_icon(restart_button, "restart", 27)
	UiStyle.button_icon(settings_button, "settings", 27)
	UiStyle.button_icon(character_button, "home", 27)

func _build_pause_panel() -> void:
	$ColorRect.color = UiStyle.SCRIM
	var center := $CenterContainer as CenterContainer
	var content := $CenterContainer/VBoxContainer as VBoxContainer
	pause_content = content
	var title := content.get_node("Title") as Label
	title.add_theme_color_override("font_color", UiStyle.IVORY)
	title.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(34))
	UiStyle.ink_outline(title, 2)
	var band := UiStyle.notice_board()
	content.add_child(band)
	content.move_child(band, 0)
	title.reparent(band, false)
	content.add_theme_constant_override("separation", 12)
	UiStyle.divider(content)
	content.move_child(content.get_child(-1), 1)
	pause_panel = UiStyle.make_panel()
	pause_panel.add_theme_stylebox_override("panel", UiStyle.modal_panel_style(UiStyle.RUST, Vector2(4, 4)))
	center.add_child(pause_panel)
	content.reparent(UiStyle.make_margin(pause_panel, 24), false)
	var fit := func():
		var safe := UiStyle.safe_insets(get_viewport())
		pause_panel.custom_minimum_size.x = minf(420, get_viewport().get_visible_rect().size.x - safe.x - safe.z - 48)
		UiStyle.center_modal(center, Vector2(12, 12))
	get_viewport().size_changed.connect(fit)
	fit.call()

func _build_orientation_button() -> void:
	orientation_button = UiStyle.make_button("", Vector2(220.0, 56.0))
	orientation_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	orientation_button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(18))
	orientation_button.pressed.connect(_on_orientation_button_pressed)
	pause_content.add_child(orientation_button)
	pause_content.move_child(orientation_button, restart_button.get_index() + 1)
	orientation_hint = UiStyle.make_label("자동 시전은 세로 · 수동 전투는 가로\n수동 처치 골드·경험치 +25%", 11, UiStyle.MUTED)
	orientation_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	orientation_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pause_content.add_child(orientation_hint)
	pause_content.move_child(orientation_hint, orientation_button.get_index() + 1)
	_update_orientation_button()

func _update_orientation_button() -> void:
	if orientation_button == null:
		return
	var landscape := GameManager.battle_screen_mode == GameManager.BATTLE_SCREEN_LANDSCAPE
	orientation_button.text = "수동 전투 · 가로" if not landscape else "자동 시전 · 세로"

func _on_orientation_button_pressed() -> void:
	GameManager.toggle_battle_screen_mode()
	_update_orientation_button()

func _build_skill_tree_button() -> void:
	skill_tree_button = UiStyle.make_button("", Vector2(220, 52))
	skill_tree_button.name = "SkillTreeButton"
	skill_tree_button.pressed.connect(_open_skill_tree)
	pause_content.add_child(skill_tree_button)
	pause_content.move_child(skill_tree_button, orientation_hint.get_index() + 1)
	# Run growth now uses survivor-like augment cards during level-up. Keep the
	# legacy tree node available for old saves/tests, but do not expose a tree
	# entry in the live pause menu.
	skill_tree_button.visible = false
	GameData.skill_points_changed.connect(_update_skill_tree_button)
	_update_skill_tree_button(GameData.run_skill_points)

func _update_skill_tree_button(points: int) -> void:
	skill_tree_button.text = "스킬 트리 · %d" % points
	UiStyle.apply_button(skill_tree_button, points > 0)

func _open_skill_tree() -> void:
	var skill_tree := get_tree().get_first_node_in_group("battle_skill_tree")
	if is_instance_valid(skill_tree):
		skill_tree.open()

func _input(event: InputEvent):
	if event.is_action_pressed("pause") and not GameActions.is_capturing():
		GameManager.request_back_navigation()
		get_viewport().set_input_as_handled()

func _on_state_changed(new_state):
	if new_state == GameManager.GameState.PAUSED:
		visible = true
		$CenterContainer.show()
		UiStyle.polish_popup_in(pause_panel, $ColorRect)
	else:
		visible = false

func _on_resume_button_pressed():
	GameManager.resume_game()

func _on_restart_button_pressed():
	if not GameData.can_enter_dungeon():
		UiFeedback.show_error("플레이 코인이 부족합니다. 코인 회복을 기다리거나 광고로 충전해 주세요.")
		return
	var balance := int(GameData.get_play_coin_wallet_info()["balance"])
	UiFeedback.confirm(
		"다시 시작 (🪙 1)",
		"현재 전투를 처음부터 다시 시작합니다. 플레이 코인 1개를 사용하며 진행 중인 보상은 사라집니다.\n현재 보유: 플레이 코인 %d개" % balance,
		func(): GameManager.restart()
	)

func _on_settings_button_pressed():
	settings_ui.call("open")

func _on_character_button_pressed():
	UiFeedback.confirm(
		"영웅 선택으로 이동",
		"전투를 포기하고 영웅 선택 화면으로 이동하시겠습니까?",
		func(): GameManager.go_to_character_select()
	)
