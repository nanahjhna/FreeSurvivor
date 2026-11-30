extends Node3D
## Procedural village scenery. Coordinates here and in the lobby scene are in metres.
## Every mesh is generated in code; the village no longer loads an external map kit.

const WALKABLE_AREA := Rect2i(-33, -39, 67, 71)
const CLEARANCE := 0.85
const HOUSE_SCALE := Vector3(1.22, 1.55, 1.16)
const FURNITURE_SCALE := Vector3(1.2, 1.38, 1.2)
const LANTERN_SCALE := Vector3(1.45, 1.65, 1.45)
const GATE_SCALE := Vector3(1.0, 1.35, 1.0)
const SIDE_WALL_HEIGHT := 3.6
const NORTH_WALL_HEIGHT := 4.2
const WALL_THICKNESS := 0.95
const GATE_TOWER_OFFSET := 5.5

var preview_only := false
var destinations: Dictionary = {}
var _mesh_cache: Dictionary = {}
var _materials: Dictionary = {}
var _batches: Dictionary = {}
var _obstacles: Array[Rect2] = []
var _walk_grid := AStarGrid2D.new()
var _rng := RandomNumberGenerator.new()

func build(north_gate: Vector3, report_progress: Callable = Callable()) -> void:
	_rng.seed = 10405
	_build_paving(north_gate)
	_build_boundary(north_gate.x)
	if report_progress.is_valid():
		await report_progress.call(81.0, "마을 건물 배치 중…")
	_build_houses()
	_build_plaza()
	if report_progress.is_valid():
		await report_progress.call(85.0, "마을 소품 배치 중…")
	_build_street_details()
	_build_gate(north_gate)
	if report_progress.is_valid():
		await report_progress.call(88.0, "마을 지형 표시 중…")
	await _flush_batches(report_progress.is_valid())
	if not preview_only:
		_build_walk_grid()

func _build_paving(north_gate: Vector3) -> void:
	var north_road_length := -8.0 - north_gate.z
	var north_road_center := -8.0 - north_road_length * 0.5
	_pave(Vector2(north_gate.x, north_road_center), Vector2(8, north_road_length), "tile")
	_pave(Vector2(0, 19), Vector2(8, 22), "tile")
	_pave(Vector2(0, 0), Vector2(22, 16), "tile")
	_pave(Vector2(-15, 0), Vector2(8, 6), "tile")
	_pave(Vector2(15, 0), Vector2(8, 6), "tile")
	_pave(Vector2(9, 14), Vector2(10, 5), "tile_brick")
	_pave(Vector2(-9, 15), Vector2(10, 5), "tile_brick")
	_pave(Vector2(-14, 20), Vector2(5, 14), "tile_brick")
	_pave(Vector2(-12, -15), Vector2(16, 4), "tile_brick")
	_pave(Vector2(12, -15), Vector2(16, 4), "tile_brick")
	for z in [-7.6, 7.6]:
		_pave(Vector2(-7.5, z), Vector2(7, 0.55), "tile_red")
		_pave(Vector2(7.5, z), Vector2(7, 0.55), "tile_red")
	for x in [-3.65, 3.65]:
		_pave(Vector2(north_gate.x + x, north_road_center), Vector2(0.45, north_road_length), "tile_brick")
		_pave(Vector2(x, 19), Vector2(0.45, 22), "tile_brick")

func _pave(center: Vector2, size: Vector2, kind: String, y: float = 0.025) -> void:
	var cols := maxi(1, ceili(size.x / 3.0))
	var rows := maxi(1, ceili(size.y / 3.0))
	var tile := size / Vector2(cols, rows)
	for row in range(rows):
		for col in range(cols):
			var point := center - size * 0.5 + tile * (Vector2(col, row) + Vector2(0.5, 0.5))
			_place(kind, Vector3(point.x, y, point.y), 0, Vector3(tile.x * 0.98, 0.06, tile.y * 0.98), false)

