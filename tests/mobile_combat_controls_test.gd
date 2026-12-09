extends Node

const HUD_SCENE := preload("res://scenes/ui/hud.tscn")
const PLAYER_SCENE := preload("res://scenes/player/player.tscn")

var _viewport := SubViewport.new()
var _errors := 0

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	GameData.input_mode = "mobile"
	GameManager.current_location = GameManager.Location.BATTLE
	_viewport.size = Vector2i(720, 1280)
	add_child(_viewport)
	var player := PLAYER_SCENE.instantiate() as PlayerCharacter
	_viewport.add_child(player)
	player.set_physics_process(false)
	var hud := HUD_SCENE.instantiate()
	_viewport.add_child(hud)
	await _settle_layout()
	var camera := player.camera_node
	if camera != null:
		camera.back_view_enabled = true
		camera.quarter_view_enabled = false
		camera.call("_configure_rig")
		var camera_touch := InputEventScreenTouch.new()
		camera_touch.index = 11
		camera_touch.position = Vector2(620.0, 420.0)
		camera_touch.pressed = true
		camera.call("_unhandled_input", camera_touch)
		_check(int(camera.get("_orbit_touch_id")) == -1, "mobile shoulder view captured a second camera touch")
		_check(not camera.is_movement_input_locked(), "mobile shoulder view locked movement for camera orbit")
	var dpad = hud.get("dpad")
	var first := Vector2(8, 750)
	_touch(first, 3, true)
	_drag(first + Vector2(14, 0), 3)
	_check(player.touch_move_vector.x > 0.2, "small edge drag did not move immediately")
	player._handle_movement(1.0 / 60.0)
	_check(Vector2(player.velocity.x, player.velocity.z).length() > 1.0, "initial touch movement was smoothed")
	var q_center: Vector2 = (hud.get("_skill_panels")["q"] as Control).get_global_rect().get_center()
	_touch(q_center, 3, false, true)
	player._handle_movement(1.0 / 60.0)
	_check(player.touch_move_vector == Vector2.ZERO and Vector2(player.velocity.x, player.velocity.z) == Vector2.ZERO, "touch release over HUD left drift")
	var second := Vector2(108, 706)
	_touch(second, 4, true)
	_check(player.touch_move_vector == Vector2.ZERO, "new touch reused the previous origin")
	_drag(second + Vector2(54, 0), 4)
	_check(is_equal_approx(player.touch_move_vector.x, 1.0), "reacquired touch failed full movement")

	for resolution in [Vector2i(568, 320), Vector2i(844, 390), Vector2i(1280, 720), Vector2i(2560, 1280)]:
		_viewport.size = resolution
		await _settle_layout()
		hud.call("reset_layout_edit")
		await _settle_layout()
		var safe := Vector4(22, 8, 18, 14)
		hud.call("_layout_top_stack_landscape", Vector2(resolution), safe)
		hud.call("_layout_battle_hud_landscape", Vector2(resolution), safe)
		await _settle_layout()
		var bounds := Rect2(safe.x, safe.y, resolution.x - safe.x - safe.z, resolution.y - safe.y - safe.w).grow(1.0)
		_check_layout(hud, dpad, bounds, resolution)
		_check(player.touch_move_vector == Vector2.ZERO, "orientation change retained old input")

	var move_start: Vector2 = dpad._base.get_global_rect().get_center()
	_touch(move_start, 5, true)
	_drag(move_start + Vector2(0, -60), 5)
	var current_move := player.touch_move_vector
	_check(current_move.y < -0.5, "landscape stick did not move")
	var attack := hud.get("basic_attack_button") as Button
	var attack_center := attack.get_global_rect().get_center()
	var presses: Array[int] = []
	attack.pressed.connect(func(): presses.append(1))
	_touch(attack_center, 6, true)
	_touch(attack_center, 6, false)
	_check(presses.size() == 1 and player.touch_move_vector == current_move, "second finger attack disrupted movement")
	_touch(move_start, 5, false)
	_check(player.touch_move_vector == Vector2.ZERO, "landscape release did not clear movement")

	_viewport.size = Vector2i(720, 1280)
	await _settle_layout()
	_check(not attack.is_visible_in_tree() and (hud.get("auto_battle_button") as Control).is_visible_in_tree(), "portrait controls did not restore after rotation")
	if _errors == 0:
		print("MOBILE_COMBAT_CONTROLS_TEST_OK")
	# The second-finger tap plays the normal UI click sound.
	await get_tree().create_timer(1.0).timeout
	get_tree().quit(0 if _errors == 0 else 1)

func _check_layout(hud: Node, dpad: Node, bounds: Rect2, resolution: Vector2i) -> void:
	var buttons: Array[Rect2] = []
	for panel in hud.get("_skill_panels").values():
		buttons.append((panel as Control).get_global_rect())
	buttons.append((hud.get("basic_attack_button") as Control).get_global_rect())
	for index in buttons.size():
		_check(bounds.encloses(buttons[index]), "%s action button %d is clipped" % [resolution, index])
		for previous in range(index):
			_check(not buttons[index].intersects(buttons[previous]), "%s action buttons overlap" % resolution)
	var stick_bounds: Rect2 = dpad.get("_base").get_global_rect()
	var status := (hud.get("landscape_status_panel") as Control).get_global_rect()
	var action := (hud.get("landscape_action_panel") as Control).get_global_rect()
	var timer := (hud.get("timer_plate") as Control).get_global_rect()
	var top_buttons := (hud.get("top_controls") as Control).get_global_rect()
	_check(bounds.encloses(stick_bounds) and bounds.encloses(status) and bounds.encloses(action), "%s bottom HUD is clipped" % resolution)
	_check(not status.intersects(action) and not status.intersects(stick_bounds), "%s bottom HUD overlaps" % resolution)
	_check(bounds.encloses(timer) and bounds.encloses(top_buttons) and timer.size.x < bounds.size.x * 0.25, "%s top HUD stretches or clips" % resolution)

func _settle_layout() -> void:
	for frame in 3:
		await get_tree().process_frame

func _touch(at: Vector2, index: int, pressed: bool, canceled: bool = false) -> void:
	var event := InputEventScreenTouch.new()
	event.position = at
	event.index = index
	event.pressed = pressed
	event.canceled = canceled
	_viewport.push_input(event, true)

func _drag(at: Vector2, index: int) -> void:
	var event := InputEventScreenDrag.new()
	event.position = at
	event.index = index
	_viewport.push_input(event, true)

func _check(result: bool, message: String) -> void:
	if not result:
		_errors += 1
		push_error("MOBILE COMBAT CONTROLS: " + message)
