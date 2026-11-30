extends Control

const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")
const STAT_EXPLANATIONS := {
	"STR": "힘은 물리 공격력을 높입니다. 현재 적용되는 공격력에는 장비·증강 보너스도 반영됩니다.",
	"AGI": "민첩은 이동 속도를 높입니다. 전투에서 이동과 회피에 영향을 줍니다.",
	"VIT": "체력은 최대 HP를 높입니다. 생존에 직접 영향을 주는 능력치입니다.",
	"INT": "지능은 마법 공격력을 높입니다. 마법 계열 스킬의 피해 계산에 사용됩니다.",
	"DEX": "손재주는 스킬 시전 속도를 높입니다. 쿨다운 감소와는 별도 능력치입니다.",
	"LUK": "행운은 치명타 확률을 높입니다. 치명타가 발생하면 피해가 증가합니다."
}
static var open_intro := false

var screen_root: Control
var screen_mode := "roster"
var roster_filter := "ALL"
var wallet_box: HBoxContainer
var selected_character_id := ""

var character_list: Container
var detail_name: Label
var detail_subtitle: Label
var detail_name_row: HBoxContainer
var detail_stats_grid: GridContainer
var detail_stat_cells: Array[Control] = []
var detail_equipment_row: HBoxContainer
var detail_equipment_cells: Array[Label] = []
var detail_progress: Label
var detail_progress_block: VBoxContainer
var feedback_label: Label
var wallet_label: Label
var growth_button: Button
var deploy_button: Button

var preview_container: SubViewportContainer
var preview_viewport: SubViewport
var preview_player: PlayerCharacter
var preview_camera: Camera3D
var preview_visual: Node3D
const PREVIEW_CAMERA_SIZE := 3.35
var preview_zoom: float = 1.0
const PREVIEW_ZOOM_MIN := 0.55
const PREVIEW_ZOOM_MAX := 1.55
const PREVIEW_ZOOM_STEP := 0.12
var _dragging := false
var _last_drag_position := Vector2.ZERO
var _preview_rotation := 0.0
var _idle_time := 0.0
var preview_skill_clips: PackedStringArray = PackedStringArray()
var preview_skill_index: int = -1
var preview_active_clip: StringName = &""


func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameManager.current_location = GameManager.Location.CHARACTER_SELECT
	GameData.currency_changed.connect(_on_currency_changed)
	selected_character_id = GameData.last_selected_character_id
	if not CharacterRegistry.has(selected_character_id):
		selected_character_id = _first_profile_id()
	var show_intro := open_intro and CharacterRegistry.has(selected_character_id)
	open_intro = false
	if show_intro:
		_show_intro()
	else:
		_show_roster()


func _on_currency_changed(_gold: int, _gems: int) -> void:
	_refresh_wallet()


func _refresh_wallet() -> void:
	if is_instance_valid(wallet_box):
		MobileChrome.update_wallet(wallet_box)
	elif is_instance_valid(wallet_label):
		wallet_label.text = "골드 %s  ·  젬 %s  ·  성장 재화 %s" % [
			String.num_int64(GameData.player_gold),
			String.num_int64(GameData.player_gems),
			String.num_int64(GameData.player_growth_currency)
		]


func _show_roster() -> void:
	_clear_screen()
	screen_mode = "roster"
	var column := _mount_chrome()
	var hud := MobileChrome.add_hud(column, "홈", GameManager.go_to_title)
	wallet_box = MobileChrome.wallet_in(hud)
	_refresh_wallet()
	var body := MobileChrome.add_body(column)
	var filters := HBoxContainer.new()
	filters.add_theme_constant_override("separation", 4)
	body.add_child(filters)
	for entry in [["ALL", "전체"], ["OWNED", "보유"], ["MELEE", "근접"], ["RANGED", "원거리"]]:
		var chip := MobileChrome.filter_chip(entry[1], roster_filter == entry[0])
		chip.pressed.connect(_set_roster_filter.bind(str(entry[0])))
		filters.add_child(chip)
	var grid := GridContainer.new()
	grid.name = "HeroGrid"
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	body.add_child(grid)
	character_list = grid
	feedback_label = _add_feedback(body, "")
	_populate_characters()


func _show_intro() -> void:
	_clear_screen()
	open_intro = false
	screen_mode = "intro"
	var column := _mount_chrome()
	var hud := MobileChrome.add_hud(column, "뒤로", _show_roster)
	wallet_box = MobileChrome.wallet_in(hud)
	_refresh_wallet()
	var body := MobileChrome.add_body(column)
	var identity := VBoxContainer.new()
	body.add_child(identity)
	_build_detail_panel(identity, false)
	detail_progress_block.visible = false
	var preview_host := PanelContainer.new()
	preview_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_host.custom_minimum_size.y = clampf(get_viewport_rect().size.y * 0.3, 190.0, 320.0)
	preview_host.add_theme_stylebox_override("panel", MobileChrome.surface())
	body.add_child(preview_host)
	_build_preview(preview_host)
	body.add_child(MobileChrome.section_label("기본 능력치"))
	var attr_grid := GridContainer.new()
	attr_grid.columns = 3 if get_viewport_rect().size.x < 420.0 else 6
	attr_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	attr_grid.add_theme_constant_override("h_separation", 6)
	attr_grid.add_theme_constant_override("v_separation", 6)
	body.add_child(attr_grid)
	detail_stats_grid = attr_grid
	body.add_child(MobileChrome.section_label("보유 스킬"))
	var skills := HFlowContainer.new()
	skills.add_theme_constant_override("h_separation", 8)
	skills.add_theme_constant_override("v_separation", 8)
	skills.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(skills)
	_fill_skill_row(skills)
	feedback_label = _add_feedback(body, "")
	var footer := MobileChrome.add_footer(column)
	deploy_button = MobileChrome.primary_button("출격 준비")
	deploy_button.tooltip_text = "선택한 영웅의 던전 출격 준비 화면으로 이동합니다."
	deploy_button.pressed.connect(_enter_selected_character)
	footer.add_child(deploy_button)
	_update_selected_profile()


