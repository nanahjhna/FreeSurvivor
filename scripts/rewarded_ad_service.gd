extends Node

signal state_changed(state: String)
signal reward_completed(reward_type: String, request_id: int)
signal reward_cancelled(request_id: int)
signal request_failed(message: String)
signal banner_inset_changed()

const ANDROID_DIAMONDS_REWARDED_UNIT_ID := "ca-app-pub-1474045642143501/6329675325"
const ANDROID_PLAY_COIN_REWARDED_UNIT_ID := "ca-app-pub-1474045642143501/5985401255"
const ANDROID_BANNER_UNIT_ID := "ca-app-pub-1474045642143501/5697838670"

const REWARDED_AD_UNIT_IDS := {
	"diamonds": ANDROID_DIAMONDS_REWARDED_UNIT_ID,
	# Skill-slot recovery uses the same placement but has a larger in-game
	# reward, handled by GameData's dedicated reward type.
	"skill_slot_diamonds": ANDROID_DIAMONDS_REWARDED_UNIT_ID,
	# Character unlocks use the same diamond placement and a larger reward so
	# the player can continue to the purchase confirmation after the ad.
	"character_unlock_diamonds": ANDROID_DIAMONDS_REWARDED_UNIT_ID,
	"play_coin": ANDROID_PLAY_COIN_REWARDED_UNIT_ID,
	"battle_continue": ANDROID_PLAY_COIN_REWARDED_UNIT_ID,
	# Reuse the existing rewarded placement until a dedicated permanent-growth
	# placement is configured in the AdMob console.
	"character_experience": ANDROID_DIAMONDS_REWARDED_UNIT_ID,
}

# Keep a clear touch-safe gap above the bottom banner so screen navigation
# bars and footer actions never sit directly against the ad surface. The
# native banner is also lifted above the Android navigation area; the layout
# inset mirrors that same position on every non-battle screen.
const BANNER_PADDING_VP := 24.0
const BANNER_LIFT_DP := 16.0
const BANNER_FALLBACK_DP := 60.0
const EDITOR_BANNER_PREVIEW_HEIGHT_VP := 100.0
const EDITOR_BANNER_LAYER := 90
const REWARDED_RETRY_BASE_DELAY_SEC := 4.0
const REWARDED_RETRY_MAX_DELAY_SEC := 30.0
const MAX_ACTIVE_LOAD_RETRIES := 3

class EditorBannerGuide extends Control:
	var unit_id := ""
	var _label: Label

	func _init(ad_unit_id: String = "") -> void:
		unit_id = ad_unit_id
		name = "EditorBannerGuide"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
		_label = UiStyle.make_label(
			"배너 광고 영역 (PC 편집기 미리보기) · %s" % unit_id,
			11,
			UiStyle.GOLD_BRIGHT
		)
		_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_label.offset_left = 10.0
		_label.offset_right = -10.0
		add_child(_label)

	func _draw() -> void:
		if size.x <= 2.0 or size.y <= 2.0:
			return
		var rect := Rect2(Vector2.ZERO, size)
		draw_rect(rect, Color(0.06, 0.09, 0.13, 0.78), true)
		var border := Color(UiStyle.GOLD_BRIGHT, 0.95)
		draw_rect(rect.grow(-1.0), border, false, 2.0)
		var inner_border := Color(UiStyle.IVORY, 0.35)
		var inset := rect.grow(-5.0)
		if inset.size.x > 4.0 and inset.size.y > 4.0:
			_draw_dashed_rect(inset, inner_border, 1.0, 10.0, 6.0)

	func _draw_dashed_rect(rect: Rect2, color: Color, width: float, dash: float, gap: float) -> void:
		var tl := rect.position
		var tr := Vector2(rect.end.x, rect.position.y)
		var br := rect.end
		var bl := Vector2(rect.position.x, rect.end.y)
		_draw_dashed_segment(tl, tr, color, width, dash, gap)
		_draw_dashed_segment(tr, br, color, width, dash, gap)
		_draw_dashed_segment(br, bl, color, width, dash, gap)
		_draw_dashed_segment(bl, tl, color, width, dash, gap)

	func _draw_dashed_segment(from: Vector2, to: Vector2, color: Color, width: float, dash: float, gap: float) -> void:
		var delta := to - from
		var length := delta.length()
		if length <= 0.0:
			return
		var dir := delta / length
		var cursor := 0.0
		while cursor < length:
			var next_end := minf(cursor + dash, length)
			draw_line(from + dir * cursor, from + dir * next_end, color, width)
			cursor += dash + gap

