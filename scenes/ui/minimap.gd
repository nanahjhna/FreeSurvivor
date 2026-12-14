extends Control

@export var radar_range: float = 40.0 # World distance represented from center to edge
@export var is_circular: bool = false

const MAP_SIZE := Vector2(160.0, 160.0)
const MIN_RANGE := 15.0
const MAX_RANGE := 100.0
const ZOOM_STEP := 10.0

var player: Node3D = null
var portal: Node3D = null
var _redraw_timer: float = 0.0
var _marker_time: float = 0.0
var compact_display := false
@onready var zoom_label: Label = $ZoomLabel
@onready var portal_distance_label: Label = $PortalDistance

func _ready():
	custom_minimum_size = Vector2(160, 184)
	LocalizationManager.locale_changed.connect(_on_locale_changed)
	_on_locale_changed(LocalizationManager.current_locale)
	_update_zoom_label()
	resized.connect(queue_redraw)
	visibility_changed.connect(_on_visibility_changed)
	_on_visibility_changed()


func _on_locale_changed(_locale: String) -> void:
	$ZoomIn.tooltip_text = tr("UI_MINIMAP_ZOOM_IN")
	$ZoomOut.tooltip_text = tr("UI_MINIMAP_ZOOM_OUT")
	if is_instance_valid(portal_distance_label) and not portal_distance_label.visible:
		portal_distance_label.text = tr("UI_PORTAL_DISTANCE").format([0])

func _on_visibility_changed() -> void:
	var shown := is_visible_in_tree()
	set_process(shown)
	if shown:
		_redraw_timer = 0.15
		queue_redraw()

func set_compact_display() -> void:
	compact_display = true
	custom_minimum_size = Vector2.ZERO
	$ZoomIn.hide()
	$ZoomOut.hide()
	zoom_label.hide()
	portal_distance_label.hide()
	queue_redraw()

func _process(delta: float):
	if GameManager.current_state != GameManager.GameState.PLAYING:
		return
	_marker_time += delta
	_redraw_timer += delta
	if _redraw_timer < 0.15:
		return
	_redraw_timer = 0.0
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
	var stage := get_tree().current_scene
	if stage == null:
		return
	if portal == null or not is_instance_valid(portal):
		portal = stage.find_child("ReturnPortal", true, false)
		if portal == null:
			portal = stage.find_child("BattlePortal", true, false)
	if portal_distance_label and not compact_display:
		if portal and is_instance_valid(portal) and player and is_instance_valid(player):
			portal_distance_label.text = tr("UI_PORTAL_DISTANCE").format([roundi(player.global_position.distance_to(portal.global_position))])
			portal_distance_label.visible = true
		else:
			portal_distance_label.visible = false
	
	queue_redraw()

func _draw():
	if compact_display:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * (minf(size.x, size.y) / MAP_SIZE.x))
	var center := MAP_SIZE * 0.5
	var radius := 72.0
	
	# Square map background and border.
	draw_rect(Rect2(Vector2(3, 3), MAP_SIZE - Vector2(6, 6)), Color(UiStyle.ASPHALT, 0.82), true)
	draw_rect(Rect2(Vector2(3, 3), MAP_SIZE - Vector2(6, 6)), Color(UiStyle.STEEL, 0.82), false, 1.0)
	
	# Crosshairs (subtle)
	draw_line(Vector2(center.x, center.y - radius), Vector2(center.x, center.y + radius), Color(UiStyle.STEEL, 0.25), 1.0)
	draw_line(Vector2(center.x - radius, center.y), Vector2(center.x + radius, center.y), Color(UiStyle.STEEL, 0.25), 1.0)
	
	# North "N" Indicator at top
	var font = ThemeDB.fallback_font
	if font and not compact_display:
		draw_string(font, Vector2(center.x - 5, 19), "N", HORIZONTAL_ALIGNMENT_CENTER, -1, 12, Color(0.9, 0.3, 0.3, 0.95))
	
	if player == null or not is_instance_valid(player):
		return
	
	var p_pos = player.global_position
	
	# 2. Render Map Entities
	_draw_battle_elements(center, radius, p_pos)
	
	# 3. Draw Player Arrow in Center
	_draw_player_arrow(center)

