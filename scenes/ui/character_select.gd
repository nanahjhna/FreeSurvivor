extends Control

const PLAYER_SCENE_PATH := "res://scenes/player/player.tscn"
const EQUIPMENT_SLOTS := [
	{"type": "weapon", "title": "무기", "icon": "sword", "clock": 11},
	{"type": "armor", "title": "Armor", "icon": "armor", "clock": 1},
	{"type": "accessory", "title": "Accessory", "icon": "ring", "clock": 5},
	{"type": "boots", "title": "Boots", "icon": "boots", "clock": 7},
]
const INVENTORY_COLUMNS := 4
const INVENTORY_MAX_VISIBLE_ROWS := 4
const INVENTORY_CELL_MIN_SIZE := Vector2(0.0, 61.0)
const INVENTORY_GRID_V_SEPARATION := 4.0
const SKILL_SLOT_FONT_SIZE := 11
const STAT_EXPLANATIONS := {
	"STR": "힘은 물리 공격력을 높입니다. 현재 적용되는 공격력에는 장비·증강 보너스도 반영됩니다.",
	"AGI": "민첩은 이동 속도를 높입니다. 전투에서 이동과 회피에 영향을 줍니다.",
	"VIT": "체력은 최대 HP를 높입니다. 생존에 직접 영향을 주는 능력치입니다.",
	"INT": "지능은 마법 공격력을 높입니다. 마법 계열 스킬의 피해 계산에 사용됩니다.",
	"DEX": "손재주는 스킬 시전 속도를 높입니다. 쿨다운 감소와는 별도 능력치입니다.",
	"LUK": "행운은 치명타 확률을 높입니다. 치명타가 발생하면 피해가 증가합니다."
}
const ATTRIBUTE_NAMES := {
	"STR": "힘", "AGI": "민첩", "VIT": "체력", "INT": "지능", "DEX": "손재주", "LUK": "행운",
}
const ATTRIBUTE_ICONS := {
	"STR": "💪", "AGI": "⚡", "VIT": "❤️", "INT": "📘", "DEX": "🎯", "LUK": "🍀",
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
var detail_combat_summary: Label
var detail_skill_row: GridContainer
var detail_skill_count_label: Label
var detail_slot_buttons: Dictionary = {}
var inventory_scroll: ScrollContainer
var inventory_grid: GridContainer
var inventory_count_label: Label
var inventory_sort_button: Button
var inventory_filter_buttons: Dictionary = {}
var inventory_item_buttons: Dictionary = {}
var inventory_filter := "ALL"
var inventory_sort_mode := "GRADE"
var equipment_picker: Control
var equipment_picker_slot: String = ""
var equipment_picker_item_id: String = ""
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
var preview_model_label: Label
# Roster card model framing: keep the full body visible while filling more of the card.
const CARD_CAMERA_SIZE := 2.15
const CARD_CAMERA_TARGET_Y := 1.0
const PREVIEW_CAMERA_SIZE := 3.35
var preview_zoom: float = 1.0
const PREVIEW_ZOOM_MIN := 0.55
const PREVIEW_ZOOM_MAX := 1.55
const PREVIEW_ZOOM_STEP := 0.12
const CHARACTER_SKILL_AUDIO := preload("res://scripts/character_skill_audio.gd")
var _dragging := false
var _last_drag_position := Vector2.ZERO
var _preview_rotation := 0.0
var _idle_time := 0.0
var preview_skill_clips: PackedStringArray = PackedStringArray()
var preview_skill_index: int = -1
var preview_active_clip: StringName = &""
var _preview_skill_audio: AudioStreamPlayer
var _preview_skill_sound_streams: Dictionary = {}
var _missing_preview_skill_sounds: Dictionary = {}
var _preview_skill_sound_token: int = 0
var _player_scene: PackedScene
var _player_scene_load_attempted := false


func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameManager.current_location = GameManager.Location.CHARACTER_SELECT
	if is_instance_valid(RewardedAdService):
		RewardedAdService.call_deferred("sync_banner_visibility")
	GameData.currency_changed.connect(_on_currency_changed)
	GameData.play_coin_wallet_changed.connect(_on_play_coin_wallet_changed)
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

func _on_play_coin_wallet_changed() -> void:
	_refresh_wallet()

func _refresh_wallet() -> void:
	if is_instance_valid(wallet_box):
		MobileChrome.update_wallet(wallet_box)
	elif is_instance_valid(wallet_label):
		wallet_label.text = "골드 %s  ·  젬 %s" % [
			String.num_int64(GameData.player_gold),
			String.num_int64(GameData.player_gems)
		]


func _show_roster() -> void:
	_clear_screen()
	screen_mode = "roster"
	var column := _mount_chrome()
	var hud := MobileChrome.add_hud(column, "Home", GameManager.go_to_title)
	wallet_box = MobileChrome.wallet_in(hud)
	_refresh_wallet()
	var body := MobileChrome.add_body(column)
	var filter_frame := PanelContainer.new()
	var filter_style := UiStyle.frame(UiStyle.TEXT_SURFACE, UiStyle.STEEL, 10, 1)
	filter_style.shadow_size = 0
	filter_style.set_corner_radius_all(10)
	filter_style.content_margin_left = 4
	filter_style.content_margin_right = 4
	filter_style.content_margin_top = 4
	filter_style.content_margin_bottom = 4
	filter_frame.add_theme_stylebox_override("panel", filter_style)
	body.add_child(filter_frame)
	var filters := HBoxContainer.new()
	filters.add_theme_constant_override("separation", 3)
	filter_frame.add_child(filters)
	for entry in [["ALL", "All"], ["OWNED", "Owned"], ["MELEE", "Melee"], ["RANGED", "Ranged"]]:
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
	call_deferred("_clear_mobile_focus_visual")


func _show_intro() -> void:
	_clear_screen()
	open_intro = false
	screen_mode = "intro"
	var column := _mount_chrome()
	var hud := MobileChrome.add_hud(column, "뒤로", _show_roster)
	wallet_box = MobileChrome.wallet_in(hud)
	_refresh_wallet()
	var body := MobileChrome.add_body(column)
	body.add_theme_constant_override("separation", 8)
	var identity := VBoxContainer.new()
	identity.add_theme_constant_override("separation", 0)
	body.add_child(identity)
	_build_detail_panel(identity, false)
	if detail_progress_block != null:
		detail_progress_block.visible = true
		detail_progress_block.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		detail_progress_block.custom_minimum_size.y = 30

	# Portrait first, then stats, skills and inventory. The common body scrolls
	# so the lower sections stay reachable on short viewports.
	var preview_host := PanelContainer.new()
	preview_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_host.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	preview_host.custom_minimum_size.y = clampf(get_viewport_rect().size.y * 0.20, 150.0, 190.0)
	var preview_surface := MobileChrome.surface()
	preview_surface.content_margin_left = 8
	preview_surface.content_margin_right = 8
	preview_surface.content_margin_top = 8
	preview_surface.content_margin_bottom = 8
	preview_host.add_theme_stylebox_override("panel", preview_surface)
	body.add_child(preview_host)
	var stage := HBoxContainer.new()
	stage.add_theme_constant_override("separation", 5)
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_host.add_child(stage)
	var left_slots := VBoxContainer.new()
	left_slots.add_theme_constant_override("separation", 5)
	left_slots.alignment = BoxContainer.ALIGNMENT_CENTER
	stage.add_child(left_slots)
	var center_stage := VBoxContainer.new()
	center_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.add_child(center_stage)
	var right_slots := VBoxContainer.new()
	right_slots.add_theme_constant_override("separation", 5)
	right_slots.alignment = BoxContainer.ALIGNMENT_CENTER
	stage.add_child(right_slots)
	_build_preview(center_stage, left_slots, right_slots)

	var stats_section := VBoxContainer.new()
	stats_section.name = "HeroStatsSection"
	stats_section.visible = true
	stats_section.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	stats_section.custom_minimum_size.y = 64
	stats_section.add_theme_constant_override("separation", 5)
	body.add_child(stats_section)
	UiStyle.divider(stats_section)
	var stats_heading := HBoxContainer.new()
	stats_heading.add_theme_constant_override("separation", 6)
	stats_section.add_child(stats_heading)
	stats_heading.add_child(MobileChrome.section_label("Base Stats"))
	detail_combat_summary = UiStyle.make_label("", 10, UiStyle.RECOVERY)
	detail_combat_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_combat_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	detail_combat_summary.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	stats_heading.add_child(detail_combat_summary)
	var attr_grid := GridContainer.new()
	attr_grid.columns = 3 if get_viewport_rect().size.x < 300.0 else 6
	attr_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	attr_grid.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	attr_grid.add_theme_constant_override("h_separation", 3)
	attr_grid.add_theme_constant_override("v_separation", 3)
	stats_section.add_child(attr_grid)
	detail_stats_grid = attr_grid

	var skills_section := VBoxContainer.new()
	skills_section.name = "HeroSkillsSection"
	skills_section.visible = true
	skills_section.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	skills_section.custom_minimum_size.y = 220
	skills_section.add_theme_constant_override("separation", 5)
	body.add_child(skills_section)
	UiStyle.divider(skills_section)
	var skills_heading := HBoxContainer.new()
	skills_heading.add_theme_constant_override("separation", 6)
	skills_section.add_child(skills_heading)
	skills_heading.add_child(MobileChrome.section_label("보유 스킬"))
	detail_skill_count_label = UiStyle.make_label("", 11, UiStyle.MUTED)
	detail_skill_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	skills_heading.add_child(detail_skill_count_label)
	var skills := GridContainer.new()
	skills.columns = 3
	skills.add_theme_constant_override("h_separation", 5)
	skills.add_theme_constant_override("v_separation", 5)
	skills.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skills.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	skills_section.add_child(skills)
	detail_skill_row = skills
	_fill_skill_row(skills)
	if detail_progress_block != null:
		var previous_parent := detail_progress_block.get_parent()
		if previous_parent != null:
			previous_parent.remove_child(detail_progress_block)
		skills_section.add_child(detail_progress_block)

	_build_inventory_section(body)
	feedback_label = _add_feedback(body, "")
	var footer := MobileChrome.add_footer(column)
	growth_button = _create_growth_button()
	footer.add_child(growth_button)
	deploy_button = _create_deploy_button()
	footer.add_child(deploy_button)
	_update_selected_profile()
	call_deferred("_clear_mobile_focus_visual")


func _mount_chrome() -> VBoxContainer:
	screen_root = MobileChrome.mount(self)
	return MobileChrome.column_of(screen_root)


func _clear_mobile_focus_visual() -> void:
	# 모바일 화면에서는 키보드 포커스 테두리가 불필요한 작은 타원/링으로
	# 남지 않도록 화면 컨트롤의 포커스를 해제합니다.
	if is_inside_tree():
		get_viewport().gui_release_focus()
	_disable_focus_recursive(screen_root)


func _disable_focus_recursive(node: Node) -> void:
	if node is Control:
		(node as Control).focus_mode = Control.FOCUS_NONE
	for child in node.get_children():
		_disable_focus_recursive(child)


func _set_roster_filter(filter_id: String) -> void:
	roster_filter = filter_id
	_show_roster()


func _fill_skill_row(row: GridContainer) -> void:
	if row == null:
		return
	# Rebuilding the cards means the selected profile changed or the screen
	# refreshed; cancel any delayed preview sound from the previous selection.
	_preview_skill_sound_token += 1
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()
	var class_id := _selected_class_id()
	var loadout := GameData.get_profile_skill_loadout(selected_character_id)
	var skill_map := _get_skill_resource_map(class_id)
	var equipped_count := 0
	for slot_key in CharacterSkillDatabase.COMBAT_SLOTS:
		var slot := str(slot_key)
		var skill_id := str(loadout.get(slot, ""))
		var skill: SkillData = skill_map.get(skill_id) as SkillData
		var tooltip := "%s 슬롯 · 비어 있습니다. 스킬 화면에서 장착할 수 있습니다." % slot.to_upper()
		var skill_name := "비어 있음"
		if skill != null:
			skill_name = skill.display_name if not skill.display_name.is_empty() else skill.reference_name
			equipped_count += 1
			var kind := "Passive" if skill.cast_type == "passive" else "Active"
			tooltip = "%s · %s · 누르면 미리보기 모션과 스킬 사운드를 재생합니다." % [slot.to_upper(), kind]
			if slot == "r":
				tooltip = "필살 슬롯 · 게이지 100% 및 주변 몬스터 5명 이상 밀집 시 자동 시전 · " + tooltip
		var card := Control.new()
		card.name = "SkillCard_%s" % slot.to_upper()
		card.custom_minimum_size = Vector2(0, 104)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		card.set_meta("skill_id", skill_id)
		var button := Button.new()
		button.name = "PreviewButton"
		button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		button.tooltip_text = tooltip
		button.set_meta("skill_id", skill_id)
		var face := UiStyle.TEXT_SURFACE_DARK if skill != null else UiStyle.WOOD
		var edge := UiStyle.STEEL_DARK if skill != null else Color(UiStyle.STEEL_DARK, 0.75)
		UiStyle.skin_button(button, face, edge, UiStyle.IVORY)
		card.add_child(button)
		var margin := MarginContainer.new()
		margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		margin.add_theme_constant_override("margin_left", 3)
		margin.add_theme_constant_override("margin_right", 38 if skill != null else 3)
		margin.add_theme_constant_override("margin_top", 3)
		margin.add_theme_constant_override("margin_bottom", 3)
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(margin)
		var content := VBoxContainer.new()
		content.add_theme_constant_override("separation", 4)
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		margin.add_child(content)
		var main_row := HBoxContainer.new()
		main_row.add_theme_constant_override("separation", 5)
		main_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		main_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(main_row)
		var icon := UiStyle.make_label(skill.icon if skill != null else "-", 22, UiStyle.IVORY if skill != null else UiStyle.MUTED)
		icon.custom_minimum_size.x = 28
		icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		main_row.add_child(icon)
		var text_column := VBoxContainer.new()
		text_column.alignment = BoxContainer.ALIGNMENT_CENTER
		text_column.add_theme_constant_override("separation", 1)
		text_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		main_row.add_child(text_column)
		var caption := UiStyle.make_label("%s · %s" % [slot.to_upper(), skill_name], SKILL_SLOT_FONT_SIZE, UiStyle.IVORY if skill != null else UiStyle.MUTED)
		caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text_column.add_child(caption)
		if skill != null:
			var description_text := skill.description if not skill.description.is_empty() else skill.reference_description
			var description := UiStyle.make_label(description_text, 9, UiStyle.MUTED)
			description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			description.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			description.mouse_filter = Control.MOUSE_FILTER_IGNORE
			text_column.add_child(description)
		var damage_text := "스킬 장착 필요" if skill == null else _skill_damage_text(skill, skill_id)
		var damage := UiStyle.make_label(damage_text, 10, UiStyle.GOLD_BRIGHT if skill != null else UiStyle.MUTED)
		damage.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		damage.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		damage.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(damage)
		if skill != null:
			button.pressed.connect(_play_skill_preview.bind(skill, skill_id, slot))
			var info_button := Button.new()
			info_button.name = "InfoButton"
			info_button.text = "?"
			info_button.custom_minimum_size = Vector2(32, 32)
			info_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			info_button.offset_left = -36.0
			info_button.offset_top = 4.0
			info_button.offset_right = -4.0
			info_button.offset_bottom = 36.0
			info_button.pivot_offset = Vector2(16, 16)
			info_button.tooltip_text = "%s 상세 설명" % skill_name
			info_button.accessibility_name = "%s 상세 설명" % skill_name
			UiStyle.skin_button(info_button, UiStyle.TEXT_SURFACE_DARK, UiStyle.STEEL, UiStyle.GOLD_BRIGHT)
			info_button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(18))
			info_button.pressed.connect(_show_skill_info.bind(skill, skill_id, slot))
			card.add_child(info_button)
		else:
			button.pressed.connect(_on_empty_skill_slot_pressed.bind(slot))
		row.add_child(card)
	if detail_skill_count_label != null:
		detail_skill_count_label.text = "%d/%d" % [equipped_count, CharacterSkillDatabase.COMBAT_SLOTS.size()]


