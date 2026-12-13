extends Node

var failures: Array[String] = []


func _ready() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)
		push_error("CHARACTER PURCHASE UI TEST: " + label)


func _wait_frames(count: int) -> void:
	for _index in range(count):
		await get_tree().process_frame


func _run() -> void:
	GameData.reset_save()
	_check(MobileChrome._format_currency(1_234_567_890) == "1.2B", "wallet did not compact a billion-scale value")
	_check(MobileChrome._format_currency(9_000_000_000_000_000_000) == "9Qi", "wallet did not compact a value near the integer limit")
	GameData.player_gems = 199
	var packed := load("res://scenes/ui/character_select.tscn") as PackedScene
	if packed == null:
		_fail_and_quit("character select scene unavailable")
		return
	var select := packed.instantiate() as Control
	add_child(select)
	await _wait_frames(2)
	select.selected_character_id = "char02"
	select.call("_show_intro")
	await _wait_frames(2)

	var deploy := select.get("deploy_button") as Button
	_check(deploy != null, "purchase CTA missing on the locked detail screen")
	if deploy != null:
		_check(not deploy.disabled, "purchase CTA should remain usable when diamonds are insufficient")
		_check(deploy.text.contains("광고"), "purchase CTA should offer an ad when diamonds are insufficient")
	select.call("_request_buy_selected_character", "char02")
	await _wait_frames(1)
	var confirm_accept := UiFeedback.get("_confirm_accept_button") as Button
	_check(confirm_accept != null and confirm_accept.text == "광고 보기", "insufficient-diamond popup should use the ad action")
	UiFeedback.handle_back_request()
	var lock_label := select.get("detail_lock_label") as Label
	_check(lock_label != null and lock_label.visible, "locked detail price label should be visible")
	if lock_label != null:
		_check(lock_label.text.contains("200") and lock_label.text.contains("199"), "locked detail label should show required and owned diamonds")
		_check(lock_label.text.contains("부족"), "locked detail label should mark the diamond shortage")

	GameData.player_gems = 200
	GameData.currency_changed.emit(GameData.player_gold, GameData.player_gems)
	await _wait_frames(2)
	if deploy != null:
		_check(not deploy.disabled, "purchase CTA should re-enable when diamonds reach the price")
		_check(deploy.text.contains("구매"), "purchase CTA should offer the purchase when affordable")
	select.call("_request_buy_selected_character", "char02")
	await _wait_frames(1)
	confirm_accept = UiFeedback.get("_confirm_accept_button") as Button
	_check(confirm_accept != null and confirm_accept.text == "다이아로 구매", "affordable popup should use the diamond purchase action")
	UiFeedback.handle_back_request()
	if lock_label != null:
		_check(lock_label.text.contains("200") and not lock_label.text.contains("부족"), "locked detail label should drop the shortage mark when affordable")

	select.call("_show_roster")
	await _wait_frames(3)
	var grid := select.get("character_list") as Container
	_check(grid != null, "roster grid missing")
	var locked_card: Button = null
	if grid != null:
		for child in grid.get_children():
			var button := child as Button
			if button != null and button.tooltip_text.contains("잠금"):
				locked_card = button
				break
	_check(locked_card != null, "locked roster card missing")
	if locked_card != null:
		var stack := locked_card.get_node_or_null("CardContent/CardStack") as VBoxContainer
		_check(stack != null, "locked roster card stack missing")
		if stack != null:
			var subtitle: Label = null
			for child in stack.get_children():
				var label := child as Label
				if label != null and label.text.contains("💎"):
					subtitle = label
					break
			_check(subtitle != null, "locked roster card diamond price label missing")
			if subtitle != null:
				var card_rect := locked_card.get_global_rect()
				var subtitle_rect := subtitle.get_global_rect()
				_check(
					subtitle_rect.end.y <= card_rect.end.y + 0.5,
					"locked roster card price label overflows the card (card bottom %.1f, label bottom %.1f)" % [card_rect.end.y, subtitle_rect.end.y]
				)
				_check(
					subtitle_rect.size.y > 0.0 and subtitle_rect.size.x > 0.0,
					"locked roster card price label has no visible area"
				)
				var model := stack.get_node_or_null("CardModel") as Control
				_check(model != null, "locked roster card portrait slot missing")
				if model != null:
					_check(
						model.size.y < card_rect.size.y - 36.0,
						"locked roster card portrait slot should leave room for the price label"
					)

	if failures.is_empty():
		print("CHARACTER_PURCHASE_UI_TEST_OK")
		get_tree().quit(0)
	else:
		print("CHARACTER_PURCHASE_UI_TEST_FAILED: ", failures)
		get_tree().quit(1)


func _fail_and_quit(message: String) -> void:
	failures.append(message)
	push_error("CHARACTER PURCHASE UI TEST: " + message)
	print("CHARACTER_PURCHASE_UI_TEST_FAILED: ", failures)
	get_tree().quit(1)