func _mount_chrome() -> VBoxContainer:
	screen_root = MobileChrome.mount(self)
	return MobileChrome.column_of(screen_root)


func _set_roster_filter(filter_id: String) -> void:
	roster_filter = filter_id
	_show_roster()


func _fill_skill_row(row: HFlowContainer) -> void:
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()
	var skills := _get_skill_resources(_selected_class_id())
	if skills.is_empty():
		row.add_child(UiStyle.make_label("등록된 스킬이 없습니다.", 13, MobileChrome.MUTED))
		return
	for skill in skills:
		var skill_name := skill.display_name if not skill.display_name.is_empty() else skill.reference_name
		var button := MobileChrome.ghost_button("%s  %s" % [skill.icon, skill_name], Vector2(140, 56))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var kind := "패시브" if skill.cast_type == "passive" else "액티브"
		button.tooltip_text = "%s · 누르면 미리보기 모션을 재생합니다." % kind
		button.pressed.connect(_play_skill_preview.bind(skill))
		row.add_child(button)


func _selected_class_id() -> String:
	var profile := GameData.get_character_profile(selected_character_id)
	if not profile.is_empty():
		return str(profile.get("class_id", selected_character_id))
	return selected_character_id


func _get_skill_resources(class_id: String) -> Array[SkillData]:
	var result: Array[SkillData] = []
	var character := CharacterRegistry.get_by_id(class_id)
	if character == null:
		return result
	if not character.skills.is_empty():
		for skill in character.skills:
			if skill != null:
				result.append(skill)
		return result
	for skill_id in character.skill_ids:
		var skill := SkillRegistry.get_by_id(str(skill_id))
		if skill != null:
			result.append(skill)
	return result


func _connect_preview_animation_finished() -> void:
	if preview_player == null or not is_instance_valid(preview_player.model_animation_player):
		return
	if not preview_player.model_animation_player.animation_finished.is_connected(_on_preview_animation_finished):
		preview_player.model_animation_player.animation_finished.connect(_on_preview_animation_finished)


func _play_skill_preview(skill: SkillData) -> void:
	if skill == null:
		return
	var skill_name := skill.display_name if not skill.display_name.is_empty() else skill.reference_name
	if preview_player == null or not is_instance_valid(preview_player.model_animation_player):
		if feedback_label:
			feedback_label.text = "미리보기를 먼저 불러와야 합니다."
		return
	var player := preview_player.model_animation_player
	var clips := preview_player.model_clips
	var sequence := PackedStringArray()
	if not skill.animation_sequence.is_empty():
		for key in skill.animation_sequence:
			var clip_key := str(key)
			if clips.has(clip_key) and player.has_animation(str(clips[clip_key])):
				sequence.append(clip_key)
	else:
		var clip_key := skill.animation_key
		if clip_key.is_empty():
			var character := CharacterRegistry.get_by_id(_selected_class_id())
			if character != null and not character.animation_aliases.is_empty():
				clip_key = str(character.animation_aliases.keys().front())
		if not clip_key.is_empty() and clips.has(clip_key) and player.has_animation(str(clips[clip_key])):
			sequence.append(clip_key)
	if sequence.is_empty():
		if feedback_label:
			feedback_label.text = "%s 모션을 찾을 수 없습니다." % skill_name
		return
	preview_skill_clips = sequence
	preview_skill_index = 0
	_play_preview_skill_clip()
	if feedback_label:
		feedback_label.text = "스킬 모션 재생: %s" % skill_name


func _play_preview_skill_clip() -> void:
	if preview_player == null or not is_instance_valid(preview_player.model_animation_player):
		return
	if preview_skill_index < 0 or preview_skill_index >= preview_skill_clips.size():
		return
	var clip_key := str(preview_skill_clips[preview_skill_index])
	var clip_name := str(preview_player.model_clips.get(clip_key, ""))
	if clip_name.is_empty() or not preview_player.model_animation_player.has_animation(clip_name):
		return
	var animation := preview_player.model_animation_player.get_animation(clip_name)
	if animation != null:
		animation.loop_mode = Animation.LOOP_NONE
	preview_active_clip = StringName(clip_name)
	preview_player.model_animation_player.stop()
	preview_player.model_animation_player.play(preview_active_clip, 0.1)


