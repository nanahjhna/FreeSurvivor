class_name UiArtSlot
extends Control
## Native placeholder art drawn with Godot. Keep this control's bounds when replacing it with commissioned art.

@export_enum("grassland", "forest", "crypt", "item", "skill", "weapon", "armor", "accessory", "boots") var art_kind := "item"
@export var asset_name := "아이템 삽화"
@export var output_width := 512
@export var output_height := 512
@export var show_spec := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
	tooltip_text = "%s · %d×%d" % [asset_name, output_width, output_height]

func configure(kind: String, label: String, width: int, height: int, show_label: bool = false) -> void:
	art_kind = kind
	asset_name = label
	output_width = width
	output_height = height
	show_spec = show_label
	tooltip_text = "%s · %d×%d" % [asset_name, output_width, output_height]
	queue_redraw()

func _draw() -> void:
	if size.x <= 1.0 or size.y <= 1.0:
		return
	var bounds := Rect2(Vector2.ZERO, size)
	var base := Color("#29241e")
	var edge := Color("#76604b")
	match art_kind:
		"grassland":
			base = Color("#354136")
			edge = Color("#b38a52")
		"forest":
			base = Color("#202f2d")
			edge = Color("#718b6c")
		"crypt":
			base = Color("#302a32")
			edge = Color("#9a7464")
		"item", "weapon", "armor", "accessory", "boots":
			base = Color("#29241e")
		"skill":
			base = Color("#2b2633")
	draw_rect(bounds, base, true)
	draw_rect(bounds.grow(-1.0), edge, false, 2.0)
	if art_kind in ["grassland", "forest", "crypt"]:
		_draw_landscape()
	else:
		_draw_item_glyph()
	if show_spec and size.x > 150 and size.y > 90:
		var font := ThemeDB.fallback_font
		if font:
			var caption := "%s  ·  %d×%d" % [asset_name, output_width, output_height]
			draw_string(font, Vector2(8, size.y - 10), caption, HORIZONTAL_ALIGNMENT_CENTER, size.x - 16, 13, Color("#f1e7d5"))

func _draw_landscape() -> void:
	var w := size.x
	var h := size.y
	var sky := Color("#59636a")
	var land := Color("#586044")
	if art_kind == "grassland":
		sky = Color("#6e8a93")
		land = Color("#77754c")
	elif art_kind == "forest":
		sky = Color("#344746")
		land = Color("#3d5740")
	elif art_kind == "crypt":
		sky = Color("#3c343d")
		land = Color("#484047")
	draw_rect(Rect2(2, 2, w - 4, h * 0.58), sky, true)
	draw_circle(Vector2(w * 0.78, h * 0.23), minf(w, h) * 0.075, Color("#d2ad72", 0.82))
	var far_hills := PackedVector2Array([
		Vector2(0, h * 0.57), Vector2(w * 0.18, h * 0.35), Vector2(w * 0.39, h * 0.57),
		Vector2(w * 0.61, h * 0.32), Vector2(w * 0.82, h * 0.57), Vector2(w, h * 0.42), Vector2(w, h * 0.66)
	])
	draw_colored_polygon(far_hills, land.lightened(0.12))
	draw_rect(Rect2(2, h * 0.57, w - 4, h * 0.40), land, true)
	var path := PackedVector2Array([
		Vector2(w * 0.43, h * 0.56), Vector2(w * 0.59, h * 0.56),
		Vector2(w * 0.87, h * 0.98), Vector2(w * 0.13, h * 0.98)
	])
	draw_colored_polygon(path, Color("#b49b73", 0.72))
	if art_kind == "forest":
		for x in [0.12, 0.26, 0.76, 0.90]:
			var trunk_x := w * x
			draw_rect(Rect2(trunk_x - w * 0.018, h * 0.28, w * 0.036, h * 0.40), Color("#382a20"), true)
			draw_circle(Vector2(trunk_x, h * 0.32), minf(w, h) * 0.12, Color("#41583f"))
	elif art_kind == "crypt":
		var gate := Rect2(w * 0.40, h * 0.28, w * 0.20, h * 0.34)
		draw_rect(gate, Color("#241d24"), true)
		draw_rect(gate, Color("#bc7352"), false, 2.0)
		for index in range(4):
			var x := gate.position.x + 7 + float(index) * (gate.size.x - 14) / 3.0
			draw_line(Vector2(x, gate.position.y + 3), Vector2(x, gate.end.y - 3), Color("#bc9a6f"), 2.0)

func _draw_item_glyph() -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.22
	var tint := Color("#ddc69f")
	match art_kind:
		"skill":
			tint = Color("#d2a9ef")
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(0, -radius), center + Vector2(radius * 0.22, -radius * 0.22),
				center + Vector2(radius, 0), center + Vector2(radius * 0.22, radius * 0.22),
				center + Vector2(0, radius), center + Vector2(-radius * 0.22, radius * 0.22),
				center + Vector2(-radius, 0), center + Vector2(-radius * 0.22, -radius * 0.22)
			]), tint)
		"weapon":
			draw_line(center + Vector2(-radius * 0.55, radius * 0.62), center + Vector2(radius * 0.54, -radius * 0.62), tint, 3.0)
			draw_line(center + Vector2(-radius * 0.76, radius * 0.35), center + Vector2(-radius * 0.34, radius * 0.78), tint, 3.0)
		"armor":
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(0, -radius), center + Vector2(radius * 0.72, -radius * 0.65),
				center + Vector2(radius * 0.58, radius * 0.30), center + Vector2(0, radius),
				center + Vector2(-radius * 0.58, radius * 0.30), center + Vector2(-radius * 0.72, -radius * 0.65)
			]), tint)
		"accessory":
			draw_arc(center, radius * 0.70, 0, TAU, 28, tint, 3.0)
			draw_circle(center + Vector2(0, -radius * 0.72), radius * 0.22, Color("#e7c47a"))
		"boots":
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(-radius * 0.5, -radius), center + Vector2(radius * 0.12, -radius),
				center + Vector2(radius * 0.18, radius * 0.38), center + Vector2(radius * 0.72, radius * 0.52),
				center + Vector2(radius * 0.72, radius * 0.82), center + Vector2(-radius * 0.48, radius * 0.82)
			]), tint)
		_:
			draw_circle(center, radius, Color(tint.r, tint.g, tint.b, 0.12))
			draw_arc(center, radius, 0, TAU, 32, tint, 2.0)
			draw_line(center + Vector2(0, -radius * 0.72), center + Vector2(0, radius * 0.72), tint, 2.0)
			draw_line(center + Vector2(-radius * 0.72, 0), center + Vector2(radius * 0.72, 0), tint, 2.0)
