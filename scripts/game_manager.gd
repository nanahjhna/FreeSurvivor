extends Node

signal state_changed(new_state)
signal time_updated(battle_time)
signal kill_count_changed(count)
signal location_changed(new_loc)
signal boss_defeated(defeated_count: int, next_reward_multiplier: float)

const FIRST_BOSS_TIME := 180.0
const BOSS_CHAIN_REWARD_MULTIPLIER := 2.0
const CHARACTER_MANAGEMENT_SCENE: PackedScene = preload("res://scenes/ui/character_management_ui.tscn")

enum GameState { PLAYING, PAUSED, LEVEL_UP, BOSS_DECISION, GAME_OVER, VICTORY }
enum LevelUpView { AUGMENT_CARDS, SKILL_TREE }
enum Location { TITLE, CHARACTER_SELECT, DEPLOY, GROWTH, BATTLE }

var current_state: GameState = GameState.PLAYING
var current_location: Location = Location.TITLE
var battle_time: float = 0.0
var kill_count: int = 0
var max_battle_time: float = INF
var dungeon_gold: int = 0
var run_settled: bool = false
var awaiting_death_continue := false
var boss_defeated_count: int = 0
var boss_decision_pending: bool = false
var boss_reward_multiplier: float = 1.0
var manual_landscape_reward_active := false
const MANUAL_LANDSCAPE_REWARD_MULTIPLIER := 1.25
const DISPLAY_CONFIG_PATH := "user://display_settings.cfg"
const BATTLE_SCREEN_PORTRAIT := "portrait"
const BATTLE_SCREEN_LANDSCAPE := "landscape"
var battle_screen_mode := BATTLE_SCREEN_PORTRAIT
var next_boss_time: float = FIRST_BOSS_TIME
var level_card_picks: int = 0
var growth_return := "select"
var _growth_overlay: CanvasLayer
var _growth_opener: Control
var _last_time_signal_second: int = -1
var _pending_battle_entry_id := ""
var _pending_battle_target_path := ""
var _exit_confirmation_open := false
var _application_suspended := false
var _application_pause_notice_pending := false

var stat_manager: StatManager = StatManager.new()
var skill_loadout: SkillLoadoutManager = SkillLoadoutManager.new()
var tutorial: TutorialGuideManager = TutorialGuideManager.new()
func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_battle_screen_mode()
	_apply_battle_screen_mode()
	if not SceneTransition.transition_completed.is_connected(_on_scene_transition_completed):
		SceneTransition.transition_completed.connect(_on_scene_transition_completed)
	for manager in [skill_loadout, tutorial]:
		add_child(manager)
	if GameData.ensure_fixed_character_profiles():
		GameData.save_to_disk()

func show_tutorial_hint(flag: String, hint_key: String, color: Color = Color(1.0, 0.82, 0.22)) -> void:
	if GameData.is_tutorial_done(flag):
		return
	GameData.mark_tutorial(flag)
	var message := tutorial.get_hint(hint_key)
	if message.is_empty():
		return
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("show_combat_subtitle"):
		player.call("show_combat_subtitle", message, color)
	else:
		UiFeedback.show_info(message)

func _load_battle_screen_mode() -> void:
	var config := ConfigFile.new()
	if config.load(DISPLAY_CONFIG_PATH) != OK:
		return
	var stored_mode := str(config.get_value("display", "battle_screen_mode", BATTLE_SCREEN_PORTRAIT))
	if stored_mode in [BATTLE_SCREEN_PORTRAIT, BATTLE_SCREEN_LANDSCAPE]:
		battle_screen_mode = stored_mode

func set_battle_screen_mode(mode: String) -> void:
	if mode not in [BATTLE_SCREEN_PORTRAIT, BATTLE_SCREEN_LANDSCAPE] or mode == battle_screen_mode:
		return
	battle_screen_mode = mode
	var config := ConfigFile.new()
	config.set_value("display", "battle_screen_mode", battle_screen_mode)
	config.save(DISPLAY_CONFIG_PATH)
	_apply_battle_screen_mode()