var _platform_ready := false
var _pc_editor_mock_enabled := false
var _state := "unavailable"
var _is_initializing := false
var _is_initialized := false
var _rewarded_ads: Dictionary = {}
var _loading_reward_types: Dictionary = {}
var _rewarded_retry_counts: Dictionary = {}
var _rewarded_retry_timers: Dictionary = {}
var _load_callbacks: Dictionary = {}
var _content_callbacks: Dictionary = {}
var _initialization_listener: OnInitializationCompleteListener
var _reward_listener: OnUserEarnedRewardListener
var _is_showing := false
var _active_request_id := 0
var _active_reward_type := ""
var _active_load_retry_count := 0
var _next_request_id := 0
var _reward_callback_received := false
var _editor_mock_dialog: ConfirmationDialog

var _banner_view: AdView
var _banner_ad_size: AdSize
var _banner_listener: AdListener
var _banner_loading := false
var _banner_loaded := false
var _banner_visible := false
var _banner_width_px := 0
var _banner_retry_scheduled := false
var _editor_banner_layer: CanvasLayer
var _editor_banner_guide: EditorBannerGuide


func _ready() -> void:
	_connect_banner_lifecycle_signals()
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


func _exit_tree() -> void:
	_destroy_banner_ad()
	for reward_type in _rewarded_ads.keys():
		_destroy_rewarded_ad(str(reward_type))


func supports_rewarded_ads() -> bool:
	return _platform_ready


func is_pc_editor_mock_enabled() -> bool:
	return _pc_editor_mock_enabled


func get_rewarded_ad_unit_id(reward_type: String) -> String:
	return str(REWARDED_AD_UNIT_IDS.get(reward_type, ""))


func get_banner_ad_unit_id() -> String:
	return ANDROID_BANNER_UNIT_ID


func get_unavailable_reason() -> String:
	if OS.get_name() != "Android":
		return "보상 광고는 Android 앱에서만 이용할 수 있습니다. PC 편집기에서는 실제 광고가 표시되지 않습니다."
	if not Engine.has_singleton("PoingGodotAdMob"):
		return "Android AdMob 플러그인이 실행 앱에 포함되지 않았습니다. Gradle Android 빌드로 다시 내보내 설치해야 합니다."
	return "보상 광고를 사용할 수 없습니다."


func is_busy() -> bool:
	if _is_initializing or _is_showing or _active_request_id != 0:
		return true
	return false


func get_state() -> String:
	return _state


func is_rewarded_ad_ready(reward_type: String) -> bool:
	if _pc_editor_mock_enabled:
		return true
	return _rewarded_ads.get(reward_type) != null


func should_show_banner() -> bool:
	if not _platform_ready:
		return false
	var manager := get_node_or_null("/root/GameManager")
	if manager == null:
		return false
	var current_location: int = int(manager.get("current_location"))
	if current_location != GameManager.Location.BATTLE:
		return true
	var current_state: int = int(manager.get("current_state"))
	return current_state in [GameManager.GameState.GAME_OVER, GameManager.GameState.VICTORY]


func get_banner_bottom_inset(viewport: Viewport) -> float:
	if viewport == null or not _banner_visible:
		return 0.0
	if _pc_editor_mock_enabled:
		return EDITOR_BANNER_PREVIEW_HEIGHT_VP + BANNER_PADDING_VP + BANNER_LIFT_DP
	if not _banner_loaded or _banner_view == null:
		return 0.0
	var banner_px := _banner_view.get_height_in_pixels()
	if banner_px <= 0:
		var dp_height := float(_banner_ad_size.height) if _banner_ad_size != null and _banner_ad_size.height > 0 else BANNER_FALLBACK_DP
		var dpi := float(DisplayServer.screen_get_dpi(DisplayServer.MAIN_WINDOW_ID))
		var density := dpi / 160.0 if dpi > 0.0 else 2.5
		banner_px = ceili(dp_height * density)
	var to_viewport := viewport.get_screen_transform().affine_inverse()
	var origin_vp := to_viewport * Vector2.ZERO
	var height_vp := to_viewport * Vector2(0.0, float(banner_px))
	return ceilf(absf(height_vp.y - origin_vp.y) + BANNER_PADDING_VP + BANNER_LIFT_DP)


