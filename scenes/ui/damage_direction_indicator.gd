extends Control

const DISPLAY_SECONDS := 0.72
const EDGE_MARGIN := 42.0

var _remaining := 0.0
var _screen_direction := Vector2.ZERO


func show_from_world(player: Node3D, source_position: Vector3) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var player_screen := camera.unproject_position(player.global_position + Vector3.UP * 0.8)
	var source_screen := camera.unproject_position(source_position)
	var direction := source_screen - player_screen
	if camera.is_position_behind(source_position):
		direction = -direction
	if direction.length_squared() < 0.001:
		return
	_screen_direction = direction.normalized()
	_remaining = DISPLAY_SECONDS
	queue_redraw()


func _process(delta: float) -> void:
	if _remaining <= 0.0:
		return
	_remaining = maxf(0.0, _remaining - delta)
	queue_redraw()


func _draw() -> void:
	if _remaining <= 0.0 or _screen_direction.is_zero_approx():
		return
	var center := size * 0.5
	var half_size := size * 0.5 - Vector2(EDGE_MARGIN, EDGE_MARGIN)
	var edge_scale := minf(half_size.x / maxf(absf(_screen_direction.x), 0.001), half_size.y / maxf(absf(_screen_direction.y), 0.001))
	var tip := center + _screen_direction * edge_scale
	var side := Vector2(-_screen_direction.y, _screen_direction.x)
	var color := Color(1.0, 0.20, 0.14, clampf(_remaining / 0.25, 0.0, 0.92))
	draw_colored_polygon(PackedVector2Array([
		tip,
		tip - _screen_direction * 30.0 + side * 13.0,
		tip - _screen_direction * 22.0,
		tip - _screen_direction * 30.0 - side * 13.0,
	]), color)