func _on_preview_animation_finished(animation_name: StringName) -> void:
	if preview_player == null or not is_instance_valid(preview_player.model_animation_player):
		return
	if animation_name != preview_active_clip:
		return
	if preview_skill_index >= 0 and preview_skill_index + 1 < preview_skill_clips.size():
		preview_skill_index += 1
		_play_preview_skill_clip()
		return
	preview_skill_clips.clear()
	preview_skill_index = -1
	preview_active_clip = &""
	var idle_clip := str(preview_player.model_clips.get("Idle", ""))
	if not idle_clip.is_empty() and preview_player.model_animation_player.has_animation(idle_clip):
		preview_player.model_animation_player.play(StringName(idle_clip), 0.18)


func _clear_screen():
	preview_player = null
	preview_camera = null
	preview_visual = null
	preview_viewport = null
	preview_container = null
	preview_skill_clips.clear()
	preview_skill_index = -1
	preview_active_clip = &""
	_dragging = false
	if is_instance_valid(screen_root):
		remove_child(screen_root)
		screen_root.queue_free()


func _build_shell(title_text: String, back_text: String, back_action: Callable) -> VBoxContainer:
	screen_root = Control.new()
	screen_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(screen_root)
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = UiStyle.ASPHALT
	screen_root.add_child(backdrop)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen_root.add_child(center)
	var panel := UiStyle.make_panel()
	var safe := UiStyle.safe_insets(get_viewport())
	center.offset_left = safe.x
	center.offset_top = safe.y
	center.offset_right = -safe.z
	center.offset_bottom = -safe.w
	var viewport_size := get_viewport_rect().size
	if _is_portrait_layout():
		panel.custom_minimum_size = Vector2(minf(viewport_size.x - safe.x - safe.z - 26.0, 710.0), viewport_size.y - safe.y - safe.w - 42.0)
	else:
		panel.custom_minimum_size = Vector2(minf(1540.0, viewport_size.x - 48.0), minf(880.0, viewport_size.y - 48.0))
	center.add_child(panel)
	var margin := UiStyle.make_margin(panel, 16 if _is_portrait_layout() else 22)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10 if _is_portrait_layout() else 14)
	margin.add_child(layout)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	var header_plate := UiStyle.notice_board()
	layout.add_child(header_plate)
	header_plate.add_child(header)
	if not title_text.is_empty():
		var title := UiStyle.make_title(title_text, 32)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		header.add_child(title)
	if not back_text.is_empty():
		var back := UiStyle.make_button(back_text, Vector2(96, 52))
		back.tooltip_text = "이전 화면으로 돌아갑니다. [Esc]"
		back.pressed.connect(back_action)
		header.add_child(back)
		header.move_child(back, 0)
	if not title_text.is_empty():
		UiStyle.divider(layout)
	wallet_label = UiStyle.make_label("", 16, UiStyle.GOLD_BRIGHT)
	wallet_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	layout.add_child(wallet_label)
	_refresh_wallet()
	return layout


func _new_body(layout: VBoxContainer) -> Control:
	if _is_portrait_layout():
		# Keep the screen itself fixed. Only data-heavy lists may scroll.
		var body := VBoxContainer.new()
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		body.add_theme_constant_override("separation", 8)
		layout.add_child(body)
		return body
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	layout.add_child(body)
	return body


func _make_section(parent: Control, width: float, heading: String) -> VBoxContainer:
	var section := VBoxContainer.new()
	section.custom_minimum_size = Vector2(0 if _is_portrait_layout() else width, 0)
	section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	section.size_flags_vertical = Control.SIZE_SHRINK_BEGIN if _is_portrait_layout() else Control.SIZE_EXPAND_FILL
	section.add_theme_constant_override("separation", 10)
	parent.add_child(section)
	if not heading.is_empty():
		section.add_child(UiStyle.make_label(heading, 19, UiStyle.GOLD_BRIGHT))
	return section


func _build_character_section(parent: Control):
	var section := _make_section(parent, 350, "")
	character_list = HBoxContainer.new()
	character_list.custom_minimum_size.y = 74.0 if _is_portrait_layout() else 120.0
	character_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	character_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	character_list.add_theme_constant_override("separation", 6)
	section.add_child(character_list)


func _create_growth_button() -> Button:
	var button := UiStyle.make_button("성장", Vector2(0, 48))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.tooltip_text = "실제 저장 골드로 선택한 영웅의 영구 경험치를 구매합니다."
	button.pressed.connect(_open_growth)
	return button


func _create_deploy_button() -> Button:
	var button := UiStyle.make_button("출격", Vector2(0, 48), true)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.tooltip_text = "선택한 영웅의 던전 출격 준비 화면으로 이동합니다."
	button.pressed.connect(_enter_selected_character)
	return button


func _open_growth() -> void:
	if selected_character_id.is_empty():
		return
	if not GameData.activate_character_profile(selected_character_id):
		feedback_label.text = "선택한 영웅을 활성화하지 못했습니다."
		return
	GameManager.go_to_growth()


func _build_portrait_details(parent: Control) -> void:
	var sheet := PanelContainer.new()
	sheet.add_theme_stylebox_override("panel", UiStyle.art_panel())
	parent.add_child(sheet)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 5)
	sheet.add_child(content)
	_build_detail_panel(content)


