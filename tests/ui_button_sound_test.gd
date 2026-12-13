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
	var audio := root.get_node("GameAudio")
	audio.play_hero_level_up_feedback()
	_check(_has_audio_stream(audio, audio.HERO_LEVEL_UP_SOUND), "hero level-up sound did not start")
	audio.play_stage_boss_up_feedback()
	_check(_has_audio_stream(audio, audio.STAGE_BOSS_UP_SOUND), "boss appearance sound did not start")
	var stage_player := audio.get("_stage_cue_player") as AudioStreamPlayer
	audio.play_stage_clear_feedback()
	_check(_has_audio_stream(audio, audio.STAGE_CLEAR_SOUND), "stage clear sound did not start")
	audio.play_stage_fail_feedback()
	_check(_has_audio_stream(audio, audio.STAGE_FAIL_SOUND), "stage fail sound did not start")
	_check(stage_player != null and stage_player == audio.get("_stage_cue_player") and stage_player.playing,
		"stage cues did not reuse the same player")
	audio.play_game_start_feedback()
	var manager := root.get_node("GameManager")
	manager.location_changed.emit(manager.Location.TITLE)
	_check(not _has_audio_stream(audio, audio.GAME_START_SOUND), "stage start sound kept playing after exit")
	var settings := load("res://scenes/ui/settings_ui.tscn").instantiate() as CanvasLayer
	root.add_child(settings)
	settings.get("master_slider").value = 62.0
	settings.get("bgm_slider").value = 37.0
	settings.get("sfx_slider").value = 0.0
	settings.call("close")
	for bus in ["Master", "BGM", "SFX"]:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus), 0.0)
	audio.call("_load_volume_settings")
	settings.call("open")
	_check(settings.get("master_slider").value == 62.0, "master volume was not restored")
	_check(settings.get("bgm_slider").value == 37.0, "BGM volume was not restored")
	_check(settings.get("sfx_slider").value == 0.0, "zero SFX volume was not restored")
	settings.queue_free()
	if failures.is_empty():
		print("UI_BUTTON_SOUND_TEST_OK")
		quit(0)
	else:
		print("UI_BUTTON_SOUND_TEST_FAILED: ", failures)
		quit(1)


func _has_audio_stream(owner: Node, stream: AudioStream) -> bool:
	for child in owner.get_children():
		if child is AudioStreamPlayer and child.playing and child.stream == stream:
			return true
	return false
