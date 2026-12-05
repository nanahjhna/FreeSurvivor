extends CanvasLayer

signal closed()

var _list: VBoxContainer
var _summary: Label
var _legacy_root: Control

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 30
	visible = false
	_build_ui()
	GameData.data_updated.connect(_refresh)

func _build_ui():
	var root := Control.new()
	_legacy_root = root
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = UiStyle.SCRIM
	root.add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	UiStyle.center_modal(center, Vector2(12, 12))

	var panel := UiStyle.make_panel()
	center.add_child(panel)
	var safe := UiStyle.safe_insets(get_viewport())
	var modal_padding := Vector2(16 + maxf(safe.x, safe.z), 24 + maxf(safe.y, safe.w))
	var portrait := UiStyle.fit_modal(panel, Vector2(700, 1050), modal_padding)
	get_viewport().size_changed.connect(func():
		var safe_insets := UiStyle.safe_insets(get_viewport())
		UiStyle.fit_modal(panel, Vector2(700, 1050), Vector2(16 + maxf(safe_insets.x, safe_insets.z), 24 + maxf(safe_insets.y, safe_insets.w)))
		UiStyle.center_modal(center, Vector2(12, 12))
	)

	var margin := UiStyle.make_margin(panel, 16 if portrait else 24)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)

	var header := HBoxContainer.new()
	vbox.add_child(header)
	header.add_child(UiStyle.icon_view("quest", 28))
	var title := UiStyle.make_title("퀘스트", 29)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := UiStyle.make_button("✕", Vector2(52, 48))
	close.pressed.connect(close_screen)
	header.add_child(close)

	_summary = UiStyle.make_label("", 16, UiStyle.MUTED)
	vbox.add_child(_summary)
	vbox.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 10)
	scroll.add_child(_list)

func open():
	visible = true
	_legacy_root.show()
	_refresh()

func close_screen():
	visible = false
	closed.emit()

func _unhandled_input(event: InputEvent):
	if visible and event.is_action_pressed("ui_cancel"):
		close_screen()
		get_viewport().set_input_as_handled()

func _refresh():
	if not visible:
		return
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()

	var claimable := 0
	var claimed_count := 0
	var in_progress := 0
	var display_quests := GameData.quests.filter(_can_claim)
	display_quests.append_array(GameData.quests.filter(func(quest: Dictionary): return not _can_claim(quest)))
	for quest in display_quests:
		if bool(quest.get("claimed", false)):
			claimed_count += 1
		if not quest.get("claimed", false) and int(quest.get("current", 0)) >= int(quest.get("target", 1)):
			claimable += 1
		elif not quest.get("claimed", false):
			in_progress += 1
		_list.add_child(_make_quest_card(quest))
	_summary.text = "진행 중 %d개  ·  수령 가능 %d개  ·  수령 완료 %d개" % [
		in_progress, claimable, claimed_count
	]


func _can_claim(quest: Dictionary) -> bool:
	return not bool(quest.get("claimed", false)) and int(quest.get("current", 0)) >= int(quest.get("target", 1))

func _make_quest_card(quest: Dictionary) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.art_panel(UiStyle.AMBER if _can_claim(quest) else UiStyle.STEEL))

	var margin := UiStyle.make_margin(panel, 14)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	var top := HBoxContainer.new()
	vbox.add_child(top)
	top.add_child(UiStyle.icon_view("quest", 25))
	var title := UiStyle.make_title(str(quest.get("title", "퀘스트")), 22)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)

	var claimed: bool = quest.get("claimed", false)
	var current: int = int(quest.get("current", 0))
	var target: int = int(quest.get("target", 1))
	var complete := current >= target
	var status_text := "수령 완료" if claimed else ("수령 가능" if complete else "%d / %d" % [min(current, target), target])
	var status_color := UiStyle.GOLD_BRIGHT if complete and not claimed else (UiStyle.RECOVERY if claimed else UiStyle.MUTED)
	top.add_child(UiStyle.status_badge(status_text, status_color))

	var description := UiStyle.make_label(str(quest.get("desc", "")), 16, UiStyle.MUTED)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(description)

	var progress := ProgressBar.new()
	progress.custom_minimum_size = Vector2(0, 18)
	progress.max_value = target
	progress.value = min(current, target)
	progress.show_percentage = false
	progress.add_theme_stylebox_override("background", UiStyle.panel_style(UiStyle.ASPHALT, UiStyle.STEEL_DARK, 1))
	progress.add_theme_stylebox_override("fill", UiStyle.panel_style(UiStyle.RECOVERY if complete else UiStyle.AMBER, UiStyle.STEEL, 1))
	vbox.add_child(progress)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 12)
	vbox.add_child(bottom)

	bottom.add_child(UiStyle.icon_view("coin", 23, UiStyle.GOLD_BRIGHT))
	var reward_gold := int(quest.get("reward_gold", 0)) + int(quest.get("reward_gems", 0)) * 10
	var reward := UiStyle.make_label("%d G" % reward_gold, 16, UiStyle.GOLD_BRIGHT)
	reward.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reward.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bottom.add_child(reward)
	if _can_claim(quest):
		var claim := UiStyle.make_button("보상 받기", Vector2(110, 48), true)
		UiStyle.set_attention(claim, true, "➤", "완료된 퀘스트 보상을 수령할 수 있습니다.")
		claim.pressed.connect(func(): _claim_quest(str(quest.get("id", ""))))
		bottom.add_child(claim)
	return panel

func _claim_quest(quest_id: String):
	var quest: Dictionary = {}
	for q in GameData.quests:
		if str(q.get("id", "")) == quest_id:
			quest = q
			break
	if quest.is_empty():
		return
	var gold := int(quest.get("reward_gold", 0)) + int(quest.get("reward_gems", 0)) * 10
	if GameData.claim_quest(quest_id):
		UiFeedback.show_reward("퀘스트 보상 획득!", ["💰 골드 +%d" % gold])
		_refresh()
	else:
		UiFeedback.show_error("아직 보상을 받을 수 없습니다.")