func toggle_battle_screen_mode() -> void:
	set_battle_screen_mode(BATTLE_SCREEN_LANDSCAPE if battle_screen_mode == BATTLE_SCREEN_PORTRAIT else BATTLE_SCREEN_PORTRAIT)

func _apply_battle_screen_mode() -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_ORIENTATION):
		return
	var battle_scene_active := current_location == Location.BATTLE and current_state not in [GameState.GAME_OVER, GameState.VICTORY]
	for settings_window in get_tree().get_nodes_in_group("settings_window"):
		if settings_window.visible:
			battle_scene_active = false
			break
	var orientation := DisplayServer.SCREEN_LANDSCAPE if battle_scene_active and battle_screen_mode == BATTLE_SCREEN_LANDSCAPE else DisplayServer.SCREEN_PORTRAIT
	if DisplayServer.screen_get_orientation() != orientation:
		DisplayServer.screen_set_orientation(orientation)

func _force_portrait_orientation() -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_ORIENTATION):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_PORTRAIT)

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_handle_back_request()
		NOTIFICATION_APPLICATION_PAUSED:
			_handle_application_paused()
		NOTIFICATION_APPLICATION_RESUMED:
			_handle_application_resumed()

func _handle_application_paused() -> void:
	if _application_suspended:
		return
	_application_suspended = true
	_application_pause_notice_pending = false

	_pause_battle_for_background()
	GameData.save_to_disk()

func _pause_battle_for_background() -> void:
	if current_location != Location.BATTLE:
		return
	match current_state:
		GameState.PLAYING:
			_application_pause_notice_pending = true
			pause_game()
		GameState.LEVEL_UP, GameState.BOSS_DECISION:
			_application_pause_notice_pending = true

func _handle_application_resumed() -> void:
	if not _application_suspended:
		return
	_application_suspended = false
	if not _application_pause_notice_pending:
		return
	_application_pause_notice_pending = false
	call_deferred("_show_application_resume_notice")

func _show_application_resume_notice() -> void:
	if current_location != Location.BATTLE:
		return
	match current_state:
		GameState.PAUSED:
			UiFeedback.show_info("앱이 백그라운드로 전환되어 전투를 일시정지했습니다. 전투 계속을 눌러 재개하세요.")
		GameState.LEVEL_UP:
			if level_up_view == LevelUpView.SKILL_TREE:
				UiFeedback.show_info("앱이 백그라운드로 전환되었습니다. 스킬 트리에서 전투로 복귀할 수 있습니다.")
			else:
				UiFeedback.show_info("앱이 백그라운드로 전환되었습니다. 증강 카드 선택을 계속하세요.")
		GameState.BOSS_DECISION:
			UiFeedback.show_info("앱이 백그라운드로 전환되었습니다. 보스 결정을 계속하세요.")

func request_back_navigation() -> void:
	_handle_back_request()

func _handle_back_request() -> void:
	if SceneTransition.is_transitioning:
		return
	if UiFeedback.handle_back_request():
		return

	if is_instance_valid(_growth_overlay) and _growth_overlay.visible:
		if _growth_overlay.has_method("close"):
			_growth_overlay.call("close")
		else:
			_growth_overlay.queue_free()
		return

	# A settings modal opened from the battle pause menu must close before the
	# pause state itself is changed.
	for settings_window in get_tree().get_nodes_in_group("settings_window"):
		if settings_window.visible:
			settings_window.close()
			return

	if current_location == Location.BATTLE:
		match current_state:
			GameState.PLAYING:
				pause_game()
			GameState.PAUSED:
				resume_game()
			GameState.LEVEL_UP:
				if level_up_view == LevelUpView.SKILL_TREE:
					var tree_panel := get_tree().get_first_node_in_group("battle_skill_tree")
					if is_instance_valid(tree_panel) and tree_panel.visible:
						tree_panel.close()
			GameState.BOSS_DECISION, GameState.GAME_OVER, GameState.VICTORY:
				# These states own a modal/result flow. Do not dismiss the choice or
				# settle/rewrite the run because Android back was pressed.
				pass
		return

	match current_location:
		Location.TITLE:
			_confirm_exit_game()
		Location.CHARACTER_SELECT:
			go_to_title()
		Location.DEPLOY, Location.GROWTH:
			go_to_character_select()