func _build_detail_panel(panel: VBoxContainer, include_stats: bool = true):
	var portrait := _is_portrait_layout()
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	panel.add_child(name_row)
	detail_name_row = name_row
	detail_name = UiStyle.make_title("", 27 if portrait else 31)
	detail_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_row.add_child(detail_name)
	detail_subtitle = UiStyle.make_label("", 16, UiStyle.MUTED)
	detail_subtitle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_row.add_child(detail_subtitle)
	UiStyle.divider(panel)
	if include_stats:
		var stats_grid := GridContainer.new()
		stats_grid.add_theme_constant_override("h_separation", 6)
		stats_grid.add_theme_constant_override("v_separation", 2)
		stats_grid.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		panel.add_child(stats_grid)
		detail_stats_grid = stats_grid
		detail_stats_grid.columns = 3
	else:
		detail_stats_grid = null
	detail_stat_cells.clear()
	var equipment_row := HBoxContainer.new()
	equipment_row.add_theme_constant_override("separation", 12)
	# Equipment text is intentionally hidden on the character selection screen;
	# equipment is managed from the village equipment menu.
	equipment_row.visible = false
	panel.add_child(equipment_row)
	detail_equipment_row = equipment_row
	var detail_equipment_weapon := UiStyle.make_label("", 14, Color(1.0, 0.84, 0.42))
	var detail_equipment_armor := UiStyle.make_label("", 14, Color(1.0, 0.84, 0.42))
	var detail_equipment_skill := UiStyle.make_label("", 14, Color(1.0, 0.84, 0.42))
	detail_equipment_cells.clear()
	detail_equipment_cells.append(detail_equipment_weapon)
	detail_equipment_cells.append(detail_equipment_armor)
	detail_equipment_cells.append(detail_equipment_skill)
	for detail_equipment_cell in detail_equipment_cells:
		detail_equipment_cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		detail_equipment_cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		detail_equipment_row.add_child(detail_equipment_cell)
	var progress_block := VBoxContainer.new()
	progress_block.add_theme_constant_override("separation", 2)
	panel.add_child(progress_block)
	detail_progress_block = progress_block
	detail_progress = UiStyle.make_label("", 15, UiStyle.MUTED)
	detail_progress.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_progress.size_flags_vertical = Control.SIZE_EXPAND_FILL
	progress_block.add_child(detail_progress)

func _populate_stat_grid(stats: StatManager, class_id: String) -> void:
	for child in detail_stats_grid.get_children():
		detail_stats_grid.remove_child(child)
		child.queue_free()
	detail_stat_cells.clear()
	var stat_cell_texts: Array = [
		"STR %d" % stats.get_stat("STR"),
		"AGI %d" % stats.get_stat("AGI"),
		"VIT %d" % stats.get_stat("VIT"),
		"INT %d" % stats.get_stat("INT"),
		"DEX %d" % stats.get_stat("DEX"),
		"LUK %d" % stats.get_stat("LUK"),
	]
	var stat_keys := ["STR", "AGI", "VIT", "INT", "DEX", "LUK"]
	for index in range(stat_cell_texts.size()):
		var stat_cell := HBoxContainer.new()
		stat_cell.add_theme_constant_override("separation", 2)
		stat_cell.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var stat_label := UiStyle.make_label(str(stat_cell_texts[index]), 16, UiStyle.IVORY)
		stat_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		stat_cell.add_child(stat_label)
		var info_button := UiStyle.attention_button(30)
		info_button.tooltip_text = UiStyle.single_line_text("%s 상세 능력치" % stat_keys[index])
		info_button.pressed.connect(_show_stat_info.bind(stat_keys[index]))
		stat_cell.add_child(info_button)
		detail_stats_grid.add_child(stat_cell)
		detail_stat_cells.append(stat_cell)

func _show_stat_info(stat_name: String) -> void:
	var stats := GameData.get_character_stat_manager(selected_character_id)
	if stats == null:
		return
	var value := int(stats.get_stat(stat_name))
	var current_effect := ""
	match stat_name:
		"STR": current_effect = "현재 물리 공격력: %d" % int(round(stats.phys_atk()))
		"AGI": current_effect = "현재 이동 속도: %.2f m/s" % (stats.base_spd * stats.move_speed_multiplier())
		"VIT": current_effect = "현재 최대 HP: %d" % int(round(stats.max_hp()))
		"INT": current_effect = "현재 마법 공격력: %.1f" % stats.mag_atk()
		"DEX": current_effect = "현재 시전 속도: %d%%" % int(round(stats.cast_speed() * 100.0))
		"LUK": current_effect = "현재 치명타 확률: %d%%" % int(round(stats.crit_rate()))
	UiFeedback.show_detail_popup(
		"%s  %d" % [stat_name, value],
		"%s · 현재 적용값: %s · 장비와 증강 효과는 최종 전투 수치에 함께 반영됩니다." % [STAT_EXPLANATIONS.get(stat_name, ""), current_effect]
	)

func _add_feedback(layout: VBoxContainer, text: String) -> Label:
	var label := UiStyle.make_label(text, 13, UiStyle.MUTED)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(label)
	return label


func _is_portrait_layout() -> bool:
	var viewport_size := get_viewport_rect().size
	return viewport_size.y >= viewport_size.x

func _character_level(id: String) -> int:
	var profile := GameData.get_character_profile(id)
	var class_id := str(profile.get("class_id", id))
	var state: Dictionary = profile.get("state", {})
	var by_class: Dictionary = state.get("characters", {})
	var saved: Dictionary = by_class.get(class_id, {})
	return maxi(1, int(saved.get("level", int(saved.get("growth_level", 0)) + 1)))


