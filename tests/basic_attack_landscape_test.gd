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
	GameManager.current_state = GameManager.GameState.PLAYING
	_viewport.size = Vector2i(1280, 720)
	add_child(_viewport)
	var player := PLAYER_SCENE.instantiate() as PlayerCharacter
	_viewport.add_child(player)
	var hud := HUD_SCENE.instantiate()
	_viewport.add_child(hud)
	await _settle_layout()
	player.set_character_appearance("char01")
	await _settle_layout()

	var attack := hud.get("basic_attack_button") as Button
	_check(attack != null and attack.is_visible_in_tree(), "landscape basic attack button is hidden")
	_check(not attack.disabled, "landscape basic attack button is disabled while playing")
	_check(int(player.call("get_basic_attack_combo_size")) == 3, "char01 basic attack animation catalog was not loaded")
	var before_step := int(player.call("get_basic_attack_combo_step"))
	attack.emit_signal("pressed")
	await get_tree().process_frame
	var active_clip := str(player.get("active_action_clip"))
	_check(not active_clip.is_empty(), "basic attack press did not start an animation clip")
	_check(int(player.call("get_basic_attack_combo_step")) != before_step, "basic attack combo did not advance")

	var action_panel := hud.get("landscape_action_panel") as Control
	var action_style := action_panel.get_theme_stylebox("panel") as StyleBoxFlat
	_check(action_style != null and action_style.bg_color.a <= 0.01, "landscape action panel still has a filled background")

	if _errors == 0:
		print("BASIC_ATTACK_LANDSCAPE_TEST_OK")
	await get_tree().create_timer(0.35).timeout
	get_tree().quit(0 if _errors == 0 else 1)

func _settle_layout() -> void:
	for _frame in 4:
		await get_tree().process_frame

func _check(result: bool, message: String) -> void:
	if not result:
		_errors += 1
		push_error(message)