func _confirm_exit_game() -> void:
	if _exit_confirmation_open:
		return
	_exit_confirmation_open = true
	UiFeedback.confirm_with_cancel(
		"앱 종료",
		"앱을 종료하시겠습니까?",
		func():
			_exit_confirmation_open = false
			get_tree().quit(),
		func():
			_exit_confirmation_open = false
	)

func _process(delta: float):
	if current_location == Location.BATTLE and current_state == GameState.PLAYING and not SceneTransition.is_transitioning:
		battle_time += delta
		var current_second := int(battle_time)
		if current_second != _last_time_signal_second:
			_last_time_signal_second = current_second
			time_updated.emit(battle_time)

func go_to_title():
	_force_portrait_orientation()
	SceneTransition.change_scene("res://scenes/ui/title_screen.tscn", _prepare_title)

func _prepare_title() -> void:
	if current_location == Location.BATTLE:
		GameData.end_survival_run()
	level_card_picks = 0
	GameData.save_to_disk()
	_set_playing_location(Location.TITLE)

func go_to_character_select():
	_force_portrait_orientation()
	SceneTransition.change_scene("res://scenes/ui/character_select.tscn", _set_playing_location.bind(Location.CHARACTER_SELECT))


func go_to_deploy(stage_id: String = "") -> void:
	if GameData.active_character_id.is_empty():
		go_to_character_select()
		return
	_force_portrait_orientation()
	var has_explicit_stage := not stage_id.is_empty()
	var target_id := GameData.normalize_stage_id(stage_id if has_explicit_stage else GameData.current_selected_stage_id)
	if not has_explicit_stage:
		var selected_stage: Dictionary = GameData.stages.get(target_id, {})
		if bool(selected_stage.get("cleared", false)):
			var next_stage_id := GameData.get_next_stage_id(target_id)
			if not next_stage_id.is_empty() and GameData.is_stage_unlocked(next_stage_id):
				target_id = next_stage_id
	SceneTransition.change_scene("res://scenes/ui/battle_prep_ui.tscn", _prepare_deploy.bind(target_id))


func _prepare_deploy(stage_id: String = "") -> void:
	GameData.current_selected_stage_id = GameData.normalize_stage_id(stage_id)
	GameData.save_to_disk()
	_set_playing_location(Location.DEPLOY)


func go_to_growth(return_to: String = "select") -> void:
	if GameData.active_character_id.is_empty():
		go_to_character_select()
		return
	if SceneTransition.is_transitioning:
		return
	_force_portrait_orientation()
	growth_return = return_to
	if is_instance_valid(_growth_overlay):
		return
	var current_scene := get_tree().current_scene
	if current_scene == null:
		push_error("Cannot open growth modal without an active scene.")
		return
	var overlay := CHARACTER_MANAGEMENT_SCENE.instantiate() as CanvasLayer
	if overlay == null or not overlay.has_method("open") or not overlay.has_signal("closed"):
		if overlay:
			overlay.free()
		push_error("Character management scene does not provide the growth modal interface.")
		return
	var connect_error := overlay.connect("closed", _on_growth_overlay_closed.bind(overlay), CONNECT_ONE_SHOT)
	if connect_error != OK:
		overlay.free()
		push_error("Could not connect the growth modal close signal.")
		return
	_growth_opener = get_viewport().gui_get_focus_owner()
	_growth_overlay = overlay
	# The growth scene is also opened from the stage-selection CanvasLayer
	# (layer 45). Its scene default is layer 40, which would render the modal
	# behind the stage screen. Always raise this transient overlay above the
	# current screen before adding it.
	overlay.layer = 100
	current_scene.add_child(overlay)
	GameData.save_to_disk()
	overlay.call("open", true)


func _on_growth_overlay_closed(overlay: CanvasLayer) -> void:
	if _growth_overlay == overlay:
		_growth_overlay = null
	# The growth popup can be opened over the detail screen. Persist and publish
	# one final snapshot on close so the underlying screen never keeps the
	# pre-growth profile dictionary after the overlay is removed.
	GameData.save_to_disk()
	GameData.data_updated.emit()
	if is_instance_valid(_growth_opener) and _growth_opener.is_visible_in_tree():
		_growth_opener.grab_focus()
	_growth_opener = null
	if is_instance_valid(overlay):
		overlay.queue_free()
	_apply_battle_screen_mode()