func _populate_characters():
	for child in character_list.get_children():
		character_list.remove_child(child)
		child.queue_free()
	var shown := 0
	for character in CharacterRegistry.all():
		var id := character.id
		if roster_filter == "OWNED" and GameData.get_character_profile(id).is_empty():
			continue
		if roster_filter == "MELEE" and character.attack_style != "melee":
			continue
		if roster_filter == "RANGED" and character.attack_style != "ranged":
			continue
		var display_name := character.display_name if not character.display_name.is_empty() else character.id
		var style_text := "근접" if character.attack_style == "melee" else "원거리"
		var subtitle := style_text if character.role.is_empty() else "%s · %s" % [style_text, character.role]
		var button := _build_character_card(character, character.icon, display_name, _character_level(id), subtitle, id == selected_character_id)
		button.tooltip_text = "고정 영웅 %s" % display_name
		button.pressed.connect(_on_fixed_character_pressed.bind(id))
		character_list.add_child(button)
		_setup_card_model(button, character)
		shown += 1
	if shown == 0:
		character_list.add_child(UiStyle.make_label("조건에 맞는 영웅이 없습니다.", 14, MobileChrome.MUTED))


func _build_character_card(character: CharacterData, icon: String, display_name: String, level: int, subtitle: String, selected: bool) -> Button:
	var button := MobileChrome.hero_card("", "", "", selected)
	button.text = ""
	button.custom_minimum_size = Vector2(0, 176)
	var content := MarginContainer.new()
	content.name = "CardContent"
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("margin_left", 6)
	content.add_theme_constant_override("margin_right", 6)
	content.add_theme_constant_override("margin_top", 6)
	content.add_theme_constant_override("margin_bottom", 6)
	button.add_child(content)
	var stack := VBoxContainer.new()
	stack.name = "CardStack"
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation", 3)
	content.add_child(stack)
	stack.add_child(_build_card_model_slot())
	var name_label := UiStyle.make_label("%s LV.%d  %s" % [icon, level, display_name], 13, MobileChrome.TEXT)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.clip_text = true
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(name_label)
	var role_label := UiStyle.make_label(subtitle, 11, MobileChrome.MUTED)
	role_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	role_label.clip_text = true
	role_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(role_label)
	return button


func _build_card_model_slot() -> SubViewportContainer:
	var host := SubViewportContainer.new()
	host.name = "CardModel"
	host.stretch = true
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	host.custom_minimum_size.y = 92
	if OS.has_feature("android"):
		host.stretch_shrink = 2
	var viewport := SubViewport.new()
	viewport.name = "ModelViewport"
	viewport.own_world_3d = true
	viewport.size = Vector2i(176, 104)
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	host.add_child(viewport)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = UiStyle.INK_SOFT
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.96, 0.78, 0.58)
	environment.ambient_light_energy = 1.05
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	viewport.add_child(world_environment)
	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-42, -28, 0)
	key_light.light_color = Color(1.0, 0.77, 0.48)
	key_light.light_energy = 1.35
	viewport.add_child(key_light)
	var rim_light := DirectionalLight3D.new()
	rim_light.rotation_degrees = Vector3(-18, 149, 0)
	rim_light.light_color = Color("#df9f61")
	rim_light.light_energy = 1.1
	viewport.add_child(rim_light)
	var floor := MeshInstance3D.new()
	var floor_mesh := CylinderMesh.new()
	floor_mesh.top_radius = 0.95
	floor_mesh.bottom_radius = 1.02
	floor_mesh.height = 0.1
	floor.mesh = floor_mesh
	floor.position.y = -0.05
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = UiStyle.WOOD
	floor_material.roughness = 0.94
	floor.material_override = floor_material
	viewport.add_child(floor)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.55
	camera.look_at_from_position(Vector3(0.6, 1.75, 4.2), Vector3(0, 1.1, 0))
	viewport.add_child(camera)
	camera.make_current()
	return host


func _setup_card_model(card_button: Button, character: CharacterData) -> void:
	if card_button == null or character == null:
		return
	var host := card_button.get_node_or_null("CardContent/CardStack/CardModel") as SubViewportContainer
	if host == null:
		return
	var viewport := host.get_node_or_null("ModelViewport") as SubViewport
	if viewport == null:
		return
	var card_player := PLAYER_SCENE.instantiate() as PlayerCharacter
	if card_player == null:
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		return
	card_player.name = "CardPlayer"
	card_player.preview_only = true
	card_player.process_mode = Node.PROCESS_MODE_DISABLED
	card_player.is_combat_enabled = false
	viewport.add_child(card_player)
	card_player.set_character_appearance(character.id)
	var visual := card_player.get_node_or_null("VisualRoot") as Node3D
	if visual != null:
		visual.rotation.y = deg_to_rad(28.0) if character.id in ["archer", "char01"] else 0.0
	var animation_player := card_player.model_animation_player
	if is_instance_valid(animation_player):
		var idle_clip := str(card_player.model_clips.get("Idle", ""))
		if idle_clip.is_empty() and animation_player.has_animation("Idle"):
			idle_clip = "Idle"
		if animation_player.has_animation(idle_clip):
			animation_player.play(StringName(idle_clip))
			animation_player.seek(0.0, true)
			animation_player.pause()
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _on_fixed_character_pressed(id: String) -> void:
	if selected_character_id != id:
		selected_character_id = id
		if not GameData.select_character_profile(id):
			feedback_label.text = "캐릭터 선택을 저장하지 못했습니다."
			return
	_open_intro_for_selected()


