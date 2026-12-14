extends Control

const PLAYER_SCENE_PATH := "res://scenes/player/player.tscn"
const SKILL_SLOT_FONT_SIZE := 13
const ROSTER_PAGE_SIZE := 4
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
var roster_page := 0
var roster_pager: HBoxContainer
var roster_page_label: Label
var roster_previous_button: Button
var roster_next_button: Button
var detail_name: Label
var detail_subtitle: Label
var detail_name_row: HBoxContainer
var detail_class_icon: Label
var detail_level_label: Label
var detail_stats_grid: GridContainer
var detail_stat_cells: Array[Control] = []
var detail_combat_summary: Label
var detail_skill_row: GridContainer
var detail_skill_count_label: Label
var detail_progress: Label
var detail_progress_block: VBoxContainer
var detail_lock_label: Label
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
# Roster card model framing. The orthographic span matches the detail preview
# camera size; the card actor uses a smaller roster scale, so the character
# stays a thumbnail while showing the full body.
const CARD_CAMERA_SIZE := 3.8
const PREVIEW_CAMERA_SIZE := 3.8
const PREVIEW_CAMERA_EYE_Y := 1.9
const PREVIEW_CAMERA_TARGET_Y := 1.5
const PREVIEW_DEFAULT_ZOOM := 1.0
var preview_zoom: float = PREVIEW_DEFAULT_ZOOM
const PREVIEW_ZOOM_MIN := 0.55
const PREVIEW_ZOOM_MAX := 1.55
const PREVIEW_ZOOM_STEP := 0.12
const CHARACTER_SKILL_AUDIO := preload("res://scripts/character_skill_audio.gd")
const PREVIEW_RUN := preload("res://scripts/augment_run.gd")
const PREVIEW_RANGE := preload("res://scripts/skill_range.gd")
const MARIA_PREVIEW := preload("res://scenes/skills/maria_skill_visual.gd")
const REINA_PREVIEW := preload("res://scenes/skills/reina_augment_combat.gd")
var _preview_span := 0.0
var _preview_framing := 0.0
const MARTIAL_VFX := preload("res://scenes/skills/martial_skill_visual.gd")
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
var _preview_effect_token: int = 0
var _preview_skill_sound_token: int = 0
var _player_scene: PackedScene
var _player_scene_load_attempted := false
var _awaiting_skill_slot_ad := false
var _skill_slot_ad_slot := ""
var _awaiting_character_unlock_ad := false
var _character_unlock_ad_id := ""


func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameManager.current_location = GameManager.Location.CHARACTER_SELECT
	LocalizationManager.locale_changed.connect(_on_locale_changed)
	if is_instance_valid(RewardedAdService):
		RewardedAdService.call_deferred("sync_banner_visibility")
		if not RewardedAdService.reward_completed.is_connected(_on_skill_slot_ad_completed):
			RewardedAdService.reward_completed.connect(_on_skill_slot_ad_completed)
		if not RewardedAdService.reward_cancelled.is_connected(_on_skill_slot_ad_cancelled):
			RewardedAdService.reward_cancelled.connect(_on_skill_slot_ad_cancelled)
		if not RewardedAdService.request_failed.is_connected(_on_skill_slot_ad_failed):
			RewardedAdService.request_failed.connect(_on_skill_slot_ad_failed)
		if not RewardedAdService.state_changed.is_connected(_on_skill_slot_ad_state_changed):
			RewardedAdService.state_changed.connect(_on_skill_slot_ad_state_changed)
		if not RewardedAdService.reward_completed.is_connected(_on_character_unlock_ad_completed):
			RewardedAdService.reward_completed.connect(_on_character_unlock_ad_completed)
		if not RewardedAdService.reward_cancelled.is_connected(_on_character_unlock_ad_cancelled):
			RewardedAdService.reward_cancelled.connect(_on_character_unlock_ad_cancelled)
		if not RewardedAdService.request_failed.is_connected(_on_character_unlock_ad_failed):
			RewardedAdService.request_failed.connect(_on_character_unlock_ad_failed)
		if not RewardedAdService.state_changed.is_connected(_on_character_unlock_ad_state_changed):
			RewardedAdService.state_changed.connect(_on_character_unlock_ad_state_changed)
	GameData.currency_changed.connect(_on_currency_changed)
	if not GameData.data_updated.is_connected(_on_data_updated):
		GameData.data_updated.connect(_on_data_updated)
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


func _on_locale_changed(_locale: String) -> void:
	_refresh_wallet()
	if screen_mode == "roster":
		_show_roster()
	else:
		_update_selected_profile()


func _on_currency_changed(_gold: int, _gems: int) -> void:
	_refresh_wallet()
	if screen_mode == "intro":
		# Only refresh the purchase CTA and lock label. Rebuilding the whole
		# profile would recreate the preview actor and skill cards for a single
		# wallet change, which is both expensive and visually disruptive.
		_refresh_selected_unlock_actions()
		if is_instance_valid(growth_button):
			var profile := GameData.get_character_profile(selected_character_id)
			MobileChrome.update_hero_growth_attention(growth_button, str(profile.get("class_id", "")))

func _on_play_coin_wallet_changed() -> void:
	_refresh_wallet()


func _on_data_updated() -> void:
	if screen_mode == "intro" and is_instance_valid(detail_name):
		_update_selected_profile()
	elif screen_mode == "roster" and is_instance_valid(character_list):
		_populate_characters()

func _refresh_wallet() -> void:
	if is_instance_valid(wallet_box):
		MobileChrome.update_wallet(wallet_box)
	elif is_instance_valid(wallet_label):
		wallet_label.text = tr("UI_WALLET").format([
			String.num_int64(GameData.player_gold),
			String.num_int64(GameData.player_gems)
		])


func _style_character_select_hud(hud: HBoxContainer) -> void:
	# Delegate to the shared enlarged HUD so the character screens and the
	# stage screen keep an identical top bar height.
	MobileChrome.style_large_hud(hud)


func _show_roster() -> void:
	_clear_screen()
	screen_mode = "roster"
	var column := _mount_chrome()
	var hud := MobileChrome.add_hud(column, tr("UI_TITLE_SCREEN"), GameManager.go_to_title)
	wallet_box = MobileChrome.wallet_in(hud)
	_style_character_select_hud(hud)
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
	for entry in [["ALL", tr("UI_FILTER_ALL")], ["OWNED", tr("UI_FILTER_OWNED")], ["MELEE", tr("UI_FILTER_MELEE")], ["RANGED", tr("UI_FILTER_RANGED")]]:
		var chip := MobileChrome.filter_chip(entry[1], roster_filter == entry[0])
		chip.pressed.connect(_set_roster_filter.bind(str(entry[0])))
		filters.add_child(chip)
	var grid := GridContainer.new()
	grid.name = "HeroGrid"
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	# The roster is the primary content on this screen. Let it consume the
	# remaining body height so the 2x2 cards do not stop near the top and leave
	# an oversized empty area above the ad footer.
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.custom_minimum_size.y = _roster_card_height() * 2.0 + 10.0
	body.add_child(grid)
	character_list = grid
	roster_pager = HBoxContainer.new()
	roster_pager.name = "RosterPager"
	roster_pager.alignment = BoxContainer.ALIGNMENT_CENTER
	roster_pager.add_theme_constant_override("separation", 8)
	roster_pager.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pager_previous := UiStyle.make_button("‹", Vector2(48, 38))
	pager_previous.tooltip_text = tr("UI_PREVIOUS_HERO_PAGE")
	pager_previous.pressed.connect(_on_roster_previous_pressed)
	roster_previous_button = pager_previous
	roster_pager.add_child(pager_previous)
	roster_page_label = UiStyle.make_label(tr("UI_PAGE_NUMBER").format([1]), 13, UiStyle.GOLD_BRIGHT)
	roster_page_label.custom_minimum_size.x = 96
	roster_page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	roster_page_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	roster_pager.add_child(roster_page_label)
	var pager_next := UiStyle.make_button("›", Vector2(48, 38))
	pager_next.tooltip_text = tr("UI_NEXT_HERO_PAGE")
	pager_next.pressed.connect(_on_roster_next_pressed)
	roster_next_button = pager_next
	roster_pager.add_child(pager_next)
	body.add_child(roster_pager)
	feedback_label = _add_feedback(body, "")
	_populate_characters()
	call_deferred("_clear_mobile_focus_visual")


