extends Node

## Verifies Android lifecycle navigation without requiring an Android device.
## The notification helpers are called directly because desktop headless runs
## do not emit Android application lifecycle notifications.

var failures: Array[String] = []
var manager: Node


func _ready() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error("ANDROID NAVIGATION TEST: " + message)


func _reset_manager() -> void:
	manager._application_suspended = false
	manager._application_pause_notice_pending = false
	manager.current_location = manager.Location.TITLE
	manager.current_state = manager.GameState.PLAYING
	get_tree().paused = false


func _run() -> void:
	manager = get_node_or_null("/root/GameManager")
	_check(manager != null, "GameManager autoload is unavailable")
	if manager == null:
		get_tree().quit(1)
		return

	# Back navigation keeps the existing battle contract: PLAYING pauses and
	# PAUSED resumes, while modal-owned states are not dismissed.
	_reset_manager()
	var bgm := get_tree().root.get_node("BattleBgmManager")
	var music := bgm.get_node("BattleBgmPlayer") as AudioStreamPlayer
	manager._set_playing_location(manager.Location.BATTLE)
	await get_tree().process_frame
	var playback := music.get_stream_playback()
	_check(playback != null and (music.stream as AudioStreamMP3).loop, "battle music did not start on a looping stream")
	manager._set_playing_location(manager.Location.BATTLE)
	await get_tree().process_frame
	playback = _check_restarted_music(music, playback)
	manager.request_back_navigation()
	_check(manager.current_state == manager.GameState.PAUSED, "Android back did not pause active battle")
	_check(get_tree().paused, "battle tree was not paused after Android back")
	_check(music.playing and not music.stream_paused and music.get_stream_playback() == playback, "manual pause changed battle BGM")
	manager.request_back_navigation()
	_check(manager.current_state == manager.GameState.PLAYING, "Android back did not resume paused battle")
	_check(not get_tree().paused, "battle tree remained paused after Android back resume")

	# Simulate the BGM notification arriving before GameManager pauses the battle.
	bgm.notification(NOTIFICATION_APPLICATION_PAUSED)
	manager._handle_application_paused()
	_check(music.stream_paused and music.get_stream_playback() == playback, "background state change restarted or unpaused BGM")
	_check(manager.current_state == manager.GameState.PAUSED, "application pause did not pause active battle")
	_check(get_tree().paused, "application pause did not pause the scene tree")
	manager._handle_application_resumed()
	_check(manager.current_state == manager.GameState.PAUSED, "application resume auto-resumed the battle")
	bgm.notification(NOTIFICATION_APPLICATION_RESUMED)
	_check(not music.stream_paused and music.get_stream_playback() == playback, "foregrounding did not restore the same BGM playback")
	manager.resume_game()

	# The death-continue prompt pauses the current playback; revival resumes it in place.
	var death_playback := music.get_stream_playback()
	manager.current_state = manager.GameState.GAME_OVER
	manager.awaiting_death_continue = true
	get_tree().paused = true
	manager.state_changed.emit(manager.current_state)
	_check(music.stream_paused, "death-continue prompt did not pause BGM playback")
	_check(
		music.get_stream_playback() == death_playback,
		"death-continue prompt replaced the existing BGM playback"
	)
	manager.awaiting_death_continue = false
	manager.current_state = manager.GameState.PLAYING
	get_tree().paused = false
	manager.state_changed.emit(manager.current_state)
	_check(
		music.playing and not music.stream_paused and music.get_stream_playback() == death_playback,
		"revival did not resume the existing BGM playback"
	)

	# Declining revival keeps the established final-game-over behavior.
	manager.current_state = manager.GameState.GAME_OVER
	manager.state_changed.emit(manager.current_state)
	_check(not music.playing, "final game over did not stop battle BGM")

	# Level-up and boss decisions remain owned by their modal and are not
	# dismissed or auto-resolved by app backgrounding.
	manager.current_state = manager.GameState.LEVEL_UP
	get_tree().paused = true
	manager._handle_application_paused()
	manager._handle_application_resumed()
	_check(manager.current_state == manager.GameState.LEVEL_UP, "application resume dismissed level-up choice")

	manager._application_suspended = false
	manager.current_state = manager.GameState.BOSS_DECISION
	get_tree().paused = true
	manager._handle_application_paused()
	manager._handle_application_resumed()
	_check(manager.current_state == manager.GameState.BOSS_DECISION, "application resume dismissed boss decision")

	manager._set_playing_location(manager.Location.TITLE)
	_check(not music.playing, "music carried into title")
	_reset_manager()
	if failures.is_empty():
		print("ANDROID_NAVIGATION_TEST_OK")
		get_tree().quit(0)
	else:
		print("ANDROID_NAVIGATION_TEST_FAILED: ", failures)
		get_tree().quit(1)


func _check_restarted_music(music: AudioStreamPlayer, previous: AudioStreamPlayback) -> AudioStreamPlayback:
	var current := music.get_stream_playback()
	_check(current != null and current != previous, "retry continued the previous BGM playback")
	return current