func _draw_battle_elements(center: Vector2, radius: float, p_pos: Vector3):
	# Buff shrines use a colored exclamation marker so they read as points of interest.
	var shrines = get_tree().get_nodes_in_group("buff_shrines")
	for shrine in shrines:
		if not is_instance_valid(shrine):
			continue
		var shrine_pos := _world_to_map_clamped_square(shrine.global_position, p_pos, center, radius - 7.0)
		var buff_id := str(shrine.get("buff_id"))
		var definition := GameData.get_shrine_buff_definition(buff_id)
		var color_value: Variant = definition.get("color", Color(0.55, 0.8, 1.0, 1.0))
		var marker_color: Color = color_value if color_value is Color else Color(0.55, 0.8, 1.0, 1.0)
		var shrine_distance := player.global_position.distance_to(shrine.global_position)
		_draw_shrine_marker(shrine_pos, marker_color, buff_id, shrine_distance)

	# XP Gems (small yellow-green dots)
	var gems = get_tree().get_nodes_in_group("xp_gems")
	for gem in gems:
		if is_instance_valid(gem):
			var g_pos = _world_to_map(gem.global_position, p_pos, center, radius)
			if _inside_map(g_pos):
				draw_circle(g_pos, 2.0, Color(0.3, 1.0, 0.4, 0.85))
	
	# Enemies (Red dots)
	var enemies = get_tree().get_nodes_in_group("enemies")
	for enemy in enemies:
		if is_instance_valid(enemy) and not enemy.get("is_dead"):
			var e_pos = _world_to_map(enemy.global_position, p_pos, center, radius)
			if _inside_map(e_pos):
				# Mutants are bigger
				if enemy.get("max_hp") and enemy.max_hp > 50:
					draw_circle(e_pos, 4.2, Color(1.0, 0.15, 0.35, 1.0))
				else:
					draw_circle(e_pos, 2.8, Color(0.95, 0.25, 0.2, 0.9))
	if portal and is_instance_valid(portal):
		var portal_pos := _world_to_map_clamped_square(portal.global_position, p_pos, center, radius - 7.0)
		_draw_diamond(portal_pos, 6.5, Color(0.2, 0.85, 1.0, 1.0))
		_draw_diamond(portal_pos, 3.2, Color(0.88, 0.98, 1.0, 1.0))

func _draw_player_arrow(center: Vector2):
	var rot_y = 0.0
	var visual_root = player.get_node_or_null("VisualRoot")
	if visual_root:
		rot_y = visual_root.rotation.y
	else:
		rot_y = player.rotation.y
	
	# Forward direction in 2D minimap
	var forward = Vector2(sin(rot_y), cos(rot_y)) # In 3D: X is right, Z is down/back
	var normal = Vector2(-forward.y, forward.x)
	
	var tip = center + forward * 8.0
	var left = center - forward * 5.0 + normal * 5.0
	var right = center - forward * 5.0 - normal * 5.0
	var back_indent = center - forward * 2.0
	
	var points = PackedVector2Array([tip, left, back_indent, right])
	draw_colored_polygon(points, Color(0.2, 0.85, 1.0, 1.0))
	draw_polyline(points, Color(1, 1, 1, 0.9), 1.2)

func _world_to_map(world_pos: Vector3, player_pos: Vector3, center: Vector2, radius: float) -> Vector2:
	var delta_3d = world_pos - player_pos
	var map_x = center.x + (delta_3d.x / radar_range) * radius
	var map_y = center.y + (delta_3d.z / radar_range) * radius
	return Vector2(map_x, map_y)

func _world_to_map_clamped(world_pos: Vector3, player_pos: Vector3, center: Vector2, max_radius: float) -> Vector2:
	var delta_3d = world_pos - player_pos
	var unscaled = Vector2(delta_3d.x, delta_3d.z)
	var dist = unscaled.length()
	var scaled_dist = (dist / radar_range) * max_radius
	
	if scaled_dist > max_radius:
		scaled_dist = max_radius
	
	var dir = unscaled.normalized() if dist > 0.001 else Vector2.UP
	return center + dir * scaled_dist

func _world_to_map_clamped_square(world_pos: Vector3, player_pos: Vector3, center: Vector2, half_extent: float) -> Vector2:
	var mapped := _world_to_map(world_pos, player_pos, center, half_extent)
	return Vector2(clampf(mapped.x, center.x - half_extent, center.x + half_extent), clampf(mapped.y, center.y - half_extent, center.y + half_extent))