func _banner_custom_position() -> AdPosition:
	# AdPosition.custom() uses density-independent coordinates in the Android
	# plugin. Match the adaptive banner's native units and reserve the system
	# navigation safe area before applying the small visual lift.
	var window_size := DisplayServer.window_get_size()
	var screen_scale := maxf(1.0, DisplayServer.screen_get_scale(DisplayServer.window_get_current_screen()))
	var window_dp := Vector2(window_size) / screen_scale
	var banner_width_dp := float(_banner_view.get_width()) if _banner_view != null else float(window_dp.x)
	var banner_height_dp := float(_banner_view.get_height()) if _banner_view != null else float(BANNER_FALLBACK_DP)
	if banner_width_dp <= 0.0:
		banner_width_dp = window_dp.x
	if banner_height_dp <= 0.0:
		banner_height_dp = BANNER_FALLBACK_DP
	var safe_bottom_dp := 0.0
	var viewport := get_viewport()
	if viewport != null:
		var viewport_size := viewport.get_visible_rect().size
		if viewport_size.y > 0.0:
			safe_bottom_dp = UiStyle.safe_insets(viewport).w * window_dp.y / viewport_size.y
	var x := maxi(0, roundi((window_dp.x - banner_width_dp) * 0.5))
	var y := maxi(0, roundi(window_dp.y - banner_height_dp - safe_bottom_dp - BANNER_LIFT_DP))
	return AdPosition.custom(x, y)


func _position_banner_view() -> void:
	if _banner_view == null or not _banner_loaded:
		return
	_banner_view.set_position(_banner_custom_position())


func sync_banner_visibility() -> void:
	if not _platform_ready or not _is_initialized:
		_set_banner_visible(false)
		return
	var show_now := should_show_banner() and not _is_showing
	if _pc_editor_mock_enabled:
		if _editor_banner_layer != null:
			_editor_banner_layer.visible = show_now
			if show_now:
				_layout_editor_banner_guide()
		_set_banner_visible(show_now)
		return
	if not show_now:
		if _banner_view != null:
			_banner_view.hide()
		_set_banner_visible(false)
		return
	if _banner_view == null:
		_create_and_load_banner_ad()
		return
	if _banner_loaded:
		_position_banner_view()
		_banner_view.show()
		_set_banner_visible(true)
	elif not _banner_loading:
		_load_banner_ad()


func request_rewarded_ad(reward_type: String, context_id: String = "") -> bool:
	if not _platform_ready:
		request_failed.emit("보상 광고는 AdMob이 연결된 Android 앱에서만 이용할 수 있습니다.")
		return false
	if is_busy():
		return false
	var ad_unit_id := get_rewarded_ad_unit_id(reward_type)
	if ad_unit_id.is_empty():
		request_failed.emit("지원하지 않는 광고 보상 유형입니다.")
		return false
	_next_request_id += 1
	if _next_request_id <= 0:
		_next_request_id = 1
	if not GameData.reserve_rewarded_ad_reward(reward_type, _next_request_id, context_id):
		request_failed.emit("현재는 이 광고 보상을 선택할 수 없습니다.")
		return false
	_active_request_id = _next_request_id
	_active_reward_type = reward_type
	_active_load_retry_count = 0
	_reward_callback_received = false
	if _pc_editor_mock_enabled:
		_show_pc_editor_mock()
		return true
	var loaded_ad := _rewarded_ads.get(reward_type) as RewardedAd
	if loaded_ad != null:
		_show_rewarded_ad(reward_type)
	elif _loading_reward_types.get(reward_type, false):
		_set_state("loading")
	else:
		_load_rewarded_ad(reward_type)
	return true


