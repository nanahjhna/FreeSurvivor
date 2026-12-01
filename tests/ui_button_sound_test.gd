extends SceneTree

var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error("UI BUTTON SOUND TEST: " + message)


func _run() -> void:
	var feedback := root.get_node_or_null("UiFeedback")
	_check(feedback != null, "UiFeedback autoload is unavailable")
	if feedback == null:
		quit(1)
		return

	var button := Button.new()
	root.add_child(button)
	var click_callback := Callable(feedback, "play_button_click")
	_check(button.has_meta("_sfx_click_bound"), "new BaseButton was not bound to the click sound")
	_check(button.pressed.is_connected(click_callback), "new BaseButton is missing the click sound callback")

	button.pressed.emit()
	var sound_player_found := false
	for child in feedback.get_children():
		if child is AudioStreamPlayer and (child as AudioStreamPlayer).stream != null:
			sound_player_found = true
			break
	_check(sound_player_found, "button activation did not start an audio stream")

	button.queue_free()
	if failures.is_empty():
		print("UI_BUTTON_SOUND_TEST_OK")
		quit(0)
	else:
		print("UI_BUTTON_SOUND_TEST_FAILED: ", failures)
		quit(1)