func _show_intro() -> void:
	_clear_screen()
	open_intro = false
	screen_mode = "intro"
	var column := _mount_chrome()
	var hud := MobileChrome.add_hud(column, tr("UI_BACK"), _show_roster)
	wallet_box = MobileChrome.wallet_in(hud)
	_style_character_select_hud(hud)
	_refresh_wallet()
	var body := MobileChrome.add_body(column)
	body.add_theme_constant_override("separation", 10)
	# Identity header: keep the requested order visible in one compact row:
	# job mark → level → character name → role.
	var identity := VBoxContainer.new()
	identity.add_theme_constant_override("separation", 2)
	body.add_child(identity)
	_build_detail_panel(identity, false)
	if detail_progress_block != null:
		detail_progress_block.visible = true
		detail_progress_block.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		detail_progress_block.custom_minimum_size.y = 30

	# Center the enlarged 3D portrait above stats and skills.
	var preview_host := PanelContainer.new()
	preview_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_host.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	preview_host.custom_minimum_size.y = clampf(get_viewport_rect().size.y * 0.39, 295.0, 380.0)
	var preview_surface := MobileChrome.surface()
	preview_surface.content_margin_left = 8
	preview_surface.content_margin_right = 8
	preview_surface.content_margin_top = 8
	preview_surface.content_margin_bottom = 8
	preview_host.add_theme_stylebox_override("panel", preview_surface)
	body.add_child(preview_host)
	_build_preview(preview_host)

	var stats_section := VBoxContainer.new()
	stats_section.name = "HeroStatsSection"
	stats_section.visible = true
	stats_section.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	stats_section.add_theme_constant_override("separation", 6)
	body.add_child(stats_section)
	UiStyle.divider(stats_section)
	var stats_heading := HBoxContainer.new()
	stats_heading.add_theme_constant_override("separation", 6)
	stats_section.add_child(stats_heading)
	stats_heading.add_child(MobileChrome.section_label(tr("UI_BASE_STATS")))
	# The headline combat values get their own larger summary card above the
	# six ability chips so HP/ATK/speed read at a glance.
	var summary_card := PanelContainer.new()
	summary_card.name = "CombatSummaryCard"
	var summary_style := UiStyle.frame(UiStyle.TEXT_SURFACE_DARK, Color(UiStyle.GOLD, 0.6), 8, 1)
	summary_style.content_margin_left = 10
	summary_style.content_margin_right = 10
	summary_style.content_margin_top = 6
	summary_style.content_margin_bottom = 6
	summary_card.add_theme_stylebox_override("panel", summary_style)
	stats_section.add_child(summary_card)
	detail_combat_summary = UiStyle.make_label("", 14, UiStyle.IVORY)
	detail_combat_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail_combat_summary.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	detail_combat_summary.autowrap_mode = TextServer.AUTOWRAP_OFF
	detail_combat_summary.max_lines_visible = 1
	detail_combat_summary.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	detail_combat_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary_card.add_child(detail_combat_summary)
	var attr_grid := GridContainer.new()
	attr_grid.columns = 3
	attr_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	attr_grid.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	attr_grid.add_theme_constant_override("h_separation", 4)
	attr_grid.add_theme_constant_override("v_separation", 4)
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
	skills_heading.add_child(MobileChrome.section_label(tr("UI_OWNED_SKILLS")))
	detail_skill_count_label = UiStyle.make_label("", 12, UiStyle.MUTED)
	detail_skill_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	skills_heading.add_child(detail_skill_count_label)
	var skills := GridContainer.new()
	skills.columns = 2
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

	feedback_label = _add_feedback(body, "")
	var footer := MobileChrome.add_footer(column)
	footer.add_theme_constant_override("separation", 10)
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
	roster_page = 0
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
	var default_loadout := CharacterSkillDatabase.get_default_loadout(class_id)
	var skill_map := _get_skill_resource_map(class_id)
	var equipped_count := 0
	for slot_key in CharacterSkillDatabase.COMBAT_SLOTS:
		var slot := str(slot_key)
		var equipped_skill_id := str(loadout.get(slot, ""))
		var preview_skill_id := equipped_skill_id
		var skill: SkillData = skill_map.get(preview_skill_id) as SkillData
		var locked := false
		var tooltip := tr("UI_SKILL_EMPTY_SLOT_TOOLTIP").format([slot.to_upper()])
		var skill_name := tr("UI_EMPTY")
		if skill != null:
			skill_name = _localized_skill_value(skill, "NAME", skill.display_name if not skill.display_name.is_empty() else skill.reference_name)
			if not locked:
				equipped_count += 1
			var kind := tr("UI_PASSIVE_SKILL_TYPE") if skill.cast_type == "passive" else tr("UI_ACTIVE_SKILL_TYPE")
			tooltip = tr("UI_SKILL_PREVIEW_SLOT_TOOLTIP").format([slot.to_upper(), kind])
			if locked:
				tooltip = tr("UI_SKILL_LOCKED_SLOT_TOOLTIP").format([slot.to_upper(), GameData.CHARACTER_SKILL_SLOT_PRICE])
			if slot == "r":
				var cast_hint := tr("UI_ULTIMATE_MANUAL_READY") if skill.manual_ultimate else tr("UI_ULTIMATE_AUTO_ONLY")
				tooltip = tr("UI_ULTIMATE_SLOT_TOOLTIP").format([cast_hint, tooltip])
		var card := Control.new()
		card.name = "SkillCard_%s" % slot.to_upper()
		card.custom_minimum_size = Vector2(0, 112)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		card.set_meta("skill_id", preview_skill_id)
		card.set_meta("locked", locked)
		var button := Button.new()
		button.name = "SkillCardButton"
		button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		button.tooltip_text = tooltip
		button.set_meta("skill_id", preview_skill_id)
		# Locked and empty slots read as inactive: deeper faces with a dimmer
		# trim. Locked cards keep a subtle gold hint so the purchase state is
		# still discoverable.
		var face := Color("#2a2318") if locked else (UiStyle.TEXT_SURFACE_DARK if skill != null else Color("#1a1e23"))
		var edge := Color(UiStyle.GOLD, 0.55) if locked else (UiStyle.STEEL_DARK if skill != null else Color(UiStyle.STEEL_DARK, 0.55))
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
		var icon_holder := Control.new()
		icon_holder.custom_minimum_size = Vector2(46.0, 46.0)
		# The icon itself is informational. Stop its click from bubbling to the
		# locked-card purchase button; playback is offered beside the damage line.
		icon_holder.mouse_filter = Control.MOUSE_FILTER_STOP if skill != null else Control.MOUSE_FILTER_IGNORE
		main_row.add_child(icon_holder)
		var icon := UiStyle.make_label(skill.icon if skill != null else "-", 22, UiStyle.IVORY if skill != null else UiStyle.MUTED)
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_holder.add_child(icon)
		var text_column := VBoxContainer.new()
		text_column.alignment = BoxContainer.ALIGNMENT_CENTER
		text_column.add_theme_constant_override("separation", 1)
		text_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		main_row.add_child(text_column)
		var caption_text := tr("UI_SKILL_SLOT_CAPTION_LOCKED").format([slot.to_upper(), skill_name]) if locked else tr("UI_SKILL_SLOT_CAPTION").format([slot.to_upper(), skill_name])
		var caption := UiStyle.make_label(caption_text, SKILL_SLOT_FONT_SIZE, UiStyle.GOLD_BRIGHT if locked else (UiStyle.IVORY if skill != null else UiStyle.MUTED))
		caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text_column.add_child(caption)
		if skill != null:
			var description_text := _localized_skill_value(skill, "DESCRIPTION", skill.description if not skill.description.is_empty() else skill.reference_description)
			var description := UiStyle.make_label(description_text, 11, UiStyle.MUTED)
			# Skill descriptions finish on a single line. clip_text keeps the
			# long description from widening the 3-column skill grid.
			description.autowrap_mode = TextServer.AUTOWRAP_OFF
			description.max_lines_visible = 1
			description.clip_text = true
			description.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			description.mouse_filter = Control.MOUSE_FILTER_IGNORE
			text_column.add_child(description)
		var damage_text := tr("UI_SKILL_EQUIP_REQUIRED") if skill == null else (tr("UI_SKILL_UNLOCK_GEM_SHORT").format([GameData.CHARACTER_SKILL_SLOT_PRICE]) if locked else _skill_damage_text(skill, preview_skill_id))
		var damage_row := HBoxContainer.new()
		damage_row.add_theme_constant_override("separation", 5)
		damage_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		damage_row.alignment = BoxContainer.ALIGNMENT_CENTER
		damage_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(damage_row)
		var damage := UiStyle.make_label(damage_text, 11, UiStyle.GOLD_BRIGHT if locked else (UiStyle.GOLD if skill != null else UiStyle.MUTED))
		damage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		damage.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		damage.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		damage.mouse_filter = Control.MOUSE_FILTER_IGNORE
		damage_row.add_child(damage)
		if skill != null:
			var preview_button := Button.new()
			preview_button.name = "PreviewButton"
			preview_button.text = "▶"
			preview_button.custom_minimum_size = Vector2(28, 22)
			preview_button.tooltip_text = tr("UI_SKILL_PREVIEW_LOCKED").format([skill_name]) if locked else tr("UI_SKILL_PREVIEW").format([skill_name])
			preview_button.accessibility_name = tr("UI_SKILL_PREVIEW").format([skill_name])
			UiStyle.skin_button(preview_button, UiStyle.TEXT_SURFACE_DARK if locked else UiStyle.INK_SOFT, UiStyle.STEEL, UiStyle.GOLD_BRIGHT)
			preview_button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(11))
			preview_button.mouse_filter = Control.MOUSE_FILTER_STOP
			preview_button.pressed.connect(_play_skill_preview.bind(skill, preview_skill_id, slot))
			damage_row.add_child(preview_button)
		if skill != null:
			if locked:
				button.pressed.connect(_buy_locked_skill_slot.bind(slot, preview_skill_id))
			else:
				# The entire unlocked card is a convenient mobile hit target. The
				# small ▶ button remains available for a clearly labelled action,
				# while locked cards keep their existing purchase behavior.
				button.pressed.connect(_play_skill_preview.bind(skill, preview_skill_id, slot))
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
			info_button.tooltip_text = tr("UI_SKILL_DETAILS").format([skill_name])
			info_button.accessibility_name = tr("UI_SKILL_DETAILS").format([skill_name])
			UiStyle.skin_button(info_button, UiStyle.TEXT_SURFACE_DARK, UiStyle.STEEL, UiStyle.GOLD_BRIGHT)
			info_button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(18))
			info_button.pressed.connect(_show_skill_info.bind(skill, preview_skill_id, slot))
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
			return tr("UI_SKILL_HEAL_PERCENT").format([float(breakdown.get("heal_ratio", 0.0)) * 100.0])
		"passive":
			return tr("UI_PASSIVE_EFFECT")
		"damage":
			var damage_type := tr("UI_DAMAGE_TYPE_MAGIC") if (not not (breakdown.get("uses_magic", false))) else tr("UI_DAMAGE_TYPE_PHYSICAL")
			return tr("UI_SKILL_DAMAGE_SUMMARY").format([damage_type, roundi(float(breakdown.get("damage", 0.0)))])
	return tr("UI_SKILL_DATA_MISSING")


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
	# In-run augment bonuses affect the active hero preview.
	var attack_multiplier := GameData.attack_damage_mult if selected_character_id == GameData.get_leader_id() else 1.0
	var run_attack_bonus := attack_multiplier - 1.0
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
		"run_attack_bonus": run_attack_bonus,
		"bonus_multiplier": multiplier,
		"damage": damage,
	}