func _set_playing_location(location: Location) -> void:
	if current_location == Location.BATTLE and location != Location.BATTLE:
		GameData.reset_augment_run()
	current_location = location
	current_state = GameState.PLAYING
	_apply_battle_screen_mode()
	state_changed.emit(current_state)
	location_changed.emit(current_location)

func go_to_battle(stage_id: String = "") -> bool:
	var target_id := GameData.normalize_stage_id(stage_id if not stage_id.is_empty() else GameData.current_selected_stage_id)
	if (
		SceneTransition.is_transitioning
		or not _pending_battle_entry_id.is_empty()
		or not GameData.is_stage_unlocked(target_id)
	):
		return false
	if not GameData.can_enter_dungeon():
		UiFeedback.show_error("플레이 코인이 부족합니다. 출격 준비에서 광고 보상을 받거나 회복을 기다려 주세요.")
		if current_location == Location.BATTLE and current_state in [GameState.GAME_OVER, GameState.VICTORY]:
			go_to_deploy(target_id)
		return false
	var stage_info: Dictionary = GameData.stages.get(target_id, GameData.ensure_endless_stage(1))
	var scene_path := str(stage_info.get("scene", "res://scenes/stages/stage_grassland.tscn"))
	var transaction_id := "%s:%d" % [target_id, Time.get_ticks_msec()]
	if not GameData.begin_battle_entry_transaction(transaction_id):
		UiFeedback.show_error("입장 코인을 저장하지 못해 던전에 입장하지 않았습니다.")
		return false
	_pending_battle_entry_id = transaction_id
	_pending_battle_target_path = scene_path
	SceneTransition.change_scene(scene_path, _prepare_battle.bind(target_id))
	return SceneTransition.is_transitioning

func _on_scene_transition_completed(target_path: String, succeeded: bool) -> void:
	if _application_suspended:
		_pause_battle_for_background()
	# Scene preparation restores the tree pause flag captured before loading.
	if current_location == Location.BATTLE and current_state != GameState.PLAYING:
		get_tree().paused = true
	if _pending_battle_entry_id.is_empty() or target_path != _pending_battle_target_path:
		return
	var transaction_id := _pending_battle_entry_id
	_pending_battle_entry_id = ""
	_pending_battle_target_path = ""
	if not GameData.finish_battle_entry_transaction(transaction_id, succeeded):
		UiFeedback.show_error("던전 입장 재화 상태를 저장하지 못했습니다.")

func _prepare_battle(stage_id: String) -> void:
	var normalized_stage_id := GameData.normalize_stage_id(stage_id)
	GameData.current_selected_stage_id = normalized_stage_id
	var stage_info: Dictionary = GameData.stages.get(normalized_stage_id, GameData.ensure_endless_stage(1))
	GameData.begin_survival_run()
	GameData.start_augment_run()
	level_card_picks = 0
	dungeon_gold = 0
	run_settled = false
	awaiting_death_continue = false
	boss_defeated_count = 0
	boss_decision_pending = false
	boss_reward_multiplier = 1.0
	manual_landscape_reward_active = false
	next_boss_time = float(stage_info.get("first_boss_time", FIRST_BOSS_TIME))
	battle_time = 0.0
	_last_time_signal_second = 0
	kill_count = 0
	_set_playing_location(Location.BATTLE)
	time_updated.emit(0.0)
	kill_count_changed.emit(0)

func add_kill():
	kill_count += 1
	kill_count_changed.emit(kill_count)

func get_manual_landscape_reward_multiplier() -> float:
	return MANUAL_LANDSCAPE_REWARD_MULTIPLIER if manual_landscape_reward_active else 1.0

func toggle_pause():
	if current_location != Location.BATTLE or SceneTransition.is_transitioning:
		return
	if current_state == GameState.PLAYING:
		pause_game()
	elif current_state == GameState.PAUSED:
		resume_game()

