extends Node

const ASSIGNED_FEEDBACK_SOUND: AudioStream = preload("res://assets/audio/UI/lolo_s-up-474080.mp3")
const XP_PICKUP_SOUND: AudioStream = preload("res://assets/audio/UI/freesound_community-item-equip-6904.mp3")
const GAME_START_SOUND: AudioStream = preload("res://assets/audio/UI/freesound_community-game-start-6104.mp3")
const GAME_OVER_SOUND: AudioStream = preload("res://assets/audio/UI/alphix-game-over-417465.mp3")
const HERO_LEVEL_UP_SOUND: AudioStream = preload("res://assets/audio/UI/chisper-rank-up-fanfare-638326.mp3")
const STAGE_CLEAR_SOUND: AudioStream = preload("res://assets/audio/stage/stage_clear.mp3")
const STAGE_BOSS_UP_SOUND: AudioStream = preload("res://assets/audio/stage/stage_boss_up.mp3")
const STAGE_FAIL_SOUND: AudioStream = preload("res://assets/audio/stage/stage_fail.mp3")
const FEEDBACK_THROTTLE_MS := 250
const XP_PICKUP_THROTTLE_MS := 700
const XP_PICKUP_VOLUME_DB := -10.0
const VOLUME_CONFIG_PATH := "user://audio_settings.cfg"
const VOLUME_BUSES := ["Master", "BGM", "SFX"]

var _last_feedback_ms: int = -FEEDBACK_THROTTLE_MS
var _last_xp_pickup_ms: int = -XP_PICKUP_THROTTLE_MS
var _xp_pickup_player: AudioStreamPlayer
var _stage_cue_player: AudioStreamPlayer
var _volume_save_timer: Timer
var _volume_settings_dirty := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if AudioServer.get_bus_index("SFX") < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "SFX")
	_load_volume_settings()
	_volume_save_timer = Timer.new()
	_volume_save_timer.one_shot = true
	_volume_save_timer.wait_time = 0.35
	_volume_save_timer.timeout.connect(flush_volume_settings)
	add_child(_volume_save_timer)
	GameManager.state_changed.connect(func(state: int):
		if state != GameManager.GameState.PLAYING:
			_stop_xp_sound()
	)
	GameManager.location_changed.connect(func(location: int):
		_stop_xp_sound()
		if location != GameManager.Location.BATTLE and _stage_cue_player != null:
			_stage_cue_player.stop()
	)


func get_volume_percent(bus: String) -> float:
	var index := AudioServer.get_bus_index(bus)
	if index < 0:
		return 100.0
	return roundf(db_to_linear(AudioServer.get_bus_volume_db(index)) * 100.0)


func set_volume_percent(bus: String, percent: float) -> void:
	if not VOLUME_BUSES.has(bus) or not is_finite(percent):
		return
	var index := AudioServer.get_bus_index(bus)
	if index < 0:
		return
	var value := clampf(percent, 0.0, 100.0)
	if is_equal_approx(get_volume_percent(bus), value):
		return
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(value / 100.0, 0.0001)))
	_volume_settings_dirty = true
	_volume_save_timer.start()


func _load_volume_settings() -> void:
	var config := ConfigFile.new()
	if config.load(VOLUME_CONFIG_PATH) != OK:
		return
	for bus in VOLUME_BUSES:
		var index := AudioServer.get_bus_index(bus)
		var value: Variant = config.get_value("volume", bus, null)
		if index >= 0 and (value is int or value is float) and is_finite(float(value)):
			var linear := clampf(float(value) / 100.0, 0.0001, 1.0)
			AudioServer.set_bus_volume_db(index, linear_to_db(linear))


func flush_volume_settings() -> void:
	if not _volume_settings_dirty:
		return
	var config := ConfigFile.new()
	for bus in VOLUME_BUSES:
		config.set_value("volume", bus, get_volume_percent(bus))
	if config.save(VOLUME_CONFIG_PATH) == OK:
		_volume_settings_dirty = false
	else:
		push_warning("음량 설정을 저장하지 못했습니다.")


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST]:
		flush_volume_settings()


func _stop_xp_sound() -> void:
	if _xp_pickup_player != null:
		_xp_pickup_player.stop()


func play_assigned_feedback(volume_db: float = -2.0) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_feedback_ms < FEEDBACK_THROTTLE_MS:
		return
	_last_feedback_ms = now
	_play_one_shot(ASSIGNED_FEEDBACK_SOUND, volume_db)


func play_game_start_feedback() -> void:
	_play_stage_cue(GAME_START_SOUND, -4.0)


func play_hero_level_up_feedback() -> void:
	_play_one_shot(HERO_LEVEL_UP_SOUND, -2.0)


func play_stage_clear_feedback() -> void:
	_play_stage_cue(STAGE_CLEAR_SOUND, -2.0)


func play_stage_boss_up_feedback() -> void:
	_play_stage_cue(STAGE_BOSS_UP_SOUND, -2.0)


func play_stage_fail_feedback() -> void:
	_play_stage_cue(STAGE_FAIL_SOUND, -2.0)


func play_boss_defeat_feedback() -> void:
	_play_one_shot(ASSIGNED_FEEDBACK_SOUND, -1.0)


func play_game_over_feedback() -> void:
	_play_one_shot(GAME_OVER_SOUND, -3.0)


func play_xp_pickup_feedback() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_xp_pickup_ms < XP_PICKUP_THROTTLE_MS:
		return
	if _xp_pickup_player != null and _xp_pickup_player.playing:
		return
	_last_xp_pickup_ms = now
	if _xp_pickup_player == null:
		_xp_pickup_player = AudioStreamPlayer.new()
		_xp_pickup_player.stream = XP_PICKUP_SOUND
		_xp_pickup_player.volume_db = XP_PICKUP_VOLUME_DB
		_xp_pickup_player.bus = "SFX"
		add_child(_xp_pickup_player)
	_xp_pickup_player.play()


func _play_stage_cue(stream: AudioStream, volume_db: float) -> void:
	if _stage_cue_player == null:
		_stage_cue_player = AudioStreamPlayer.new()
		_stage_cue_player.bus = "SFX"
		add_child(_stage_cue_player)
	_stage_cue_player.stop()
	_stage_cue_player.stream = stream
	_stage_cue_player.volume_db = volume_db
	_stage_cue_player.play()


func _play_one_shot(stream: AudioStream, volume_db: float) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume_db
	player.bus = "SFX"
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