func _open_intro_for_selected() -> void:
	if selected_character_id.is_empty():
		if feedback_label:
			feedback_label.text = "선택된 캐릭터가 없습니다."
		return
	if GameData.get_character_profile(selected_character_id).is_empty():
		if feedback_label:
			feedback_label.text = "선택한 캐릭터의 저장 데이터를 찾을 수 없습니다."
		return
	_show_intro()


func _update_selected_profile():
	var profile := GameData.get_character_profile(selected_character_id)
	var exists := not profile.is_empty()
	if is_instance_valid(preview_visual):
		preview_visual.visible = exists
	if is_instance_valid(growth_button):
		growth_button.disabled = not exists
	if is_instance_valid(deploy_button):
		deploy_button.disabled = not exists
	if not exists:
		detail_name.text = "저장된 캐릭터 없음"
		detail_subtitle.text = "등록된 캐릭터 프로필을 불러오지 못했습니다."
		detail_subtitle.visible = true
		for detail_stat_grid_child in detail_stats_grid.get_children():
			detail_stats_grid.remove_child(detail_stat_grid_child)
			detail_stat_grid_child.queue_free()
		detail_stat_cells.clear()
		detail_equipment_cells[0].text = ""
		detail_equipment_cells[1].text = ""
		detail_equipment_cells[2].text = ""
		detail_progress.text = ""
		_set_preview_class(GameData.FIGHTER_ID, {})
		return
	var class_id := str(profile.get("class_id", GameData.FIGHTER_ID))
	var class_data := GameData.get_profile_class_data(profile)
	var stats := GameData.get_profile_stat_manager(profile)
	var state: Dictionary = profile.get("state", {})
	var saved: Dictionary = state.get("characters", {}).get(class_id, {})
	var saved_level := int(saved.get("level", int(saved.get("growth_level", 0)) + 1))
	detail_name.text = UiStyle.character_identity_text(
		str(profile.get("name", "")),
		maxi(1, saved_level),
		str(class_data.get("icon", "⚔️"))
	)
	var registered := CharacterRegistry.get_by_id(class_id)
	var role_text := registered.role if registered != null else ""
	if role_text.is_empty():
		role_text = "근접" if (registered != null and registered.attack_style == "melee") else "원거리"
	detail_subtitle.text = role_text
	detail_subtitle.visible = not role_text.is_empty()
	_populate_stat_grid(stats, class_id)
	var equipment := _get_profile_equipment(profile)
	detail_equipment_cells[0].text = str(equipment.weapon)
	detail_equipment_cells[1].text = str(equipment.armor)
	detail_equipment_cells[2].text = str(class_data.get("signature_skill", ""))
	if _is_portrait_layout():
		detail_progress.text = _passive_text(class_id)
	else:
		detail_progress.text = "최고 생존 시간 %s · 최고 서바이벌 레벨 %d · 총 플레이 시간 %s · 마지막 접속 %s" % [
			_format_survival_time(float(profile.get("best_survival_time", 0.0))), int(profile.get("best_survival_level", 1)),
			_format_play_time(int(profile.get("play_time_seconds", 0))), str(profile.get("last_played_at", "아직 접속하지 않음"))]
	_set_preview_class(class_id, class_data)


func _passive_text(class_id: String) -> String:
	var character := CharacterRegistry.get_by_id(class_id)
	if character == null:
		return ""
	for skill in character.skills:
		if skill != null and skill.cast_type == "passive":
			var skill_name := skill.display_name if not skill.display_name.is_empty() else skill.reference_name
			return "고유 패시브  %s" % skill_name
	return ""


func _get_profile_equipment(profile: Dictionary) -> Dictionary:
	var state_value: Variant = profile.get("state", {})
	var state: Dictionary = state_value if state_value is Dictionary else {}
	var class_id := str(profile.get("class_id", GameData.FIGHTER_ID))
	var gear_value: Variant = state.get("equipped_gear", {})
	var gear_by_class: Dictionary = gear_value if gear_value is Dictionary else {}
	var equipped_value: Variant = gear_by_class.get(class_id, {})
	var equipped: Dictionary = equipped_value if equipped_value is Dictionary else {}
	var registered_character := CharacterRegistry.get_by_id(class_id)
	var default_weapon := "없음"
	if registered_character != null and registered_character.weapon_scene != null:
		default_weapon = registered_character.weapon_name
	var result := {"weapon": default_weapon, "armor": "없음"}
	for item in state.get("inventory", []):
		if not item is Dictionary:
			continue
		if str(item.get("id", "")) == str(equipped.get("weapon", "__none__")):
			result.weapon = str(item.get("name", "없음"))
		if str(item.get("id", "")) == str(equipped.get("armor", "__none__")):
			result.armor = str(item.get("name", "없음"))
	return result


func _format_play_time(total_seconds: int) -> String:
	return "%d시간 %02d분" % [int(total_seconds / 3600.0), int((total_seconds % 3600) / 60.0)]

func _format_survival_time(total_seconds: float) -> String:
	return "%02d:%02d" % [int(total_seconds / 60.0), int(total_seconds) % 60]