func _build_houses() -> void:
	destinations["forge"] = _house("Forge", Vector3(-18, 0, -3), PI * 0.5, 3, 4, 1, true, 0)
	destinations["shop"] = _house("EquipmentShop", Vector3(18, 0, -3), -PI * 0.5, 3, 4, 2, false, 1)
	destinations["inn"] = _house("Inn", Vector3(18, 0, 14), -PI * 0.5, 4, 4, 2, true, 2)
	_house("WestGabledHouse", Vector3(-19, 0, -16), PI * 0.5, 4, 4, 2, true, 3)
	_house("EastGabledHouse", Vector3(19, 0, -17), -PI * 0.5, 3, 4, 2, true, 0)
	_house("WestCottage", Vector3(-20, 0, 10), PI * 0.5, 3, 4, 1, false, 4)
	_house("GardenHouse", Vector3(-23, 0, 23), PI * 0.5, 3, 4, 2, false, 5)
	_house("SouthCottage", Vector3(21, 0, 24), PI, 3, 4, 1, true, 0)
	_house("NorthWestCottage", Vector3(-18, 0, -29), 0, 3, 4, 1, false, 1)
	_house("NorthEastCottage", Vector3(18, 0, -29), 0, 3, 4, 1, true, 3)
	_shop_sign(destinations["forge"], "대장간", Vector3(0, 2.85, 4.23))
	_shop_sign(destinations["shop"], "스킬 상점", Vector3(0, 2.85, 4.23))
	_shop_sign(destinations["inn"], "여관", Vector3(-1, 3.1, 4.23))

func _house(node_name: String, center: Vector3, yaw: float, columns: int, depth: int, floors: int, stone: bool, style: int) -> StaticBody3D:
	var width := float(columns) * 2.0
	var length := float(depth) * 2.0
	var door_x := -width * 0.5 + float((columns - 1) >> 1) * 2.0 + 1.0
	var base_y := 0.5 if style % 3 == 2 else 0.24
	var roof_y := float(floors) * 3.0 + base_y
	var body := _solid(node_name, center, Vector3(width, roof_y, length) * HOUSE_SCALE, yaw)
	var frame := Transform3D(Basis(Vector3.UP, yaw).scaled_local(HOUSE_SCALE), center)
	_add_shape(body, Vector3(0, base_y * 0.5, 0) * HOUSE_SCALE, Vector3(width + 0.35, base_y, length + 0.35) * HOUSE_SCALE)
	_at(frame, "stone_light", Vector3(0, base_y * 0.5, 0), 0, Vector3(width, base_y, length))
	for face in range(4):
		var side := face % 2 != 0
		var wall_width := length if side else width
		var wall_depth := width if side else length
		var count := depth if side else columns
		var face_yaw := float(face) * PI * 0.5
		var wall := frame * Transform3D(Basis(Vector3.UP, face_yaw), Vector3.ZERO)
		for i in range(count):
			var x := -wall_width * 0.5 + float(i) * 2.0 + 1.0
			for level in range(floors):
				var pos := Vector3(x, base_y + float(level) * 3.0, wall_depth * 0.5)
				var wall_kind := "stone" if stone and level == 0 else "plaster"
				var is_door := face == 0 and level == 0 and is_equal_approx(x, door_x)
				var is_window := i > 0 or face == 0 or level > 0
				if is_door:
					_at(wall, wall_kind, pos + Vector3(0, 1.5, 0), 0, Vector3(2, 3, 0.3))
					_at(wall, "wood", pos + Vector3(0, 1.5, 0.18), 0, Vector3(1.5, 2.7, 0.12))
					_at(wall, "iron", pos + Vector3(0.56, 1.4, 0.27), 0, Vector3(0.1, 0.1, 0.1))
				elif is_window:
					_at(wall, "glass", pos + Vector3(0, 1.6, 0.02), 0, Vector3(1.5, 1.2, 0.12))
					_at(wall, "wood", pos + Vector3(0, 1.6, 0.10), 0, Vector3(1.72, 0.12, 0.12))
					_at(wall, "wood", pos + Vector3(0, 1.6, 0.10), 0, Vector3(0.12, 1.42, 0.12))
					if (i + style + level) % 3 == 0:
						_at(wall, "wood", pos + Vector3(0, 1.6, 0.10), 0, Vector3(1.5, 0.08, 0.12))
				else:
					_at(wall, wall_kind, pos + Vector3(0, 1.5, 0), 0, Vector3(2, 3, 0.3))
			if floors == 2 and face == 0 and i > 0 and i < count - 1:
				_at(wall, "wood", Vector3(x, base_y + 3.0, length * 0.5 + 0.45), 0, Vector3(1.8, 0.12, 0.9))
				_at(wall, "iron", Vector3(x, base_y + 3.5, length * 0.5 + 0.85), 0, Vector3(1.8, 0.08, 0.08))
			if i == count - 1 and (face == 0 or face == 1):
				_at(wall, "leaf", Vector3(x + 0.35, base_y + 2.5, wall_depth * 0.5 + 0.18), 0, Vector3(0.5, 1.2, 0.18), false)
		_at(wall, "stone" if stone else "wood",
			Vector3(wall_width * 0.5, base_y + float(floors) * 1.5, wall_depth * 0.5), 0,
			Vector3(0.35, float(floors) * 3.0, 0.35))
	_at(frame, "gable", Vector3(0, roof_y, 0), 0, Vector3(width + 0.9, 2.0, length + 0.9))
	_at(frame, "roof", Vector3(0, roof_y + 2.05, 0), 0, Vector3(0.36, 0.34, length + 1.0))
	_at(frame, "brick", Vector3(width * 0.24, roof_y + 1.35, -length * 0.31), 0, Vector3(0.9, 1.9, 0.9))
	if floors == 2:
		_at(frame, "gable", Vector3(width * 0.29, roof_y + 1.3, 1.18), 0, Vector3(2.2, 1.3, 2.4))
	if style % 2 == 0:
		_at(frame, "wood", Vector3(door_x, base_y + 2.65, length * 0.5), 0, Vector3(2.2, 0.16, 1.1))
	_at(frame, "stone_light", Vector3(door_x, base_y * 0.25, length * 0.5 + 0.74), 0, Vector3(2.0, base_y * 0.5, 1.4))
	return body

