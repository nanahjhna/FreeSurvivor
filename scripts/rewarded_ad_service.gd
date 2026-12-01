extends Node

signal state_changed(state: String)
signal reward_completed(reward_type: String, request_id: int)
signal reward_cancelled(request_id: int)
signal request_failed(message: String)

const ANDROID_REWARDED_TEST_UNIT_ID := "ca-app-pub-3940256099942544/5224354917"

var _platform_ready := false
var _pc_editor_mock_enabled := false
var _state := "unavailable"
var _is_initializing := false
var _is_initialized := false
var _rewarded_ad: RewardedAd
var _initialization_listener: OnInitializationCompleteListener
var _load_callback: RewardedAdLoadCallback
var _content_callback: FullScreenContentCallback
var _reward_listener: OnUserEarnedRewardListener
var _is_loading := false
var _is_showing := false
var _active_request_id := 0
var _active_reward_type := ""
var _next_request_id := 0
var _reward_callback_received := false
var _editor_mock_dialog: ConfirmationDialog


func _ready() -> void:
	if OS.get_name() != "Android":
		if OS.has_feature("editor"):
			_enable_pc_editor_mock()
		return
	if not Engine.has_singleton("PoingGodotAdMob"):
		push_warning("RewardedAdService: AdMob Android plugin is not available in this export.")
		return
	_platform_ready = true
	_is_initializing = true
	_initialization_listener = OnInitializationCompleteListener.new()
	_initialization_listener.on_initialization_complete = _on_mobile_ads_initialized
	_set_state("initializing")
	MobileAds.initialize(_initialization_listener)


func supports_rewarded_ads() -> bool:
	return _platform_ready


func is_pc_editor_mock_enabled() -> bool:
	return _pc_editor_mock_enabled


func get_unavailable_reason() -> String:
	if OS.get_name() != "Android":
		return "보상 광고는 Android 앱에서만 이용할 수 있습니다. PC 편집기에서는 실제 광고가 표시되지 않습니다."
	if not Engine.has_singleton("PoingGodotAdMob"):
		return "Android AdMob 플러그인이 실행 앱에 포함되지 않았습니다. Gradle Android 빌드로 다시 내보내 설치해야 합니다."
	return "보상 광고를 사용할 수 없습니다."


func is_busy() -> bool:
	return _is_initializing or _is_loading or _is_showing or _active_request_id != 0


func get_state() -> String:
	return _state


func request_rewarded_ad(reward_type: String) -> bool:
	if not _platform_ready:
		request_failed.emit("보상 광고는 AdMob이 연결된 Android 앱에서만 이용할 수 있습니다.")
		return false
	if is_busy():
		return false
	_next_request_id += 1
	if _next_request_id <= 0:
		_next_request_id = 1
	if not GameData.reserve_rewarded_ad_reward(reward_type, _next_request_id):
		request_failed.emit("현재는 이 광고 보상을 선택할 수 없습니다.")
		return false
	_active_request_id = _next_request_id
	_active_reward_type = reward_type
	_reward_callback_received = false
	if _pc_editor_mock_enabled:
		_show_pc_editor_mock()
		return true
	if _rewarded_ad != null:
		_show_rewarded_ad()
	elif not _is_loading:
		_load_rewarded_ad()
	return true


func _enable_pc_editor_mock() -> void:
	_pc_editor_mock_enabled = true
	_platform_ready = true
	_is_initialized = true
	_editor_mock_dialog = ConfirmationDialog.new()
	# 출격 준비 화면이 paused 상태에서도 확인/취소 입력을 받아야 합니다.
	_editor_mock_dialog.process_mode = Node.PROCESS_MODE_ALWAYS
	_editor_mock_dialog.title = "PC 개발용 모의 광고"
	_editor_mock_dialog.dialog_text = (
		"실제 광고 영상은 재생되지 않습니다.\n"
		+ "확인을 누르면 보상 광고 완료를 시뮬레이션합니다."
	)
	var complete_button := _editor_mock_dialog.get_ok_button()
	complete_button.text = "보상 완료 시뮬레이션"
	complete_button.pressed.connect(_on_pc_editor_mock_confirmed)
	var cancel_button := _editor_mock_dialog.get_cancel_button()
	cancel_button.text = "취소"
	cancel_button.pressed.connect(_on_pc_editor_mock_canceled)
	_editor_mock_dialog.close_requested.connect(_on_pc_editor_mock_canceled)
	add_child(_editor_mock_dialog)
	_set_state("ready")