func _inside_map(point: Vector2) -> bool:
	return point.x >= 6.0 and point.x <= MAP_SIZE.x - 6.0 and point.y >= 6.0 and point.y <= MAP_SIZE.y - 6.0

func _on_zoom_in():
	radar_range = maxf(MIN_RANGE, radar_range - ZOOM_STEP)
	_update_zoom_label()
	queue_redraw()

func _on_zoom_out():
	radar_range = minf(MAX_RANGE, radar_range + ZOOM_STEP)
	_update_zoom_label()
	queue_redraw()

func _update_zoom_label():
	if zoom_label:
		zoom_label.text = "%dm" % int(radar_range)

func _draw_diamond(pos: Vector2, s: float, col: Color):
	var pts = PackedVector2Array([
		pos + Vector2(0, -s),
		pos + Vector2(s, 0),
		pos + Vector2(0, s),
		pos + Vector2(-s, 0)
	])
	draw_colored_polygon(pts, col)

func _draw_shrine_marker(pos: Vector2, marker_color: Color, buff_id: String, distance: float) -> void:
	var fill := Color(marker_color.r, marker_color.g, marker_color.b, 0.96)
	var outline := Color(0.01, 0.02, 0.05, 0.98)
	var inner_outline := Color(1.0, 1.0, 1.0, 0.92)
	var icon := Color(1.0, 1.0, 1.0, 1.0)
	var close_scale := 1.12 if distance < radar_range * 0.45 else 1.0
	var pulse := 0.5 + 0.5 * sin(_marker_time * TAU * 1.1)
	var ring_radius := 10.0 + pulse * 2.0
	# A soft animated ring makes a shrine visible without hiding nearby enemies.
	draw_arc(pos, ring_radius, 0.0, TAU, 28, Color(fill.r, fill.g, fill.b, 0.28 + pulse * 0.24), 1.6)
	draw_circle(pos, 9.0 * close_scale, outline)
	draw_circle(pos, 7.4 * close_scale, inner_outline)
	draw_circle(pos, 6.5 * close_scale, fill)
	_draw_shrine_icon(pos, buff_id, icon, close_scale)

func _draw_shrine_icon(pos: Vector2, buff_id: String, icon: Color, scale: float) -> void:
	var s := scale
	if buff_id == "attack":
		# Crossed blades.
		draw_line(pos + Vector2(-3.3, -3.8) * s, pos + Vector2(3.2, 3.6) * s, icon, 1.8 * s, true)
		draw_line(pos + Vector2(3.3, -3.8) * s, pos + Vector2(-3.2, 3.6) * s, icon, 1.8 * s, true)
		draw_line(pos + Vector2(-4.2, -2.8) * s, pos + Vector2(-2.2, -4.8) * s, icon, 1.2 * s, true)
		draw_line(pos + Vector2(4.2, -2.8) * s, pos + Vector2(2.2, -4.8) * s, icon, 1.2 * s, true)
	elif buff_id == "speed":
		# Forward arrow.
		var points := PackedVector2Array([
			pos + Vector2(4.8, 0.0) * s,
			pos + Vector2(-1.8, -4.0) * s,
			pos + Vector2(-1.2, -1.2) * s,
			pos + Vector2(-4.5, -1.2) * s,
			pos + Vector2(-4.5, 1.2) * s,
			pos + Vector2(-1.2, 1.2) * s,
			pos + Vector2(-1.8, 4.0) * s
		])
		draw_colored_polygon(points, icon)
	elif buff_id == "heal":
		# Plus sign.
		draw_rect(Rect2(pos + Vector2(-1.35, -4.3) * s, Vector2(2.7, 8.6) * s), icon, true)
		draw_rect(Rect2(pos + Vector2(-4.3, -1.35) * s, Vector2(8.6, 2.7) * s), icon, true)
	else:
		# Shield/defense diamond.
		var shield := PackedVector2Array([
			pos + Vector2(0.0, -4.4) * s,
			pos + Vector2(4.0, -2.0) * s,
			pos + Vector2(3.0, 2.6) * s,
			pos + Vector2(0.0, 4.6) * s,
			pos + Vector2(-3.0, 2.6) * s,
			pos + Vector2(-4.0, -2.0) * s
		])
		draw_colored_polygon(shield, icon)