func _connect_banner_lifecycle_signals() -> void:
	var manager := get_node_or_null("/root/GameManager")
	if manager != null:
		if manager.has_signal("location_changed") and not manager.location_changed.is_connected(_on_banner_context_changed):
			manager.location_changed.connect(_on_banner_context_changed)
		if manager.has_signal("state_changed") and not manager.state_changed.is_connected(_on_banner_context_changed):
			manager.state_changed.connect(_on_banner_context_changed)
	var tree := get_tree()
	if tree != null and not tree.scene_changed.is_connected(_on_scene_changed):
		tree.scene_changed.connect(_on_scene_changed)
	var viewport := get_viewport()
	if viewport != null and not viewport.size_changed.is_connected(_on_viewport_resized):
		viewport.size_changed.connect(_on_viewport_resized)


func _on_banner_context_changed(_value: Variant = null) -> void:
	sync_banner_visibility()


func _on_scene_changed() -> void:
	sync_banner_visibility()
	call_deferred("sync_banner_visibility")


func _on_viewport_resized() -> void:
	if not _platform_ready or not _is_initialized:
		return
	if _pc_editor_mock_enabled:
		if _editor_banner_layer != null and _editor_banner_layer.visible:
			_layout_editor_banner_guide()
		if _banner_visible:
			banner_inset_changed.emit()
		return
	var current_width := DisplayServer.window_get_size().x
	if _banner_view != null and _banner_width_px > 0 and current_width > 0 and current_width != _banner_width_px:
		_destroy_banner_ad()
		sync_banner_visibility()
		return
	if _banner_visible:
		_position_banner_view()
		banner_inset_changed.emit()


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
	_build_editor_banner_guide()
	_set_state("ready")
	sync_banner_visibility.call_deferred()


func _build_editor_banner_guide() -> void:
	if _editor_banner_layer != null:
		return
	_editor_banner_layer = CanvasLayer.new()
	_editor_banner_layer.name = "EditorBannerLayer"
	_editor_banner_layer.layer = EDITOR_BANNER_LAYER
	_editor_banner_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_editor_banner_layer.visible = false
	add_child(_editor_banner_layer)
	_editor_banner_guide = EditorBannerGuide.new(get_banner_ad_unit_id())
	_editor_banner_guide.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_editor_banner_layer.add_child(_editor_banner_guide)
	_layout_editor_banner_guide()


func _layout_editor_banner_guide() -> void:
	if _editor_banner_guide == null:
		return
	var viewport := get_viewport()
	if viewport == null:
		return
	var safe := UiStyle.safe_insets(viewport)
	_editor_banner_guide.offset_left = safe.x
	_editor_banner_guide.offset_right = -safe.z
	_editor_banner_guide.offset_top = -safe.w - EDITOR_BANNER_PREVIEW_HEIGHT_VP - BANNER_LIFT_DP
	_editor_banner_guide.offset_bottom = -safe.w - BANNER_LIFT_DP
	_editor_banner_guide.queue_redraw()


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


func _on_mobile_ads_initialized(_status: InitializationStatus) -> void:
	_is_initializing = false
	_is_initialized = true
	_set_state("ready")
	for reward_type in REWARDED_AD_UNIT_IDS.keys():
		_load_rewarded_ad(str(reward_type))
	sync_banner_visibility()


func _create_and_load_banner_ad() -> void:
	if _banner_view != null or not _platform_ready or not _is_initialized or _pc_editor_mock_enabled:
		return
	_banner_width_px = DisplayServer.window_get_size().x
	_banner_ad_size = AdSize.get_current_orientation_anchored_adaptive_banner_ad_size(AdSize.FULL_WIDTH)
	_banner_view = AdView.new(get_banner_ad_unit_id(), _banner_ad_size, AdPosition.BOTTOM)
	_banner_listener = AdListener.new()
	_banner_listener.on_ad_loaded = _on_banner_ad_loaded
	_banner_listener.on_ad_failed_to_load = _on_banner_ad_failed_to_load
	_banner_view.ad_listener = _banner_listener
	_banner_loaded = false
	_load_banner_ad()


