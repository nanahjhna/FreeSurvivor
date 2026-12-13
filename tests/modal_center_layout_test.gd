extends SceneTree

var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error("MODAL CENTER LAYOUT TEST: " + message)


func _run() -> void:
	var safe_viewport_rect := Rect2(0.0, 0.0, 720.0, 1280.0)
	var bounded_insets := UiStyle.safe_area_insets_for_viewport_rect(
		safe_viewport_rect,
		Rect2(18.0, 36.0, 684.0, 1208.0)
	)
	_check(is_equal_approx(bounded_insets.x, 18.0), "safe-area left inset mismatch")
	_check(is_equal_approx(bounded_insets.y, 36.0), "safe-area top inset mismatch")
	_check(is_equal_approx(bounded_insets.z, 18.0), "safe-area right inset mismatch")
	_check(is_equal_approx(bounded_insets.w, 36.0), "safe-area bottom inset mismatch")
	var outside_insets := UiStyle.safe_area_insets_for_viewport_rect(
		safe_viewport_rect,
		Rect2(900.0, 1400.0, 120.0, 160.0)
	)
	_check(outside_insets == Vector4.ZERO, "out-of-viewport safe-area coordinates collapsed usable layout")

	var host := Control.new()
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(host)
	var center := CenterContainer.new()
	host.add_child(center)
	var padding := Vector2(12.0, 20.0)
	UiStyle.center_modal(center, padding)
	_check_center_offsets(center, padding, "initial center")

	var updated_padding := Vector2(24.0, 32.0)
	UiStyle.center_modal(center, updated_padding)
	_check_center_offsets(center, updated_padding, "updated center")
	center.offset_left = -999.0
	var resize_callback: Variant = center.get_meta("_safe_center_refresh", null)
	_check(resize_callback is Callable, "viewport resize callback was not registered")
	if resize_callback is Callable:
		resize_callback.call()
	_check_center_offsets(center, updated_padding, "viewport resize")

	var layer := CanvasLayer.new()
	root.add_child(layer)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	layer.add_child(panel)
	var safe := UiStyle.safe_insets(root)
	var modal_padding := Vector2(
		16.0 + maxf(safe.x, safe.z),
		16.0 + maxf(safe.y, safe.w)
	)
	UiStyle.fit_modal(panel, Vector2(680.0, 920.0), modal_padding)
	var expected_shift := Vector2((safe.x - safe.z) * 0.5, (safe.y - safe.w) * 0.5)
	_check(UiStyle.safe_center_offset(root).is_equal_approx(expected_shift), "safe-area center offset mismatch")
	_check(is_equal_approx(panel.offset_left + panel.custom_minimum_size.x * 0.5, expected_shift.x), "direct modal panel was not shifted to the safe-area center")
	_check(is_equal_approx(panel.offset_top + panel.custom_minimum_size.y * 0.5, expected_shift.y), "direct modal panel was not vertically centered in the safe area")

	var existing_resize_connections := root.size_changed.get_connections().size()
	var margin_host := PanelContainer.new()
	UiStyle.make_margin(margin_host, 24)
	root.add_child(margin_host)
	_check(root.size_changed.get_connections().size() > existing_resize_connections, "margin did not subscribe to viewport resize")
	root.remove_child(margin_host)
	_check(root.size_changed.get_connections().size() == existing_resize_connections, "closed margin kept a viewport resize callback")
	margin_host.free()

	host.queue_free()
	layer.queue_free()
	if failures.is_empty():
		print("MODAL_CENTER_LAYOUT_TEST_OK")
		quit(0)
	else:
		print("MODAL_CENTER_LAYOUT_TEST_FAILED: ", failures)
		quit(1)


func _check_center_offsets(center: CenterContainer, padding: Vector2, case_name: String) -> void:
	var safe := UiStyle.safe_insets(center.get_viewport())
	_check(is_equal_approx(center.offset_left, safe.x + padding.x), "%s left inset mismatch" % case_name)
	_check(is_equal_approx(center.offset_top, safe.y + padding.y), "%s top inset mismatch" % case_name)
	_check(is_equal_approx(center.offset_right, -safe.z - padding.x), "%s right inset mismatch" % case_name)
	_check(is_equal_approx(center.offset_bottom, -safe.w - padding.y), "%s bottom inset mismatch" % case_name)