func pause_game():
	if current_state != GameState.PLAYING:
		return
	current_state = GameState.PAUSED
	get_tree().paused = true
	_apply_battle_screen_mode()
	state_changed.emit(current_state)

func resume_game():
	if current_state != GameState.PAUSED or _application_suspended:
		return
	current_state = GameState.PLAYING
	get_tree().paused = false
	_apply_battle_screen_mode()
	state_changed.emit(current_state)

var level_up_return_state := GameState.PLAYING
var level_up_view := LevelUpView.AUGMENT_CARDS

func enter_level_up(from_pause: bool = false, view: LevelUpView = LevelUpView.AUGMENT_CARDS) -> void:
	if current_state != (GameState.PAUSED if from_pause else GameState.PLAYING):
		return
	level_up_return_state = current_state
	level_up_view = view
	current_state = GameState.LEVEL_UP
	get_tree().paused = true
	_apply_battle_screen_mode()
	state_changed.emit(current_state)

func exit_level_up():
	if current_state != GameState.LEVEL_UP:
		return
	current_state = level_up_return_state
	get_tree().paused = current_state == GameState.PAUSED
	_apply_battle_screen_mode()
	state_changed.emit(current_state)

func game_over():
	if current_state == GameState.GAME_OVER or current_state == GameState.VICTORY:
		return
	current_state = GameState.GAME_OVER
	get_tree().paused = true
	_apply_battle_screen_mode()
	awaiting_death_continue = (
		current_location == Location.BATTLE
		and not run_settled
		and _is_battle_player_dead()
	)
	if awaiting_death_continue:
		state_changed.emit(current_state)
		return
	_finalize_game_over()

func finalize_game_over() -> void:
	if not awaiting_death_continue or current_state != GameState.GAME_OVER:
		return
	awaiting_death_continue = false
	_finalize_game_over()

func _finalize_game_over() -> void:
	GameAudio.play_stage_fail_feedback()
	settle_dungeon(false)
	GameData.reset_augment_run()
	state_changed.emit(current_state)

func continue_after_death(use_play_coin: bool) -> bool:
	if not awaiting_death_continue or current_state != GameState.GAME_OVER:
		return false
	var player := get_tree().get_first_node_in_group("player") as PlayerCharacter
	if player == null or not player.is_dead:
		return false
	if use_play_coin and not GameData.spend_play_coin():
		return false
	player.revive_from_death()
	awaiting_death_continue = false
	current_state = GameState.PLAYING
	get_tree().paused = false
	_apply_battle_screen_mode()
	state_changed.emit(current_state)
	return true

func victory(collected_gold: int = -1):
	if current_state == GameState.GAME_OVER or current_state == GameState.VICTORY:
		return
	current_state = GameState.VICTORY
	GameAudio.play_stage_clear_feedback()
	get_tree().paused = true
	_apply_battle_screen_mode()
	# Calculate and record result
	GameData.record_battle_result(true, battle_time, kill_count, collected_gold)
	GameData.reset_augment_run()
	state_changed.emit(current_state)

func add_dungeon_gold(amount: int):
	if run_settled or amount <= 0:
		return
	dungeon_gold += amount
	time_updated.emit(battle_time)

func settle_dungeon(returned_to_town: bool) -> int:
	if run_settled:
		return 0
	run_settled = true
	var paid := dungeon_gold if returned_to_town else int(floor(float(dungeon_gold) * 0.5))
	GameData.record_infinite_dungeon_result(battle_time, kill_count, paid, returned_to_town)
	return paid

