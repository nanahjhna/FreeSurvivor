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

	var player := root.get_tree().get_first_node_in_group("player") as PlayerCharacter
	_check(player != null, "restarted battle did not create a player")
	if player != null:
		manager.battle_time = 38.0
		manager.kill_count = 7
		manager.dungeon_gold = 12
		manager.run_settled = false
		data.play_coins = 1
		data.play_coin_last_regen_at = data._now_unix()
		player.current_hp = 0.0
		player.is_dead = true
		manager.game_over()
		_check(manager.awaiting_death_continue, "death should wait for a continue decision")
		_check(not manager.run_settled, "run settled before the continue decision")
		_check(manager.continue_after_death(true), "coin continue should revive the player")
		_check(data.play_coins == 0, "coin continue should spend exactly one play coin")
		_check(
			not player.is_dead and is_equal_approx(player.current_hp, player.max_hp),
			"coin continue should revive at full health"
		)
		_check(
			player._death_revive_invulnerability_remaining > 0.0,
			"revival should grant temporary invulnerability"
		)
		player.take_damage(player.max_hp * 10.0)
		_check(
			is_equal_approx(player.current_hp, player.max_hp),
			"revival invulnerability should block incoming damage"
		)
		_check(
			manager.battle_time == 38.0 and manager.kill_count == 7 and manager.dungeon_gold == 12,
			"coin continue should preserve run progress"
		)
		_check(not manager.run_settled, "coin continue should keep the run unsettled")

		player.current_hp = 0.0
		player.is_dead = true
		manager.game_over()
		_check(not manager.continue_after_death(true), "continue should fail without a play coin")
		_check(manager.awaiting_death_continue, "failed coin continue should keep the decision pending")
		var request_id := Time.get_ticks_msec() + 100000
		var coins_before_ad: int = data.play_coins
		var ad_views_before: int = data.rewarded_ad_views_today
		_check(
			data.reserve_rewarded_ad_reward(GameData.REWARDED_AD_BATTLE_CONTINUE, request_id),
			"continue ad reward should reserve"
		)
		_check(
			data.grant_rewarded_ad_reward(GameData.REWARDED_AD_BATTLE_CONTINUE, request_id),
			"continue ad reward should grant"
		)
		_check(data.play_coins == coins_before_ad, "continue ad should not grant extra play coins")
		_check(
			data.rewarded_ad_views_today == ad_views_before + 1,
			"continue ad should count as a rewarded view"
		)
		_check(manager.continue_after_death(false), "completed ad should allow a free continue")
		_check(
			not player.is_dead and is_equal_approx(player.current_hp, player.max_hp),
			"ad continue should revive at full health"
		)

		player.current_hp = 0.0
		player.is_dead = true
		manager.game_over()
		manager.finalize_game_over()
		_check(
			not manager.awaiting_death_continue and manager.run_settled,
			"declining continue should settle the run"
		)
		_check(
			manager.current_state == manager.GameState.GAME_OVER,
			"declining continue should retain the game-over result state"
		)

	# Result screen keeps the coin retry and offers an ad when the wallet is empty.
	var packed := load("res://scenes/ui/game_over_screen.tscn") as PackedScene
	_check(packed != null, "result screen scene did not load")
	if packed != null:
		var screen := packed.instantiate()
		root.add_child(screen)
		await process_frame
		await process_frame
		var ad_service := root.get_node("RewardedAdService")
		var original_ad_support: bool = ad_service._platform_ready
		var original_ad_state: String = ad_service._state
		data.play_coins = 0
		ad_service._platform_ready = false
		screen._refresh_result_actions()
		_check(screen.retry_button.text == "광고 시청", "zero-coin retry should offer an ad")
		_check(screen.retry_button.disabled, "retry ad should be disabled when ads are unsupported")
		_check(
			screen.retry_info.text.contains("현재 광고로 재도전할 수 없습니다."),
			"retry screen should explain when ads are unavailable"
		)
		_check(screen.retry_info.text.contains("비용 1개"), "retry info should show the cost")
		ad_service._platform_ready = true
		screen._refresh_result_actions()
		_check(not screen.retry_button.disabled, "retry ad should be enabled when ads are supported")
		_check(screen.retry_info.text.contains("플레이 코인 +3"), "retry ad reward should be shown")
		data.play_coins = 1
		screen._refresh_result_actions()
		_check(screen.retry_button.text.contains("🪙 1"), "coin retry should show its cost")
		_check(not screen.retry_button.disabled, "retry button should be enabled with one coin")

		data.play_coins = 0
		var result_scene_path := root.get_tree().current_scene.scene_file_path
		var cancelled_request_id := Time.get_ticks_msec() + 300000
		_check(
			data.reserve_rewarded_ad_reward("play_coin", cancelled_request_id),
			"cancelled retry ad should reserve"
		)
		screen._waiting_for_retry_ad = true
		data.cancel_rewarded_ad_reward(cancelled_request_id)
		screen._on_rewarded_ad_cancelled(cancelled_request_id)
		_check(data.play_coins == 0, "cancelled retry ad should not grant coins")
		_check(not screen._waiting_for_retry_ad, "cancelled retry ad should clear its waiting state")
		_check(
			root.get_tree().current_scene.scene_file_path == result_scene_path,
			"cancelled retry ad should not leave the result scene"
		)
		var failed_request_id := Time.get_ticks_msec() + 400000
		_check(
			data.reserve_rewarded_ad_reward("play_coin", failed_request_id),
			"failed retry ad should reserve"
		)
		screen._waiting_for_retry_ad = true
		data.cancel_rewarded_ad_reward(failed_request_id)
		screen._on_rewarded_ad_failed("simulated ad failure")
		_check(data.play_coins == 0, "failed retry ad should not grant coins")
		_check(not screen._waiting_for_retry_ad, "failed retry ad should clear its waiting state")
		_check(
			root.get_tree().current_scene.scene_file_path == result_scene_path,
			"failed retry ad should not leave the result scene"
		)

		screen._refresh_result_actions()
		var ad_request_id := Time.get_ticks_msec() + 200000
		var ad_views_before: int = data.rewarded_ad_views_today
		_check(
			data.reserve_rewarded_ad_reward("play_coin", ad_request_id),
			"retry ad reward should reserve"
		)
		screen._waiting_for_retry_ad = true
		ad_service._active_request_id = ad_request_id
		ad_service._active_reward_type = "play_coin"
		ad_service._is_showing = true
		ad_service._set_state("showing")
		ad_service.reward_completed.emit("play_coin", ad_request_id)
		_check(data.play_coins == 0, "retry should wait until the ad is dismissed before granting coins")
		_check(
			manager._pending_battle_entry_id.is_empty(),
			"retry should not start while the ad is showing"
		)
		ad_service._clear_active_request()
		ad_service._set_state("ready")
		_check(data.play_coins == 2, "ad retry should grant three coins and spend one on the retry")
		_check(
			data.rewarded_ad_views_today == ad_views_before + 1,
			"completed retry ad should count as a rewarded view"
		)
		await _wait_transition(transition)
		_check(not transition.is_transitioning, "ad retry transition timed out")
		_check(manager._pending_battle_entry_id.is_empty(), "ad retry should finish its coin transaction")
		ad_service._platform_ready = original_ad_support
		ad_service._set_state(original_ad_state)
		screen.queue_free()

	if failures.is_empty():
		print("RETRY_COST_TEST_OK")
		quit(0)
	else:
		print("RETRY_COST_TEST_FAILED: ", failures)
		quit(1)
