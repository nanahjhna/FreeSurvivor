extends Node

var failures: Array[String] = []


func _ready() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)
		push_error("SKILL INFO POPUP TEST: " + label)


func _run() -> void:
	var packed := load("res://scenes/ui/character_select.tscn") as PackedScene
	if packed == null:
		_fail_and_quit("character select scene unavailable")
		return
	var select := packed.instantiate() as Control
	add_child(select)
	await get_tree().process_frame

	var profile_id := str(select.get("selected_character_id"))
	var profile := GameData.get_character_profile(profile_id)
	_check(not profile.is_empty(), "selected profile unavailable")
	var class_id := str(profile.get("class_id", profile_id))
	var skill_map: Dictionary = select.call("_get_skill_resource_map", class_id)
	var row := GridContainer.new()
	row.columns = 3
	add_child(row)
	select.call("_fill_skill_row", row)

	var skill_card: Control
	for child in row.get_children():
		var candidate := child as Control
		if candidate != null and not str(candidate.get_meta("skill_id", "")).is_empty():
			skill_card = candidate
			break
	_check(skill_card != null, "no equipped skill card found")
	if skill_card == null:
		_fail_and_quit("no equipped skill card found")
		return

	var skill_id := str(skill_card.get_meta("skill_id", ""))
	var skill := skill_map.get(skill_id) as SkillData
	var info_button := skill_card.get_node_or_null("InfoButton") as Button
	var preview_button := skill_card.find_child("PreviewButton", true, false) as Button
	_check(skill != null, "skill resource missing")
	_check(info_button != null, "question-mark info button missing")
	_check(preview_button != null and preview_button.pressed.get_connections().size() > 0, "preview action not connected")
	if info_button == null or skill == null:
		_fail_and_quit("skill info action unavailable")
		return

	var preview_index := int(select.get("preview_skill_index"))
	info_button.emit_signal("pressed")
	await get_tree().process_frame
	var expected_name := skill.display_name if not skill.display_name.is_empty() else skill.reference_name
	_check(UiFeedback._detail_root.visible, "skill info popup did not open")
	_check(UiFeedback._detail_title.text == expected_name, "popup title is not the selected SkillData name")
	_check(int(select.get("preview_skill_index")) == preview_index, "info tap triggered skill preview")
	_check(not UiFeedback._detail_body.text.is_empty(), "popup description is empty")
	_check(UiFeedback._detail_body.size.y > 0.0, "popup description has no visible height")
	_check(UiFeedback._detail_scroll != null, "popup content is not in a scroll container")
	if UiFeedback._detail_scroll != null:
		_check(UiFeedback._detail_scroll.is_ancestor_of(UiFeedback._detail_body), "popup body cannot scroll with the detail rows")
		_check(UiFeedback._detail_scroll.size.y > 40.0, "popup detail rows collapsed")
		_check(UiFeedback._detail_scroll.scroll_vertical == 0, "popup opened scrolled away from the top")
	_check(not UiFeedback._detail_rows.get_children().is_empty(), "popup detail rows are empty")
	_check(UiFeedback._detail_panel.size.y > 0.0, "popup panel has no visible height")
	var minimum_popup_width := minf(280.0, maxf(1.0, get_viewport().get_visible_rect().size.x - 24.0))
	_check(UiFeedback._detail_panel.size.x >= minimum_popup_width - 1.0, "skill popup width collapsed and would stack text vertically")
	var popup_height_limit := get_viewport().get_visible_rect().size.y - 24.0
	_check(UiFeedback._detail_panel.size.y <= popup_height_limit + 1.0, "popup exceeds the visible viewport")
	UiFeedback.call("_close_detail_popup")

	var extensive_details: Array = []
	for row_index in range(30):
		extensive_details.append({"label": "계산 항목 %d" % row_index, "value": "12345678901234567890"})
	UiFeedback.show_detail_popup("긴 설명", "여러 줄을 차지하는 상세 설명입니다. ".repeat(180), "?", "", extensive_details)
	for frame in 8:
		await get_tree().process_frame
	var scroll_bar := UiFeedback._detail_scroll.get_v_scroll_bar()
	_check(scroll_bar.max_value > scroll_bar.page, "long details do not have a usable scroll range")
	var dismiss := UiFeedback._detail_panel.find_children("*", "Button", true, false).back() as Button
	_check(dismiss.size.y > 0.0 and get_viewport().get_visible_rect().grow(1.0).encloses(dismiss.get_global_rect()), "long details pushed the dismiss action off screen")
	UiFeedback._detail_scroll.scroll_vertical = int(scroll_bar.max_value)
	await get_tree().process_frame
	_check(UiFeedback._detail_scroll.scroll_vertical > 0, "cannot scroll to the end of a long detail popup")
	UiFeedback.call("_close_detail_popup")

	var saved_profile: Dictionary = GameData.character_profiles.get(profile_id, {})
	var state: Dictionary = saved_profile.get("state", {})
	var loadout: Dictionary = state.get("skill_loadout", {})
	var previous_e := str(loadout.get("e", ""))
	loadout["e"] = ""
	state["skill_loadout"] = loadout
	saved_profile["state"] = state
	GameData.character_profiles[profile_id] = saved_profile
	select.call("_fill_skill_row", row)
	var restored_card := row.get_node_or_null("SkillCard_E") as Control
	var default_skill_id := str(CharacterSkillDatabase.get_default_loadout(class_id).get("e", ""))
	_check(restored_card != null and not default_skill_id.is_empty(), "default E slot unavailable")
	if restored_card != null:
		_check(restored_card.get_meta("skill_id", "") == default_skill_id, "empty saved E slot did not use the registered fallback skill")
		_check(restored_card.get_node_or_null("InfoButton") != null, "fallback skill has no detail action")
	loadout["e"] = previous_e
	state["skill_loadout"] = loadout
	saved_profile["state"] = state
	GameData.character_profiles[profile_id] = saved_profile

	if failures.is_empty():
		print("SKILL_INFO_POPUP_CHECK_OK")
		get_tree().quit(0)
	else:
		print("SKILL_INFO_POPUP_CHECK_FAILED: ", failures)
		get_tree().quit(1)


func _fail_and_quit(message: String) -> void:
	_check(false, message)
	print("SKILL_INFO_POPUP_CHECK_FAILED: ", failures)
	get_tree().quit(1)
