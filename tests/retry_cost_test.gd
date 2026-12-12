extends SceneTree

var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error("RETRY COST TEST: " + message)


func _wait_transition(transition: Node) -> void:
	var deadline := Time.get_ticks_msec() + 60000
	while transition.is_transitioning and Time.get_ticks_msec() < deadline:
		await process_frame


func _run() -> void:
	var data := root.get_node("GameData")
	var manager := root.get_node("GameManager")
	var transition := root.get_node("SceneTransition")

	# Load a real battle scene so restart() has a current_scene to transition.
	data.play_coins = 1
	data.play_coin_last_regen_at = data._now_unix()
	_check(manager.go_to_battle("stage_1"), "battle entry transition did not start")
	await _wait_transition(transition)
	_check(not transition.is_transitioning, "battle entry transition timed out")
	_check(data.play_coins == 0, "battle entry should spend one coin")

	# Former free-retry condition: stage_1, GAME_OVER, battle_time < 60 seconds.
	manager.current_location = manager.Location.BATTLE
	manager.current_state = manager.GameState.GAME_OVER
	manager.battle_time = 10.0
	data.current_selected_stage_id = "stage_1"
	data.play_coins = 1
	data.play_coin_last_regen_at = data._now_unix()
	_check(not manager.has_method("is_intro_retry_free"), "free retry helper should be removed")
	manager.restart()
	_check(not data.pending_battle_entry_id.is_empty(), "retry should start a coin transaction")
	_check(data.play_coins == 0, "retry should deduct one coin even in the former free condition")
	await _wait_transition(transition)
	_check(not transition.is_transitioning, "retry transition timed out")
	_check(data.play_coins == 0, "retry should keep the deducted coin after the transition")
	_check(data.pending_battle_entry_id.is_empty(), "retry should finish its coin transaction")

	# Result screen shows the cost and disables retry at zero balance.
	var packed := load("res://scenes/ui/game_over_screen.tscn") as PackedScene
	_check(packed != null, "result screen scene did not load")
	if packed != null:
		var screen := packed.instantiate()
		root.add_child(screen)
		await process_frame
		await process_frame
		data.play_coins = 0
		screen._refresh_result_actions()
		_check(screen.retry_button.text.contains("다시 도전"), "retry button text missing")
		_check(screen.retry_button.text.contains("🪙 1"), "retry button should show the coin cost")
		_check(not screen.retry_button.text.contains("무료"), "retry button should not offer a free retry")
		_check(screen.retry_button.disabled, "retry button should be disabled at zero coins")
		_check(screen.retry_info.text.contains("비용 1개"), "retry info should show the cost")
		data.play_coins = 1
		screen._refresh_result_actions()
		_check(not screen.retry_button.disabled, "retry button should be enabled with one coin")
		screen.queue_free()

	if failures.is_empty():
		print("RETRY_COST_TEST_OK")
		quit(0)
	else:
		print("RETRY_COST_TEST_FAILED: ", failures)
		quit(1)