func _shop_sign(building: Node3D, caption: String, position_on_wall: Vector3) -> void:
	var scaled_pos := position_on_wall * HOUSE_SCALE
	_box_mesh(building, scaled_pos, Vector3(1.65, 0.43, 0.12) * HOUSE_SCALE, _mat_kind("wood"))
	var label := Label3D.new()
	label.text = caption
	label.font_size = 28
	label.pixel_size = 0.015
	label.modulate = Color(0.93, 0.87, 0.75)
	label.outline_size = 3
	label.position = scaled_pos + Vector3(0, 0, 0.068 * HOUSE_SCALE.z)
	building.add_child(label)

func _build_gate(center: Vector3) -> void:
	var frame := Transform3D(Basis.from_scale(GATE_SCALE), center)
	for side in [-1.0, 1.0]:
		var tower := center + Vector3(side * GATE_TOWER_OFFSET, 0, 0)
		_solid("GateTower", tower, Vector3(4, 9, 4) * GATE_SCALE)
		_at(frame, "stone", Vector3(side * GATE_TOWER_OFFSET, 4.5, 0), 0, Vector3(4, 9, 4))
		for face in range(4):
			var yaw := float(face) * PI * 0.5
			var wall := Transform3D(Basis(Vector3.UP, yaw).scaled_local(GATE_SCALE), tower)
			for x in [-1.0, 1.0]:
				_at(wall, "stone", Vector3(x, 1.5, 2), 0, Vector3(2, 3, 0.3))
				_at(wall, "stone", Vector3(x, 4.5, 2), 0, Vector3(2, 3, 0.3))
				_at(wall, "glass", Vector3(x, 7.5, 2), 0, Vector3(1.1, 1.1, 0.12))
			_at(wall, "stone_light", Vector3(2, 4.5, 2), 0, Vector3(0.35, 9, 0.35))
		_at(frame, "cone_roof", Vector3(side * GATE_TOWER_OFFSET, 9.2, 0), 0, Vector3(5.2, 2.7, 5.2))
		_lantern(center + Vector3(side * 3.75, 0, 3.2))
	for z in [-0.58, 0.58]:
		var yaw := 0.0 if z > 0 else PI
		_at(frame, "stone", Vector3(0, 4.13, z), yaw, Vector3(7.3, 1.9, 0.5))
	_at(frame, "gable", Vector3(0, 5.45, 0), 0, Vector3(7.4, 1.8, 2.3))
	# The portcullis closes the wall opening behind the portal effect.
	var rear_z := float(WALKABLE_AREA.position.y)
	_solid("NorthPortcullis", Vector3(center.x, 0, rear_z), Vector3(7.2, 4.15, 0.4))
	for x in [-2.625, -0.875, 0.875, 2.625]:
		_place("iron", Vector3(center.x + x, 2.0, rear_z), 0, Vector3(0.22, 4.0, 0.22))
	_pave(Vector2(center.x, center.z + 0.5), Vector2(7, 3), "tile_brick", 0.045)

