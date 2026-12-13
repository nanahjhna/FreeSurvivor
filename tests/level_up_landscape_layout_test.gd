extends Node

var failures: Array[String] = []


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)

	var panel_scene := load("res://scenes/ui/level_up_panel.tscn") as PackedScene
	_check(panel_scene != null, "level-up panel scene loaded")
	if panel_scene == null:
		_finish()
		return

	var panel := panel_scene.instantiate()
	panel.visible = true
	viewport.add_child(panel)
	await _settle()

	var sample_cards: Array[Dictionary] = [
		SurvivalCardDatabase.get_card("001"),
		SurvivalCardDatabase.get_card("002"),
		SurvivalCardDatabase.get_card("031"),
	]
	var long_description := "성소를 발동하면 최대 체력에 비례하는 보호막을 얻습니다. ".repeat(9)
	sample_cards[0]["description"] = long_description
	panel.current_upgrades = sample_cards
	GameData.party_slots.assign(["char01"])
	GameData.leader_index = 0
	GameData._set_character_skill_set("char01")
	GameData.skill_loadout = CharacterSkillDatabase.get_starting_loadout("char01")
	GameData.begin_survival_run()
	GameData.player_level = 7
	var first_offers := SurvivalCardDatabase.draw_offers(3, {})
	var manager := preload("res://scenes/skills/skill_manager.gd").new()
	var previous_counts := GameData.survival_card_counts
	GameData.survival_card_counts = {"043": 1, "042": 1}
	_check(manager._augment_count({"cast_type": "wave"}) == 2, "range and amplification both advance attack visuals")
	_check(manager._augment_count({"cast_type": "buff"}) == 0, "offensive cards do not advance defensive visuals")
	GameData.survival_card_counts = previous_counts
	manager.free()
	_check(first_offers.size() == 3 and first_offers.all(func(card: Dictionary) -> bool: return card.type == "skill_branch_evolution"), "first offer only includes skill augments")
	for attempt in range(12):
		var offers := SurvivalCardDatabase.draw_offers(3, {"001": 1})
		var effects := {}
		for offer in offers:
			effects[offer.id] = true
		_check(offers.size() == 3 and effects.size() == 3 and offers.all(func(card: Dictionary) -> bool: return card.type == "skill_branch_evolution"), "later offer has unique skill augments only")

	var cases := [
		{"size": Vector2i(1280, 720), "columns": 3},
		{"size": Vector2i(568, 320), "columns": 2},
		{"size": Vector2i(720, 1280), "columns": 1},
	]
	for test_case in cases:
		viewport.size = test_case["size"]
		panel._render_cards()
		await _settle()
		var first_card := panel.cards_container.get_child(0) as Control
		_check(first_card.find_child("RecommendationBanner", true, false) != null, "recommendation is visible on the first card")
		var found_description := false
		for node in panel.cards_container.find_children("*", "Label", true, false):
			var label := node as Label
			if label.text == long_description:
				found_description = true
				var container: Node = label
				while container.get_parent() != panel.cards_container:
					container = container.get_parent()
				var card_root := container as Control
				_check(label.get_line_count() > 3 and label.get_visible_line_count() == label.get_line_count(), "long description displays every line")
				var text_bottom := (card_root.get_global_transform().affine_inverse() * label.get_global_transform() * Vector2(0.0, label.size.y)).y
				_check(text_bottom <= card_root.size.y + 1.0, "long description fits in the card")
		_check(found_description, "long description is still present after recommendation reordering")
		_check(
			int(panel.cards_container.columns) == int(test_case["columns"]),
			"%s uses %s card columns" % [test_case["size"], test_case["columns"]]
		)
		_check(
			float(panel.cards_scroll.custom_minimum_size.x) <= float(test_case["size"].x),
			"%s card scroll width is clipped" % test_case["size"]
		)

	GameData.start_augment_run()
	panel._show_pack_offers()
	await _settle()
	var pack_grid := panel.cards_container as GridContainer
	var pack_labels := pack_grid.find_children("*", "Label", true, false)
	_check(not pack_labels.is_empty(), "character pack did not render")
	if not pack_labels.is_empty():
		var first_label := pack_labels[0] as Label
		var portrait_font_size := first_label.get_theme_font_size("font_size")
		viewport.size = Vector2i(2770, 1280)
		await _settle()
		_check(int(panel.cards_container.columns) == 3, "expanded landscape character pack did not use three columns")
		_check(first_label.get_theme_font_size("font_size") > portrait_font_size, "expanded landscape pack font did not scale")
		var cards_scroll := panel.cards_scroll as ScrollContainer
		_check(viewport.get_visible_rect().encloses(cards_scroll.get_global_rect()), "scaled character pack scroll exceeds the viewport")
		viewport.size = Vector2i(720, 1280)
		await _settle()
		_check(int(panel.cards_container.columns) == 1, "character pack did not restore portrait columns")
		_check(first_label.get_theme_font_size("font_size") == portrait_font_size, "character pack did not restore portrait font size")

	_finish()


func _settle() -> void:
	for _frame in 10:
		await get_tree().process_frame


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error("LEVEL_UP_LANDSCAPE_LAYOUT: " + message)


func _finish() -> void:
	if failures.is_empty():
		print("LEVEL_UP_LANDSCAPE_LAYOUT_TEST_OK")
	else:
		print("LEVEL_UP_LANDSCAPE_LAYOUT_TEST_FAILED: ", failures)
	get_tree().quit(0 if failures.is_empty() else 1)