func register_boss_defeat():
	if current_location != Location.BATTLE or boss_decision_pending or current_state != GameState.PLAYING:
		return
	if _is_battle_player_dead():
		return
	boss_defeated_count += 1
	var stage_id := GameData.normalize_stage_id(GameData.current_selected_stage_id)
	if GameData.stages.has(stage_id) and not (not not (GameData.stages[stage_id].get("cleared", false))):
		# A stage is cleared by defeating its first boss. The run can still
		# continue through the existing boss-chain decision afterward.
		GameData.stages[stage_id]["cleared"] = true
		GameData.mark_endless_round_cleared(stage_id)
		GameData.endless_round = maxi(GameData.endless_round, GameData.get_stage_round(stage_id) + 1)
		GameData.ensure_endless_stage(GameData.endless_round)
		GameData.data_updated.emit()
		GameData.save_to_disk()
	# Defeating a boss opens the existing continue/return decision. If the
	# player extends the run, the next boss pays the requested 2x reward.
	boss_reward_multiplier = BOSS_CHAIN_REWARD_MULTIPLIER
	boss_decision_pending = true
	current_state = GameState.BOSS_DECISION
	get_tree().paused = true
	_apply_battle_screen_mode()
	boss_defeated.emit(boss_defeated_count, boss_reward_multiplier)
	state_changed.emit(current_state)

func continue_boss_chain():
	if not boss_decision_pending or current_state != GameState.BOSS_DECISION:
		return
	boss_decision_pending = false
	var stage_info: Dictionary = GameData.stages.get(GameData.current_selected_stage_id, {})
	next_boss_time = battle_time + float(stage_info.get("boss_interval", 60.0))
	current_state = GameState.PLAYING
	get_tree().paused = false
	_apply_battle_screen_mode()
	time_updated.emit(battle_time)
	state_changed.emit(current_state)

func decline_boss_chain():
	if not boss_decision_pending:
		return
	boss_decision_pending = false
	confirm_return_to_town()

func create_return_portal() -> bool:
	if current_location != Location.BATTLE or get_tree().current_scene.find_child("ReturnPortal", true, false):
		return false
	var camera := get_viewport().get_camera_3d()
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if camera == null or player == null:
		return false
	var screen_center := get_viewport().get_visible_rect().size * 0.5
	var ray_origin := camera.project_ray_origin(screen_center)
	var ray_end := ray_origin + camera.project_ray_normal(screen_center) * 30.0
	var query := PhysicsRayQueryParameters3D.create(ray_origin, ray_end)
	query.exclude = [player.get_rid()]
	query.collision_mask = 32
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	var spawn_pos: Vector3
	if hit.is_empty():
		spawn_pos = player.global_position + -player.global_transform.basis.z * 3.0
		spawn_pos.y = player.global_position.y
	else:
		spawn_pos = hit.position
		if spawn_pos.distance_to(player.global_position) > 12.0:
			spawn_pos = player.global_position + (spawn_pos - player.global_position).normalized() * 8.0
	var portal := preload("res://scenes/stages/return_portal.tscn").instantiate()
	get_tree().current_scene.add_child(portal)
	portal.global_position = spawn_pos
	return true

func confirm_return_to_town():
	if current_location != Location.BATTLE or run_settled or current_state in [GameState.GAME_OVER, GameState.VICTORY]:
		return
	if _is_battle_player_dead():
		return
	current_state = GameState.VICTORY
	get_tree().paused = true
	_apply_battle_screen_mode()
	settle_dungeon(true)
	GameData.reset_augment_run()
	state_changed.emit(current_state)

func _is_battle_player_dead() -> bool:
	var player := get_tree().get_first_node_in_group("player") as PlayerCharacter
	return player != null and player.is_dead

func restart():
	var scene := get_tree().current_scene
	if scene == null:
		return
	if SceneTransition.is_transitioning or not _pending_battle_entry_id.is_empty():
		return
	if not GameData.can_enter_dungeon():
		UiFeedback.show_error("플레이 코인이 부족합니다. 코인 회복을 기다리거나 광고로 충전해 주세요.")
		return
	var target_id := GameData.normalize_stage_id(GameData.current_selected_stage_id)
	var scene_path := scene.scene_file_path
	var transaction_id := "restart:%s:%d" % [target_id, Time.get_ticks_msec()]
	if not GameData.begin_battle_entry_transaction(transaction_id):
		UiFeedback.show_error("입장 코인을 저장하지 못해 다시 시작하지 못했습니다.")
		return
	_pending_battle_entry_id = transaction_id
	_pending_battle_target_path = scene_path
	SceneTransition.change_scene(scene_path, _prepare_battle.bind(target_id))