func decorate_portal(portal: Area3D, caption: String, tint: Color) -> void:
	var collision := portal.get_node("CollisionShape3D") as CollisionShape3D
	var shape := collision.shape.duplicate() as BoxShape3D
	shape.size *= GATE_SCALE
	collision.shape = shape
	collision.position *= GATE_SCALE
	var veil := QuadMesh.new()
	veil.size = Vector2(4.35, 3.9 * GATE_SCALE.y)
	var effect := ShaderMaterial.new()
	effect.shader = preload("res://scenes/stages/village_portal.gdshader")
	effect.set_shader_parameter("tint", tint)
	_mesh(portal, veil, Vector3(0, 2 * GATE_SCALE.y, 0), effect, false)
	var label := Label3D.new()
	label.text = caption
	label.font_size = 30
	label.pixel_size = 0.012
	label.modulate = Color(0.94, 0.89, 0.81)
	label.outline_modulate = Color(0.12, 0.08, 0.05)
	label.outline_size = 5
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0, 2.9 * GATE_SCALE.y, 0)
	portal.add_child(label)

func _build_plaza() -> void:
	_bench(Vector3(-8.9, 0, -2.7), PI * 0.5)
	_bench(Vector3(7.8, 0, 5.6), PI)
	_bench(Vector3(-8.9, 0, 3.3), PI * 0.5)
	var board := _solid("NoticeBoard", Vector3(7.5, 0, -4.4), Vector3(2.4, 2.4, 0.48) * FURNITURE_SCALE)
	destinations["quest"] = board
	var sign := _scaled_detail(board, Vector3.ZERO, FURNITURE_SCALE)
	var wood := _mat_kind("wood")
	for x in [-1.0, 1.0]:
		_box_mesh(sign, Vector3(x, 1.12, 0), Vector3(0.14, 2.24, 0.14), wood)
	_box_mesh(sign, Vector3(0, 1.57, 0.02), Vector3(2.17, 1.16, 0.18), wood)
	var paper := _mat_kind("paper")
	for i in range(3):
		var note := _box_mesh(sign, Vector3(-0.66 + i * 0.65, 1.59, 0.125), Vector3(0.36, 0.61, 0.018), paper)
		note.rotation.z = _rng.randf_range(-0.13, 0.13)
		for row in range(4):
			_box_mesh(note, Vector3(0, 0.15 - row * 0.085, 0.010), Vector3(0.23, 0.019, 0.009), wood)
	_at(Transform3D(Basis.from_scale(FURNITURE_SCALE), board.position),
		"gable", Vector3(0, 2.14, -0.28), 0, Vector3(2.6, 0.8, 1.0))

func _build_street_details() -> void:
	for p: Vector2 in [Vector2(-9.8, 6.5), Vector2(9.8, 6.5), Vector2(-9.8, -6.5), Vector2(10, -6.5),
		Vector2(4.8, 13), Vector2(-4.8, 13), Vector2(-4.9, -19), Vector2(4.9, -19), Vector2(12, 17)]:
		_lantern(Vector3(p.x, 0, p.y))
	for p: Vector2 in [Vector2(-11.2, -8.5), Vector2(11.2, -8.5), Vector2(-6.8, 10.1), Vector2(7.2, 8.7),
		Vector2(-8, -23), Vector2(8, -23), Vector2(-10.1, 24.7), Vector2(12, 22)]:
		_planter(Vector3(p.x, 0, p.y))
	_supply_corner(Vector3(-15, 0, -8.5), -0.22)
	_supply_corner(Vector3(14.8, 0, 5.1), 0.48)
	_supply_corner(Vector3(14.6, 0, 20.0), -0.4)
	_market_stall(Vector3(-8.3, 0, -11.7), 0.14)
	_market_stall(Vector3(8.5, 0, -11.7), -0.22)
	_wagon(Vector3(-25, 0, -6), 0.5)
	_wagon(Vector3(26, 0, 8), 2.4)
	_wagon(Vector3(-20, 0, 17.1), PI * 0.5)
	for x in [-1.0, 1.0]:
		for z in [-24.0, -22.0, 20.0, 22.0, 24.0, 26.0]:
			_place("wood", Vector3(x * 6.0, 0.5, z), PI * 0.5, Vector3(1.4, 1.0, 0.14))
			_place("wood", Vector3(x * 6.0 - 0.55, 0.5, z), PI * 0.5, Vector3(0.14, 1.0, 0.14))
		_solid("StreetFence", Vector3(x * 6.0, 0, -23), Vector3(0.16, 0.8, 4.0))
		_solid("StreetFence", Vector3(x * 6.0, 0, 23), Vector3(0.16, 0.8, 8.0))
		for z in [-12.0, -10.0, 8.3, 10.3]:
			_place("stone_light", Vector3(x * 11.5, 0.4, z), PI * 0.5, Vector3(1.6, 0.8, 0.2))
	for i in range(42):
		var side := -1.0 if i % 2 == 0 else 1.0
		var p := Vector3(side * _rng.randf_range(28.4, 32.2), 0.035, _rng.randf_range(-36.0, 28.0))
		var n := _rng.randf_range(0.6, 1.8)
		_place("brick", p, _rng.randf_range(0, TAU), Vector3.ONE * n, false)