func _load_banner_ad() -> void:
	if _banner_view == null or _banner_loading:
		return
	_banner_loading = true
	_banner_view.load_ad(AdRequest.new())


func _on_banner_ad_loaded() -> void:
	_banner_loading = false
	_banner_loaded = true
	if _banner_view == null:
		return
	if should_show_banner() and not _is_showing:
		_position_banner_view()
		_banner_view.show()
		_set_banner_visible(true)
	else:
		_banner_view.hide()
		_set_banner_visible(false)


func _on_banner_ad_failed_to_load(error: LoadAdError) -> void:
	_banner_loading = false
	_banner_loaded = false
	push_warning("RewardedAdService: Banner failed to load: %s" % error.message)
	if _banner_view != null:
		_banner_view.hide()
	_set_banner_visible(false)
	_schedule_banner_retry()


func _schedule_banner_retry() -> void:
	if _banner_retry_scheduled or not is_inside_tree():
		return
	if not should_show_banner() or _is_showing:
		return
	_banner_retry_scheduled = true
	get_tree().create_timer(5.0, false).timeout.connect(_retry_banner_load)


func _retry_banner_load() -> void:
	_banner_retry_scheduled = false
	if not is_inside_tree() or not should_show_banner() or _is_showing:
		return
	if _banner_view == null:
		_create_and_load_banner_ad()
	elif not _banner_loaded and not _banner_loading:
		_load_banner_ad()


func _destroy_banner_ad() -> void:
	_banner_loading = false
	_banner_retry_scheduled = false
	_banner_loaded = false
	_banner_width_px = 0
	if _banner_view != null:
		_banner_view.destroy()
		_banner_view = null
	_banner_listener = null
	_banner_ad_size = null
	_set_banner_visible(false)


func _set_banner_visible(visible_now: bool) -> void:
	var changed := _banner_visible != visible_now
	_banner_visible = visible_now
	if changed or visible_now:
		banner_inset_changed.emit()


func _load_rewarded_ad(reward_type: String) -> void:
	if not _platform_ready or not _is_initialized:
		return
	if _loading_reward_types.get(reward_type, false) or _rewarded_ads.get(reward_type) != null:
		return
	# A manual request can start a new load before the scheduled retry fires.
	# The timer callback checks its identity and will then safely do nothing.
	_rewarded_retry_timers.erase(reward_type)
	var ad_unit_id := get_rewarded_ad_unit_id(reward_type)
	if ad_unit_id.is_empty():
		return
	_loading_reward_types[reward_type] = true
	if _active_request_id != 0 and _active_reward_type == reward_type:
		_set_state("loading")
	var callback := RewardedAdLoadCallback.new()
	callback.on_ad_loaded = _on_ad_loaded.bind(reward_type)
	callback.on_ad_failed_to_load = _on_ad_failed_to_load.bind(reward_type)
	_load_callbacks[reward_type] = callback
	RewardedAdLoader.new().load(ad_unit_id, AdRequest.new(), callback)


func _on_ad_loaded(ad: RewardedAd, reward_type: String) -> void:
	_loading_reward_types.erase(reward_type)
	_rewarded_retry_counts.erase(reward_type)
	_rewarded_retry_timers.erase(reward_type)
	_load_callbacks.erase(reward_type)
	_rewarded_ads[reward_type] = ad
	var content_callback := FullScreenContentCallback.new()
	content_callback.on_ad_dismissed_full_screen_content = _on_ad_dismissed.bind(reward_type)
	content_callback.on_ad_failed_to_show_full_screen_content = _on_ad_failed_to_show.bind(reward_type)
	_content_callbacks[reward_type] = content_callback
	ad.full_screen_content_callback = content_callback
	if _active_request_id != 0 and _active_reward_type == reward_type:
		_active_load_retry_count = 0
		_show_rewarded_ad(reward_type)
	elif _active_request_id == 0:
		_set_state("ready")
		# The service may already be in "ready" while this reward type was still
		# preloading. Notify screens so their availability text refreshes.
		state_changed.emit(_state)


