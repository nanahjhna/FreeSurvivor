extends Node

const ASSIGNED_FEEDBACK_SOUND: AudioStream = preload("res://assets/audio/UI/lolo_s-up-474080.mp3")
const XP_PICKUP_SOUND: AudioStream = preload("res://assets/audio/UI/freesound_community-item-equip-6904.mp3")
const GAME_START_SOUND: AudioStream = preload("res://assets/audio/UI/freesound_community-game-start-6104.mp3")
const GAME_OVER_SOUND: AudioStream = preload("res://assets/audio/UI/alphix-game-over-417465.mp3")
const FEEDBACK_THROTTLE_MS := 250
const XP_PICKUP_THROTTLE_MS := 700
const XP_PICKUP_VOLUME_DB := -10.0

var _last_feedback_ms: int = -FEEDBACK_THROTTLE_MS
var _last_xp_pickup_ms: int = -XP_PICKUP_THROTTLE_MS
var _xp_pickup_player: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if AudioServer.get_bus_index("SFX") < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "SFX")


func play_assigned_feedback(volume_db: float = -2.0) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_feedback_ms < FEEDBACK_THROTTLE_MS:
		return
	_last_feedback_ms = now
	_play_one_shot(ASSIGNED_FEEDBACK_SOUND, volume_db)


func play_game_start_feedback() -> void:
	_play_one_shot(GAME_START_SOUND, -4.0)


func play_boss_defeat_feedback() -> void:
	_play_one_shot(ASSIGNED_FEEDBACK_SOUND, -1.0)


func play_game_over_feedback() -> void:
	_play_one_shot(GAME_OVER_SOUND, -3.0)


func play_xp_pickup_feedback() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_xp_pickup_ms < XP_PICKUP_THROTTLE_MS:
		return
	if is_instance_valid(_xp_pickup_player) and _xp_pickup_player.playing:
		return
	_last_xp_pickup_ms = now
	_xp_pickup_player = _play_one_shot(XP_PICKUP_SOUND, XP_PICKUP_VOLUME_DB)
	_xp_pickup_player.finished.connect(_on_xp_pickup_finished.bind(_xp_pickup_player))


func _play_one_shot(stream: AudioStream, volume_db: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume_db
	player.bus = "SFX"
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
	return player


func _on_xp_pickup_finished(player: AudioStreamPlayer) -> void:
	if _xp_pickup_player == player:
		_xp_pickup_player = null