func _stat_effect_value(stats: StatManager, stat_name: String) -> float:
	match stat_name:
		"STR": return stats.phys_atk()
		"AGI": return stats.base_spd * stats.move_speed_multiplier()
		"VIT": return stats.max_hp()
		"INT": return stats.mag_atk()
		"DEX": return stats.cast_speed() * 100.0
		"LUK": return stats.crit_rate()
	return 0.0


func _stat_effect_format(stat_name: String, value: float) -> String:
	match stat_name:
		"STR": return tr("UI_STAT_EFFECT_STR").format([value])
		"AGI": return tr("UI_STAT_EFFECT_AGI").format([value])
		"VIT": return tr("UI_STAT_EFFECT_VIT").format([value])
		"INT": return tr("UI_STAT_EFFECT_INT").format([value])
		"DEX": return tr("UI_STAT_EFFECT_DEX").format([value])
		"LUK": return tr("UI_STAT_EFFECT_LUK").format([value])
	return "%.1f" % value


func _stat_formula_text(stats: StatManager, stat_name: String) -> String:
	match stat_name:
		"STR": return tr("UI_STAT_FORMULA_STR").format([stats.base_atk, stats.get_stat("STR"), int(stats.base_stats.STR), StatManager.STR_ATTACK_PER_POINT])
		"AGI": return tr("UI_STAT_FORMULA_AGI").format([stats.base_spd, stats.get_stat("AGI"), int(stats.base_stats.AGI), StatManager.AGI_MOVE_SPEED_PER_POINT])
		"VIT": return tr("UI_STAT_FORMULA_VIT").format([stats.base_hp, stats.get_stat("VIT"), int(stats.base_stats.VIT), StatManager.VIT_HP_PER_POINT])
		"INT": return tr("UI_STAT_FORMULA_INT").format([stats.get_stat("INT"), int(stats.base_stats.INT), StatManager.INT_MAGIC_ATTACK_PER_POINT])
		"DEX": return tr("UI_STAT_FORMULA_DEX").format([stats.get_stat("DEX"), int(stats.base_stats.DEX), StatManager.DEX_CAST_SPEED_PER_POINT])
		"LUK": return tr("UI_STAT_FORMULA_LUK").format([stats.get_stat("LUK"), int(stats.base_stats.LUK), StatManager.LUK_CRIT_PER_POINT])
	return ""


func _show_skill_info(skill: SkillData, skill_id: String, slot: String) -> void:
	if skill == null:
		return
	var skill_name := _localized_skill_value(skill, "NAME", skill.display_name if not skill.display_name.is_empty() else skill.reference_name)
	var description := _localized_skill_value(skill, "DESCRIPTION", skill.description.strip_edges()).strip_edges()
	if description.is_empty():
		description = _localized_skill_value(skill, "DESCRIPTION", skill.reference_description.strip_edges()).strip_edges()
	var skill_type := tr("UI_PASSIVE_SKILL_TYPE") if skill.cast_type == "passive" else (tr("UI_HEAL_SKILL_TYPE") if skill.cast_type == "heal" else tr("UI_ACTIVE_SKILL_TYPE"))
	var level := int(GameData.skill_levels.get(skill_id, 1))
	if description.is_empty():
		description = _fallback_skill_description(skill, skill_id, skill_type)
	var details: Array[Dictionary] = [
		{"label": tr("UI_EQUIPPED_SLOT"), "value": slot.to_upper()},
		{"label": tr("UI_SKILL_TYPE_LABEL"), "value": skill_type},
		{"label": tr("UI_SKILL_LEVEL_LABEL"), "value": "Lv.%d" % level},
	]
	if skill.cooldown > 0.0:
		details.append({"label": tr("UI_COOLDOWN"), "value": "%.1fs" % skill.cooldown})
	var displayed_range := _skill_range_for_display(skill)
	if displayed_range > 0.0:
		details.append({"label": tr("UI_RANGE"), "value": "%.1fm" % displayed_range})

	var breakdown := _skill_damage_breakdown(skill, skill_id)
	match str(breakdown.get("kind", "")):
		"damage":
			var attack_type := tr("UI_LINKED_STAT_INT") if (not not (breakdown.get("uses_magic", false))) else tr("UI_LINKED_STAT_STR")
			var power := float(breakdown.get("power", 0.0))
			var total_ratio := float(breakdown.get("total_ratio", 0.0))
			var attack_multiplier := float(breakdown.get("attack_damage_mult", 1.0))
			var run_attack_bonus := float(breakdown.get("run_attack_bonus", 0.0))
			var bonus_multiplier := float(breakdown.get("bonus_multiplier", 1.0))
			var damage := roundi(float(breakdown.get("damage", 0.0)))
			details.append({"label": tr("UI_BASE_STAT_VALUE").format([attack_type]), "value": "%.1f" % power})
			if absf(run_attack_bonus) > 0.001:
				details.append({"label": tr("UI_BATTLE_ATTACK_BONUS"), "value": "+%.0f%%" % (run_attack_bonus * 100.0)})
			details.append({"label": tr("UI_CURRENT_LEVEL_COEFFICIENT"), "value": "×%.3f" % float(breakdown.get("ratio", 0.0))})
			details.append({"label": tr("UI_TOTAL_SKILL_COEFFICIENT"), "value": "×%.3f" % total_ratio})
			details.append({"label": tr("UI_ATTACK_BONUS_TOTAL"), "value": "×%.2f" % attack_multiplier})
			details.append({"label": tr("UI_BATTLE_DAMAGE_BONUS"), "value": "×%.2f" % bonus_multiplier})
			details.append({
				"label": tr("UI_DAMAGE_CALCULATION"),
				"value": "%.1f × %.2f × %.3f × %.2f = %d" % [
					power, attack_multiplier, total_ratio, bonus_multiplier, damage
				],
			})
			details.append({"label": tr("UI_FINAL_EXPECTED_DAMAGE"), "value": "%d" % damage})
		"heal":
			details.append({
				"label": tr("UI_MAX_HP_HEAL"),
				"value": "%.0f%%" % (float(breakdown.get("heal_ratio", 0.0)) * 100.0),
			})
		"passive":
			if str(breakdown.get("handler", "")) == "regen_after_damage":
				details.append({
					"label": tr("UI_HEAL_DELAY"),
					"value": "%.1fs" % float(breakdown.get("regen_delay", 0.0)),
				})
				details.append({
					"label": tr("UI_HEAL_PER_SECOND"),
					"value": tr("UI_MAX_HP_PERCENT").format([float(breakdown.get("hp_regen_ratio", 0.0)) * 100.0]),
				})
			elif not description.is_empty():
				details.append({"label": tr("UI_PASSIVE_EFFECT"), "value": description})
	UiFeedback.show_detail_popup(
		skill_name,
		description,
		skill.icon,
		tr("UI_SKILL_SLOT_LEVEL_SUMMARY").format([slot.to_upper(), skill_type, level]),
		details
	)


func _skill_range_for_display(skill: SkillData) -> float:
	var definition := skill.to_game_dictionary()
	var skill_range := float(definition.get("range", 0.0))
	return skill_range * PREVIEW_RANGE.multiplier(0.0, 0.0)


## Skill resources should always provide a description, but older custom
## characters may only have gameplay values. Summarize them so the popup never
## opens with an empty description area.
func _fallback_skill_description(skill: SkillData, skill_id: String, skill_type: String) -> String:
	var parts: Array[String] = [tr("UI_SKILL_TYPE_NAMED").format([skill_type])]
	var breakdown := _skill_damage_breakdown(skill, skill_id)
	match str(breakdown.get("kind", "")):
		"damage":
			var damage_type := tr("UI_DAMAGE_TYPE_MAGIC") if (not not (breakdown.get("uses_magic", false))) else tr("UI_DAMAGE_TYPE_PHYSICAL")
			parts.append(tr("UI_SKILL_DAMAGE_SUMMARY").format([damage_type, roundi(float(breakdown.get("damage", 0.0)))]))
		"heal":
			parts.append(tr("UI_MAX_HP_PERCENT_HEAL").format([float(breakdown.get("heal_ratio", 0.0)) * 100.0]))
		"passive":
			parts.append(tr("UI_PASSIVE_EFFECT_APPLIED"))
	if skill.cooldown > 0.0:
		parts.append(tr("UI_COOLDOWN_SECONDS").format([skill.cooldown]))
	var displayed_range := _skill_range_for_display(skill)
	if displayed_range > 0.0:
		parts.append(tr("UI_RANGE_METER").format([displayed_range]))
	parts.append(tr("UI_SKILL_FALLBACK_DESCRIPTION"))
	var result := ""
	for part in parts:
		result = part if result.is_empty() else result + " · " + part
	return result