func _skill_damage_text(skill: SkillData, skill_id: String) -> String:
	var breakdown := _skill_damage_breakdown(skill, skill_id)
	match str(breakdown.get("kind", "")):
		"heal":
			return "회복 %.0f%%" % (float(breakdown.get("heal_ratio", 0.0)) * 100.0)
		"passive":
			return "패시브 효과"
		"damage":
			var damage_type := "마법" if bool(breakdown.get("uses_magic", false)) else "물리"
			return "%s 데미지 %d" % [damage_type, roundi(float(breakdown.get("damage", 0.0)))]
	return "스킬 데이터 없음"


func _skill_damage_breakdown(skill: SkillData, skill_id: String) -> Dictionary:
	if skill.cast_type == "heal":
		return {"kind": "heal", "heal_ratio": skill.heal_ratio}
	if skill.cast_type == "passive":
		return {
			"kind": "passive",
			"handler": skill.passive_handler,
			"regen_delay": skill.regen_delay,
			"hp_regen_ratio": skill.hp_regen_ratio,
		}
	var profile := GameData.get_character_profile(selected_character_id)
	var stats := GameData.get_profile_stat_manager(profile)
	var uses_magic := skill.uses_magic_power
	var power := stats.mag_atk() if uses_magic else stats.phys_atk()
	var equipment_totals := _equipment_stat_totals(selected_character_id)
	var equipment_attack_multiplier := 1.0 + float(equipment_totals.get("atk", 0.0)) / 100.0
	# The active character can also have temporary run cards in the global
	# multiplier. Non-active character previews use their own equipped gear.
	var attack_multiplier := equipment_attack_multiplier
	var run_attack_bonus := 0.0
	if selected_character_id == GameData.get_leader_id():
		attack_multiplier = GameData.attack_damage_mult
		run_attack_bonus = attack_multiplier - equipment_attack_multiplier
	var level := int(GameData.skill_levels.get(skill_id, 1))
	var ratio := skill.damage_ratio + skill.damage_step * float(level - 1)
	var total_ratio := ratio
	if not skill.effect_sequence_damage_ratios.is_empty():
		var base_ratio := maxf(0.001, skill.damage_ratio)
		total_ratio = 0.0
		for hit_ratio in skill.effect_sequence_damage_ratios:
			total_ratio += float(hit_ratio) * ratio / base_ratio
	var multiplier := 1.0
	multiplier += GameData.get_survival_bonus("damage")
	multiplier += GameData.get_survival_bonus("damage_reckless")
	multiplier += GameData.get_survival_bonus("skill_damage")
	multiplier += GameData.get_survival_bonus("magic_damage") if uses_magic else GameData.get_survival_bonus("physical_damage")
	if skill.bonus_type == "fire":
		multiplier += GameData.get_survival_bonus("fire_damage")
	if skill.bonus_type == "area":
		multiplier += GameData.get_survival_bonus("area_damage")
	var damage := power * attack_multiplier * total_ratio * multiplier
	return {
		"kind": "damage",
		"uses_magic": uses_magic,
		"power": power,
		"level": level,
		"ratio": ratio,
		"total_ratio": total_ratio,
		"attack_damage_mult": attack_multiplier,
		"equipment_attack": float(equipment_totals.get("atk", 0.0)),
		"equipment_attack_mult": equipment_attack_multiplier,
		"run_attack_bonus": run_attack_bonus,
		"bonus_multiplier": multiplier,
		"damage": damage,
	}