func _market_stall(pos: Vector3, yaw: float) -> void:
	var frame := Transform3D(Basis(Vector3.UP, yaw).scaled_local(FURNITURE_SCALE), pos)
	var stall_body := _solid("MarketStall", pos, Vector3(3.7, 2.3, 1.6) * FURNITURE_SCALE, yaw)
	var stall := _scaled_detail(stall_body, Vector3.ZERO, FURNITURE_SCALE)
	var wood := _mat_kind("wood")
	for side in [-1.0, 1.0]:
		_box_mesh(stall, Vector3(side * 1.68, 1.15, -0.58), Vector3(0.16, 2.3, 0.16), wood)
		_box_mesh(stall, Vector3(side * 1.68, 1.20, 0.66), Vector3(0.14, 2.4, 0.14), wood)
		_crate(frame, Vector3(side * 1.06, 0, 0.22), 0.91)
	_box_mesh(stall, Vector3(0, 0.98, 0.25), Vector3(3.30, 0.14, 1.02), _mat_kind("wood_light"))
	_at(frame, "gable", Vector3(0, 2.38, -0.05), 0, Vector3(3.9, 0.8, 2.1))
	_at(frame, "roof", Vector3(0, 2.82, -0.05), 0, Vector3(0.3, 0.18, 2.2))
	_box_mesh(stall, Vector3(0, 0.90, 0.78), Vector3(1.02, 0.46, 0.028), _mat_kind("cloth"))

func _crate(frame: Transform3D, pos: Vector3, s: float) -> void:
	_at(frame, "wood_light", pos + Vector3(0, 0.5 * s, 0), 0, Vector3(s, s, s))
	_at(frame, "wood", pos + Vector3(0, 0.08 * s, 0.51 * s), 0, Vector3(s, 0.09 * s, 0.06 * s))
	_at(frame, "wood", pos + Vector3(0, 0.92 * s, 0.51 * s), 0, Vector3(s, 0.09 * s, 0.06 * s))

func _build_boundary(gate_x: float) -> void:
	var min_edge := Vector2(WALKABLE_AREA.position)
	var max_edge := Vector2(WALKABLE_AREA.end - Vector2i.ONE)
	var center := (min_edge + max_edge) * 0.5
	var span := max_edge - min_edge
	_edge_run("WestWall", Vector3(min_edge.x, 0, center.y), span.y + WALL_THICKNESS, PI * 0.5, SIDE_WALL_HEIGHT)
	_edge_run("EastWall", Vector3(max_edge.x, 0, center.y), span.y + WALL_THICKNESS, -PI * 0.5, SIDE_WALL_HEIGHT)
	_edge_run("SouthWall", Vector3(center.x, 0, max_edge.y), span.x, PI, 0.8)
	var west_join := gate_x - GATE_TOWER_OFFSET - 0.75
	var east_join := gate_x + GATE_TOWER_OFFSET + 0.75
	_edge_run("NorthWestWall", Vector3((min_edge.x + west_join) * 0.5, 0, min_edge.y),
		west_join - min_edge.x, 0, NORTH_WALL_HEIGHT)
	_edge_run("NorthEastWall", Vector3((max_edge.x + east_join) * 0.5, 0, min_edge.y),
		max_edge.x - east_join, 0, NORTH_WALL_HEIGHT)

func _edge_run(node_name: String, point: Vector3, span: float, yaw: float, height: float) -> void:
	_solid(node_name, point, Vector3(span, height, WALL_THICKNESS), yaw)
	var frame := Transform3D(Basis(Vector3.UP, yaw), point)
	var pieces := maxi(1, roundi(span / 2.0))
	var width := span / float(pieces)
	var layers := ceili(height / 2.5)
	var course := height / layers
	for i in range(pieces):
		var x := -span * 0.5 + width * (float(i) + 0.5)
		for level in range(layers):
			_at(frame, "stone", Vector3(x, course * float(level) + course * 0.5, 0),
				0, Vector3(width, course, WALL_THICKNESS))
		_at(frame, "brick", Vector3(x, height + 0.06, 0), 0, Vector3(width, 0.12, WALL_THICKNESS + 0.24))
		if i % 5 == 2:
			_at(frame, "leaf", Vector3(x, height * 0.58, WALL_THICKNESS * 0.5 + 0.08),
				0, Vector3(0.7, minf(height * 0.65, 1.65), 0.18), false)