func _on_empty_skill_slot_pressed(slot: String) -> void:
	if feedback_label:
		feedback_label.text = tr("UI_EMPTY_SKILL_SLOT").format([slot.to_upper()])


func _buy_locked_skill_slot(slot: String, _skill_id: String) -> void:
	if selected_character_id.is_empty() or _awaiting_skill_slot_ad:
		return
	if GameData.player_gems < GameData.CHARACTER_SKILL_SLOT_PRICE:
		UiFeedback.confirm_yes_no(
			tr("UI_GEMS_SHORT"),
			tr("UI_SKILL_SLOT_PURCHASE_GEMS_SHORT").format([GameData.CHARACTER_SKILL_SLOT_PRICE, GameData.SKILL_SLOT_AD_GEM_REWARD]),
			Callable(self, "_request_skill_slot_ad").bind(slot)
		)
		return
	UiFeedback.confirm_yes_no(
		tr("UI_BUY_SKILL"),
		tr("UI_CONFIRM_BUY_SKILL_SLOT").format([slot.to_upper(), GameData.CHARACTER_SKILL_SLOT_PRICE]),
		Callable(self, "_confirm_buy_locked_skill_slot").bind(slot)
	)


func _confirm_buy_locked_skill_slot(slot: String) -> void:
	if selected_character_id.is_empty() or _awaiting_skill_slot_ad:
		return
	if GameData.player_gems < GameData.CHARACTER_SKILL_SLOT_PRICE:
		if feedback_label:
			feedback_label.text = tr("UI_NOT_ENOUGH_GEMS")
			feedback_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.35))
		return
	var error_text := GameData.buy_character_skill_slot(selected_character_id, slot)
	if not error_text.is_empty():
		if feedback_label:
			feedback_label.text = error_text
			feedback_label.add_theme_color_override("font_color", UiStyle.GOLD_BRIGHT if GameData.player_gems >= GameData.CHARACTER_SKILL_SLOT_PRICE else Color(1.0, 0.45, 0.35))
		return
	if feedback_label:
		feedback_label.text = tr("UI_SKILL_SLOT_UNLOCKED").format([slot.to_upper()])
		feedback_label.add_theme_color_override("font_color", UiStyle.GOLD_BRIGHT)
	_refresh_wallet()
	_update_selected_profile()


func _request_skill_slot_ad(slot: String) -> void:
	if _awaiting_skill_slot_ad or selected_character_id.is_empty():
		return
	_skill_slot_ad_slot = slot
	if RewardedAdService.request_rewarded_ad("skill_slot_diamonds", selected_character_id):
		_awaiting_skill_slot_ad = true
		if is_instance_valid(feedback_label):
			feedback_label.text = tr("UI_AD_WAITING_AUTO")
		return
	_skill_slot_ad_slot = ""
	UiFeedback.show_error(tr("UI_AD_PREPARE_FAILED"))


func _on_skill_slot_ad_completed(reward_type: String, request_id: int) -> void:
	if reward_type != "skill_slot_diamonds" or not _awaiting_skill_slot_ad:
		return
	_awaiting_skill_slot_ad = false
	var slot := _skill_slot_ad_slot
	_skill_slot_ad_slot = ""
	if not GameData.grant_rewarded_ad_reward(reward_type, request_id):
		UiFeedback.show_error(tr("UI_AD_REWARD_SAVE_FAILED"))
		return
	var gems_before_purchase := GameData.player_gems
	# Always run the purchase transaction after the ad reward. The GameData
	# method performs the >= 150 check itself, so an exact 150 balance is also
	# charged and unlocked instead of being left in a preview-only state.
	var purchase_error := GameData.buy_character_skill_slot(selected_character_id, slot)
	var purchased := purchase_error.is_empty() and GameData.player_gems < gems_before_purchase
	UiFeedback.show_reward(tr("UI_AD_REWARD_RECEIVED"), [tr("UI_GEMS_PLUS_COUNT").format([GameData.SKILL_SLOT_AD_GEM_REWARD])])
	if purchased:
		UiFeedback.show_success(tr("UI_SKILL_SLOT_UNLOCKED_SHORT").format([slot.to_upper()]))
	elif not purchase_error.is_empty() or GameData.player_gems < GameData.CHARACTER_SKILL_SLOT_PRICE:
		UiFeedback.show_info(tr("UI_SKILL_SLOT_NEED_GEMS").format([slot.to_upper()]))
	_refresh_wallet()
	_update_selected_profile()


func _on_skill_slot_ad_cancelled(_request_id: int) -> void:
	if not _awaiting_skill_slot_ad:
		return
	_awaiting_skill_slot_ad = false
	_skill_slot_ad_slot = ""
	UiFeedback.show_info(tr("UI_AD_WATCH_CANCELLED"))


func _on_skill_slot_ad_failed(message: String) -> void:
	if not _awaiting_skill_slot_ad:
		return
	_awaiting_skill_slot_ad = false
	_skill_slot_ad_slot = ""
	UiFeedback.show_error(message)


func _on_skill_slot_ad_state_changed(state: String) -> void:
	if not _awaiting_skill_slot_ad or not is_instance_valid(feedback_label):
		return
	if state == "showing":
		feedback_label.text = tr("UI_AD_PLAYING")
	elif state == "loading" or state == "initializing":
		feedback_label.text = tr("UI_AD_WAITING_AUTO")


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
	var skill_name := _localized_skill_value(skill, "NAME", skill.display_name if not skill.display_name.is_empty() else skill.reference_name)
	if preview_player == null or not is_instance_valid(preview_player.model_animation_player):
		if feedback_label:
			feedback_label.text = tr("UI_LOAD_PREVIEW_FIRST")
		return
	var player: AnimationPlayer = preview_player.model_animation_player
	var clips: Dictionary = preview_player.model_clips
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
			feedback_label.text = tr("UI_MOTION_NOT_FOUND").format([skill_name])
		return
	preview_skill_clips = sequence
	preview_skill_index = 0
	_preview_effect_token += 1
	_clear_preview_skill_effects()
	preview_player.ensure_preview_idle()
	_set_preview_skill_card(loadout_skill_id)
	if preview_model_label != null:
		preview_model_label.text = tr("UI_BASIC_SKILL_PREVIEW").format([skill_name])
		preview_model_label.add_theme_color_override("font_color", UiStyle.GOLD_BRIGHT)
	_play_preview_skill_clip()
	var pack := _preview_pack_skill(skill, slot.to_lower())
	var contact_times: PackedFloat32Array = pack.get("effect_sequence_delays", skill.effect_sequence_delays)
	contact_times = contact_times.duplicate()
	if contact_times.is_empty():
		contact_times.append(skill.impact_delay)
	contact_times[0] = maxf(contact_times[0], float(pack.get("dash_duration", 0.0)))
	MARTIAL_VFX.start(preview_player, preview_player.character_model, player,
		skill.motion_vfx, skill.motion_vfx_times, skill.effect_color, 0, Vector3.ZERO, false, contact_times)
	if pack.is_empty():
		_schedule_preview_skill_effects(skill, _preview_effect_token)
	else:
		_preview_span = pack["reach"]
		for index in contact_times.size():
			get_tree().create_timer(contact_times[index], false).timeout.connect(
				_draw_pack_preview.bind(pack, index, index == contact_times.size() - 1, _preview_effect_token))
	_play_preview_skill_sound(slot, skill)


# A private tier-zero snapshot keeps the selected hero independent of the active run.
func _preview_pack_skill(skill: SkillData, slot: String) -> Dictionary:
	if slot not in CharacterSkillDatabase.COMBAT_SLOTS:
		return {}
	var run := PREVIEW_RUN.new()
	run.start(CharacterRegistry.get_by_id(preview_player.current_appearance), {slot: skill.id})
	if run.battle_level_cap() == 0 or run.get_state(skill.id).is_empty():
		return {}
	var pack := run.definition(skill.id, skill.to_game_dictionary())
	pack["skill_slot"] = slot
	var maria := bool(pack.get("maria_branching", false))
	if maria and not MARIA_PREVIEW.COLORS.has(skill.effect_visual):
		return {}
	var reach := float(pack["range"]) * PREVIEW_RANGE.multiplier(0.0, 0.0)
	pack["reach"] = reach * SkillEffectBase.slot_hitbox_scale(pack) * (SkillEffectBase.HITBOX_VISUAL_SCALE if maria else 1.0)
	pack["width"] = float(pack.get("maria_half_width" if maria else "reina_half_width", 1.0)) * SkillEffectBase.HITBOX_WIDTH_SCALE * SkillEffectBase.slot_width_scale(pack)
	pack["angle"] = 1.04 * SkillEffectBase.slot_width_scale(pack)
	return pack


func _draw_pack_preview(pack: Dictionary, beat: int, final: bool, token: int) -> void:
	if token != _preview_effect_token or not is_instance_valid(preview_player):
		return
	var host := Node3D.new()
	host.set_meta("_preview_skill_effect", true)
	preview_player.add_child(host)
	host.create_tween().tween_callback(host.queue_free).set_delay(0.75)
	var facing := preview_player.get_facing_direction()
	var origin := preview_player.global_position
	if pack["maria_branching"]:
		var style := str(pack["effect_visual"])
		MARIA_PREVIEW.impact(host, preview_player, origin, facing, style, pack["reach"], pack["width"],
			pack["angle"], MARIA_PREVIEW.COLORS[style], beat, final, 1.0, 0)
	else:
		var slot := str(pack["skill_slot"])
		var anchor := REINA_PREVIEW.limb_anchor(preview_player, slot, beat, final, facing,
			str(pack.get("motion_vfx", "")))
		REINA_PREVIEW.draw_impact(host, slot, origin, anchor.call(), anchor, facing, pack["reach"],
			pack["width"], pack["angle"], {"visual_tier": 0, "fx": {}, "playback_rate": 1.0},
			beat, final, pack["augment_shape"])