func _equipment_stat_totals(character_id: String) -> Dictionary:
	var totals := {"atk": 0.0, "def": 0.0, "hp": 0.0, "spd": 0.0, "count": 0}
	var gear := GameData.get_character_equipped_gear(character_id)
	for item_id in gear.values():
		if item_id == null or str(item_id).is_empty():
			continue
		var item := GameData.get_character_inventory_item(character_id, str(item_id))
		if item.is_empty():
			continue
		for stat_name in ["atk", "def", "hp", "spd"]:
			totals[stat_name] = float(totals.get(stat_name, 0.0)) + float(item.get(stat_name, 0.0))
		totals["count"] = int(totals.get("count", 0)) + 1
	return totals


func _stat_effect_value(stats: StatManager, stat_name: String, equipment: Dictionary) -> float:
	var equipment_attack_multiplier := 1.0 + float(equipment.get("atk", 0.0)) / 100.0
	match stat_name:
		"STR": return stats.phys_atk() * equipment_attack_multiplier
		"AGI": return stats.base_spd * stats.move_speed_multiplier()
		"VIT": return stats.max_hp() + float(equipment.get("hp", 0.0))
		"INT": return stats.mag_atk() * equipment_attack_multiplier
		"DEX": return stats.cast_speed() * 100.0
		"LUK": return stats.crit_rate()
	return 0.0


func _stat_effect_format(stat_name: String, value: float) -> String:
	match stat_name:
		"STR": return "물리 공격력 %.1f" % value
		"AGI": return "이동 속도 %.2f m/s" % value
		"VIT": return "최대 HP %.0f" % value
		"INT": return "마법 공격력 %.1f" % value
		"DEX": return "시전 속도 %.0f%%" % value
		"LUK": return "치명타 확률 %.0f%%" % value
	return "%.1f" % value


func _stat_formula_text(stats: StatManager, stat_name: String) -> String:
	match stat_name:
		"STR": return "기본 공격력 %.1f + (STR %d - 기준 %d) × 2.0" % [stats.base_atk, stats.get_stat("STR"), int(stats.base_stats.STR)]
		"AGI": return "기본 이동속도 %.2f × [1 + (AGI %d - 기준 %d) × 0.01]" % [stats.base_spd, stats.get_stat("AGI"), int(stats.base_stats.AGI)]
		"VIT": return "기본 HP %.0f + (VIT %d - 기준 %d) × 8" % [stats.base_hp, stats.get_stat("VIT"), int(stats.base_stats.VIT)]
		"INT": return "INT %d × 2.5 + 기준 DEX %d × 0.5 + 기준 LUK %d × 0.3" % [stats.get_stat("INT"), int(stats.base_stats.DEX), int(stats.base_stats.LUK)]
		"DEX": return "1.0 + (DEX %d - 기준 %d) × 0.02" % [stats.get_stat("DEX"), int(stats.base_stats.DEX)]
		"LUK": return "LUK %d × 1%% (최대 75%%)" % stats.get_stat("LUK")
	return ""


func _show_skill_info(skill: SkillData, skill_id: String, slot: String) -> void:
	if skill == null:
		return
	var skill_name := skill.display_name if not skill.display_name.is_empty() else skill.reference_name
	var description := skill.description.strip_edges()
	if description.is_empty():
		description = skill.reference_description.strip_edges()
	var skill_type := "패시브" if skill.cast_type == "passive" else ("회복" if skill.cast_type == "heal" else "액티브")
	var level := int(GameData.skill_levels.get(skill_id, 1))
	if description.is_empty():
		description = _fallback_skill_description(skill, skill_id, skill_type)
	var details: Array[Dictionary] = [
		{"label": "장착 슬롯", "value": slot.to_upper()},
		{"label": "스킬 종류", "value": skill_type},
		{"label": "스킬 레벨", "value": "Lv.%d" % level},
	]
	if skill.cooldown > 0.0:
		details.append({"label": "쿨다운", "value": "%.1fs" % skill.cooldown})
	if skill.range > 0.0:
		details.append({"label": "사거리", "value": "%.1fm" % skill.range})

	var breakdown := _skill_damage_breakdown(skill, skill_id)
	match str(breakdown.get("kind", "")):
		"damage":
			var attack_type := "마법 공격력" if bool(breakdown.get("uses_magic", false)) else "물리 공격력"
			var power := float(breakdown.get("power", 0.0))
			var equipment_attack := float(breakdown.get("equipment_attack", 0.0))
			var equipment_attack_mult := float(breakdown.get("equipment_attack_mult", 1.0))
			var total_ratio := float(breakdown.get("total_ratio", 0.0))
			var attack_multiplier := float(breakdown.get("attack_damage_mult", 1.0))
			var run_attack_bonus := float(breakdown.get("run_attack_bonus", 0.0))
			var bonus_multiplier := float(breakdown.get("bonus_multiplier", 1.0))
			var damage := roundi(float(breakdown.get("damage", 0.0)))
			details.append({"label": "기본 %s" % attack_type, "value": "%.1f" % power})
			details.append({"label": "장비 공격 수치", "value": "+%.0f%% → ×%.2f" % [equipment_attack, equipment_attack_mult]})
			if absf(run_attack_bonus) > 0.001:
				details.append({"label": "전투 공격 보정", "value": "+%.0f%%" % (run_attack_bonus * 100.0)})
			details.append({"label": "현재 레벨 계수", "value": "×%.3f" % float(breakdown.get("ratio", 0.0))})
			details.append({"label": "스킬 계수(총합)", "value": "×%.3f" % total_ratio})
			details.append({"label": "공격 보정 합계", "value": "×%.2f" % attack_multiplier})
			details.append({"label": "전투 피해 보정", "value": "×%.2f" % bonus_multiplier})
			details.append({
				"label": "피해 계산",
				"value": "%.1f × %.2f × %.3f × %.2f = %d" % [
					power, attack_multiplier, total_ratio, bonus_multiplier, damage
				],
			})
			details.append({"label": "최종 예상 피해", "value": "%d" % damage})
		"heal":
			details.append({
				"label": "최대 HP 회복",
				"value": "%.0f%%" % (float(breakdown.get("heal_ratio", 0.0)) * 100.0),
			})
		"passive":
			if str(breakdown.get("handler", "")) == "regen_after_damage":
				details.append({
					"label": "회복 지연",
					"value": "%.1fs" % float(breakdown.get("regen_delay", 0.0)),
				})
				details.append({
					"label": "초당 회복",
					"value": "최대 HP의 %.1f%%" % (float(breakdown.get("hp_regen_ratio", 0.0)) * 100.0),
				})
			elif not description.is_empty():
				details.append({"label": "패시브 효과", "value": description})
	UiFeedback.show_detail_popup(
		skill_name,
		description,
		skill.icon,
		"슬롯 %s · %s · Lv.%d" % [slot.to_upper(), skill_type, level],
		details
	)