func _planter(pos: Vector3) -> void:
	_solid("Planter", pos, Vector3(2.1, 0.32, 1.4))
	_box_mesh(self, pos + Vector3(0, 0.17, 0), Vector3(2.04, 0.22, 1.36), _mat_kind("soil"))
	_place("wood", pos + Vector3(0, 0.075, -0.69), 0, Vector3(2.1, 0.22, 0.12))
	_place("wood", pos + Vector3(0, 0.075, 0.69), 0, Vector3(2.1, 0.22, 0.12))
	for x in [-0.5, 0.48]:
		_place("leaf", pos + Vector3(x, 0.44, 0.17), 0, Vector3(0.52, 0.56, 0.42), false)
		_place("leaf", pos + Vector3(x, 0.72, 0.11), 0, Vector3(0.36, 0.42, 0.30), false)
		_place("iron", pos + Vector3(x, 0.16, -0.67), 0, Vector3(0.08, 0.32, 0.08))

func _wagon(pos: Vector3, yaw: float) -> void:
	var frame := Transform3D(Basis(Vector3.UP, yaw).scaled_local(FURNITURE_SCALE), pos)
	_at(frame, "wood_light", Vector3(0, 0.72, 0), 0, Vector3(1.9, 0.9, 3.6))
	_at(frame, "wood", Vector3(0, 1.25, 0), 0, Vector3(2.0, 0.12, 3.8))
	for x in [-0.95, 0.95]:
		_at(frame, "iron", Vector3(x, 0.42, 1.1), 0, Vector3(0.14, 0.84, 0.14))
		_at(frame, "iron", Vector3(x, 0.42, -1.1), 0, Vector3(0.14, 0.84, 0.14))
	var center_offset := Basis(Vector3.UP, yaw) * (Vector3.FORWARD * FURNITURE_SCALE)
	_solid("Wagon", pos + center_offset, Vector3(1.9, 1.55, 3.85) * FURNITURE_SCALE, yaw)

func _supply_corner(pos: Vector3, yaw: float) -> void:
	var frame := Transform3D(Basis(Vector3.UP, yaw), pos)
	_crate(frame, Vector3(-0.62, 0, 0), 1.0)
	_crate(frame, Vector3(0.63, 0, -0.14), 0.84)
	_crate(frame, Vector3(-0.62, 1.06, 0), 0.73)
	_solid("SupplyCrates", pos, Vector3(2.35, 1.15, 1.25), yaw)

func _lantern(pos: Vector3) -> void:
	var lantern := _scaled_detail(self, pos, LANTERN_SCALE)
	var iron := _mat_kind("iron")
	var glass := _mat_kind("glass_warm")
	_place("stone", pos + Vector3(0, 0.12, 0) * LANTERN_SCALE, 0, LANTERN_SCALE * 1.25)
	_round_mesh(lantern, Vector3(0, 1.22, 0), 0.06, 0.09, 2.35, iron)
	_box_mesh(lantern, Vector3(0, 2.53, 0), Vector3(0.34, 0.36, 0.34), glass, false)
	_round_mesh(lantern, Vector3(0, 2.80, 0), 0.07, 0.30, 0.22, iron, 4).rotation.y = PI * 0.25
	_box_mesh(lantern, Vector3(0, 2.31, 0), Vector3(0.42, 0.10, 0.42), iron)

func _bench(pos: Vector3, yaw: float) -> void:
	var body := _solid("Bench", pos, Vector3(2.5, 0.94, 0.78) * FURNITURE_SCALE, yaw)
	var bench := _scaled_detail(body, Vector3.ZERO, FURNITURE_SCALE)
	var wood := _mat_kind("wood")
	_box_mesh(bench, Vector3(0, 0.53, 0), Vector3(2.5, 0.13, 0.73), wood)
	_box_mesh(bench, Vector3(0, 0.93, -0.31), Vector3(2.5, 0.42, 0.13), wood)
	for x in [-0.94, 0.94]:
		_box_mesh(bench, Vector3(x, 0.25, 0), Vector3(0.17, 0.5, 0.57), wood)