func _on_ad_failed_to_load(error: LoadAdError, reward_type: String) -> void:
	_loading_reward_types.erase(reward_type)
	_load_callbacks.erase(reward_type)
	_destroy_rewarded_ad(reward_type)
	if _active_request_id != 0 and _active_reward_type == reward_type:
		_active_load_retry_count += 1
		if _active_load_retry_count > MAX_ACTIVE_LOAD_RETRIES:
			_fail_active_request("광고 연결이 지연되고 있습니다. 잠시 뒤 다시 시도해 주세요.")
		else:
			_set_state("loading")
	_schedule_rewarded_retry(reward_type)
	if error != null:
		push_warning("RewardedAdService: %s 광고 로드 실패, 자동 재시도합니다: %s" % [reward_type, error.message])


func _schedule_rewarded_retry(reward_type: String) -> void:
	if not is_inside_tree() or _rewarded_retry_timers.has(reward_type):
		return
	var retry_count := int(_rewarded_retry_counts.get(reward_type, 0)) + 1
	_rewarded_retry_counts[reward_type] = retry_count
	var exponent := mini(retry_count - 1, 3)
	var delay := minf(REWARDED_RETRY_BASE_DELAY_SEC * pow(2.0, float(exponent)), REWARDED_RETRY_MAX_DELAY_SEC)
	var timer := get_tree().create_timer(delay)
	_rewarded_retry_timers[reward_type] = timer
	timer.timeout.connect(_on_rewarded_retry_timeout.bind(reward_type, timer), CONNECT_ONE_SHOT)


func _on_rewarded_retry_timeout(reward_type: String, timer: SceneTreeTimer) -> void:
	if _rewarded_retry_timers.get(reward_type) != timer:
		return
	_rewarded_retry_timers.erase(reward_type)
	if not is_inside_tree() or not _is_initialized:
		return
	if _rewarded_ads.get(reward_type) != null or _loading_reward_types.get(reward_type, false):
		return
	_load_rewarded_ad(reward_type)


func _show_rewarded_ad(reward_type: String) -> void:
	var ad := _rewarded_ads.get(reward_type) as RewardedAd
	if ad == null or _active_request_id == 0:
		return
	_is_showing = true
	sync_banner_visibility()
	_set_state("showing")
	_reward_listener = OnUserEarnedRewardListener.new()
	_reward_listener.on_user_earned_reward = _on_user_earned_reward
	ad.show(_reward_listener)


func _on_user_earned_reward(_item: RewardedItem) -> void:
	if not _is_showing or _reward_callback_received or _active_request_id == 0:
		return
	_reward_callback_received = true
	reward_completed.emit(_active_reward_type, _active_request_id)


func _on_ad_dismissed(reward_type: String) -> void:
	var request_id := _active_request_id
	if request_id != 0 and _active_reward_type == reward_type and not _reward_callback_received:
		GameData.cancel_rewarded_ad_reward(request_id)
		reward_cancelled.emit(request_id)
	_clear_active_request()
	_destroy_rewarded_ad(reward_type)
	_set_state("ready")
	sync_banner_visibility()
	_load_rewarded_ad.call_deferred(reward_type)


func _on_ad_failed_to_show(error: AdError, reward_type: String) -> void:
	_fail_active_request("광고를 표시하지 못했습니다: %s" % error.message)
	_destroy_rewarded_ad(reward_type)
	sync_banner_visibility()
	_load_rewarded_ad.call_deferred(reward_type)


func _fail_active_request(message: String) -> void:
	if _active_request_id != 0:
		GameData.cancel_rewarded_ad_reward(_active_request_id)
		request_failed.emit(message)
	_clear_active_request()
	_set_state("ready")


func _clear_active_request() -> void:
	_active_request_id = 0
	_active_reward_type = ""
	_active_load_retry_count = 0
	_reward_callback_received = false
	_is_showing = false


func _destroy_rewarded_ad(reward_type: String) -> void:
	var ad := _rewarded_ads.get(reward_type) as RewardedAd
	_rewarded_ads.erase(reward_type)
	_content_callbacks.erase(reward_type)
	if ad != null:
		ad.destroy()
	if _active_reward_type == reward_type or _active_reward_type.is_empty():
		_reward_listener = null


func _set_state(new_state: String) -> void:
	if _state == new_state:
		return
	_state = new_state
	state_changed.emit(_state)