## Skill resources should always provide a description, but older custom
## characters may only have gameplay values. Summarize them so the popup never
## opens with an empty description area.
func _fallback_skill_description(skill: SkillData, skill_id: String, skill_type: String) -> String:
	var parts: Array[String] = ["%s 스킬" % skill_type]
	var breakdown := _skill_damage_breakdown(skill, skill_id)
	match str(breakdown.get("kind", "")):
		"damage":
			var damage_type := "마법" if bool(breakdown.get("uses_magic", false)) else "물리"
			parts.append("%s 피해 %d" % [damage_type, roundi(float(breakdown.get("damage", 0.0)))])
		"heal":
			parts.append("최대 HP의 %.0f%% 회복" % (float(breakdown.get("heal_ratio", 0.0)) * 100.0))
		"passive":
			parts.append("지속 효과 적용")
	if skill.cooldown > 0.0:
		parts.append("Cooldown %.1fs" % skill.cooldown)
	if skill.range > 0.0:
		parts.append("사거리 %.1fm" % skill.range)
	parts.append("등록된 설명이 없어 수치로 요약했습니다")
	var result := ""
	for part in parts:
		result = part if result.is_empty() else result + " · " + part
	return result


func _on_empty_skill_slot_pressed(slot: String) -> void:
	if feedback_label:
		feedback_label.text = "%s 슬롯은 비어 있습니다. 스킬 화면에서 장착하세요." % slot.to_upper()


func _refresh_detail_skill_row() -> void:
	if is_instance_valid(detail_skill_row):
		_fill_skill_row(detail_skill_row)


func _selected_class_id() -> String:
	var profile := GameData.get_character_profile(selected_character_id)
	if not profile.is_empty():
		return str(profile.get("class_id", selected_character_id))
	return selected_character_id


func _get_skill_resource_map(class_id: String) -> Dictionary:
	var result := {}
	var character := CharacterRegistry.get_by_id(class_id)
	if character == null:
		return result
	if not character.skills.is_empty():
		for index in range(character.skills.size()):
			var skill: SkillData = character.skills[index]
			if skill == null:
				continue
			var runtime_id := CharacterSkillDatabase.get_runtime_skill_id(character, skill, index)
			result[runtime_id] = skill
			if not skill.id.is_empty():
				result[skill.id] = skill
			if not skill.legacy_id.is_empty():
				result[skill.legacy_id] = skill
		return result
	for skill_id in character.skill_ids:
		var canonical_id := str(skill_id)
		var skill := SkillRegistry.get_by_id(canonical_id)
		if skill == null:
			skill = SkillRegistry.get_by_id(
				CharacterSkillDatabase.canonicalize_skill_id(class_id, canonical_id))
		if skill == null:
			continue
		result[canonical_id] = skill
		if not skill.id.is_empty():
			result[skill.id] = skill
		if not skill.legacy_id.is_empty():
			result[skill.legacy_id] = skill
	return result


func _connect_preview_animation_finished() -> void:
	if preview_player == null or not is_instance_valid(preview_player.model_animation_player):
		return
	if not preview_player.model_animation_player.animation_finished.is_connected(_on_preview_animation_finished):
		preview_player.model_animation_player.animation_finished.connect(_on_preview_animation_finished)


func _play_skill_preview(skill: SkillData, loadout_skill_id: String = "", slot: String = "") -> void:
	if skill == null:
		return
	_play_preview_skill_sound(slot, skill)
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
	_set_preview_skill_card(loadout_skill_id)
	if preview_model_label != null:
		preview_model_label.text = "%s · 모션 미리보기" % skill_name
		preview_model_label.add_theme_color_override("font_color", UiStyle.GOLD_BRIGHT)
	_play_preview_skill_clip()
	if feedback_label:
		feedback_label.text = "스킬 모션 재생: %s" % skill_name


func _play_preview_skill_sound(slot: String, skill: SkillData) -> void:
	if slot.is_empty():
		return
	_preview_skill_sound_token += 1
	var token := _preview_skill_sound_token
	var character := CharacterRegistry.get_by_id(_selected_class_id())
	if character == null or character.skill_sounds.is_empty():
		return
	var sound_path := CHARACTER_SKILL_AUDIO.get_sound_path(character, slot)
	if sound_path.is_empty():
		return
	var stream := _get_preview_skill_sound_stream(sound_path)
	if stream == null:
		return
	var delay := _get_preview_skill_sound_delay(slot, skill)
	if delay <= 0.0:
		_play_preview_skill_stream(token, stream)
		return
	get_tree().create_timer(delay, false).timeout.connect(
		_play_preview_skill_stream.bind(token, stream))


func _get_preview_skill_sound_delay(slot: String, skill: SkillData) -> float:
	return CHARACTER_SKILL_AUDIO.get_skill_delay(slot, skill)


func _play_preview_skill_stream(token: int, stream: AudioStream) -> void:
	if token != _preview_skill_sound_token or not is_inside_tree():
		return
	if not is_instance_valid(_preview_skill_audio):
		_preview_skill_audio = AudioStreamPlayer.new()
		_preview_skill_audio.bus = CHARACTER_SKILL_AUDIO.get_bus_name()
		_preview_skill_audio.volume_db = CHARACTER_SKILL_AUDIO.VOLUME_DB
		add_child(_preview_skill_audio)
	_preview_skill_audio.stop()
	_preview_skill_audio.stream = stream
	_preview_skill_audio.play()


func _get_preview_skill_sound_stream(sound_path: String) -> AudioStream:
	if _preview_skill_sound_streams.has(sound_path):
		return _preview_skill_sound_streams[sound_path] as AudioStream
	if not ResourceLoader.exists(sound_path):
		if not _missing_preview_skill_sounds.has(sound_path):
			_missing_preview_skill_sounds[sound_path] = true
			push_warning("캐릭터 스킬 사운드를 찾을 수 없습니다: %s" % sound_path)
		return null
	var stream := ResourceLoader.load(sound_path) as AudioStream
	if stream == null:
		if not _missing_preview_skill_sounds.has(sound_path):
			_missing_preview_skill_sounds[sound_path] = true
			push_warning("캐릭터 스킬 사운드를 불러오지 못했습니다: %s" % sound_path)
		return null
	_preview_skill_sound_streams[sound_path] = stream
	return stream


func _set_preview_skill_card(skill_id: String) -> void:
	if not is_instance_valid(detail_skill_row):
		return
	for child in detail_skill_row.get_children():
		var card := child as Control
		if card == null:
			continue
		var button := card.get_node_or_null("PreviewButton") as Button
		if button == null:
			continue
		var selected := not skill_id.is_empty() and str(card.get_meta("skill_id", "")) == skill_id
		var skill_is_set := not str(card.get_meta("skill_id", "")).is_empty()
		var face := UiStyle.SELECTED if selected else (UiStyle.TEXT_SURFACE_DARK if skill_is_set else UiStyle.WOOD)
		var edge := UiStyle.GOLD_BRIGHT if selected else (UiStyle.STEEL_DARK if skill_is_set else Color(UiStyle.STEEL_DARK, 0.75))
		UiStyle.skin_button(button, face, edge, UiStyle.IVORY if skill_is_set else UiStyle.MUTED)


func _reset_preview_model_label() -> void:
	if not is_instance_valid(preview_model_label):
		return
	var profile := GameData.get_character_profile(selected_character_id)
	preview_model_label.text = "%s Model" % str(profile.get("name", "Character"))
	preview_model_label.add_theme_color_override("font_color", UiStyle.MUTED)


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
	_set_preview_skill_card("")
	_reset_preview_model_label()
	var idle_clip := str(preview_player.model_clips.get("Idle", ""))
	if not idle_clip.is_empty() and preview_player.model_animation_player.has_animation(idle_clip):
		preview_player.model_animation_player.play(StringName(idle_clip), 0.18)


func _clear_screen():
	_preview_skill_sound_token += 1
	if is_instance_valid(_preview_skill_audio):
		_preview_skill_audio.stop()
	preview_player = null
	preview_camera = null
	preview_visual = null
	preview_model_label = null
	preview_viewport = null
	preview_container = null
	preview_skill_clips.clear()
	preview_skill_index = -1
	preview_active_clip = &""
	detail_slot_buttons.clear()
	detail_skill_row = null
	detail_skill_count_label = null
	detail_combat_summary = null
	inventory_scroll = null
	inventory_grid = null
	inventory_count_label = null
	inventory_sort_button = null
	inventory_filter_buttons.clear()
	inventory_item_buttons.clear()
	inventory_filter = "ALL"
	inventory_sort_mode = "GRADE"
	equipment_picker = null
	equipment_picker_slot = ""
	equipment_picker_item_id = ""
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
	var button := MobileChrome.screen_secondary_button("영웅 강화", Vector2(0, 48))
	button.tooltip_text = "실제 저장 골드로 선택한 영웅의 영구 경험치를 구매합니다."
	button.pressed.connect(_open_growth)
	return button