func _first_profile_id() -> String:
	var registered := CharacterRegistry.all()
	if not registered.is_empty():
		return registered[0].id
	return ""


func _enter_selected_character():
	if selected_character_id.is_empty():
		if feedback_label:
			feedback_label.text = "선택된 캐릭터가 없습니다."
		return
	var profile := GameData.get_character_profile(selected_character_id)
	if profile.is_empty():
		if feedback_label:
			feedback_label.text = "캐릭터 데이터를 찾을 수 없습니다."
		return
	if not GameData.activate_character_profile(selected_character_id):
		if feedback_label:
			feedback_label.text = "캐릭터 데이터를 불러오지 못했습니다."
			feedback_label.add_theme_color_override("font_color", Color(1.0, 0.55, 0.45))
		return
	if feedback_label:
		feedback_label.text = "출격 준비 화면으로 이동 중..."
		feedback_label.add_theme_color_override("font_color", UiStyle.GOLD_BRIGHT)
	GameManager.go_to_deploy()


func _build_preview(parent: Control):
	preview_zoom = 1.0
	preview_container = SubViewportContainer.new()
	var viewport_size := get_viewport_rect().size
	var portrait := _is_portrait_layout()
	var preview_height := clampf(viewport_size.y * 0.36, 220.0, 490.0) if portrait else 570.0
	var preview_width := 200.0 if portrait else 550.0
	preview_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_container.stretch = true
	if OS.has_feature("android"):
		preview_container.stretch_shrink = 2
	preview_container.mouse_filter = Control.MOUSE_FILTER_STOP
	preview_container.gui_input.connect(_on_preview_input)
	var preview_frame := PanelContainer.new()
	preview_frame.custom_minimum_size = Vector2(preview_width + 4.0, preview_height + 4.0)
	preview_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_frame.add_theme_stylebox_override("panel", UiStyle.art_panel())
	parent.add_child(preview_frame)
	var preview_stack := Control.new()
	preview_stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preview_frame.add_child(preview_stack)
	preview_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preview_stack.add_child(preview_container)
	var zoom_box := PanelContainer.new()
	zoom_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	zoom_box.offset_left = -156.0
	zoom_box.offset_top = -52.0
	zoom_box.offset_right = -8.0
	zoom_box.offset_bottom = -8.0
	zoom_box.add_theme_stylebox_override("panel", UiStyle.panel_style(Color(UiStyle.ASPHALT, 0.88), UiStyle.STEEL, 1))
	preview_stack.add_child(zoom_box)
	var zoom_row := HBoxContainer.new()
	zoom_row.add_theme_constant_override("separation", 4)
	zoom_box.add_child(zoom_row)
	var zoom_out := UiStyle.make_button("−", Vector2(42, 38))
	zoom_out.tooltip_text = "캐릭터 미리보기 축소"
	zoom_out.pressed.connect(_adjust_preview_zoom.bind(1.0 + PREVIEW_ZOOM_STEP))
	zoom_row.add_child(zoom_out)
	var zoom_reset := UiStyle.make_button("기본", Vector2(54, 38))
	zoom_reset.tooltip_text = "미리보기 배율을 기본값으로 되돌립니다."
	zoom_reset.pressed.connect(_reset_preview_zoom)
	zoom_row.add_child(zoom_reset)
	var zoom_in := UiStyle.make_button("+", Vector2(42, 38), true)
	zoom_in.tooltip_text = "캐릭터 미리보기 확대"
	zoom_in.pressed.connect(_adjust_preview_zoom.bind(1.0 / (1.0 + PREVIEW_ZOOM_STEP)))
	zoom_row.add_child(zoom_in)
	preview_viewport = SubViewport.new()
	preview_viewport.own_world_3d = true
	preview_viewport.size = Vector2i(int(preview_width), int(preview_height))
	preview_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	preview_container.add_child(preview_viewport)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = UiStyle.INK_SOFT
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.96, 0.78, 0.58)
	environment.ambient_light_energy = 0.9
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	preview_viewport.add_child(world_environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-42, -28, 0)
	light.light_color = Color(1.0, 0.77, 0.48)
	light.light_energy = 1.35
	preview_viewport.add_child(light)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-18, 149, 0)
	rim.light_color = Color("#df9f61")
	rim.light_energy = 1.3
	preview_viewport.add_child(rim)
	var floor := MeshInstance3D.new()
	var floor_mesh := CylinderMesh.new()
	floor_mesh.top_radius = 1.25
	floor_mesh.bottom_radius = 1.34
	floor_mesh.height = 0.12
	floor.mesh = floor_mesh
	floor.position.y = -0.06
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = UiStyle.WOOD
	floor_material.roughness = 0.94
	floor.material_override = floor_material
	preview_viewport.add_child(floor)
	preview_player = PLAYER_SCENE.instantiate() as PlayerCharacter
	preview_player.preview_only = true
	preview_player.process_mode = Node.PROCESS_MODE_DISABLED
	preview_player.is_combat_enabled = false
	preview_viewport.add_child(preview_player)
	preview_visual = preview_player.get_node("VisualRoot")
	preview_camera = Camera3D.new()
	preview_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	preview_viewport.add_child(preview_camera)
	preview_camera.look_at_from_position(Vector3(0, 1.9, 5), Vector3(0, 1.25, 0))
	preview_camera.make_current()
	_apply_preview_zoom()
	_connect_preview_animation_finished()