func _show_pc_editor_mock() -> void:
	if _editor_mock_dialog == null or _active_request_id == 0:
		return
	_is_showing = true
	_set_state("showing")
	_editor_mock_dialog.popup_centered()
	_editor_mock_dialog.get_ok_button().grab_focus()


func _on_pc_editor_mock_confirmed() -> void:
	if _active_request_id == 0 or _reward_callback_received:
		return
	_reward_callback_received = true
	reward_completed.emit(_active_reward_type, _active_request_id)
	_clear_active_request()
	_set_state("ready")


func _on_pc_editor_mock_canceled() -> void:
	if _active_request_id == 0:
		return
	var request_id := _active_request_id
	GameData.cancel_rewarded_ad_reward(request_id)
	reward_cancelled.emit(request_id)
	_clear_active_request()
	_set_state("ready")


func _load_rewarded_ad() -> void:
	if not _platform_ready or not _is_initialized or _is_loading or _rewarded_ad != null:
		return
	_is_loading = true
	_set_state("loading")
	_load_callback = RewardedAdLoadCallback.new()
	_load_callback.on_ad_loaded = _on_ad_loaded
	_load_callback.on_ad_failed_to_load = _on_ad_failed_to_load
	RewardedAdLoader.new().load(ANDROID_REWARDED_TEST_UNIT_ID, AdRequest.new(), _load_callback)


func _on_mobile_ads_initialized(_status: InitializationStatus) -> void:
	_is_initializing = false
	_is_initialized = true
	_load_rewarded_ad()


func _on_ad_loaded(ad: RewardedAd) -> void:
	_is_loading = false
	_rewarded_ad = ad
	_content_callback = FullScreenContentCallback.new()
	_content_callback.on_ad_dismissed_full_screen_content = _on_ad_dismissed
	_content_callback.on_ad_failed_to_show_full_screen_content = _on_ad_failed_to_show
	_rewarded_ad.full_screen_content_callback = _content_callback
	if _active_request_id != 0:
		_show_rewarded_ad()
	else:
		_set_state("ready")


func _on_ad_failed_to_load(error: LoadAdError) -> void:
	_is_loading = false
	_destroy_rewarded_ad()
	if _active_request_id != 0:
		_fail_active_request("광고를 불러오지 못했습니다: %s" % error.message)
	else:
		_set_state("unavailable")


func _show_rewarded_ad() -> void:
	if _rewarded_ad == null or _active_request_id == 0:
		return
	_is_showing = true
	_set_state("showing")
	_reward_listener = OnUserEarnedRewardListener.new()
	_reward_listener.on_user_earned_reward = _on_user_earned_reward
	_rewarded_ad.show(_reward_listener)


func _on_user_earned_reward(_item: RewardedItem) -> void:
	if not _is_showing or _reward_callback_received or _active_request_id == 0:
		return
	_reward_callback_received = true
	reward_completed.emit(_active_reward_type, _active_request_id)


func _on_ad_dismissed() -> void:
	var request_id := _active_request_id
	if request_id != 0 and not _reward_callback_received:
		GameData.cancel_rewarded_ad_reward(request_id)
		reward_cancelled.emit(request_id)
	_clear_active_request()
	_destroy_rewarded_ad()
	_load_rewarded_ad.call_deferred()


func _on_ad_failed_to_show(error: AdError) -> void:
	_fail_active_request("광고를 표시하지 못했습니다: %s" % error.message)
	_destroy_rewarded_ad()
	_load_rewarded_ad.call_deferred()


func _fail_active_request(message: String) -> void:
	if _active_request_id != 0:
		GameData.cancel_rewarded_ad_reward(_active_request_id)
		request_failed.emit(message)
	_clear_active_request()
	_set_state("unavailable")


func _clear_active_request() -> void:
	_active_request_id = 0
	_active_reward_type = ""
	_reward_callback_received = false
	_is_showing = false


func _destroy_rewarded_ad() -> void:
	if _rewarded_ad == null:
		return
	_rewarded_ad.destroy()
	_rewarded_ad = null
	_content_callback = null
	_reward_listener = null


func _set_state(new_state: String) -> void:
	if _state == new_state:
		return
	_state = new_state
	state_changed.emit(_state)