func _create_deploy_button() -> Button:
	var button := MobileChrome.screen_primary_button("Start", Vector2(0, 48))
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
	detail_name = UiStyle.make_title("", 24 if portrait else 31)
	detail_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_row.add_child(detail_name)
	detail_subtitle = UiStyle.make_label("", 12 if portrait else 16, UiStyle.GOLD_BRIGHT if portrait else UiStyle.MUTED)
	detail_subtitle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_row.add_child(detail_subtitle)
	if include_stats:
		UiStyle.divider(panel)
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
	if include_stats:
		var equipment_hint := UiStyle.make_label("모델 좌우 장비 칸을 눌러 장착 상태를 확인하고, 아래 인벤토리에서 장비를 교체합니다.", 12, UiStyle.MUTED)
		equipment_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		panel.add_child(equipment_hint)
	var progress_block := VBoxContainer.new()
	progress_block.add_theme_constant_override("separation", 2)
	panel.add_child(progress_block)
	detail_progress_block = progress_block
	detail_progress_block.visible = include_stats
	detail_progress = UiStyle.make_label("", 15, UiStyle.MUTED)
	detail_progress.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_progress.size_flags_vertical = Control.SIZE_EXPAND_FILL
	progress_block.add_child(detail_progress)

func _populate_stat_grid(stats: StatManager) -> void:
	for child in detail_stats_grid.get_children():
		detail_stats_grid.remove_child(child)
		child.queue_free()
	detail_stat_cells.clear()
	for stat_key in StatManager.STAT_KEYS:
		var stat_name := str(stat_key)
		var button := Button.new()
		button.name = "Stat_%s" % stat_name
		button.custom_minimum_size = Vector2(0, 49)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.tooltip_text = "%s Details" % ATTRIBUTE_NAMES.get(stat_name, stat_name)
		UiStyle.skin_button(button, UiStyle.TEXT_SURFACE_DARK, UiStyle.STEEL_DARK, UiStyle.IVORY)
		button.pressed.connect(_show_stat_info.bind(stat_name))
		detail_stats_grid.add_child(button)
		detail_stat_cells.append(button)

		var margin := MarginContainer.new()
		margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		margin.add_theme_constant_override("margin_left", 2)
		margin.add_theme_constant_override("margin_right", 2)
		margin.add_theme_constant_override("margin_top", 1)
		margin.add_theme_constant_override("margin_bottom", 1)
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(margin)
		var content := VBoxContainer.new()
		content.alignment = BoxContainer.ALIGNMENT_CENTER
		content.add_theme_constant_override("separation", 0)
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		margin.add_child(content)
		var icon := UiStyle.make_label(str(ATTRIBUTE_ICONS.get(stat_name, "*")), 14, UiStyle.GOLD_BRIGHT)
		icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(icon)
		var code := UiStyle.make_label(stat_name, 8, UiStyle.GOLD_BRIGHT)
		code.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		code.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(code)
		var value := UiStyle.make_label(str(stats.get_stat(stat_name)), 11, UiStyle.IVORY)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		value.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(value)