func _scaled_detail(parent: Node3D, pos: Vector3, size: Vector3) -> Node3D:
	var detail := Node3D.new()
	detail.position = pos
	detail.scale = size
	parent.add_child(detail)
	return detail

func _solid(node_name: String, pos: Vector3, size: Vector3, yaw: float = 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.rotation.y = yaw
	body.collision_layer = 32
	body.collision_mask = 1
	_add_shape(body, Vector3(0, size.y * 0.5, 0), size)
	add_child(body, true)
	if preview_only:
		return body
	var footprint := body.transform * AABB(-size * 0.5, size) # only X/Z are used for routing
	_obstacles.append(Rect2(Vector2(footprint.position.x, footprint.position.z), Vector2(footprint.size.x, footprint.size.z)))
	return body

func _add_shape(body: StaticBody3D, pos: Vector3, size: Vector3) -> void:
	if preview_only:
		return
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = pos
	body.add_child(collider)

func _build_walk_grid() -> void:
	_walk_grid.region = WALKABLE_AREA
	_walk_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_walk_grid.update()
	for obstacle in _obstacles:
		var padded := obstacle.grow(CLEARANCE)
		for z in range(ceili(padded.position.y), floori(padded.end.y) + 1):
			for x in range(ceili(padded.position.x), floori(padded.end.x) + 1):
				if _walk_grid.is_in_bounds(x, z):
					_walk_grid.set_point_solid(Vector2i(x, z))

func walking_path(from: Vector3, to: Vector3, occupied: PackedVector2Array = PackedVector2Array()) -> Array[Vector3]:
	# NPCs move independently of static scenery. Mark their current cells only
	# while building this route, so future routes still use the same base grid.
	var temporary_blocks: Array[Vector2i] = []
	for point in occupied:
		for z in range(ceili(point.y - 0.9), floori(point.y + 0.9) + 1):
			for x in range(ceili(point.x - 0.9), floori(point.x + 0.9) + 1):
				var cell := Vector2i(x, z)
				if WALKABLE_AREA.has_point(cell) and not _walk_grid.is_point_solid(cell):
					_walk_grid.set_point_solid(cell)
					temporary_blocks.append(cell)
	var start := _nearest_open_cell(from)
	var finish := _nearest_open_cell(to)
	var path: Array[Vector3] = []
	if WALKABLE_AREA.has_point(start) and WALKABLE_AREA.has_point(finish):
		for point in _walk_grid.get_point_path(start, finish):
			path.append(Vector3(point.x, from.y, point.y))
	for cell in temporary_blocks:
		_walk_grid.set_point_solid(cell, false)
	return path

func _nearest_open_cell(pos: Vector3) -> Vector2i:
	var cell := Vector2i(roundi(pos.x), roundi(pos.z))
	var best := WALKABLE_AREA.end
	var distance := INF
	for z in range(cell.y - 2, cell.y + 3):
		for x in range(cell.x - 2, cell.x + 3):
			var id := Vector2i(x, z)
			if not WALKABLE_AREA.has_point(id) or _walk_grid.is_point_solid(id):
				continue
			var gap := Vector2(pos.x, pos.z).distance_squared_to(Vector2(id))
			if gap < distance:
				distance = gap
				best = id
	return best

func _mat_kind(kind: String) -> Material:
	if _materials.has(kind):
		return _materials[kind]
	var color := Color(0.55, 0.53, 0.49)
	var roughness := 0.88
	var metallic := 0.0
	var emission := Color(0, 0, 0)
	match kind:
		"stone":
			color = Color(0.56, 0.53, 0.48)
		"stone_light", "tile":
			color = Color(0.68, 0.65, 0.59)
		"plaster":
			color = Color(0.82, 0.76, 0.64)
		"brick", "tile_brick":
			color = Color(0.54, 0.30, 0.23)
		"brick_red", "tile_red":
			color = Color(0.63, 0.32, 0.24)
		"wood":
			color = Color(0.33, 0.21, 0.13)
		"wood_light":
			color = Color(0.53, 0.37, 0.22)
		"roof", "cone_roof", "gable":
			color = Color(0.46, 0.19, 0.16)
		"glass":
			color = Color(0.49, 0.67, 0.78)
			roughness = 0.25
		"glass_warm":
			color = Color(1.0, 0.68, 0.29)
			roughness = 0.45
			emission = Color(1.0, 0.54, 0.19)
		"iron":
			color = Color(0.19, 0.15, 0.11)
			roughness = 0.65
			metallic = 0.35
		"soil":
			color = Color(0.15, 0.24, 0.09)
		"leaf":
			color = Color(0.20, 0.36, 0.14)
		"paper":
			color = Color(0.88, 0.74, 0.51)
		"cloth":
			color = Color(0.45, 0.16, 0.10)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	if emission != Color(0, 0, 0):
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = 0.9
	if kind == "gable":
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials[kind] = mat
	return mat

func _material(color: Color, roughness: float = 0.87) -> Material:
	var key := "custom/%s/%.2f" % [color.to_html(false), roughness]
	if _materials.has(key):
		return _materials[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	_materials[key] = mat
	return mat

func _unit_mesh(kind: String) -> Mesh:
	var key := "unit/" + kind
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var mesh: Mesh
	if kind == "cone_roof":
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.5
		cone.height = 1.0
		cone.radial_segments = 8
		mesh = cone
	elif kind == "gable":
		mesh = _gable_mesh()
	else:
		var box := BoxMesh.new()
		box.size = Vector3.ONE
		mesh = box
	_mesh_cache[key] = mesh
	return mesh

func _gable_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := Vector3(-0.5, 0.0, 0.5)
	var b := Vector3(0.5, 0.0, 0.5)
	var c := Vector3(0.5, 0.0, -0.5)
	var d := Vector3(-0.5, 0.0, -0.5)
	var p := Vector3(0.0, 0.5, 0.5)
	var q := Vector3(0.0, 0.5, -0.5)
	_triangle(st, a, b, p)
	_triangle(st, c, d, q)
	_quad(st, d, a, p, q)
	_quad(st, b, c, q, p)
	st.generate_normals()
	return st.commit()

func _triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_triangle(st, a, b, c)
	_triangle(st, a, c, d)

func _box_mesh(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, shadow: bool = true) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	return _mesh(parent, box, pos, mat, shadow)

func _round_mesh(parent: Node3D, pos: Vector3, top: float, bottom: float, height: float, mat: Material, segments: int = 24) -> MeshInstance3D:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = top
	cylinder.bottom_radius = bottom
	cylinder.height = height
	cylinder.radial_segments = segments
	cylinder.rings = 1
	return _mesh(parent, cylinder, pos, mat)

func _mesh(parent: Node3D, model: Mesh, pos: Vector3, mat: Material, shadow: bool = true) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.mesh = model
	visual.position = pos
	visual.material_override = mat
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(visual)
	return visual

func _place(kind: String, pos: Vector3, yaw: float = 0.0, size: Vector3 = Vector3.ONE, shadow: bool = true) -> void:
	_at(Transform3D.IDENTITY, kind, pos, yaw, size, shadow)

func _at(parent: Transform3D, kind: String, pos: Vector3, yaw: float = 0.0, size: Vector3 = Vector3.ONE, shadow: bool = true) -> void:
	var basis := Basis(Vector3.UP, yaw).scaled_local(size)
	_queue_mesh(kind, parent * Transform3D(basis, pos), shadow)

func _queue_mesh(kind: String, placement: Transform3D, shadow: bool) -> void:
	# Local batches preserve frustum culling while reusing repeated walls, tiles and props.
	var block := Vector2i(floori(placement.origin.x / 16.0), floori(placement.origin.z / 16.0))
	var key := "%s/%s/%s" % [kind, block, shadow]
	if not _batches.has(key):
		_batches[key] = [kind, shadow, []]
	_batches[key][2].append(placement)

func _flush_batches(spread_over_frames: bool) -> void:
	var frame_start := Time.get_ticks_usec()
	for batch in _batches.values():
		var kind: String = batch[0]
		var transforms: Array = batch[2]
		var model := _unit_mesh(kind)
		var item: GeometryInstance3D
		if transforms.size() == 1:
			var single := MeshInstance3D.new()
			single.mesh = model
			single.transform = transforms[0]
			item = single
		else:
			var instances := MultiMesh.new()
			instances.transform_format = MultiMesh.TRANSFORM_3D
			instances.mesh = model
			instances.instance_count = transforms.size()
			for i in range(transforms.size()):
				instances.set_instance_transform(i, transforms[i])
			var multi := MultiMeshInstance3D.new()
			multi.multimesh = instances
			item = multi
		item.material_override = _mat_kind(kind)
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if batch[1] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(item)
		if spread_over_frames and Time.get_ticks_usec() - frame_start >= 8000:
			await get_tree().process_frame
			frame_start = Time.get_ticks_usec()
	_batches.clear()
