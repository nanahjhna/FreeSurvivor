extends Node

## Verifies that result-screen safe margins are recalculated when the safe area
## changes between landscape (notch on the left) and portrait.

var failures: Array[String] = []


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var margin := MarginContainer.new()
	add_child(margin)

	# Landscape-safe values: the notch inset remains on the left.
	MobileChrome.apply_margins_for_safe_area(
		margin, Vector4(56, 24, 0, 20), 10, 12, true, false
	)
	_check(margin.get_theme_constant("margin_left") == 70, "landscape left margin follows safe.x")
	_check(margin.get_theme_constant("margin_right") == 14, "landscape right margin has no stale inset")
	_check(margin.get_theme_constant("margin_top") == 34, "result body includes the top safe inset")
	_check(margin.get_theme_constant("margin_bottom") == 12, "result body leaves the footer safe inset to the footer")

	# After rotating to portrait the same margin must use portrait safe values.
	MobileChrome.apply_margins_for_safe_area(
		margin, Vector4(0, 24, 0, 20), 10, 12, true, false
	)
	_check(margin.get_theme_constant("margin_left") == 14, "portrait left margin replaces the landscape inset")
	_check(margin.get_theme_constant("margin_right") == 14, "portrait right margin stays symmetric")
	_check(margin.get_theme_constant("margin_top") == 34, "portrait top safe inset stays applied")

	# Footer margins include the bottom safe inset and skip the top safe inset.
	MobileChrome.apply_margins_for_safe_area(
		margin, Vector4(0, 24, 0, 20), 8, 14, false, true
	)
	_check(margin.get_theme_constant("margin_top") == 8, "footer ignores the top safe inset")
	_check(margin.get_theme_constant("margin_bottom") == 34, "footer includes the bottom safe inset")

	margin.queue_free()
	if failures.is_empty():
		print("RESULT_LAYOUT_TEST_OK")
	else:
		print("RESULT_LAYOUT_TEST_FAILED: ", failures)
	get_tree().quit(0 if failures.is_empty() else 1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error("RESULT_LAYOUT_TEST: " + message)
