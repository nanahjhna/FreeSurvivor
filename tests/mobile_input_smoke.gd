extends SceneTree
## Run with a fresh user directory. This test activates a character and plays a run.

var failures := 0
var manager: Node
var transition: Node


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> bool:
	if not condition:
		failures += 1
		printerr("MOBILE INPUT FAIL: ", message)
	return condition


func _find_button(parent: Node, caption: String) -> Button:
	for child in parent.find_children("*", "Button", true, false):
		var button := child as Button
		if button.is_visible_in_tree() and (caption in [button.text, button.accessibility_name, button.tooltip_text] or caption in button.text):
			return button
	_check(false, "visible button missing: " + caption)
	return null


func _center(control: Control) -> Vector2:
	return control.get_global_transform_with_canvas() * (control.size * 0.5)


func _touch(viewport_position: Vector2, down: bool, index: int = 0, canceled: bool = false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = root.get_final_transform() * viewport_position
	event.pressed = down
	event.canceled = canceled
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(control: Control) -> void:
	if not is_instance_valid(control):
		_check(false, "tap target missing")
		return
	await _tap_at(_center(control))


func _tap_at(point: Vector2) -> void:
	_touch(point, true)
	await process_frame
	_touch(point, false)
	await process_frame
	await process_frame


func _wait_for_scene(path: String) -> bool:
	var deadline := Time.get_ticks_msec() + 45000
	while Time.get_ticks_msec() < deadline:
		if not transition.is_transitioning:
			return _check(current_scene != null and current_scene.scene_file_path.ends_with(path), "screen did not open: " + path)
		await process_frame
	return _check(false, "screen transition timed out: " + path)


func _run() -> void:
	manager = root.get_node("GameManager")
	transition = root.get_node("SceneTransition")
	var data := root.get_node("GameData")
	data.input_mode = "mobile"
	if "--narrow" in OS.get_cmdline_user_args():
		root.size = Vector2i(360, 800)
		root.content_scale_size = Vector2i(360, 800)
	if "--battle-only" in OS.get_cmdline_user_args():
		manager.go_to_battle("stage_1")
		if await _wait_for_scene("stage_grassland.tscn"):
			await _check_battle()
		print("MOBILE INPUT COMPLETE: ", failures)
		quit(0 if failures == 0 else 1)
		return
	change_scene_to_file("res://scenes/ui/title_screen.tscn")
	await scene_changed
	await process_frame
	var title := current_scene
	if "--title-only" in OS.get_cmdline_user_args():
		if "--resize-title" in OS.get_cmdline_user_args():
			await _check_title_resizing(title)
		await _check_title_entry(title)
		print("TITLE ENTRY COMPLETE: ", failures)
		quit(0 if failures == 0 else 1)
		return
	var shoulder_radio := _find_button(title, "숄더뷰")
	if shoulder_radio != null:
		await _tap(shoulder_radio)
		_check(data.camera_view_mode == "shoulder", "shoulder camera mode was not selected before battle entry")
	await _tap(_find_button(title, "환경 설정"))
	var settings := title.get_node("SettingsUI")
	_check(settings.visible, "title settings tap did not work")
	await _tap(_find_button(settings, "완료"))
	_check(not settings.visible, "settings done tap did not work")
	await _tap(_find_button(title, "게임 시작"))
	if not await _wait_for_scene("character_select.tscn"):
		quit(1)
		return
	var selection := current_scene
	var hero_grid := selection.find_child("HeroGrid", true, false) as GridContainer
	_check(hero_grid != null and hero_grid.get_child_count() > 0, "character roster did not render")
	var slot: Button = null
	if hero_grid != null and hero_grid.get_child_count() > 0:
		slot = hero_grid.get_child(0) as Button
	_check(slot != null and not slot.disabled, "owned character card is not available")
	await _tap(slot)
	_check(selection.screen_mode == "intro", "character card did not open character details")
	_check(selection.deploy_button != null and selection.deploy_button.is_visible_in_tree() and not selection.deploy_button.disabled, "deploy button is not available")
	await _tap(selection.deploy_button)
	if not await _wait_for_scene("battle_prep_ui.tscn"):
		quit(1)
		return
	var battle_prep := current_scene
	_check(battle_prep.start_button != null and battle_prep.start_button.is_visible_in_tree(), "battle prep entry button is missing")
	await _tap(battle_prep.start_button)
	if not await _wait_for_scene("stage_grassland.tscn"):
		quit(1)
		return
	await _check_battle()
	print("MOBILE INPUT COMPLETE: ", failures)
	quit(0 if failures == 0 else 1)


func _check_title_entry(title: Node) -> void:
	var data := root.get_node("GameData")
	var quarter_radio := _find_button(title, "쿼터뷰")
	var shoulder_radio := _find_button(title, "숄더뷰")
	_check(quarter_radio != null and shoulder_radio != null, "title camera mode radio buttons are missing")
	if shoulder_radio != null and quarter_radio != null:
		await _tap(shoulder_radio)
		_check(data.camera_view_mode == "shoulder", "shoulder camera radio did not update the saved mode")
		_check(not transition.is_transitioning and current_scene == title, "camera radio tap started a scene transition")
		await _tap(quarter_radio)
		_check(data.camera_view_mode == "quarter", "quarter camera radio did not update the saved mode")
		_check(not transition.is_transitioning and current_scene == title, "camera radio tap started a scene transition")
	var guest := _find_button(title, "게임 시작")
	if guest == null:
		return
	if quarter_radio != null:
		_check(quarter_radio.get_global_rect().position.y >= guest.get_global_rect().end.y, "camera mode radio buttons are not below the game-start button")
	if "--native-touch" in OS.get_cmdline_user_args():
		Input.emulate_mouse_from_touch = false
	var point := _center(guest)
	_touch(point, true)
	_touch(point, false, 0, true)
	await process_frame
	_check(not transition.is_transitioning and current_scene == title, "canceled guest press started a scene transition")
	var started_at := Time.get_ticks_msec()
	await _tap_at(point)
	_check(transition.is_transitioning or current_scene != title, "guest tap did not start a scene transition")
	if await _wait_for_scene("character_select.tscn"):
		print("TITLE ENTRY ELAPSED MS: ", Time.get_ticks_msec() - started_at)
		var mobile_chrome := current_scene.get_node_or_null("MobileChrome") as Control
		var hero_grid := current_scene.find_child("HeroGrid", true, false) as GridContainer
		_check(mobile_chrome != null and mobile_chrome.is_visible_in_tree(), "character selection UI did not finish building")
		_check(hero_grid != null and hero_grid.is_visible_in_tree() and hero_grid.get_child_count() > 0, "character roster did not appear after guest entry")
		_check(not paused, "character selection remained paused")


func _check_title_resizing(title: Node) -> void:
	var settings := title.get_node("SettingsUI")
	for window_size in [Vector2i(1280, 720), Vector2i(720, 1280), Vector2i(1080, 2400), Vector2i(480, 960)]:
		root.size = window_size
		await process_frame
		await process_frame
		await _tap(_find_button(title, "환경 설정"))
		_check(settings.visible, "settings tap missed artwork after resize to %s" % str(window_size))
		if settings.visible:
			await _tap(_find_button(settings, "완료"))
		_check(not settings.visible, "settings did not close after resize to %s" % str(window_size))
		var guest := _find_button(title, "게임 시작")
		if guest != null:
			_check(root.get_visible_rect().encloses(guest.get_global_rect()), "guest button extends beyond the viewport after resize to %s" % str(window_size))
		print("TITLE WINDOW / VIEWPORT: ", root.size, " / ", root.get_visible_rect().size)


func _check_battle() -> void:
	var stage := current_scene
	var camera := stage.get_node_or_null("Player/CameraPivot/SpringArm3D/Camera3D") as Camera3D
	if camera != null:
		_check(camera.get_view_mode() == "shoulder", "title shoulder selection was not applied to the battle camera")
		_check(bool(camera.get("back_view_enabled")) and not bool(camera.get("quarter_view_enabled")), "battle camera rig is not shoulder view")
	var cards := stage.get_node("LevelUpPanel")
	if not _check(cards.has_method("show_upgrades"), "start card panel failed to load"):
		return
	for picks in range(10, 0, -1):
		if not _check(manager.starting_draft_picks == picks and cards.visible, "start cards did not advance by one"):
			break
		_check(paused and manager.current_state == manager.GameState.LEVEL_UP and is_zero_approx(manager.battle_time), "combat advanced during start card selection")
		_check(cards.title_label.text == "시작 카드 · %d / 10" % (11 - picks), "start card title did not show the current pick")
		if not _check(cards.cards_container.get_child_count() >= 3, "start card choices were not shown"):
			break
		var recommendation_badges := 0
		for card_node in cards.cards_container.get_children():
			for label in card_node.find_children("*", "Label", true, false):
				if (label as Label).text == "추천":
					recommendation_badges += 1
		_check(recommendation_badges >= 1, "start card recommendation badge missing")
		await _tap(cards.cards_container.get_child(0) as Button)
	if not _check(not paused and not cards.visible and manager.starting_draft_picks == 0 and manager.current_state == manager.GameState.PLAYING, "combat did not start after the draft"):
		return
	var hud := stage.get_node("HUD")
	await _tap(hud.pause_button)
	_check(manager.current_state == manager.GameState.PAUSED, "combat pause tap did not work")
	var pause_menu := stage.get_node("PauseMenu")
	await _tap(_find_button(pause_menu, "전투 계속"))
	_check(manager.current_state == manager.GameState.PLAYING, "combat resume tap did not work")
	var skills := stage.get_node("Player/SkillManager")
	_check(skills.auto_battle_enabled, "auto cast is off at start")
	await _tap(hud.auto_battle_button)
	_check(not skills.auto_battle_enabled, "auto cast toggle tap did not work")
	var q := hud._skill_panels["q"] as Control
	var q_center := _center(q)
	for panel in hud._skill_panels.values():
		_check(root.get_visible_rect().encloses(panel.get_global_rect()), "combat skill slot extends beyond the viewport")
	var feedback := root.get_node("UiFeedback")
	await feedback.show_tooltip("입력 검사", "설명창이 아래 스킬 슬롯의 입력을 가리면 안 됩니다.", q_center)
	feedback._tooltip_panel.position = q_center - Vector2(20, 20)
	var auto_q: bool = skills.is_skill_auto_enabled("q")
	_touch(q_center, true)
	await create_timer(0.65).timeout
	_check(is_zero_approx(skills.get_cooldown("q")), "long press cast Q before release")
	_check(skills.is_skill_auto_enabled("q") != auto_q, "long press did not toggle Q auto cast")
	_touch(q_center, false)
	await process_frame
	_check(is_zero_approx(skills.get_cooldown("q")), "long press cast Q on release")
	_touch(q_center, true)
	_touch(q_center, false, 0, true)
	await process_frame
	_check(is_zero_approx(skills.get_cooldown("q")), "canceled touch cast Q")
	await _tap(q)
	_check(skills.get_cooldown("q") > 0, "tap did not cast Q")

	var data := root.get_node("GameData")
	var card_database_script := load("res://scripts/survival_card_database.gd") as Script
	_check(card_database_script != null, "survival card database script did not load")
	if card_database_script == null:
		return
	var card_rows: Array = card_database_script.get_script_constant_map().get("CARD_ROWS", [])
	for row in card_rows:
		data.survival_card_counts[str(row[0])] = 10000
	manager.level_card_picks = 1
	manager.enter_level_up()
	await process_frame
	await process_frame
	_check(not paused and not cards.visible, "exhausted augment pool trapped the player in a paused screen")
	manager.game_over()
	await process_frame
	var result := stage.get_node("GameOverScreen")
	await _tap(_find_button(result, "상세 전투 기록"))
	_check(result.legacy_layout.visible, "combat result details tap did not work")
