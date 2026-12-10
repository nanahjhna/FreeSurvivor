extends Node

const HUD_SCENE := preload("res://scenes/ui/hud.tscn")

class TestPlayer extends Node3D:
	signal hp_changed(current_hp: float, max_hp: float)
	var current_hp := 100.0
	var max_hp := 100.0

var _failures := 0

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	GameData.begin_survival_run()
	GameManager.current_location = GameManager.Location.BATTLE
	var player := TestPlayer.new()
	player.add_to_group("player")
	add_child(player)
	var hud := HUD_SCENE.instantiate()
	add_child(hud)
	var panels: Dictionary = hud.get("_skill_panels")
	var damage_label := (panels["q"] as Control).get_node("DamageLabel") as Label
	var initial_damage := damage_label.text
	_check(damage_label.visible and initial_damage.begins_with("물리 "), "Initial damage label missing")
	player.hp_changed.emit(72.0, 100.0)
	_check(is_equal_approx(hud.get("hp_bar").value, 72.0), "HP signal did not update the HUD immediately")
	var vignette := hud.get_node("LowHealthVignette") as ColorRect
	GameManager.current_state = GameManager.GameState.PLAYING
	hud._on_hp_changed(30.0, 100.0)
	_check(vignette.visible, "Low health warning is missing at 30% HP")
	hud._on_game_state_changed(GameManager.GameState.PAUSED)
	_check(not vignette.visible, "Low health warning covers the pause menu")
	hud._on_hp_changed(31.0, 100.0)
	_check(not vignette.visible, "Low health warning remained after recovery")

	GameData.activate_shrine_buff("attack")
	_check(damage_label.text != initial_damage, "Shrine activation did not refresh the damage label")
	var active_rows: Dictionary = hud.get("_buff_status_controls")
	var timer_label := (active_rows.get("attack", {}) as Dictionary).get("timer") as Label
	_check(timer_label != null and timer_label.text == "30s", "Shrine row did not appear with its initial timer")
	GameData.tick_shrine_buffs(1.25)
	await get_tree().create_timer(0.2).timeout
	_check(timer_label != null and timer_label.text == "29s", "Active shrine countdown did not refresh")
	GameManager.pause_game()
	_check((hud.get("buff_status_panel") as Control).visible, "Active buff panel disappeared on pause")
	GameManager.resume_game()
	GameData.tick_shrine_buffs(30.0)
	_check(damage_label.text == initial_damage and active_rows.is_empty(), "Shrine expiry did not restore damage and remove the row")

	GameData.apply_upgrade({"type": "survival_bonus", "id": "hud_test", "stat": "damage", "value": 0.25})
	_check(damage_label.text != initial_damage, "Upgrade did not refresh the damage label")
	GameData.begin_survival_run()
	_check(damage_label.text == initial_damage, "Reset did not restore the original damage label")
	GameData.skill_loadout["q"] = ""
	GameData.data_updated.emit()
	_check(not damage_label.visible, "Empty slot kept a stale damage label")

	if _failures == 0:
		print("BATTLE_HUD_UPDATE_TEST_OK")
	get_tree().quit(0 if _failures == 0 else 1)

func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("BATTLE_HUD_UPDATE: " + message)