func _show_stat_info(stat_name: String) -> void:
	var profile := GameData.get_character_profile(selected_character_id)
	var stats := GameData.get_profile_stat_manager(profile)
	if stats == null:
		return
	var value := int(stats.get_stat(stat_name))
	var stat_icon := "i"
	match stat_name:
		"STR":
			stat_icon = "💪"
		"AGI":
			stat_icon = "⚡"
		"VIT":
			stat_icon = "❤️"
		"INT":
			stat_icon = "📘"
		"DEX":
			stat_icon = "🎯"
		"LUK":
			stat_icon = "🍀"
	var equipment := _equipment_stat_totals(selected_character_id)
	var current_value := _stat_effect_value(stats, stat_name, equipment)
	var preview_stats := GameData.get_profile_stat_manager(profile)
	preview_stats.set_stat(stat_name, value + 1)
	var preview_value := _stat_effect_value(preview_stats, stat_name, equipment)
	var delta := preview_value - current_value
	var equipment_text := "공격 +%.0f%% · HP +%.0f · 방어 +%.0f · 이동속도 +%.1f" % [
		float(equipment.get("atk", 0.0)), float(equipment.get("hp", 0.0)),
		float(equipment.get("def", 0.0)), float(equipment.get("spd", 0.0))
	]
	var details: Array[Dictionary] = [
		{"label": "현재 적용", "value": _stat_effect_format(stat_name, current_value)},
		{"label": "능력치 계산", "value": _stat_formula_text(stats, stat_name)},
		{"label": "장착 장비 합계", "value": equipment_text},
		{"label": "+1 올리면", "value": "%s (+%.2f)" % [_stat_effect_format(stat_name, preview_value), delta]},
	]
	UiFeedback.show_detail_popup(
		"%s · %s" % [stat_name, str(ATTRIBUTE_NAMES.get(stat_name, stat_name))],
		str(STAT_EXPLANATIONS.get(stat_name, "")),
		stat_icon,
		"현재 수치: %d" % value,
		details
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
		var style_text := "Melee" if character.attack_style == "melee" else "Ranged"
		var subtitle := style_text if character.role.is_empty() else "%s · %s" % [style_text, character.role]
		var button := _build_character_card(character, character.icon, display_name, _character_level(id), subtitle, id == selected_character_id)
		button.tooltip_text = "고정 영웅 %s" % display_name
		button.pressed.connect(_on_fixed_character_pressed.bind(id))
		character_list.add_child(button)
		# 카드 3D 모델과 GLB 애니메이션 리소스를 함께 로드하면
		# 즉시 _ready() 안에서 생성할 때 전환 직후 화면이 멈출 수 있습니다.
		# 목록 UI를 먼저 표시한 다음 프레임에 모델을 준비합니다.
		call_deferred("_setup_card_model_deferred", button, character)
		shown += 1
	if shown == 0:
		character_list.add_child(UiStyle.make_label("조건에 맞는 영웅이 없습니다.", 14, MobileChrome.MUTED))


func _build_character_card(character: CharacterData, icon: String, display_name: String, level: int, subtitle: String, selected: bool) -> Button:
	var button := MobileChrome.hero_card("", "", "", selected)
	button.text = ""
	button.custom_minimum_size = Vector2(0, clampf(get_viewport_rect().size.y * 0.22, 145.0, 205.0))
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
	camera.size = CARD_CAMERA_SIZE
	camera.look_at_from_position(Vector3(0.6, 1.7, 4.2), Vector3(0, CARD_CAMERA_TARGET_Y, 0))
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
	var player_scene := _get_player_scene()
	if player_scene == null:
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		return
	var card_player := player_scene.instantiate() as PlayerCharacter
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


func _setup_card_model_deferred(card_button: Button, character: CharacterData) -> void:
	if not is_instance_valid(card_button) or not card_button.is_inside_tree():
		return
	_setup_card_model(card_button, character)


func _get_player_scene() -> PackedScene:
	if _player_scene_load_attempted:
		return _player_scene
	_player_scene_load_attempted = true
	if not ResourceLoader.exists(PLAYER_SCENE_PATH):
		push_warning("캐릭터 선택 미리보기 씬을 찾을 수 없습니다: %s" % PLAYER_SCENE_PATH)
		return null
	_player_scene = load(PLAYER_SCENE_PATH) as PackedScene
	if _player_scene == null:
		push_warning("캐릭터 선택 미리보기 씬을 불러오지 못했습니다. UI는 계속 표시합니다.")
	return _player_scene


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
		UiStyle.set_attention(
			growth_button,
			exists and GameData.has_permanent_upgrade_available(selected_character_id),
			"➤",
			"골드로 선택한 영웅의 영구 능력치를 올릴 수 있습니다."
		)
	if is_instance_valid(deploy_button):
		deploy_button.disabled = not exists
	if not exists:
		detail_name.text = "저장된 캐릭터 없음"
		detail_subtitle.text = "등록된 캐릭터 프로필을 불러오지 못했습니다."
		detail_subtitle.visible = true
		if detail_combat_summary != null:
			detail_combat_summary.text = ""
		if preview_model_label != null:
			preview_model_label.text = "Character Model"
		for detail_stat_grid_child in detail_stats_grid.get_children():
			detail_stats_grid.remove_child(detail_stat_grid_child)
			detail_stat_grid_child.queue_free()
		detail_stat_cells.clear()
		_refresh_equipment_slots()
		_refresh_inventory_grid()
		detail_progress.text = ""
		_refresh_detail_skill_row()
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
		role_text = "Melee" if (registered != null and registered.attack_style == "melee") else "Ranged"
	detail_subtitle.text = role_text
	detail_subtitle.visible = not role_text.is_empty()
	if detail_combat_summary != null:
		detail_combat_summary.text = "체력 %d · 공격력 %.1f · 이속 %.2f" % [
			int(round(stats.max_hp())), stats.phys_atk(), stats.base_spd * stats.move_speed_multiplier()]
	if preview_model_label != null:
		preview_model_label.text = "%s Model" % str(profile.get("name", "Character"))
	_populate_stat_grid(stats)
	_refresh_detail_skill_row()
	_refresh_equipment_slots()
	_refresh_inventory_grid()
	if _is_portrait_layout():
		detail_progress.text = _detail_description_text(class_id)
	else:
		detail_progress.text = "최고 생존 시간 %s · 최고 서바이벌 레벨 %d · 총 플레이 시간 %s · 마지막 접속 %s" % [
			_format_survival_time(float(profile.get("best_survival_time", 0.0))), int(profile.get("best_survival_level", 1)),
			_format_play_time(int(profile.get("play_time_seconds", 0))), str(profile.get("last_played_at", "아직 접속하지 않음"))]
	_set_preview_class(class_id, class_data)


func _detail_description_text(class_id: String) -> String:
	var character := CharacterRegistry.get_by_id(class_id)
	if character == null:
		return ""
	var parts: Array[String] = []
	for skill in character.skills:
		if skill != null and skill.cast_type == "passive":
			var skill_name := skill.display_name if not skill.display_name.is_empty() else skill.reference_name
			parts.append("고유 패시브 %s" % skill_name)
			break
	var description := character.description.strip_edges()
	if description.is_empty():
		description = character.combat_style.strip_edges()
	if not description.is_empty():
		parts.append(description)
	var result := ""
	for part in parts:
		result = part if result.is_empty() else result + " · " + part
	return result


func _equipment_slot_def(slot: String) -> Dictionary:
	for definition in EQUIPMENT_SLOTS:
		if str(definition["type"]) == slot:
			return definition
	return {}


func _equipment_slot_title(slot: String) -> String:
	var definition := _equipment_slot_def(slot)
	return str(definition.get("title", slot)) if not definition.is_empty() else slot


func _equipment_slot_index(slot: String) -> int:
	for index in range(EQUIPMENT_SLOTS.size()):
		if str(EQUIPMENT_SLOTS[index].get("type", "")) == slot:
			return index
	return EQUIPMENT_SLOTS.size()


func _find_equipped_item(items: Array[Dictionary], gear: Dictionary, slot: String) -> Dictionary:
	var item_id := str(gear.get(slot, ""))
	if item_id.is_empty():
		return {}
	for item in items:
		if str(item.get("id", "")) == item_id:
			return item
	return {}


func _equipment_display_name(item: Dictionary) -> String:
	if item.is_empty():
		return "비어 있음"
	var icon := str(item.get("icon", ""))
	var item_name := str(item.get("name", "이름 없음"))
	return "%s %s" % [icon, item_name] if not icon.is_empty() else item_name


func _item_summary(item: Dictionary) -> String:
	if item.is_empty():
		return "비어 있음"
	var parts: Array[String] = []
	var grade := str(item.get("grade", ""))
	if not grade.is_empty():
		parts.append(grade)
	for entry in [["atk", "공격"], ["def", "방어"], ["hp", "HP"], ["spd", "속도"]]:
		var value := float(item.get(str(entry[0]), 0.0))
		if not is_zero_approx(value):
			parts.append("%s %s" % [str(entry[1]), String.num(value, 1)])
	return " · ".join(parts)


func _tighten_slot_button(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := button.get_theme_stylebox(state)
		if style is StyleBoxFlat:
			style.content_margin_left = 3
			style.content_margin_right = 3
			style.content_margin_top = 2
			style.content_margin_bottom = 2


func _refresh_equipment_slots() -> void:
	if detail_slot_buttons.is_empty():
		return
	var profile_exists := not GameData.get_character_profile(selected_character_id).is_empty()
	var items := GameData.get_character_inventory(selected_character_id)
	var gear := GameData.get_character_equipped_gear(selected_character_id)
	for definition in EQUIPMENT_SLOTS:
		var slot := str(definition["type"])
		var button := detail_slot_buttons.get(slot) as Button
		if button == null:
			continue
		var item := _find_equipped_item(items, gear, slot)
		var equipped := not item.is_empty()
		var grade := str(item.get("grade", "")) if equipped else ""
		UiStyle.skin_button(
			button,
			UiStyle.SELECTED if equipped else UiStyle.WOOD,
			UiStyle.grade_color(grade) if equipped else UiStyle.STEEL,
			UiStyle.IVORY
		)
		_tighten_slot_button(button)
		UiStyle.button_icon(button, str(definition["icon"]), 24, true)
		button.text = "%s\n%s" % [str(definition["title"]), _equipment_display_name(item) if equipped else "비어 있음"]
		button.tooltip_text = "%s · %s\n눌러서 장비 확인" % [str(definition["title"]), _item_summary(item)]
		button.disabled = not profile_exists
		_set_badge(button, "GradeBadge", grade, PRESET_TOP_RIGHT, -32.0, 2.0, -3.0, 18.0, UiStyle.grade_color(grade), not grade.is_empty())


func _build_inventory_section(parent: VBoxContainer) -> void:
	UiStyle.divider(parent)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 4)
	parent.add_child(header)
	var title_wrap := HBoxContainer.new()
	title_wrap.add_theme_constant_override("separation", 3)
	header.add_child(title_wrap)
	var title := MobileChrome.section_label("인벤토리")
	title.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(12))
	title_wrap.add_child(title)
	inventory_count_label = UiStyle.make_label("", 13, UiStyle.MUTED)
	inventory_count_label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(10))
	title_wrap.add_child(inventory_count_label)
	var tools := HBoxContainer.new()
	tools.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tools.alignment = BoxContainer.ALIGNMENT_END
	tools.add_theme_constant_override("separation", 3)
	header.add_child(tools)
	inventory_sort_button = MobileChrome.ghost_button("Sort", Vector2(61, 30))
	inventory_sort_button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(10))
	inventory_sort_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	inventory_sort_button.pressed.connect(_toggle_inventory_sort)
	tools.add_child(inventory_sort_button)
	var unequip_all := MobileChrome.ghost_button("일괄해제", Vector2(68, 30))
	unequip_all.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(10))
	unequip_all.size_flags_horizontal = Control.SIZE_SHRINK_END
	unequip_all.pressed.connect(_unequip_all_selected)
	tools.add_child(unequip_all)
	var auto_equip := MobileChrome.screen_primary_button("⚡ 자동장착", Vector2(75, 30))
	auto_equip.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(10))
	auto_equip.size_flags_horizontal = Control.SIZE_SHRINK_END
	auto_equip.pressed.connect(_auto_equip_selected)
	tools.add_child(auto_equip)
	var filters := GridContainer.new()
	filters.columns = 5
	filters.add_theme_constant_override("h_separation", 3)
	filters.add_theme_constant_override("v_separation", 3)
	parent.add_child(filters)
	for entry in [["ALL", "전체"], ["weapon", "무기"], ["armor", "방어구"], ["accessory", "장신구"], ["boots", "신발"]]:
		var filter_id := str(entry[0])
		var chip := MobileChrome.filter_chip(str(entry[1]), inventory_filter == filter_id)
		chip.custom_minimum_size.y = 30
		chip.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(11))
		chip.pressed.connect(_set_inventory_filter.bind(filter_id))
		filters.add_child(chip)
		inventory_filter_buttons[filter_id] = chip
	inventory_scroll = ScrollContainer.new()
	inventory_scroll.name = "InventoryScroll"
	inventory_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inventory_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	inventory_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inventory_scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	UiStyle.hide_scrollbars(inventory_scroll)
	parent.add_child(inventory_scroll)
	inventory_grid = GridContainer.new()
	inventory_grid.columns = INVENTORY_COLUMNS
	inventory_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inventory_grid.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	inventory_grid.add_theme_constant_override("h_separation", 6)
	inventory_grid.add_theme_constant_override("v_separation", int(INVENTORY_GRID_V_SEPARATION))
	inventory_scroll.add_child(inventory_grid)


func _set_inventory_filter(filter_id: String) -> void:
	inventory_filter = filter_id
	for id in inventory_filter_buttons.keys():
		MobileChrome.apply_chip(inventory_filter_buttons[id] as Button, id == filter_id)
	_refresh_inventory_grid()


func _toggle_inventory_sort() -> void:
	inventory_sort_mode = "SLOT" if inventory_sort_mode == "GRADE" else "GRADE"
	inventory_sort_button.text = "Grade" if inventory_sort_mode == "GRADE" else "Slot"
	_refresh_inventory_grid()


