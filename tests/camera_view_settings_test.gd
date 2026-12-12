extends SceneTree

var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error("CAMERA VIEW SETTINGS TEST: " + message)


func _run() -> void:
	var data := root.get_node("GameData")
	var saved: Dictionary = data._serialize_runtime_state()
	data.camera_view_mode = "quarter"
	data.camera_elevation_degrees = 24.0
	data.camera_azimuth_degrees = 35.0
	data.camera_distance = 12.0
	data.reset_camera_view_settings()
	_check(is_equal_approx(data.camera_elevation_degrees, data.DEFAULT_CAMERA_ELEVATION_DEGREES), "quarter elevation reset preset mismatch")
	_check(is_equal_approx(data.camera_azimuth_degrees, data.DEFAULT_CAMERA_AZIMUTH_DEGREES), "quarter azimuth reset preset mismatch")
	_check(is_equal_approx(data.camera_distance, data.DEFAULT_CAMERA_DISTANCE), "quarter distance reset preset mismatch")
	data.camera_view_mode = "shoulder"
	data.camera_shoulder_elevation_degrees = 44.0
	data.camera_shoulder_azimuth_degrees = 25.0
	data.camera_shoulder_distance = 8.0
	data.reset_camera_view_settings()
	_check(is_equal_approx(data.camera_shoulder_elevation_degrees, data.DEFAULT_CAMERA_SHOULDER_ELEVATION_DEGREES), "shoulder elevation reset preset mismatch")
	_check(is_equal_approx(data.camera_shoulder_azimuth_degrees, data.DEFAULT_CAMERA_SHOULDER_AZIMUTH_DEGREES), "shoulder azimuth reset preset mismatch")
	_check(is_equal_approx(data.camera_shoulder_distance, data.DEFAULT_CAMERA_SHOULDER_DISTANCE), "shoulder distance reset preset mismatch")
	data.camera_view_mode = "shoulder"
	data.camera_shoulder_elevation_degrees = 31.0
	data.camera_shoulder_azimuth_degrees = -12.0
	data.camera_shoulder_distance = 6.5
	var shoulder_save: Dictionary = data._serialize_runtime_state()

	_check(shoulder_save.get("camera_view_mode") == "shoulder", "selected camera mode was not serialized")
	_check(is_equal_approx(float(shoulder_save.get("camera_shoulder_distance", 0.0)), 6.5), "shoulder distance was not serialized")
	_check(
		is_equal_approx(float(shoulder_save.get("camera_distance", 0.0)), float(saved.get("camera_distance", 0.0))),
		"shoulder settings overwrote quarter-view distance"
	)

	var legacy_save := shoulder_save.duplicate(true)
	legacy_save.erase("camera_shoulder_elevation_degrees")
	legacy_save.erase("camera_shoulder_azimuth_degrees")
	legacy_save.erase("camera_shoulder_distance")
	legacy_save["camera_view_mode"] = "follow"
	data._apply_runtime_state(legacy_save)
	_check(data.camera_view_mode == "quarter", "unsupported legacy camera mode was not normalized to quarter view")
	_check(
		is_equal_approx(data.camera_shoulder_distance, data.DEFAULT_CAMERA_SHOULDER_DISTANCE),
		"save without shoulder settings did not use the default preset"
	)

	data._apply_runtime_state(shoulder_save)
	_check(data.camera_view_mode == "shoulder", "shoulder camera mode was not restored")
	_check(is_equal_approx(data.camera_shoulder_elevation_degrees, 31.0), "shoulder elevation was not restored")
	_check(is_equal_approx(data.camera_shoulder_azimuth_degrees, -12.0), "shoulder azimuth was not restored")
	_check(is_equal_approx(data.camera_shoulder_distance, 6.5), "shoulder distance was not restored")
	_check(
		is_equal_approx(data.camera_distance, float(saved.get("camera_distance", 0.0))),
		"restoring shoulder settings changed quarter-view distance"
	)

	if failures.is_empty():
		print("CAMERA_VIEW_SETTINGS_TEST_OK")
		quit(0)
	else:
		print("CAMERA_VIEW_SETTINGS_TEST_FAILED: ", failures)
		quit(1)