func _schedule_preview_skill_effects(skill: SkillData, token: int) -> void:
	if skill == null or skill.effect_scene == null or not is_inside_tree():
		return
	var impact_times := skill.effect_sequence_delays
	if impact_times.is_empty():
		impact_times.append(maxf(0.0, skill.impact_delay))
	for index in impact_times.size():
		var delay := maxf(0.0, float(impact_times[index]))
		if delay <= 0.0:
			call_deferred("_spawn_preview_skill_effect", skill, index, token)
		else:
			get_tree().create_timer(delay, false).timeout.connect(
				_spawn_preview_skill_effect.bind(skill, index, token))


func _spawn_preview_skill_effect(skill: SkillData, sequence_index: int, token: int) -> void:
	if token != _preview_effect_token or skill == null or skill.effect_scene == null:
		return
	if preview_player == null or not is_instance_valid(preview_player) or not preview_player.is_inside_tree():
		return
	var definition := skill.to_game_dictionary()
	definition["effect_sequence_index"] = sequence_index
	definition["resolved_damage"] = 0.0
	var range_multiplier := PREVIEW_RANGE.multiplier(0.0, 0.0)
	definition["range_multiplier"] = range_multiplier
	definition["effect_range"] = maxf(0.1, skill.range * range_multiplier)
	definition["visual_only"] = true
	var direction := preview_player.get_facing_direction()
	if direction.is_zero_approx():
		direction = -preview_player.global_basis.z
	var count := 1
	if str(definition.get("cast_pattern", "")) == "fan":
		count = maxi(1, int(definition.get("projectile_count", 3)))
	var spread := float(definition.get("spread_radians", 0.0))
	for projectile_index in range(count):
		var angle := (float(projectile_index) - float(count - 1) * 0.5) * spread
		var effect := skill.effect_scene.instantiate() as SkillEffectBase
		if effect == null:
			push_warning("상세 미리보기 효과 씬은 SkillEffectBase를 상속해야 합니다: %s" % skill.effect_scene.resource_path)
			return
		effect.set_meta("_preview_skill_effect", true)
		effect.set_meta("resolved_damage", 0.0)
		effect.set_meta("range_multiplier", range_multiplier)
		effect.set_meta("effect_range", float(definition["effect_range"]))
		effect.set_meta("hitbox_width_multiplier", skill.hitbox_width_multiplier)
		effect.set_meta("hitbox_range_multiplier", skill.hitbox_range_multiplier)
		effect.configure_footprint(definition)
		preview_player.add_child(effect)
		# SkillEffectBase is intentionally visual-only in the detail preview. Some
		# concrete effects set their collision properties in _ready(), so apply
		# this guard both before and after the scene enters the tree.
		effect.collision_layer = 0
		effect.collision_mask = 0
		effect.monitoring = false
		effect.monitorable = false
		effect.cast(preview_player, null, direction.rotated(Vector3.UP, angle), 1.0, definition)
		effect.collision_layer = 0
		effect.collision_mask = 0
		effect.monitoring = false
		effect.monitorable = false


func _clear_preview_skill_effects() -> void:
	_preview_span = 0.0
	if preview_player == null or not is_instance_valid(preview_player):
		return
	for child in preview_player.get_children():
		if child.get_meta("_preview_skill_effect", false):
			child.queue_free()


func _play_preview_skill_sound(slot: String, skill: SkillData) -> void:
	if slot.is_empty():
		return
	_preview_skill_sound_token += 1
	if is_instance_valid(_preview_skill_audio):
		_preview_skill_audio.stop()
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
	var delay := CHARACTER_SKILL_AUDIO.get_skill_delay(slot, skill, 1.0, character)
	if delay <= 0.0:
		_play_preview_skill_stream(token, stream)
		return
	get_tree().create_timer(delay, false).timeout.connect(
		_play_preview_skill_stream.bind(token, stream))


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
		var button := card.get_node_or_null("SkillCardButton") as Button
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
	preview_model_label.text = tr("UI_DRAG_TO_ROTATE")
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
	var animation: Animation = preview_player.model_animation_player.get_animation(clip_name)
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
	_preview_span = 0.0
	_set_preview_skill_card("")
	_reset_preview_model_label()
	preview_player.ensure_preview_idle()


func _clear_screen():
	_preview_skill_sound_token += 1
	_preview_effect_token += 1
	_clear_preview_skill_effects()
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
	detail_skill_row = null
	detail_skill_count_label = null
	detail_combat_summary = null
	detail_lock_label = null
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
		back.tooltip_text = tr("UI_BACK_TO_PREVIOUS")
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
	var button := MobileChrome.screen_secondary_button(tr("UI_HERO_GROWTH"), Vector2(0, 52))
	button.tooltip_text = tr("UI_GROW_HERO_BY_AD")
	button.pressed.connect(_open_growth)
	return button


func _create_deploy_button() -> Button:
	var button := MobileChrome.screen_primary_button(tr("UI_SELECT_STAGE"), Vector2(0, 52))
	button.tooltip_text = tr("UI_GO_TO_DUNGEON_PREP")
	button.pressed.connect(_on_primary_action_pressed)
	return button


func _on_primary_action_pressed() -> void:
	if selected_character_id.is_empty():
		return
	var profile := GameData.get_character_profile(selected_character_id)
	var class_id := str(profile.get("class_id", GameData.FIGHTER_ID))
	if not GameData.is_character_unlocked(class_id):
		_request_buy_selected_character(class_id)
		return
	_enter_selected_character()


func _request_buy_selected_character(class_id: String) -> void:
	if _awaiting_character_unlock_ad:
		return
	var character := CharacterRegistry.get_by_id(class_id)
	if character == null:
		UiFeedback.show_error(tr("UI_HERO_DATA_MISSING"))
		return
	var cost := GameData.get_character_unlock_cost(class_id)
	var error_text := GameData.get_character_purchase_error(class_id)
	if not error_text.is_empty():
		if GameData.player_gems < cost:
			UiFeedback.confirm_with_buttons(
				tr("UI_GEMS_SHORT"),
				tr("UI_HERO_BUY_GEMS_SHORT_CONFIRM").format([character.display_name, cost, GameData.player_gems, GameData.CHARACTER_UNLOCK_AD_GEM_REWARD]),
				tr("UI_WATCH_AD"),
				tr("UI_CLOSE"),
				Callable(self, "_request_character_unlock_ad").bind(class_id)
			)
		else:
			UiFeedback.show_error(error_text)
		return
	UiFeedback.confirm_with_buttons(
		tr("UI_BUY_HERO"),
		tr("UI_HERO_BUY_GEMS_CONFIRM").format([character.display_name, cost, GameData.player_gems]),
		tr("UI_BUY_WITH_GEMS"),
		tr("UI_CANCEL"),
		Callable(self, "_confirm_buy_selected_character").bind(class_id)
	)


func _confirm_buy_selected_character(class_id: String) -> void:
	var character := CharacterRegistry.get_by_id(class_id)
	var error_text := GameData.buy_character(class_id)
	if not error_text.is_empty():
		UiFeedback.show_error(error_text)
		if feedback_label:
			feedback_label.text = error_text
			feedback_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.35))
		return
	_refresh_wallet()
	_update_selected_profile()
	var display_name := _localized_character_value(class_id, "NAME", character.display_name if character != null else class_id)
	UiFeedback.show_success(tr("UI_HERO_PURCHASE_SUCCESS").format([display_name]))
	if feedback_label:
		feedback_label.text = tr("UI_HERO_PURCHASED").format([display_name])
		feedback_label.add_theme_color_override("font_color", UiStyle.GOLD_BRIGHT)


func _request_character_unlock_ad(class_id: String) -> void:
	if _awaiting_character_unlock_ad or class_id.is_empty():
		return
	_character_unlock_ad_id = class_id
	if RewardedAdService.request_rewarded_ad("character_unlock_diamonds", class_id):
		_awaiting_character_unlock_ad = true
		if is_instance_valid(feedback_label):
			feedback_label.text = tr("UI_AD_WAITING_AUTO")
		return
	_character_unlock_ad_id = ""
	UiFeedback.show_error(tr("UI_AD_PREPARE_FAILED"))


func _on_character_unlock_ad_completed(reward_type: String, request_id: int) -> void:
	if reward_type != "character_unlock_diamonds" or not _awaiting_character_unlock_ad:
		return
	_awaiting_character_unlock_ad = false
	var class_id := _character_unlock_ad_id
	_character_unlock_ad_id = ""
	if not GameData.grant_rewarded_ad_reward(reward_type, request_id):
		UiFeedback.show_error(tr("UI_AD_REWARD_SAVE_FAILED"))
		return
	UiFeedback.show_reward(tr("UI_AD_REWARD_RECEIVED"), [tr("UI_GEMS_PLUS_COUNT").format([GameData.CHARACTER_UNLOCK_AD_GEM_REWARD])])
	_refresh_wallet()
	_refresh_selected_unlock_actions()
	# 광고 시청만으로 구매를 확정하지 않고, 보상 후 같은 구매 확인을
	# 다시 보여 주어 다이아 차감에 대한 사용자의 확인을 유지합니다.
	_request_buy_selected_character(class_id)


func _on_character_unlock_ad_cancelled(_request_id: int) -> void:
	if not _awaiting_character_unlock_ad:
		return
	_awaiting_character_unlock_ad = false
	_character_unlock_ad_id = ""
	UiFeedback.show_info(tr("UI_AD_WATCH_CANCELLED"))


