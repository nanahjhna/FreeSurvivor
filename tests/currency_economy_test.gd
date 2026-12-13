extends SceneTree

var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error("CURRENCY ECONOMY TEST: " + message)


func _run() -> void:
	var data := root.get_node("GameData")
	var manager := root.get_node("GameManager")
	_check(data.play_coins == data.PLAY_COIN_CAP, "new account should start at the play-coin cap")
	_check(data.player_gems == 100, "new account should retain the 100-diamond starter grant")

	var timestamp: int = data._now_unix()
	var coin_cap: int = data.PLAY_COIN_CAP
	var balance_before_regeneration := coin_cap - 3
	data.play_coins = balance_before_regeneration
	data.play_coin_last_regen_at = timestamp
	_check(not data._advance_play_coin_wallet(timestamp + 1799), "wallet regenerated before 30 minutes")
	_check(data.play_coins == balance_before_regeneration, "wallet balance changed before a full regeneration interval")
	data._advance_play_coin_wallet(timestamp + 3600)
	_check(data.play_coins == balance_before_regeneration + 2, "offline regeneration did not grant elapsed coins")
	_check(data.play_coin_last_regen_at == timestamp + 3600, "regeneration timestamp did not retain the remainder")

	data.play_coins = data.PLAY_COIN_CAP
	data.play_coin_last_regen_at = timestamp
	data._advance_play_coin_wallet(timestamp + 86400)
	_check(data.play_coins == data.PLAY_COIN_CAP, "wallet exceeded its cap")
	_check(data.play_coin_last_regen_at == timestamp, "time spent at the cap was banked")

	var prior_day: String = data._get_kst_day_key(timestamp)
	var next_kst_midnight: int = int((timestamp + data.KST_UTC_OFFSET_SECONDS) / 86400 + 1) * 86400 - data.KST_UTC_OFFSET_SECONDS
	data.rewarded_ad_day_key = prior_day
	data.rewarded_ad_views_today = 99
	data._refresh_account_economy(next_kst_midnight - 1)
	_check(data.rewarded_ad_views_today == 99, "ad usage counter changed before KST midnight")
	data._refresh_account_economy(next_kst_midnight)
	_check(data.rewarded_ad_day_key != prior_day, "KST day key did not roll over")
	_check(data.rewarded_ad_views_today == 0, "daily ad usage did not reset at KST midnight")

	data.player_gems = 40
	data.skill_coins = 17
	var legacy_save: Dictionary = data._serialize_runtime_state()
	legacy_save["schema_version"] = 4
	legacy_save["player_gems"] = 40
	for profile_id in data.character_profiles:
		var profile: Dictionary = data.character_profiles[profile_id]
		var profile_state: Dictionary = profile.get("state", {}).duplicate(true)
		profile_state["player_gems"] = 40
		profile["state"] = profile_state
	legacy_save["character_profiles"] = data.character_profiles.duplicate(true)
	legacy_save["last_selected_character_id"] = data.last_selected_character_id
	var source_profile_id: String = data.active_character_id
	var alternate_profile: Dictionary = data.character_profiles[source_profile_id].duplicate(true)
	alternate_profile["id"] = "economy-profile-test"
	legacy_save["character_profiles"]["economy-profile-test"] = alternate_profile
	legacy_save["skill_shop"] = {
		"coins": 17,
		"owned_motions": {"legacy_owned_motion": true}
	}
	var legacy_file := FileAccess.open(data.SAVE_FILE_PATH, FileAccess.WRITE)
	_check(legacy_file != null, "could not create v4 migration fixture")
	if legacy_file != null:
		legacy_file.store_string(JSON.stringify(legacy_save))
		legacy_file.close()
	_check(data.load_from_disk(), "v4 save did not load for economy migration")
	_check(data.play_coins == data.PLAY_COIN_CAP, "v4 save did not receive the one-time full play-coin grant")
	_check(data.player_gems == 57 and data.skill_coins == 0, "legacy skill coins were not converted 1:1")
	_check(data.currency_migration_version == data.CURRENCY_MIGRATION_VERSION, "currency migration marker was not set")
	_check(data._owned_skill_motions.has("legacy_owned_motion"), "legacy owned skill motion was not preserved")
	_check(data.save_to_disk(), "migrated v4 save did not persist")
	_check(data.load_from_disk(), "migrated v5 save did not reload")
	_check(data.player_gems == 57 and data.skill_coins == 0, "v5 reload repeated the legacy currency conversion")
	var migrated_wallet: int = data.play_coins
	_check(data.activate_character_profile("economy-profile-test"), "alternate profile did not activate")
	_check(data.play_coins == migrated_wallet and data.player_gems == 57, "account currencies changed during profile switch")
	_check(data.activate_character_profile(source_profile_id), "original profile did not reactivate")

	var motion_to_buy := ""
	for clip_name in data.SKILL_SHOP_MOTIONS:
		var clip := str(clip_name)
		if (
			data.get_skill_shop_motion_role(clip) == data.get_skill_shop_player_role()
			and not data.has_skill_shop_motion(clip)
		):
			motion_to_buy = clip
			break
	_check(not motion_to_buy.is_empty(), "no unowned skill-shop motion matched the active character")
	if not motion_to_buy.is_empty():
		data._skill_shop_clips = PackedStringArray([motion_to_buy])
		data.player_gems = data.SKILL_MOTION_PRICE - 1
		_check(
			data.get_skill_shop_purchase_error(motion_to_buy) == "다이아가 부족합니다.",
			"skill-motion shop did not check diamond balance"
		)
		data.player_gems = data.SKILL_MOTION_PRICE
		_check(data.buy_skill_motion(motion_to_buy).is_empty(), "skill-motion shop diamond purchase failed")
		_check(data.player_gems == 0, "skill-motion shop did not spend the diamond price")

	data._pending_rewarded_ad_requests.clear()
	data._processed_rewarded_ad_requests.clear()
	data.player_gems = 40
	var natural_recovery_limit: int = coin_cap - data.REWARDED_AD_COIN_REWARD
	data.play_coins = natural_recovery_limit - 1
	data.play_coin_last_regen_at = data._now_unix()
	data.rewarded_ad_day_key = data._get_kst_day_key(data._now_unix())
	data.rewarded_ad_views_today = 0
	_check(data.reserve_rewarded_ad_reward("play_coin", 1001), "play-coin ad reward was not reserved")
	data._advance_play_coin_wallet(data.play_coin_last_regen_at + data.PLAY_COIN_REGEN_SECONDS)
	_check(data.play_coins == natural_recovery_limit, "reserved ad coin did not prevent over-cap natural regeneration")
	_check(data.grant_rewarded_ad_reward("play_coin", 1001), "completed play-coin ad was not granted")
	_check(data.play_coins == coin_cap and data.rewarded_ad_views_today == 1, "play-coin ad grant or quota count was incorrect")
	_check(not data.grant_rewarded_ad_reward("play_coin", 1001), "duplicate ad callback granted a second reward")
	_check(data.reserve_rewarded_ad_reward("diamonds", 1002), "diamond ad reward was not reserved")
	_check(data.grant_rewarded_ad_reward("diamonds", 1002), "completed diamond ad was not granted")
	_check(data.player_gems == 45 and data.rewarded_ad_views_today == 2, "diamond ad grant or shared quota count was incorrect")
	_check(data.reserve_rewarded_ad_reward("diamonds", 1003), "cancellation test reward was not reserved")
	data.cancel_rewarded_ad_reward(1003)
	_check(data.rewarded_ad_views_today == 2, "cancelled ad incorrectly consumed daily quota")
	data.rewarded_ad_views_today = 99
	_check(data.reserve_rewarded_ad_reward("diamonds", 1004), "ad reward was blocked despite unlimited daily rewards")
	data.cancel_rewarded_ad_reward(1004)

	data.play_coins = coin_cap
	data.play_coin_last_regen_at = data._now_unix()
	data.pending_battle_entry_id = ""
	_check(data.begin_battle_entry_transaction("failed-load-test"), "battle entry transaction did not reserve a coin")
	_check(data.play_coins == coin_cap - 1, "battle entry did not reserve exactly one coin")
	_check(data.finish_battle_entry_transaction("failed-load-test", false), "failed entry transaction did not complete")
	_check(data.play_coins == coin_cap and data.pending_battle_entry_id.is_empty(), "failed entry did not refund its coin")
	_check(data.begin_battle_entry_transaction("successful-load-test"), "successful battle entry transaction did not reserve a coin")
	_check(data.finish_battle_entry_transaction("successful-load-test", true), "successful entry transaction did not complete")
	_check(data.play_coins == coin_cap - 1 and data.pending_battle_entry_id.is_empty(), "successful entry did not consume exactly one coin")

	if not root.get_node("RewardedAdService").supports_rewarded_ads():
		var diamonds_before_unsupported_ad: int = data.player_gems
		_check(not root.get_node("RewardedAdService").request_rewarded_ad("diamonds"), "unsupported platform accepted a rewarded ad")
		_check(data.player_gems == diamonds_before_unsupported_ad, "unsupported platform granted diamonds")

	var original_scene := str(data.stages["stage_1"].get("scene", ""))
	data.stages["stage_1"]["scene"] = "res://tests/missing_battle_scene.tscn"
	var coins_before_failed_transition: int = data.play_coins
	_check(not manager.go_to_battle("stage_1"), "missing battle scene was accepted")
	_check(data.play_coins == coins_before_failed_transition, "failed scene load charged a play coin")
	_check(data.pending_battle_entry_id.is_empty(), "failed scene load left an entry transaction pending")
	data.stages["stage_1"]["scene"] = original_scene

	var transition := root.get_node("SceneTransition")
	data.play_coins = 0
	data.play_coin_last_regen_at = data._now_unix()
	manager.current_location = manager.Location.BATTLE
	manager.current_state = manager.GameState.GAME_OVER
	_check(not manager.go_to_battle("stage_1"), "retry was accepted without a play coin")
	var deploy_deadline := Time.get_ticks_msec() + 60000
	while transition.is_transitioning and Time.get_ticks_msec() < deploy_deadline:
		await process_frame
	_check(not transition.is_transitioning, "coinless retry transition timed out")
	_check(manager.current_location == manager.Location.DEPLOY, "coinless retry did not restore the preparation location")
	_check(
		str(current_scene.scene_file_path) == "res://scenes/ui/battle_prep_ui.tscn",
		"coinless retry did not load the preparation scene"
	)
	data.play_coins = 1
	data.play_coin_last_regen_at = data._now_unix()

	var coins_before_successful_transition: int = data.play_coins
	var clear_starting_choice := func(location: int):
		if location == manager.Location.BATTLE:
			data.augment_run.pending_levels.clear()
	manager.location_changed.connect(clear_starting_choice)
	_check(manager.go_to_battle("stage_1"), "valid battle scene transition was not started")
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var transition_deadline := Time.get_ticks_msec() + 60000
	while transition.is_transitioning and Time.get_ticks_msec() < transition_deadline:
		await process_frame
	_check(not transition.is_transitioning, "valid battle scene transition timed out")
	_check(str(current_scene.scene_file_path) == original_scene, "valid battle scene did not load")
	_check(data.play_coins == coins_before_successful_transition - 1, "successful scene load did not consume exactly one coin")
	_check(data.pending_battle_entry_id.is_empty(), "successful scene load left an entry transaction pending")
	manager.location_changed.disconnect(clear_starting_choice)
	_check(manager.current_state == manager.GameState.PAUSED and paused, "battle started while the application was suspended during loading")
	var suspended_time: float = manager.battle_time
	await process_frame
	await process_frame
	_check(is_equal_approx(manager.battle_time, suspended_time), "battle clock advanced in the background after loading")
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	_check(manager.current_state == manager.GameState.PAUSED and paused, "foregrounding auto-resumed the newly loaded battle")
	manager.resume_game()
	var battle_transition_deadline := Time.get_ticks_msec() + 10000
	while transition.is_transitioning and Time.get_ticks_msec() < battle_transition_deadline:
		await process_frame
	await create_timer(3.5).timeout
	var bgm_player := root.get_node_or_null("BattleBgmManager/BattleBgmPlayer") as AudioStreamPlayer
	if bgm_player != null:
		bgm_player.stop()
		bgm_player.stream = null
		bgm_player.queue_free()
		await process_frame

	_check(data.save_to_disk(), "final economy state did not save")
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(data.SAVE_FILE_PATH))
	_check(saved is Dictionary and int(saved.get("schema_version", 0)) == data.SAVE_SCHEMA_VERSION, "save schema version was not persisted")
	if saved is Dictionary:
		var economy: Dictionary = saved.get("account_economy", {})
		_check(int(economy.get("play_coins", -1)) == data.play_coins, "wallet balance was not persisted")
		_check(int(economy.get("rewarded_ad_views_today", -1)) == data.rewarded_ad_views_today, "daily ad count was not persisted")
	_check(not data._serialize_runtime_state().has("play_coins"), "account wallet leaked into character-profile runtime state")

	if failures.is_empty():
		print("CURRENCY_ECONOMY_TEST_OK")
		if current_scene != null:
			current_scene.queue_free()
		await process_frame
		await process_frame
		quit(0)
	else:
		print("CURRENCY_ECONOMY_TEST_FAILED: ", failures)
		quit(1)
