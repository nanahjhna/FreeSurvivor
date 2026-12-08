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
	panel.current_upgrades = sample_cards

	var cases := [
		{"size": Vector2i(1280, 720), "columns": 3},
		{"size": Vector2i(568, 320), "columns": 2},
		{"size": Vector2i(720, 1280), "columns": 1},
	]
	for test_case in cases:
		viewport.size = test_case["size"]
		panel._render_cards()
		await _settle()
		_check(
			int(panel.cards_container.columns) == int(test_case["columns"]),
			"%s uses %s card columns" % [test_case["size"], test_case["columns"]]
		)
		_check(
			float(panel.cards_scroll.custom_minimum_size.x) <= float(test_case["size"].x),
			"%s card scroll width is clipped" % test_case["size"]
		)

	_finish()


func _settle() -> void:
	for _frame in 3:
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
