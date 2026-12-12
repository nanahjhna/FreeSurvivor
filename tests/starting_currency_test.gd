extends SceneTree

var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error("STARTING CURRENCY TEST: " + message)


func _run() -> void:
	var data := root.get_node("GameData")
	data.player_gold = 9999
	data.player_gems = 999
	data.play_coins = 0
	_check(data.reset_save(), "reset should save")
	_check(data.player_gold == 1500, "reset should grant 1500 gold")
	_check(data.player_gems == 100, "reset should grant 100 diamonds")
	_check(data.play_coins == 5, "reset should grant 5 play coins")

	_check(data.load_from_disk(), "reset save should reload")
	_check(data.player_gold == 1500, "reloaded reset should keep 1500 gold")
	_check(data.player_gems == 100, "reloaded reset should keep 100 diamonds")
	_check(data.play_coins == 5, "reloaded reset should keep 5 play coins")

	if failures.is_empty():
		print("STARTING_CURRENCY_TEST_OK")
		quit(0)
	else:
		print("STARTING_CURRENCY_TEST_FAILED: ", failures)
		quit(1)