func _set_preview_class(class_id: String, character: Dictionary):
	if not is_instance_valid(preview_visual) or not is_instance_valid(preview_player):
		return
	preview_skill_clips.clear()
	preview_skill_index = -1
	preview_active_clip = &""
	var fallback := GameData.get_class_template_data(class_id)
	var color_value: Variant = character.get("color", fallback.get("color", Color(0.25, 0.55, 0.9)))
	preview_player.set_character_appearance(class_id)
	if is_instance_valid(preview_player.model_animation_player):
		preview_player.model_animation_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_connect_preview_animation_finished()
	if class_id == "fighter_2d":
		_update_preview_color(color_value if color_value is Color else Color(0.25, 0.55, 0.9))
	_update_preview_weapon(class_id)
	_preview_rotation = deg_to_rad(28.0) if class_id in ["archer", "char01"] else 0.0
	_idle_time = 0.0


func _update_preview_color(color: Color):
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 0.25
	material.roughness = 0.45
	for node in preview_visual.find_children("*", "MeshInstance3D", true, false):
		if is_instance_valid(node) and not node.has_meta("preview_prop"):
			(node as MeshInstance3D).material_override = material


func _update_preview_weapon(class_id: String):
	if not is_instance_valid(preview_visual):
		return
	for child in preview_visual.get_children():
		if child.has_meta("preview_prop"):
			child.queue_free()
	var sword_node := preview_visual.get_node_or_null("ArmR/Sword")
	var sword: MeshInstance3D = sword_node as MeshInstance3D if is_instance_valid(sword_node) else null
	if sword:
		sword.visible = class_id in ["warrior", "paladin"]
	match class_id:
		"mage": _add_preview_staff(Color(0.95, 0.35, 0.2))
		"paladin":
			var shield := BoxMesh.new()
			shield.size = Vector3(0.45, 0.66, 0.13)
			_add_preview_prop(shield, Vector3(0.58, 0.83, -0.12), Vector3(0, 0, -0.12), Color(0.85, 0.72, 0.3))
		"assassin":
			var blade := BoxMesh.new()
			blade.size = Vector3(0.07, 0.72, 0.045)
			_add_preview_prop(blade, Vector3(-0.49, 0.98, -0.12), Vector3(0, 0, 0.2), Color(0.7, 0.82, 0.95))
			_add_preview_prop(blade, Vector3(0.49, 0.98, -0.12), Vector3(0, 0, -0.2), Color(0.7, 0.82, 0.95))
		"priest": _add_preview_staff(Color(0.45, 0.8, 1.0))


func _add_preview_staff(crystal_color: Color):
	var staff := CylinderMesh.new()
	staff.top_radius = 0.035
	staff.bottom_radius = 0.055
	staff.height = 1.2
	_add_preview_prop(staff, Vector3(0.56, 0.86, -0.1), Vector3.ZERO, Color(0.48, 0.31, 0.2))
	var crystal := SphereMesh.new()
	crystal.radius = 0.16
	crystal.height = 0.32
	_add_preview_prop(crystal, Vector3(0.56, 1.57, -0.1), Vector3.ZERO, crystal_color)


func _add_preview_prop(mesh: Mesh, pos: Vector3, rotation_value: Vector3, color: Color):
	var prop := MeshInstance3D.new()
	prop.mesh = mesh
	prop.position = pos
	prop.rotation = rotation_value
	prop.set_meta("preview_prop", true)
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 0.35
	prop.material_override = material
	preview_visual.add_child(prop)


func _process(delta: float):
	if preview_visual == null:
		return
	_idle_time += delta
	preview_visual.rotation.y = _preview_rotation + sin(_idle_time * 0.7) * 0.08
	preview_visual.position.y = sin(_idle_time * 2.0) * 0.025


func _adjust_preview_zoom(multiplier: float):
	preview_zoom = clampf(preview_zoom * multiplier, PREVIEW_ZOOM_MIN, PREVIEW_ZOOM_MAX)
	_apply_preview_zoom()


func _reset_preview_zoom():
	preview_zoom = 1.0
	_apply_preview_zoom()


func _apply_preview_zoom():
	if preview_camera == null:
		return
	preview_camera.size = PREVIEW_CAMERA_SIZE * preview_zoom


func _on_preview_input(event: InputEvent):
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
			_last_drag_position = event.position
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_adjust_preview_zoom(1.0 / (1.0 + PREVIEW_ZOOM_STEP))
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_adjust_preview_zoom(1.0 + PREVIEW_ZOOM_STEP)
	elif event is InputEventMouseMotion and _dragging:
		_preview_rotation += (event.position.x - _last_drag_position.x) * 0.01
		_last_drag_position = event.position
	elif event is InputEventScreenTouch:
		_dragging = event.pressed
		_last_drag_position = event.position
	elif event is InputEventScreenDrag and _dragging:
		_preview_rotation += event.relative.x * 0.01


func _unhandled_input(event: InputEvent):
	if event.is_action_pressed("ui_cancel"):
		if screen_mode == "intro":
			_show_roster()
		else:
			GameManager.go_to_title()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept"):
		if screen_mode == "intro":
			_enter_selected_character()
		else:
			_open_intro_for_selected()
		get_viewport().set_input_as_handled()
