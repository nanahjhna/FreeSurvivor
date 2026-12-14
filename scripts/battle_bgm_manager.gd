extends Node

## Battle-only background music.

const BGM_PATH := "res://assets/audio/bgm/Morning_Tide_at_Low_Water.mp3"
const BGM_BUS := "BGM"

var _player: AudioStreamPlayer
var _app_suspended := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bgm_bus()
	var stream := _load_stream()
	if stream == null:
		push_warning("전투 BGM을 불러올 수 없습니다: %s" % BGM_PATH)
		return
	_player = AudioStreamPlayer.new()
	_player.name = "BattleBgmPlayer"
	_player.stream = stream
	_player.bus = BGM_BUS if AudioServer.get_bus_index(BGM_BUS) >= 0 else "Master"
	_player.volume_db = -28.0
	add_child(_player)
	GameManager.location_changed.connect(_on_location_changed)
	GameManager.state_changed.connect(_on_state_changed)
	_sync()


func _ensure_bgm_bus() -> void:
	# The settings screen exposes this bus once it exists. SFX stays untouched.
	if AudioServer.get_bus_index(BGM_BUS) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, BGM_BUS)


func _load_stream() -> AudioStream:
	var stream := ResourceLoader.load(BGM_PATH) as AudioStream
	if stream == null:
		# Allow playback before the editor has generated an .import file.
		var file := FileAccess.open(BGM_PATH, FileAccess.READ)
		if file == null:
			return null
		var mp3 := AudioStreamMP3.new()
		mp3.data = file.get_buffer(file.get_length())
		file.close()
		stream = mp3
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	return stream


func _on_location_changed(_location: int) -> void:
	# A new run emits location_changed even when restarting the same stage.
	_player.stop()
	_sync()


func _on_state_changed(_state: int) -> void:
	_sync()


func _sync() -> void:
	if _player == null:
		return
	var in_battle := GameManager.current_location == GameManager.Location.BATTLE
	var run_finished := GameManager.current_state in [
		GameManager.GameState.GAME_OVER, GameManager.GameState.VICTORY
	]
	var awaiting_death_continue := (
		GameManager.current_state == GameManager.GameState.GAME_OVER
		and GameManager.awaiting_death_continue
	)
	if not in_battle or (run_finished and not awaiting_death_continue):
		_player.stop()
		return
	_player.stream_paused = _app_suspended or awaiting_death_continue
	if not _app_suspended and not awaiting_death_continue and not _player.playing:
		_player.play()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_RESUMED:
			_app_suspended = what == NOTIFICATION_APPLICATION_PAUSED
			_sync()
		NOTIFICATION_WM_CLOSE_REQUEST:
			if _player != null:
				_player.stop()