func _on_character_unlock_ad_failed(message: String) -> void:
	if not _awaiting_character_unlock_ad:
		return
	_awaiting_character_unlock_ad = false
	_character_unlock_ad_id = ""
	UiFeedback.show_error(message)


func _on_character_unlock_ad_state_changed(state: String) -> void:
	if not _awaiting_character_unlock_ad or not is_instance_valid(feedback_label):
		return
	if state == "showing":
		feedback_label.text = tr("UI_AD_PLAYING")
	elif state == "loading" or state == "initializing":
		feedback_label.text = tr("UI_AD_WAITING_AUTO")


func _open_growth() -> void:
	if selected_character_id.is_empty():
		return
	var profile := GameData.get_character_profile(selected_character_id)
	var class_id := str(profile.get("class_id", GameData.FIGHTER_ID))
	if not GameData.is_character_unlocked(class_id):
		UiFeedback.show_info(tr("UI_HERO_LOCKED_BUY_FIRST"))
		return
	if not GameData.activate_character_profile(selected_character_id):
		feedback_label.text = tr("UI_HERO_ACTIVATION_FAILED")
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
	detail_name_row = HBoxContainer.new()
	detail_name_row.add_theme_constant_override("separation", 6)
	detail_name_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(detail_name_row)
	detail_class_icon = UiStyle.make_label("", 22 if portrait else 27, UiStyle.IVORY)
	detail_class_icon.custom_minimum_size.x = 30
	detail_class_icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	detail_name_row.add_child(detail_class_icon)
	detail_level_label = UiStyle.make_label("", 14 if portrait else 17, UiStyle.GOLD_BRIGHT)
	detail_level_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	detail_name_row.add_child(detail_level_label)
	detail_name = UiStyle.make_title("", 24 if portrait else 31)
	# Size the name to its own text so the role sits right next to it. The role
	# label absorbs the remaining width and trims with an ellipsis.
	detail_name.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	detail_name.autowrap_mode = TextServer.AUTOWRAP_OFF
	detail_name.max_lines_visible = 1
	detail_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	detail_subtitle = UiStyle.make_label("", 13 if portrait else 16, UiStyle.GOLD_BRIGHT if portrait else UiStyle.MUTED)
	detail_subtitle.visible = false
	detail_subtitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_subtitle.max_lines_visible = 4
	detail_subtitle.clip_text = false
	detail_subtitle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	detail_subtitle.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	detail_name_row.add_child(detail_name)
	detail_name_row.add_child(detail_subtitle)
	detail_lock_label = UiStyle.make_label("", 13 if portrait else 15, Color("#f2c46d"))
	detail_lock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	detail_lock_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_lock_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_lock_label.visible = false
	panel.add_child(detail_lock_label)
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
	var progress_block := VBoxContainer.new()
	progress_block.add_theme_constant_override("separation", 2)
	panel.add_child(progress_block)
	detail_progress_block = progress_block
	detail_progress_block.visible = include_stats
	detail_progress = UiStyle.make_label("", 15, UiStyle.MUTED)
	detail_progress.autowrap_mode = TextServer.AUTOWRAP_OFF
	detail_progress.max_lines_visible = 1
	detail_progress.clip_text = true
	detail_progress.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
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
		button.custom_minimum_size = Vector2(0, 46)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.tooltip_text = tr("UI_STAT_DETAILS").format([_attribute_name(stat_name)])
		UiStyle.skin_button(button, Color("#263039"), Color("#a47b3d"), UiStyle.IVORY)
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
		var content := HBoxContainer.new()
		content.alignment = BoxContainer.ALIGNMENT_CENTER
		content.add_theme_constant_override("separation", 4)
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		margin.add_child(content)
		var icon := UiStyle.make_label(str(ATTRIBUTE_ICONS.get(stat_name, "*")), 18, UiStyle.GOLD_BRIGHT)
		icon.custom_minimum_size.x = 22
		icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(icon)
		var name_label := UiStyle.make_label(_attribute_name(stat_name), 12, UiStyle.GOLD_BRIGHT)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(name_label)
		var value := UiStyle.make_label(str(stats.get_stat(stat_name)), 16, UiStyle.IVORY)
		value.custom_minimum_size.x = 24
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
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
	var current_value := _stat_effect_value(stats, stat_name)
	var preview_stats := GameData.get_profile_stat_manager(profile)
	preview_stats.set_stat(stat_name, value + 1)
	var preview_value := _stat_effect_value(preview_stats, stat_name)
	var delta := preview_value - current_value
	var details: Array[Dictionary] = [
		{"label": tr("UI_CURRENT_APPLIED"), "value": _stat_effect_format(stat_name, current_value)},
		{"label": tr("UI_STAT_CALCULATION"), "value": _stat_formula_text(stats, stat_name)},
		{"label": tr("UI_IF_PLUS_ONE"), "value": "%s (+%.2f)" % [_stat_effect_format(stat_name, preview_value), delta]},
	]
	UiFeedback.show_detail_popup(
		"%s · %s" % [stat_name, _attribute_name(stat_name)],
		tr("UI_STAT_EXPLANATION_" + stat_name),
		stat_icon,
		tr("UI_CURRENT_VALUE_NUMBER").format([value]),
		details
	)


func _attribute_name(stat_name: String) -> String:
	return tr("UI_ATTRIBUTE_" + stat_name)

func _add_feedback(layout: VBoxContainer, text: String) -> Label:
	var label := UiStyle.make_label(text, 13, UiStyle.MUTED)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.max_lines_visible = 1
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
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


func _on_roster_previous_pressed() -> void:
	if roster_page <= 0:
		return
	roster_page -= 1
	_populate_characters()


func _on_roster_next_pressed() -> void:
	roster_page += 1
	_populate_characters()


func _populate_characters() -> void:
	var visible_characters: Array = []
	for character in CharacterRegistry.all():
		var id := character.id
		var unlocked := GameData.is_character_unlocked(id)
		if roster_filter == "OWNED" and not unlocked:
			continue
		if roster_filter == "MELEE" and character.attack_style != "melee":
			continue
		if roster_filter == "RANGED" and character.attack_style != "ranged":
			continue
		visible_characters.append(character)

	var page_count := maxi(1, int(ceili(float(visible_characters.size()) / float(ROSTER_PAGE_SIZE))))
	roster_page = clampi(roster_page, 0, page_count - 1)
	if is_instance_valid(roster_pager):
		roster_pager.visible = page_count > 1
		roster_page_label.text = tr("UI_PAGE_OF").format([roster_page + 1, page_count])
		roster_previous_button.disabled = roster_page <= 0
		roster_next_button.disabled = roster_page >= page_count - 1
	for child in character_list.get_children():
		character_list.remove_child(child)
		child.queue_free()
	var first_index := roster_page * ROSTER_PAGE_SIZE
	var last_index := mini(first_index + ROSTER_PAGE_SIZE, visible_characters.size())
	for index in range(first_index, last_index):
		var character: CharacterData = visible_characters[index] as CharacterData
		var id := character.id
		var display_name := _localized_character_value(character.id, "NAME", character.display_name if not character.display_name.is_empty() else character.id)
		var unlocked := GameData.is_character_unlocked(id)
		var subtitle := ""
		if not unlocked:
			subtitle = tr("UI_LOCKED_GEM_PRICE").format([GameData.get_character_unlock_cost(id)])
		var button := _build_character_card(character, character.icon, display_name, _character_level(id), subtitle, id == selected_character_id, not unlocked)
		if unlocked:
			button.tooltip_text = tr("UI_FIXED_HERO").format([display_name])
		else:
			button.tooltip_text = tr("UI_LOCKED_CHARACTER_TOOLTIP").format([display_name, GameData.get_character_unlock_cost(id)])
		button.pressed.connect(_on_fixed_character_pressed.bind(id))
		character_list.add_child(button)
		# 카드 3D 모델과 GLB 애니메이션 리소스를 함께 로드하면
		# 즉시 _ready() 안에서 생성할 때 전환 직후 화면이 멈출 수 있습니다.
		# 목록 UI를 먼저 표시한 다음 프레임에 모델을 준비합니다.
		call_deferred("_setup_card_model_deferred", button, character)
	for placeholder_index in range(last_index - first_index, ROSTER_PAGE_SIZE):
		character_list.add_child(_build_roster_placeholder_card())


func _roster_card_height() -> float:
	var viewport_size := get_viewport_rect().size
	var safe := UiStyle.safe_insets(get_viewport())
	var banner_inset := UiStyle.banner_bottom_inset(get_viewport())
	# Reserve space for the top HUD, filter chips, page controls and body
	# padding, then split the remaining portrait area into two equal rows.
	var available_height := viewport_size.y - safe.y - safe.w - banner_inset - 150.0
	return clampf((available_height - 10.0) * 0.5, 170.0, 520.0)


func _build_roster_placeholder_card() -> Button:
	var button := MobileChrome.hero_card("✦", tr("UI_COMING_SOON"), tr("UI_NEW_HERO_PREPARING"), false)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(0, _roster_card_height())
	button.disabled = true
	button.focus_mode = Control.FOCUS_NONE
	button.tooltip_text = tr("UI_NEW_HERO_TOOLTIP")
	return button


