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
	manager.current_location = manager.Location.BATTLE
	manager.current_state = manager.GameState.PLAYING
	manager.request_back_navigation()
	_check(manager.current_state == manager.GameState.PAUSED, "Android back did not pause active battle")
	_check(get_tree().paused, "battle tree was not paused after Android back")
	manager.request_back_navigation()
	_check(manager.current_state == manager.GameState.PLAYING, "Android back did not resume paused battle")
	_check(not get_tree().paused, "battle tree remained paused after Android back resume")

	# Home/Recent Apps pause a live battle and never auto-resume it.
	manager._handle_application_paused()
	_check(manager.current_state == manager.GameState.PAUSED, "application pause did not pause active battle")
	_check(get_tree().paused, "application pause did not pause the scene tree")
	manager._handle_application_resumed()
	_check(manager.current_state == manager.GameState.PAUSED, "application resume auto-resumed the battle")
	manager.resume_game()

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

	_reset_manager()
	if failures.is_empty():
		print("ANDROID_NAVIGATION_TEST_OK")
		get_tree().quit(0)
	else:
		print("ANDROID_NAVIGATION_TEST_FAILED: ", failures)
		get_tree().quit(1)
