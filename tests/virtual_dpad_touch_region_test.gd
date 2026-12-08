extends SceneTree

const VIRTUAL_DPAD_SCRIPT = preload("res://scenes/ui/virtual_dpad.gd")

var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error("VIRTUAL DPAD TOUCH REGION TEST: " + message)


func _run() -> void:
	GameManager.current_state = GameManager.GameState.PLAYING
	var dpad: Variant = CanvasLayer.new()
	dpad.set_script(VIRTUAL_DPAD_SCRIPT)
	dpad.set("use_combat_layout", true)
	root.add_child(dpad)
	dpad._floating_mode = true
	dpad._touch_bounds = Rect2(Vector2.ZERO, Vector2(720.0, 1280.0))
	dpad._movement_bounds = dpad._touch_bounds
	dpad._base.size = Vector2.ONE * 170.0
	dpad._knob.size = Vector2.ONE * 61.2
	dpad._stick_radius = 54.4

	var hud_panel := Control.new()
	hud_panel.position = Vector2(200.0, 200.0)
	hud_panel.size = Vector2(180.0, 180.0)
	hud_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud_panel)
	var exclusions: Array[Control] = [hud_panel]
	dpad.set_touch_exclusion_controls(exclusions)

	_check(dpad._can_start_touch(Vector2(570.0, 700.0)), "clear right-side play area rejected joystick start")
	_check(not dpad._can_start_touch(Vector2(300.0, 300.0)), "touch on passive HUD panel started a joystick")
	_check(dpad._can_start_touch(Vector2(430.0, 300.0)), "clear touch beside HUD was rejected")
	_check(dpad._can_start_touch(Vector2(20.0, 700.0)), "touch inside the safe edge was rejected")
	_check(not dpad._can_start_touch(Vector2(-1.0, 700.0)), "touch outside the viewport was allowed")

	hud_panel.position = Vector2(500.0, 600.0)
	_check(not dpad._can_start_touch(Vector2(580.0, 680.0)), "moved HUD panel was not excluded")
	_check(dpad._can_start_touch(Vector2(300.0, 300.0)), "old HUD position stayed excluded after moving")
	hud_panel.hide()
	_check(dpad._can_start_touch(Vector2(300.0, 300.0)), "hidden HUD panel still blocked joystick start")
	GameManager.current_state = GameManager.GameState.LEVEL_UP
	_check(not dpad._can_start_touch(Vector2(570.0, 700.0)), "joystick started while a level-up UI state was active")

	dpad.queue_free()
	hud_panel.queue_free()
	if failures.is_empty():
		print("VIRTUAL_DPAD_TOUCH_REGION_TEST_OK")
		quit(0)
	else:
		print("VIRTUAL_DPAD_TOUCH_REGION_TEST_FAILED: ", failures)
		quit(1)