func _build_character_card(character: CharacterData, icon: String, display_name: String, level: int, subtitle: String, selected: bool, locked: bool = false) -> Button:
	var button := MobileChrome.hero_card("", "", "", selected)
	button.text = ""
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(0, _roster_card_height())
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
	stack.add_child(_build_card_model_slot(84.0 if not subtitle.is_empty() else 36.0))
	var name_label := UiStyle.make_label("%s LV.%d  %s" % [icon, level, display_name], 13, UiStyle.MUTED if locked else MobileChrome.TEXT)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Locked cards add a price line under the name. Keep the name to one line
	# so the diamond price always fits inside the card instead of spilling over
	# the portrait area and being hidden by the next card.
	name_label.max_lines_visible = 1 if not subtitle.is_empty() else 2
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(name_label)
	if not subtitle.is_empty():
		var role_label := UiStyle.make_label(subtitle, 12, Color("#f2c46d") if locked else MobileChrome.MUTED)
		role_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		role_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		role_label.max_lines_visible = 2
		role_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		role_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stack.add_child(role_label)
	if locked:
		button.modulate = Color(0.88, 0.9, 0.97, 1.0)
	return button


func _build_card_model_slot(reserved_height: float = 36.0) -> SubViewportContainer:
	var host := SubViewportContainer.new()
	host.name = "CardModel"
	host.stretch = true
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var model_height := maxf(84.0, _roster_card_height() - reserved_height)
	host.custom_minimum_size.y = model_height
	if OS.has_feature("android"):
		host.stretch_shrink = 2
	var viewport := SubViewport.new()
	viewport.name = "ModelViewport"
	viewport.own_world_3d = true
	viewport.size = Vector2i(176, maxi(104, int(model_height)))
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
	camera.name = "CardCamera"
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = CARD_CAMERA_SIZE
	camera.look_at_from_position(Vector3(0.0, PREVIEW_CAMERA_EYE_Y, 5.0), Vector3(0, PREVIEW_CAMERA_TARGET_Y, 0))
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
	var card_camera := viewport.get_node_or_null("CardCamera") as Camera3D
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
	# Roster cards are live previews too. Keep the actor and its AnimationPlayer
	# active after the model settles so the Idle clip is visibly animated.
	card_player.process_mode = Node.PROCESS_MODE_ALWAYS
	card_player.is_combat_enabled = false
	viewport.add_child(card_player)
	# The player scene ships with a gameplay Camera3D marked current. Because it
	# enters this SubViewport after the card camera, it takes over the viewport
	# and renders the thumbnail from the high follow camera. Disable it and
	# re-select the card framing so the roster card matches the detail preview.
	if card_camera != null:
		if is_instance_valid(card_player.camera_node):
			card_player.camera_node.current = false
			card_player.camera_node.process_mode = Node.PROCESS_MODE_DISABLED
		var target_y := _card_camera_target_y(character)
		var eye_y := target_y + (PREVIEW_CAMERA_EYE_Y - PREVIEW_CAMERA_TARGET_Y)
		card_camera.look_at_from_position(Vector3(0.0, eye_y, 5.0), Vector3(0.0, target_y, 0.0))
		card_camera.make_current()
	card_player.position.y = 0.0
	card_player.set_character_appearance(character.id)
	var model: Node3D = card_player.character_model
	if is_instance_valid(model):
		model.scale *= character.roster_preview_scale
		model.hide()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var visual := card_player.get_node_or_null("VisualRoot") as Node3D
	if visual != null:
		visual.rotation.y = 0.0
	card_player.ensure_preview_idle()
	if is_instance_valid(model):
		# Reveal the posed model after its bone attachments have updated.
		# The tween is owned by the card actor and ends if the list is rebuilt.
		var reveal := card_player.create_tween()
		reveal.tween_interval(0.05)
		reveal.tween_callback(model.show)


func _setup_card_model_deferred(card_button: Button, character: CharacterData) -> void:
	if not is_instance_valid(card_button) or not card_button.is_inside_tree():
		return
	_setup_card_model(card_button, character)


func _card_camera_target_y(character: CharacterData) -> float:
	# Match the detail preview's relative placement: the card actor uses
	# roster_preview_scale while the detail actor uses detail_preview_scale on
	# top of the same player scaling, so scale the look target by that ratio.
	var detail_scale := maxf(0.001, absf(character.detail_preview_scale.y))
	var roster_scale := maxf(0.001, absf(character.roster_preview_scale.y))
	return PREVIEW_CAMERA_TARGET_Y * (roster_scale / detail_scale)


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
			feedback_label.text = tr("UI_CHARACTER_SELECT_SAVE_FAILED")
			return
	_open_intro_for_selected()
	var profile := GameData.get_character_profile(selected_character_id)
	var class_id := str(profile.get("class_id", id))
	if not GameData.is_character_unlocked(class_id):
		_request_buy_selected_character(class_id)


func _open_intro_for_selected() -> void:
	if selected_character_id.is_empty():
		if feedback_label:
			feedback_label.text = tr("UI_NO_HERO_SELECTED")
		return
	if GameData.get_character_profile(selected_character_id).is_empty():
		if feedback_label:
			feedback_label.text = tr("UI_HERO_SAVE_MISSING")
		return
	_show_intro()


func _refresh_selected_unlock_actions() -> void:
	var profile := GameData.get_character_profile(selected_character_id)
	var exists := not profile.is_empty()
	var class_id := str(profile.get("class_id", GameData.FIGHTER_ID)) if exists else ""
	var unlocked := exists and GameData.is_character_unlocked(class_id)
	var unlock_cost := GameData.get_character_unlock_cost(class_id) if exists else 0
	_refresh_unlock_actions(exists, unlocked, unlock_cost)


func _refresh_unlock_actions(exists: bool, unlocked: bool, unlock_cost: int) -> void:
	var affordable := GameData.player_gems >= unlock_cost
	if is_instance_valid(deploy_button):
		deploy_button.visible = true
		if not exists:
			deploy_button.disabled = true
			deploy_button.text = tr("UI_SELECT_STAGE")
			deploy_button.tooltip_text = tr("UI_GO_TO_DUNGEON_PREP")
		elif unlocked:
			deploy_button.disabled = false
			deploy_button.text = tr("UI_SELECT_STAGE")
			deploy_button.tooltip_text = tr("UI_GO_TO_DUNGEON_PREP")
		else:
			# A locked hero opens the same purchase dialog from the detail CTA.
			# When diamonds are short, the dialog's primary action becomes an ad.
			deploy_button.disabled = false
			if affordable:
				deploy_button.text = tr("UI_BUY_HERO_GEMS").format([unlock_cost])
				deploy_button.tooltip_text = tr("UI_BUY_HERO_GEMS_TOOLTIP").format([unlock_cost, GameData.player_gems])
			else:
				deploy_button.text = tr("UI_WATCH_AD_TO_BUY")
				deploy_button.tooltip_text = tr("UI_GEMS_LOW_WATCH_AD")
	if is_instance_valid(detail_lock_label):
		detail_lock_label.visible = exists and not unlocked
		if exists and not unlocked:
			var suffix := " · " + tr("UI_GEMS_LOW") if not affordable else ""
			detail_lock_label.text = tr("UI_HERO_LOCK_STATUS").format([unlock_cost, GameData.player_gems, suffix])
		else:
			detail_lock_label.text = ""


func _update_selected_profile():
	var profile := GameData.get_character_profile(selected_character_id)
	var exists := not profile.is_empty()
	var class_id := str(profile.get("class_id", GameData.FIGHTER_ID)) if exists else ""
	var unlocked := exists and GameData.is_character_unlocked(class_id)
	var unlock_cost := GameData.get_character_unlock_cost(class_id) if exists else 0
	if is_instance_valid(preview_visual):
		preview_visual.visible = exists
	if is_instance_valid(growth_button):
		growth_button.disabled = not exists or not unlocked
		MobileChrome.update_hero_growth_attention(growth_button, class_id if unlocked else "")
	_refresh_unlock_actions(exists, unlocked, unlock_cost)
	if not exists:
		detail_name.text = tr("UI_NO_SAVED_HERO")
		detail_class_icon.text = ""
		detail_level_label.text = ""
		detail_subtitle.text = tr("UI_HERO_PROFILE_LOAD_FAILED")
		detail_subtitle.visible = true
		if detail_combat_summary != null:
			detail_combat_summary.text = ""
		if preview_model_label != null:
			preview_model_label.text = tr("UI_CHARACTER")
		for detail_stat_grid_child in detail_stats_grid.get_children():
			detail_stats_grid.remove_child(detail_stat_grid_child)
			detail_stat_grid_child.queue_free()
		detail_stat_cells.clear()
		detail_progress.text = ""
		_refresh_detail_skill_row()
		_set_preview_class(GameData.FIGHTER_ID, {})
		return
	var class_data := GameData.get_profile_class_data(profile)
	var stats := GameData.get_profile_stat_manager(profile)
	var state: Dictionary = profile.get("state", {})
	var saved: Dictionary = state.get("characters", {}).get(class_id, {})
	var saved_level := int(saved.get("level", int(saved.get("growth_level", 0)) + 1))
	if selected_character_id == GameData.active_character_id and class_id == GameData.get_leader_id():
		saved_level = GameData.get_character_total_level(class_id)
	var registered := CharacterRegistry.get_by_id(class_id)
	var canonical_name := _localized_character_value(class_id, "NAME", registered.display_name if registered != null and not registered.display_name.is_empty() else str(class_data.get("name", profile.get("name", tr("UI_CHARACTER")))))
	var icon_text := str(class_data.get("icon", "⚔️"))
	detail_class_icon.text = icon_text
	detail_class_icon.visible = not icon_text.is_empty()
	detail_name.text = canonical_name
	var role_text := ""
	if registered != null:
		role_text = _localized_character_value(class_id, "ROLE", registered.role.strip_edges())
	if role_text.is_empty():
		role_text = str(class_data.get("role", "")).strip_edges()
	if role_text.is_empty():
		role_text = _detail_description_text(class_id)
	detail_level_label.text = "LV.%d" % maxi(1, saved_level)
	detail_subtitle.text = _localized_character_value(class_id, "STYLE", registered.combat_style) if registered != null and not registered.combat_style.is_empty() else role_text
	detail_subtitle.visible = true
	if detail_combat_summary != null:
		detail_combat_summary.text = tr("UI_COMBAT_STATS_SUMMARY").format([
			int(round(stats.max_hp())), stats.phys_atk(), stats.base_spd * stats.move_speed_multiplier()])
	if preview_model_label != null:
		preview_model_label.text = tr("UI_DRAG_TO_ROTATE")
	_populate_stat_grid(stats)
	_refresh_detail_skill_row()
	if _is_portrait_layout():
		detail_progress.text = ""
		detail_progress_block.visible = false
	else:
		detail_progress.text = tr("UI_HERO_PROGRESS_SUMMARY").format([
			_format_survival_time(float(profile.get("best_survival_time", 0.0))), int(profile.get("best_survival_level", 1)),
			_format_play_time(int(profile.get("play_time_seconds", 0))), str(profile.get("last_played_at", tr("UI_NOT_PLAYED_YET")))])
	_set_preview_class(class_id, class_data)