func _refresh_inventory_grid() -> void:
	if inventory_grid == null:
		return
	for child in inventory_grid.get_children():
		inventory_grid.remove_child(child)
		child.queue_free()
	inventory_item_buttons.clear()
	var items := GameData.get_character_inventory(selected_character_id)
	if inventory_filter != "ALL":
		var filtered: Array[Dictionary] = []
		for item in items:
			if str(item.get("type", "")) == inventory_filter:
				filtered.append(item)
		items = filtered
	items.sort_custom(func(a: Dictionary, b: Dictionary):
		if inventory_sort_mode == "SLOT":
			var slot_a := _equipment_slot_index(str(a.get("type", "")))
			var slot_b := _equipment_slot_index(str(b.get("type", "")))
			if slot_a != slot_b:
				return slot_a < slot_b
		else:
			var rank_a := GameData.equipment_grade_rank(str(a.get("grade", "")))
			var rank_b := GameData.equipment_grade_rank(str(b.get("grade", "")))
			if rank_a != rank_b:
				return rank_a > rank_b
		return GameData.equipment_score(a) > GameData.equipment_score(b)
	)
	var gear := GameData.get_character_equipped_gear(selected_character_id)
	var all_items := GameData.get_character_inventory(selected_character_id)
	var equipped_count := 0
	for definition in EQUIPMENT_SLOTS:
		if not _find_equipped_item(all_items, gear, str(definition["type"])).is_empty():
			equipped_count += 1
	if inventory_count_label != null:
		inventory_count_label.text = "보유 %d · 장착 %d/%d" % [all_items.size(), equipped_count, EQUIPMENT_SLOTS.size()]
	for item in items:
		var item_id := str(item.get("id", ""))
		var slot := str(item.get("type", ""))
		var equipped_item := _find_equipped_item(all_items, gear, slot)
		var is_current := not equipped_item.is_empty() and item_id == str(equipped_item.get("id", ""))
		var button := Button.new()
		button.name = "InvItem_%s" % item_id
		button.custom_minimum_size = INVENTORY_CELL_MIN_SIZE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(11))
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.autowrap_mode = TextServer.AUTOWRAP_OFF
		button.text = "%s\n%s" % [str(item.get("icon", "?")), str(item.get("name", "Unknown"))]
		var tooltip_parts: Array[String] = [_equipment_slot_title(slot)]
		var grade_text := str(item.get("grade", ""))
		if not grade_text.is_empty():
			tooltip_parts.append(grade_text)
		button.tooltip_text = "%s\n%s" % [" · ".join(tooltip_parts), _item_summary(item)]
		UiStyle.skin_button(
			button,
			UiStyle.SELECTED if is_current else UiStyle.WOOD,
			UiStyle.grade_color(str(item.get("grade", ""))),
			UiStyle.IVORY
		)
		_tighten_slot_button(button)
		button.pressed.connect(_open_item_modal.bind(item_id))
		inventory_grid.add_child(button)
		inventory_item_buttons[item_id] = button
		if is_current:
			_set_badge(button, "EquippedBadge", "장착", PRESET_TOP_LEFT, 3.0, 2.0, 30.0, 18.0, UiStyle.GOLD_BRIGHT, true)
		else:
			var comparison: Dictionary = GameData.equipment_compare(item, equipped_item)
			var direction := int(comparison.get("direction", 0))
			var marker := "+" if direction > 0 else ("-" if direction < 0 else "")
			_set_badge(button, "CompareBadge", marker, PRESET_TOP_RIGHT, -26.0, 2.0, -3.0, 20.0, UiStyle.RECOVERY if direction > 0 else UiStyle.DANGER_EDGE, not marker.is_empty())
	if items.is_empty():
		var empty := UiStyle.make_label("표시할 아이템이 없습니다.", 13, UiStyle.MUTED)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		inventory_grid.add_child(empty)
	_refresh_inventory_scroll_height(items.size())


func _set_badge(button: Button, badge_name: String, text_value: String, preset: int, left: float, top: float, right: float, bottom: float, color: Color, visible_badge: bool) -> void:
	var badge := button.get_node_or_null(badge_name) as Label
	if badge == null:
		badge = UiStyle.make_label("", 10, color)
		badge.name = badge_name
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_theme_constant_override("outline_size", 3)
		badge.add_theme_color_override("font_outline_color", UiStyle.ASPHALT)
		button.add_child(badge)
	badge.set_anchors_preset(preset)
	badge.offset_left = left
	badge.offset_top = top
	badge.offset_right = right
	badge.offset_bottom = bottom
	badge.text = text_value
	badge.add_theme_color_override("font_color", color)
	badge.visible = visible_badge


func _format_compare_value(value: float) -> String:
	if absf(value - roundf(value)) < 0.01:
		return String.num_int64(int(roundf(value)))
	return String.num(value, 2)


func _refresh_inventory_scroll_height(item_count: int) -> void:
	if inventory_scroll == null:
		return
	var rows := ceili(float(maxi(item_count, 1)) / float(INVENTORY_COLUMNS))
	var visible_rows := mini(rows, INVENTORY_MAX_VISIBLE_ROWS)
	var height := float(visible_rows) * INVENTORY_CELL_MIN_SIZE.y + float(maxi(visible_rows - 1, 0)) * INVENTORY_GRID_V_SEPARATION
	inventory_scroll.custom_minimum_size.y = height


func _open_equipment_picker(slot: String) -> void:
	if not is_instance_valid(screen_root):
		return
	if GameData.get_character_profile(selected_character_id).is_empty():
		if feedback_label:
			feedback_label.text = "선택한 캐릭터의 저장 데이터를 찾을 수 없습니다."
		return
	var items := GameData.get_character_inventory(selected_character_id)
	var gear := GameData.get_character_equipped_gear(selected_character_id)
	var item := _find_equipped_item(items, gear, slot)
	if item.is_empty():
		_set_inventory_filter(slot)
		if feedback_label:
			feedback_label.text = "%s 장비가 없습니다. 아래 인벤토리에서 선택하세요." % _equipment_slot_title(slot)
		return
	_open_item_modal(str(item.get("id", "")))


func _open_item_modal(item_id: String) -> void:
	var item := GameData.get_character_inventory_item(selected_character_id, item_id)
	if item.is_empty() or not is_instance_valid(screen_root):
		return
	_close_equipment_picker()
	var slot := str(item.get("type", ""))
	equipment_picker_slot = slot
	equipment_picker_item_id = item_id
	var root := Control.new()
	root.name = "ItemDetailModal"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	screen_root.add_child(root)
	equipment_picker = root
	var scrim := ColorRect.new()
	scrim.color = UiStyle.SCRIM
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(scrim)
	scrim.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_close_equipment_picker()
	)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)
	UiStyle.center_modal(center, Vector2(12, 12))
	var viewport_size := get_viewport_rect().size
	var safe := UiStyle.safe_insets(get_viewport())
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(
		minf(430.0, viewport_size.x - safe.x - safe.z - 24.0),
		minf(600.0, maxf(320.0, viewport_size.y - safe.y - safe.w - 24.0))
	)
	panel.add_theme_stylebox_override("panel", UiStyle.modal_panel_style(UiStyle.STEEL, Vector2(18, 18)))
	center.add_child(panel)
	_fit_equipment_modal(center, panel)
	call_deferred("_fit_equipment_modal", center, panel)
	get_viewport().size_changed.connect(func():
		if is_instance_valid(center) and is_instance_valid(panel):
			_fit_equipment_modal(center, panel)
	)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UiStyle.hide_scrollbars(scroll)
	panel.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 8)
	scroll.add_child(column)
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 10)
	var icon_panel := UiStyle.make_panel(UiStyle.INK_SOFT)
	icon_panel.custom_minimum_size = Vector2(48, 48)
	icon_panel.add_theme_stylebox_override("panel", UiStyle.sub_panel_style())
	header_row.add_child(icon_panel)
	var item_icon := UiStyle.make_label(str(item.get("icon", "?")), 24, UiStyle.IVORY)
	item_icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item_icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	icon_panel.add_child(item_icon)
	var info_column := VBoxContainer.new()
	info_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(info_column)
	var grade := str(item.get("grade", ""))
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 6)
	info_column.add_child(title_row)
	var title := UiStyle.make_title(str(item.get("name", "이름 없음")), 19)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_row.add_child(title)
	if not grade.is_empty():
		title_row.add_child(UiStyle.make_label(grade, 11, UiStyle.grade_color(grade)))
	info_column.add_child(UiStyle.make_label(
		"%s · 종합 %s" % [_equipment_slot_title(slot), _format_compare_value(GameData.equipment_score(item))],
		12,
		UiStyle.MUTED
	))
	column.add_child(header_row)
	var desc := UiStyle.make_label(str(item.get("desc", "")), 13, UiStyle.IVORY)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(desc)
	var gear := GameData.get_character_equipped_gear(selected_character_id)
	var all_items := GameData.get_character_inventory(selected_character_id)
	var equipped_item := _find_equipped_item(all_items, gear, slot)
	var is_current := not equipped_item.is_empty() and item_id == str(equipped_item.get("id", ""))
	var comparison: Dictionary = GameData.equipment_compare(item, equipped_item)
	var banner := UiStyle.make_panel(UiStyle.INK_SOFT)
	var banner_row := HBoxContainer.new()
	banner_row.add_theme_constant_override("separation", 8)
	banner.add_child(banner_row)
	banner_row.add_child(UiStyle.make_label("Current", 12, UiStyle.MUTED))
	var banner_value := UiStyle.make_label("동일", 13, UiStyle.MUTED)
	banner_value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	banner_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var direction := int(comparison.get("direction", 0))
	var score_delta := absf(float(comparison.get("score_delta", 0.0)))
	if direction > 0:
		banner_value.text = "↑ 전투력 +%s" % _format_compare_value(score_delta)
		banner_value.add_theme_color_override("font_color", UiStyle.RECOVERY)
	elif direction < 0:
		banner_value.text = "↓ 전투력 -%s" % _format_compare_value(score_delta)
		banner_value.add_theme_color_override("font_color", UiStyle.DANGER_EDGE)
	banner_row.add_child(banner_value)
	column.add_child(banner)
	for field in comparison.get("fields", []):
		var before := float(field.get("before", 0.0))
		var after := float(field.get("after", 0.0))
		var delta := float(field.get("delta", 0.0))
		if is_equal_approx(before, after) and is_zero_approx(after):
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var key_label := UiStyle.make_label(str(field.get("label", "")), 13, UiStyle.MUTED)
		key_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(key_label)
		var value_text := _format_compare_value(after) if is_current else "%s → %s" % [_format_compare_value(before), _format_compare_value(after)]
		var tint := UiStyle.IVORY if is_current or is_zero_approx(delta) else (UiStyle.RECOVERY if delta > 0.0 else UiStyle.DANGER_EDGE)
		row.add_child(UiStyle.make_label(value_text, 14, tint))
		column.add_child(row)
		UiStyle.divider(column)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	column.add_child(footer)
	var action := MobileChrome.primary_button("장착 해제" if is_current else "장착", Vector2(0, 46))
	action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action.pressed.connect(_on_item_action.bind(item_id))
	footer.add_child(action)
	var close_button := MobileChrome.ghost_button("닫기", Vector2(0, 46))
	close_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close_button.pressed.connect(_close_equipment_picker)
	footer.add_child(close_button)
	UiStyle.polish_popup_in(panel, scrim)


func _fit_equipment_modal(center: CenterContainer, panel: Control) -> void:
	if not is_instance_valid(center) or not is_instance_valid(panel):
		return
	var viewport := get_viewport()
	if viewport == null:
		return
	var viewport_size := viewport.get_visible_rect().size
	var safe := UiStyle.safe_insets(viewport)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.offset_left = safe.x + 12.0
	center.offset_top = safe.y + 12.0
	center.offset_right = -safe.z - 12.0
	center.offset_bottom = -safe.w - 12.0
	panel.custom_minimum_size = Vector2(
		maxf(1.0, minf(430.0, viewport_size.x - safe.x - safe.z - 24.0)),
		maxf(1.0, minf(600.0, viewport_size.y - safe.y - safe.w - 24.0))
	)
	center.queue_sort()


func _close_equipment_picker() -> void:
	if is_instance_valid(equipment_picker):
		var picker := equipment_picker
		equipment_picker = null
		picker.queue_free()
	equipment_picker_slot = ""
	equipment_picker_item_id = ""


func _on_item_action(item_id: String) -> void:
	var item := GameData.get_character_inventory_item(selected_character_id, item_id)
	if item.is_empty():
		return
	var slot := str(item.get("type", ""))
	var gear := GameData.get_character_equipped_gear(selected_character_id)
	var is_current := str(gear.get(slot, "")) == item_id
	var changed := GameData.unequip_character_slot(selected_character_id, slot) if is_current else GameData.equip_character_item(selected_character_id, item_id)
	if not changed:
		UiFeedback.show_error("장비를 변경하지 못했습니다.")
		return
	UiStyle.play_sfx("equip", -2.0)
	UiFeedback.show_success("장비를 해제했습니다." if is_current else "장비를 장착했습니다.")
	_close_equipment_picker()
	_update_selected_profile()


func _auto_equip_selected() -> void:
	if GameData.get_character_profile(selected_character_id).is_empty():
		UiFeedback.show_error("선택한 캐릭터의 저장 데이터를 찾을 수 없습니다.")
		return
	if not GameData.auto_equip_character(selected_character_id):
		UiFeedback.show_success("이미 슬롯별 최고 장비가 장착되어 있습니다.")
		return
	UiStyle.play_sfx("equip", -2.0)
	UiFeedback.show_success("추천 장비를 장착했습니다.")
	_close_equipment_picker()
	_update_selected_profile()


func _unequip_all_selected() -> void:
	if GameData.get_character_profile(selected_character_id).is_empty():
		UiFeedback.show_error("선택한 캐릭터의 저장 데이터를 찾을 수 없습니다.")
		return
	if not GameData.unequip_all_character_slots(selected_character_id):
		UiFeedback.show_success("장착된 장비가 없습니다.")
		return
	UiStyle.play_sfx("equip", -2.0)
	UiFeedback.show_success("장비를 모두 해제했습니다.")
	_close_equipment_picker()
	_update_selected_profile()


func _format_play_time(total_seconds: int) -> String:
	return "%d h %02d m" % [int(total_seconds / 3600.0), int((total_seconds % 3600) / 60.0)]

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


func _build_equipment_slots(left_column: Control, right_column: Control) -> void:
	detail_slot_buttons.clear()
	var portrait := _is_portrait_layout()
	var slot_width := (64.0 if get_viewport_rect().size.x >= 380.0 else 57.0) if portrait else 68.0
	var slot_height := 61.0 if portrait else 74.0
	for index in range(EQUIPMENT_SLOTS.size()):
		var definition: Dictionary = EQUIPMENT_SLOTS[index]
		var slot := str(definition["type"])
		var button := Button.new()
		button.name = "EquipSlot_%s" % slot
		button.custom_minimum_size = Vector2(slot_width, slot_height)
		button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(11))
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.pressed.connect(_open_equipment_picker.bind(slot))
		if index < 2:
			left_column.add_child(button)
		else:
			right_column.add_child(button)
		detail_slot_buttons[slot] = button
	_refresh_equipment_slots()


func _build_preview(parent: Control, left_column: Control, right_column: Control):
	preview_zoom = 1.0
	preview_container = SubViewportContainer.new()
	var viewport_size := get_viewport_rect().size
	var portrait := _is_portrait_layout()
	var preview_height := clampf(viewport_size.y * 0.21, 160.0, 196.0) if portrait else 570.0
	var preview_width := 210.0 if portrait else 550.0
	preview_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_container.stretch = true
	if OS.has_feature("android"):
		preview_container.stretch_shrink = 2
	preview_container.mouse_filter = Control.MOUSE_FILTER_STOP
	preview_container.gui_input.connect(_on_preview_input)
	var preview_frame := Control.new()
	preview_frame.name = "ModelPreview"
	preview_frame.custom_minimum_size = Vector2(0.0 if portrait else preview_width, preview_height)
	preview_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_frame.size_flags_vertical = Control.SIZE_FILL
	parent.add_child(preview_frame)
	preview_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preview_frame.add_child(preview_container)
	preview_model_label = UiStyle.make_label("3D 미리보기 · 드래그로 회전", 10, UiStyle.MUTED)
	preview_model_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(preview_model_label)
	var zoom_box := PanelContainer.new()
	zoom_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	zoom_box.offset_left = -104.0
	zoom_box.offset_top = -34.0
	zoom_box.offset_right = -5.0
	zoom_box.offset_bottom = -5.0
	zoom_box.add_theme_stylebox_override("panel", UiStyle.panel_style(Color(UiStyle.ASPHALT, 0.88), UiStyle.STEEL, 1))
	preview_frame.add_child(zoom_box)
	_build_equipment_slots(left_column, right_column)
	var zoom_row := HBoxContainer.new()
	zoom_row.add_theme_constant_override("separation", 2)
	zoom_box.add_child(zoom_row)
	var zoom_out := UiStyle.make_button("-", Vector2(28, 26))
	zoom_out.tooltip_text = "캐릭터 미리보기 축소"
	zoom_out.pressed.connect(_adjust_preview_zoom.bind(1.0 + PREVIEW_ZOOM_STEP))
	zoom_row.add_child(zoom_out)
	var zoom_reset := UiStyle.make_button("1:1", Vector2(32, 26))
	zoom_reset.tooltip_text = "미리보기 배율을 기본값으로 되돌립니다."
	zoom_reset.pressed.connect(_reset_preview_zoom)
	zoom_row.add_child(zoom_reset)
	var zoom_in := UiStyle.make_button("+", Vector2(28, 26), true)
	zoom_in.tooltip_text = "캐릭터 미리보기 확대"
	zoom_in.pressed.connect(_adjust_preview_zoom.bind(1.0 / (1.0 + PREVIEW_ZOOM_STEP)))
	zoom_row.add_child(zoom_in)
	preview_viewport = SubViewport.new()
	preview_viewport.own_world_3d = true
	preview_viewport.size = Vector2i(int(preview_width), int(preview_height))
	preview_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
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
	var player_scene := _get_player_scene()
	if player_scene == null:
		return
	preview_player = player_scene.instantiate() as PlayerCharacter
	if preview_player == null:
		return
	preview_player.preview_only = true
	preview_player.process_mode = Node.PROCESS_MODE_INHERIT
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
	if is_instance_valid(preview_player.character_model):
		preview_player.character_model.visible = true
	if is_instance_valid(preview_visual):
		preview_visual.visible = true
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
		if is_instance_valid(equipment_picker):
			_close_equipment_picker()
			get_viewport().set_input_as_handled()
			return
		if screen_mode == "intro":
			_show_roster()
		else:
			GameManager.go_to_title()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept"):
		if is_instance_valid(equipment_picker):
			return
		if screen_mode == "intro":
			_enter_selected_character()
		else:
			_open_intro_for_selected()
		get_viewport().set_input_as_handled()