func _detail_description_text(class_id: String) -> String:
	var character := CharacterRegistry.get_by_id(class_id)
	if character == null:
		return ""
	var parts: Array[String] = []
	for skill in character.skills:
		if skill != null and skill.cast_type == "passive":
			var skill_name := skill.display_name if not skill.display_name.is_empty() else skill.reference_name
			parts.append(tr("UI_UNIQUE_PASSIVE_NAMED").format([skill_name]))
			break
	var description := _localized_character_value(class_id, "DESCRIPTION", character.description.strip_edges())
	if description.is_empty():
		description = _localized_character_value(class_id, "STYLE", character.combat_style.strip_edges())
	if not description.is_empty():
		parts.append(_linebreak_after_periods(description))
	var result := ""
	for part in parts:
		result = part if result.is_empty() else result + "\n" + part
	return result


func _localized_character_value(class_id: String, content_field: String, fallback: String) -> String:
	return LocalizationManager.translate_content("UI_CHARACTER", class_id, content_field, fallback)


func _localized_skill_value(skill: SkillData, content_field: String, fallback: String) -> String:
	return LocalizationManager.translate_content("UI_SKILL", skill.id, content_field, fallback)


func _linebreak_after_periods(text: String) -> String:
	var result := text.strip_edges().replace("\r\n", "\n")
	if result.is_empty():
		return result
	result = result.replace(". ", ".\n")
	# If a period remains before more text on the same line, break there too.
	var rebuilt := ""
	for i in range(result.length()):
		var ch := result[i]
		rebuilt += ch
		if ch == "." and i < result.length() - 1:
			var next_ch := result[i + 1]
			if next_ch != "\n" and next_ch != " " and next_ch != ".":
				rebuilt += "\n"
	return rebuilt.strip_edges()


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
			feedback_label.text = tr("UI_NO_HERO_SELECTED")
		return
	var profile := GameData.get_character_profile(selected_character_id)
	if profile.is_empty():
		if feedback_label:
			feedback_label.text = tr("UI_HERO_DATA_MISSING")
		return
	var class_id := str(profile.get("class_id", GameData.FIGHTER_ID))
	if not GameData.is_character_unlocked(class_id):
		UiFeedback.show_info(tr("UI_HERO_LOCKED_BUY_FIRST"))
		return
	if not GameData.activate_character_profile(selected_character_id):
		if feedback_label:
			feedback_label.text = tr("UI_HERO_DATA_LOAD_FAILED")
			feedback_label.add_theme_color_override("font_color", Color(1.0, 0.55, 0.45))
		return
	if feedback_label:
		feedback_label.text = tr("UI_OPENING_DUNGEON_PREP")
		feedback_label.add_theme_color_override("font_color", UiStyle.GOLD_BRIGHT)
	GameManager.go_to_deploy()


func _build_preview(parent: Control):
	preview_zoom = PREVIEW_DEFAULT_ZOOM
	preview_container = SubViewportContainer.new()
	var viewport_size := get_viewport_rect().size
	var portrait := _is_portrait_layout()
	var preview_height := clampf(viewport_size.y * 0.34, 265.0, 330.0) if portrait else 570.0
	var preview_width := 300.0 if portrait else 550.0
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
	preview_model_label = UiStyle.make_label(tr("UI_3D_PREVIEW_DRAG"), 12, UiStyle.MUTED)
	preview_model_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	preview_model_label.offset_left = -190.0
	preview_model_label.offset_top = 8.0
	preview_model_label.offset_right = -32.0
	preview_model_label.offset_bottom = 32.0
	preview_model_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	preview_model_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	preview_model_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	preview_model_label.max_lines_visible = 1
	preview_model_label.clip_text = true
	preview_model_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	preview_model_label.z_index = 15
	preview_model_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_frame.add_child(preview_model_label)
	var zoom_box := PanelContainer.new()
	zoom_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	zoom_box.offset_left = -128.0
	zoom_box.offset_top = -38.0
	zoom_box.offset_right = -28.0
	zoom_box.offset_bottom = -5.0
	zoom_box.z_index = 20
	zoom_box.mouse_filter = Control.MOUSE_FILTER_STOP
	zoom_box.add_theme_stylebox_override("panel", UiStyle.panel_style(Color(UiStyle.ASPHALT, 0.88), UiStyle.STEEL, 1))
	preview_frame.add_child(zoom_box)
	var zoom_row := HBoxContainer.new()
	zoom_row.add_theme_constant_override("separation", 2)
	zoom_box.add_child(zoom_row)
	var zoom_out := UiStyle.make_button("-", Vector2(28, 26))
	zoom_out.tooltip_text = tr("UI_PREVIEW_ZOOM_OUT")
	zoom_out.pressed.connect(_adjust_preview_zoom.bind(1.0 + PREVIEW_ZOOM_STEP))
	zoom_row.add_child(zoom_out)
	var zoom_reset := UiStyle.make_button("1:1", Vector2(32, 26))
	zoom_reset.tooltip_text = tr("UI_PREVIEW_ZOOM_RESET")
	zoom_reset.pressed.connect(_reset_preview_zoom)
	zoom_row.add_child(zoom_reset)
	var zoom_in := UiStyle.make_button("+", Vector2(28, 26), true)
	zoom_in.tooltip_text = tr("UI_PREVIEW_ZOOM_IN")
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
	preview_player.process_mode = Node.PROCESS_MODE_ALWAYS
	preview_player.is_combat_enabled = false
	preview_viewport.add_child(preview_player)
	preview_visual = preview_player.get_node("VisualRoot")
	preview_camera = Camera3D.new()
	preview_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	preview_viewport.add_child(preview_camera)
	preview_camera.look_at_from_position(Vector3(0, 1.9, 5), Vector3(0, PREVIEW_CAMERA_TARGET_Y, 0))
	preview_camera.make_current()
	_apply_preview_zoom()
	_connect_preview_animation_finished()


func _set_preview_class(class_id: String, character: Dictionary):
	if not is_instance_valid(preview_visual) or not is_instance_valid(preview_player):
		return
	_preview_effect_token += 1
	_clear_preview_skill_effects()
	preview_skill_clips.clear()
	preview_skill_index = -1
	preview_active_clip = &""
	var fallback := GameData.get_class_template_data(class_id)
	var color_value: Variant = character.get("color", fallback.get("color", Color(0.25, 0.55, 0.9)))
	preview_player.set_character_appearance(class_id)
	var preview_character_data := CharacterRegistry.get_by_id(class_id)
	if is_instance_valid(preview_player.character_model):
		if preview_character_data != null:
			preview_player.character_model.scale *= preview_character_data.detail_preview_scale
		preview_player.character_model.visible = true
	if is_instance_valid(preview_visual):
		preview_visual.visible = true
	if is_instance_valid(preview_player.model_animation_player):
		preview_player.ensure_preview_idle()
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
	if is_instance_valid(preview_camera) and (_preview_span > 0.0 or _preview_framing > 0.0):
		_preview_framing = move_toward(_preview_framing, _preview_span, delta * 46.0)
		var blend := minf(_preview_framing / 4.0, 1.0)
		var target := Vector3.UP * lerpf(PREVIEW_CAMERA_TARGET_Y, 0.83, blend)
		preview_camera.look_at_from_position(Vector3(0.0, PREVIEW_CAMERA_EYE_Y + blend, 5.0), target)
		var aspect := float(preview_viewport.size.x) / maxf(preview_viewport.size.y, 1.0)
		preview_camera.size = preview_zoom * maxf(PREVIEW_CAMERA_SIZE, _preview_framing * maxf(0.88, 2.12 / aspect))
	_idle_time += delta
	preview_visual.rotation.y = _preview_rotation + sin(_idle_time * 0.7) * 0.08
	preview_visual.position.y = sin(_idle_time * 2.0) * 0.025
	if is_instance_valid(preview_player) and preview_skill_clips.is_empty():
		preview_player.ensure_preview_idle()


func _adjust_preview_zoom(multiplier: float):
	preview_zoom = clampf(preview_zoom * multiplier, PREVIEW_ZOOM_MIN, PREVIEW_ZOOM_MAX)
	_apply_preview_zoom()


func _reset_preview_zoom():
	preview_zoom = PREVIEW_DEFAULT_ZOOM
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
