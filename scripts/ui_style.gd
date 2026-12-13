class_name UiStyle
extends RefCounted
## Shared visual system for the game's post-apocalyptic interface.

## Shared screen backdrop: a soft charcoal/light-black that keeps ivory text readable.
const ASPHALT := Color("#111418")
const TEXT_SURFACE := Color("#20262de8")
const TEXT_SURFACE_DARK := Color("#151a20eb")
const INK := TEXT_SURFACE
const INK_SOFT := Color("#252c33")
const STEEL := Color("#82909b")
const STEEL_DARK := Color("#52606b")
const RUST := Color("#667580")
const SELECTED := Color("#3a4853")
const WOOD := Color("#20262d")
const PAPER := Color("#f4f7f8")
const PAPER_EDGE := Color("#82909b")
const PAPER_INK := Color("#111418")
const CTA := Color("#f0b84b")
const CTA_EDGE := Color("#fff2c4")
const DANGER := Color("#4b2027")
const DANGER_EDGE := Color("#e95c62")
const EVENT := Color("#b9f3ff")
const SCRIM := Color(0.02, 0.025, 0.03, 0.82)
const GOLD := Color("#e0a943")
const GOLD_BRIGHT := Color("#ffd477")
const IVORY := Color("#f4f7f8")
const MUTED := Color("#9eabb4")
const AMBER := Color("#f0b84b")
const ATTACK := Color("#ff9a75")
const DEFENSE := Color("#9bd4ff")
const RECOVERY := Color("#77e0a0")
const UI_TEXT_SCALE := 1.3

# Optional image slots remain disabled; the original code-drawn UI is used.
const FANTASY_PANEL_TEXTURE: Texture2D = null
const FANTASY_BUTTON_TEXTURE: Texture2D = null
const FANTASY_HUD_TEXTURE: Texture2D = null
const FANTASY_MODAL_TEXTURE: Texture2D = null

const ICON_PATHS := {
	"person": "M12 11a4 4 0 1 0 0-8a4 4 0 0 0 0 8m0 2c-5 0-9 3-9 7v1h18v-1c0-4-4-7-9-7",
	"sword": "M21 2l-2 6L9 18l-3-3L16 5zM3 12l9 9l-2 2l-3-3l-3 3l-3-3l3-3l-3-3z",
	"armor": "M8 3l-5 2l-2 6l5 2l1-3v11h10V10l1 3l5-2l-2-6l-5-2c-1 4-7 4-8 0",
	"shield": "M12 2l9 4v6c0 5-5 9-9 11c-4-2-9-6-9-11V6zm0 3L6 7v5c0 3 3 6 6 8c3-2 6-5 6-8V7z",
	"ring": "M7 3h10l3 4l-4 4h-8L4 7zm5 8a6.5 6.5 0 1 1 0 13a6.5 6.5 0 0 1 0-13m0 3a3.5 3.5 0 1 0 0 7a3.5 3.5 0 0 0 0-7",
	"boots": "M10 2h9v12l2 2v5H3v-4l7-4zm2 2v2h5V4z",
	"skill": "M12 0l3 8l8 4l-8 3l-3 9l-3-9l-8-3l8-4z",
	"speed": "M13 1L3 14h7l-1 9l12-13h-8z",
	"heal": "M8 2h8v6h6v8h-6v6H8v-6H2V8h6z",
	"compass": "M12 1a11 11 0 1 0 0 22a11 11 0 0 0 0-22m0 2a9 9 0 1 1 0 18a9 9 0 0 1 0-18m5 4l-3 7l-7 3l3-7z",
	"gate": "M1 6l4-4l4 4H7v6l5-4l5 4V6h-2l4-4l4 4h-2v15h-7v-5a2 2 0 0 0-4 0v5H3V6z",
	"bed": "M2 4h2v8h2V8h5a3 3 0 0 1 3 3v1h1V9h4a3 3 0 0 1 3 3v8h-2v-3H4v3H2z",
	"quest": "M5 2h14v16h-8l-4 4v-4H5zm3 4v2h8V6zm0 4v2h8v-2zm0 4v2h5v-2z",
	"play": "M5 3l16 9L5 21z",
	"restart": "M20 2v7h-7l2.6-2.6A7 7 0 1 0 19 14h3a10 10 0 1 1-4.2-9.8z",
	"home": "M12 2l11 9h-3v10h-6v-6h-4v6H4V11H1z",
	"back": "M15.5 3.5L7 12l8.5 8.5l2-2L11 12l6.5-6.5z",
	"settings": "M10 1h4l1 4l3-1l3 3l-2 3l4 1v4l-4 1l1 3l-3 3l-3-2l-1 3h-4l-1-4l-3 1l-3-3l2-3l-3-1v-4l4-1l-1-3l3-3l3 2zm2 7a4 4 0 1 0 0 8a4 4 0 0 0 0-8",
	"coin": "M12 1a11 11 0 1 0 0 22a11 11 0 0 0 0-22m0 2a9 9 0 1 1 0 18a9 9 0 0 1 0-18m-2 3h4l3 6l-5 6l-5-6z",
}

static var _icon_cache: Dictionary = {}
static var _stage_art_cache: Dictionary = {}

static func scaled_font_size(size: float) -> int:
	return maxi(1, roundi(size * UI_TEXT_SCALE))


static func touch_ui_enabled() -> bool:
	return OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()


static func character_identity_text(character_name: String, character_level: int, character_icon: String = "") -> String:
	var level_and_name := "LV.%d  %s" % [maxi(1, character_level), character_name]
	return "%s  %s" % [character_icon, level_and_name] if not character_icon.is_empty() else level_and_name


static func single_line_text(text: String) -> String:
	var normalized := text.replace("\r\n", "\n").replace("\r", "\n")
	while normalized.contains("\n\n"):
		normalized = normalized.replace("\n\n", "\n")
	return normalized.replace("\n", " · ").strip_edges()


static func icon(kind: String) -> Texture2D:
	if not _icon_cache.has(kind):
		var shape: String = ICON_PATHS.get(kind, ICON_PATHS["skill"])
		var source := '<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 24 24"><path fill="#ffffff" fill-rule="evenodd" d="%s"/></svg>' % shape
		var image := Image.new()
		if image.load_svg_from_string(source) != OK:
			return null
		_icon_cache[kind] = ImageTexture.create_from_image(image)
	return _icon_cache[kind]

static func icon_view(kind: String, pixels: int, tint: Color = IVORY) -> TextureRect:
	var view := TextureRect.new()
	view.texture = icon(kind)
	view.modulate = tint
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.custom_minimum_size = Vector2(pixels, pixels)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return view

static func stage_art_texture(kind: String, width: int = 1024, height: int = 576) -> Texture2D:
	var cache_key := "%s:%d×%d" % [kind, width, height]
	if _stage_art_cache.has(cache_key):
		return _stage_art_cache[cache_key]
	var sky := "#6e8a93"
	var land := "#77754c"
	var scene := ""
	match kind:
		"forest":
			sky = "#344746"
			land = "#3d5740"
			scene = '<path d="M125 150h28v245h-28z M267 176h25v218h-25z M743 152h29v244h-29z M883 166h26v230h-26z" fill="#382a20"/><circle cx="139" cy="190" r="74" fill="#41583f"/><circle cx="279" cy="199" r="72" fill="#41583f"/><circle cx="758" cy="187" r="78" fill="#41583f"/><circle cx="896" cy="205" r="70" fill="#41583f"/>'
		"crypt":
			sky = "#3c343d"
			land = "#484047"
			scene = '<path d="M410 360V224a102 102 0 0 1 204 0v136z" fill="#241d24" stroke="#bc7352" stroke-width="9"/><path d="M444 245v112m45-132v132m46-132v132m46-112v112" stroke="#bc9a6f" stroke-width="10"/>'
		_:
			scene = '<path d="M125 150h28v245h-28z M883 166h26v230h-26z" fill="#4a3829"/><circle cx="139" cy="190" r="65" fill="#62724a"/><circle cx="896" cy="205" r="62" fill="#62724a"/>'
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 1024 576">' % [width, height]
	svg += '<rect width="1024" height="576" fill="#29241e"/><rect x="2" y="2" width="1020" height="332" fill="%s"/>' % sky
	svg += '<circle cx="800" cy="132" r="42" fill="#d2ad72" opacity="0.82"/>'
	svg += '<path d="M0 328 184 202 399 328 625 184 840 328 1024 236 1024 380 0 380z" fill="%s"/>' % land
	svg += '<rect x="2" y="328" width="1020" height="242" fill="%s"/>' % land
	svg += '<path d="M440 326h144l252 244H188z" fill="#b49b73" fill-opacity="0.72"/>%s</svg>' % scene
	var image := Image.new()
	if image.load_svg_from_string(svg) != OK:
		return null
	var texture := ImageTexture.create_from_image(image)
	_stage_art_cache[cache_key] = texture
	return texture

static func button_icon(button: Button, kind: String, pixels: int = 24, above: bool = false) -> void:
	button.icon = icon(kind)
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", pixels)
	button.add_theme_constant_override("h_separation", 8)
	var ink := IVORY
	button.add_theme_color_override("icon_normal_color", ink)
	button.add_theme_color_override("icon_hover_color", ink)
	button.add_theme_color_override("icon_pressed_color", ink)
	button.add_theme_color_override("icon_disabled_color", MUTED)
	if above:
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP

static func category_tint(category: String) -> Color:
	match category:
		"attack": return ATTACK
		"defense": return DEFENSE
		"recovery": return RECOVERY
	return GOLD_BRIGHT

static func category_icon(category: String) -> String:
	match category:
		"attack": return "sword"
		"defense": return "shield"
		"recovery": return "heal"
	return "skill"

static func frame(face: Color, edge: Color, radius: int = 10, thickness: int = 2) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = face
	style.border_color = edge
	style.set_border_width_all(thickness)
	style.border_width_bottom = thickness
	style.set_corner_radius_all(radius)
	style.corner_detail = 1
	style.shadow_color = Color.TRANSPARENT
	style.shadow_offset = Vector2.ZERO
	style.shadow_size = 0
	style.content_margin_left = 13
	style.content_margin_right = 13
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style

static func fantasy_texture_style(
	texture: Texture2D,
	tint: Color,
	padding: Vector2 = Vector2(13, 8),
	opacity: float = 1.0
) -> StyleBox:
	if texture == null:
		var fallback := frame(Color(tint.r, tint.g, tint.b, clampf(tint.a * opacity, 0.0, 1.0)), tint.darkened(0.18), 8, 1)
		fallback.content_margin_left = padding.x
		fallback.content_margin_right = padding.x
		fallback.content_margin_top = padding.y
		fallback.content_margin_bottom = padding.y
		return fallback
	var style := StyleBoxTexture.new()
	style.texture = texture
	style.modulate_color = Color(tint.r, tint.g, tint.b, clampf(tint.a * opacity, 0.0, 1.0))
	style.texture_margin_left = 12.0
	style.texture_margin_top = 12.0
	style.texture_margin_right = 12.0
	style.texture_margin_bottom = 12.0
	style.content_margin_left = padding.x
	style.content_margin_right = padding.x
	style.content_margin_top = padding.y
	style.content_margin_bottom = padding.y
	style.expand_margin_left = 1.0
	style.expand_margin_top = 1.0
	style.expand_margin_right = 1.0
	style.expand_margin_bottom = 1.0
	return style

static func art_panel(edge: Color = RUST, padding: Vector2 = Vector2(13, 8), opacity: float = 1.0) -> StyleBox:
	var face := TEXT_SURFACE_DARK
	var fallback := frame(Color(face.r, face.g, face.b, opacity), edge, 8, 1)
	fallback.content_margin_left = padding.x
	fallback.content_margin_right = padding.x
	fallback.content_margin_top = padding.y
	fallback.content_margin_bottom = padding.y
	return fallback

static func hud_panel(edge: Color = STEEL_DARK, padding: Vector2 = Vector2(8, 6), opacity: float = 0.94) -> StyleBox:
	var face := Color("#162333")
	var tint := face.lerp(edge, 0.24)
	tint.a = opacity
	return fantasy_texture_style(FANTASY_HUD_TEXTURE, tint, padding)

static func modal_panel_style(edge: Color = RUST, padding: Vector2 = Vector2(4, 4)) -> StyleBox:
	if FANTASY_MODAL_TEXTURE == null:
		var fallback := frame(TEXT_SURFACE_DARK, edge, 8, 1)
		fallback.content_margin_left = padding.x
		fallback.content_margin_right = padding.x
		fallback.content_margin_top = padding.y
		fallback.content_margin_bottom = padding.y
		return fallback
	return fantasy_texture_style(FANTASY_MODAL_TEXTURE, Color.WHITE, padding)

static func notice_board() -> PanelContainer:
	var board := PanelContainer.new()
	board.add_theme_stylebox_override("panel", art_panel())
	return board

static func paper_style(edge: Color = PAPER_EDGE) -> StyleBoxFlat:
	return frame(PAPER, edge, 4)

static func metric(parent: Control, caption: String, value: String, on_paper: bool = false) -> void:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 3)
	parent.add_child(column)
	var label := make_label(caption, 15, PAPER_INK if on_paper else MUTED)
	var number := make_label(value, 20, PAPER_INK if on_paper else IVORY)
	for text in [label, number]:
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(text)

static func metric_card(parent: Control, caption: String, value: String) -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size.y = 66
	card.add_theme_stylebox_override("panel", art_panel(STEEL_DARK, Vector2(8, 6), 0.96))
	parent.add_child(card)
	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		margin.add_theme_constant_override(side, 5)
	card.add_child(margin)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 3)
	margin.add_child(column)
	var label := make_label(caption, 14, MUTED)
	var number := make_label(value, 21, IVORY)
	for text in [label, number]:
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(text)
	return card

static func apply_tab_state(button: Button, selected: bool, font_size: int = 18) -> void:
	button.custom_minimum_size.y = maxf(button.custom_minimum_size.y, 48.0)
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.add_theme_font_size_override("font_size", scaled_font_size(font_size))
	style_clean_button(button, selected, false)

static func status_badge(caption: String, tone: Color) -> PanelContainer:
	var badge := PanelContainer.new()
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var style := frame(SELECTED, tone, 7, 1)
	style.shadow_size = 0
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	badge.add_theme_stylebox_override("panel", style)
	var label := make_label(caption, 13, tone)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_child(label)
	return badge

static func skin_button(button: Button, face: Color, edge: Color, ink: Color = Color.WHITE) -> void:
	if button == null:
		return
	bind_press_feedback(button)
	var normal := fantasy_texture_style(FANTASY_BUTTON_TEXTURE, face.lerp(edge, 0.18))
	var hover := fantasy_texture_style(FANTASY_BUTTON_TEXTURE, face.lightened(0.11).lerp(edge.lightened(0.12), 0.18))
	var pressed := fantasy_texture_style(FANTASY_BUTTON_TEXTURE, face.darkened(0.14).lerp(edge, 0.18), Vector2(13, 7))
	var disabled := fantasy_texture_style(FANTASY_BUTTON_TEXTURE, face.darkened(0.38).lerp(edge.darkened(0.30), 0.18))
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", disabled)
	var focus_color := edge.lightened(0.45)
	var focus := fantasy_texture_style(FANTASY_BUTTON_TEXTURE, Color(focus_color.r, focus_color.g, focus_color.b, 0.82), Vector2(13, 7))
	button.add_theme_stylebox_override("focus", focus)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, ink)
	button.add_theme_color_override("font_disabled_color", ink.lerp(face, 0.43))

static func ink_outline(label: Label, width: int = 6, tint: Color = ASPHALT) -> void:
	label.add_theme_color_override("font_outline_color", tint)
	label.add_theme_constant_override("outline_size", width)

static func tint_gradient(top: Color, bottom: Color) -> GradientTexture2D:
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([top, bottom])
	var texture := GradientTexture2D.new()
	texture.gradient = ramp
	texture.width = 8
	texture.height = 256
	texture.fill_to = Vector2(0, 1)
	return texture

static func plaque(text: String, face: Color, trim: Color, ink: Color, font_size: int = 30) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", frame(face, trim))
	var label := make_label(text, font_size, ink)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(label)
	return panel

static func safe_insets(viewport: Viewport) -> Vector4:
	if not OS.has_feature("mobile"):
		return Vector4.ZERO
	var area := DisplayServer.get_display_safe_area()
	if not area.has_area():
		return Vector4.ZERO
	var to_viewport := viewport.get_screen_transform().affine_inverse()
	var start := to_viewport * Vector2(area.position)
	var end := to_viewport * Vector2(area.end)
	var rect := viewport.get_visible_rect()
	return safe_area_insets_for_viewport_rect(rect, Rect2(start, end - start))

static func safe_area_insets_for_viewport_rect(viewport_rect: Rect2, safe_rect: Rect2) -> Vector4:
	var clipped_start := Vector2(
		maxf(viewport_rect.position.x, safe_rect.position.x),
		maxf(viewport_rect.position.y, safe_rect.position.y)
	)
	var clipped_end := Vector2(
		minf(viewport_rect.end.x, safe_rect.end.x),
		minf(viewport_rect.end.y, safe_rect.end.y)
	)
	if clipped_end.x <= clipped_start.x or clipped_end.y <= clipped_start.y:
		return Vector4.ZERO
	return Vector4(
		clipped_start.x - viewport_rect.position.x,
		clipped_start.y - viewport_rect.position.y,
		viewport_rect.end.x - clipped_end.x,
		viewport_rect.end.y - clipped_end.y
	)

static func safe_center_offset(viewport: Viewport) -> Vector2:
	var safe := safe_insets(viewport)
	return Vector2((safe.x - safe.z) * 0.5, (safe.y - safe.w) * 0.5)

static func center_modal(center: CenterContainer, padding: Vector2 = Vector2(12, 12)) -> void:
	if not is_instance_valid(center):
		return
	var viewport := center.get_viewport()
	center.set_meta("_safe_center_padding", padding)
	var existing: Variant = center.get_meta("_safe_center_refresh") if center.has_meta("_safe_center_refresh") else null
	if existing is Callable:
		existing.call()
		return
	var refresh := func():
		if not is_instance_valid(center):
			return
		var safe := safe_insets(viewport)
		var inset: Vector2 = center.get_meta("_safe_center_padding", Vector2(12, 12))
		var banner_inset := banner_bottom_inset(viewport)
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		center.offset_left = safe.x + inset.x
		center.offset_top = safe.y + inset.y
		center.offset_right = -safe.z - inset.x
		center.offset_bottom = -safe.w - inset.y - banner_inset
	center.set_meta("_safe_center_refresh", refresh)
	viewport.size_changed.connect(refresh)
	var service := ad_service()
	if service != null and service.has_signal("banner_inset_changed"):
		service.banner_inset_changed.connect(refresh)
	center.tree_exiting.connect(func():
		if is_instance_valid(viewport) and viewport.size_changed.is_connected(refresh):
			viewport.size_changed.disconnect(refresh)
		if is_instance_valid(service) and service.has_signal("banner_inset_changed") and service.banner_inset_changed.is_connected(refresh):
			service.banner_inset_changed.disconnect(refresh)
	, CONNECT_ONE_SHOT)
	refresh.call()

static func ad_service() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null("RewardedAdService")

static func banner_bottom_inset(viewport: Viewport) -> float:
	if viewport == null:
		return 0.0
	var service := ad_service()
	if service != null and service.has_method("get_banner_bottom_inset"):
		return maxf(0.0, float(service.call("get_banner_bottom_inset", viewport)))
	return 0.0

static func apply_safe_margins(margin: MarginContainer, base: int = 24) -> void:
	var safe := safe_insets(margin.get_viewport())
	margin.add_theme_constant_override("margin_left", base + ceili(safe.x))
	margin.add_theme_constant_override("margin_top", base + ceili(safe.y))
	margin.add_theme_constant_override("margin_right", base + ceili(safe.z))
	margin.add_theme_constant_override("margin_bottom", base + ceili(safe.w))

static func divider(parent: Control) -> void:
	var line := ColorRect.new()
	line.color = Color(STEEL, 0.72)
	line.custom_minimum_size.y = 1
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)

static func format_time(seconds: float) -> String:
	var whole := int(seconds)
	return "%02d:%02d" % [int(whole / 60.0), whole % 60]

static func grade_color(grade: String) -> Color:
	match grade:
		"SSR": return GOLD_BRIGHT
		"SR": return Color("#c7a0ed")
		"R": return Color("#8fb9e6")
	return Color("#a49a8d")

static func dialog_layout(layer: CanvasLayer, title: String, max_width: float = 700.0) -> VBoxContainer:
	var inset := CenterContainer.new()
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(inset)
	var panel := make_panel()
	inset.add_child(panel)
	var refresh := func():
		if not is_instance_valid(inset) or not is_instance_valid(layer):
			return
		var viewport := layer.get_viewport()
		if viewport == null:
			return
		var viewport_size := viewport.get_visible_rect().size
		var compact := viewport_size.y >= viewport_size.x and viewport_size.x < 600.0
		var safe := safe_insets(viewport)
		var side := maxi(14 if compact else 24, int((viewport_size.x - max_width) / 2.0))
		var vertical_margin := 14 if compact else 24
		var banner_inset := ceili(banner_bottom_inset(viewport))
		inset.offset_left = safe.x + side
		inset.offset_top = safe.y + vertical_margin
		inset.offset_right = -safe.z - side
		inset.offset_bottom = -safe.w - vertical_margin - banner_inset
		panel.custom_minimum_size.x = maxf(1.0, viewport_size.x - safe.x - safe.z - side * 2.0)
	var viewport := layer.get_viewport()
	viewport.size_changed.connect(refresh)
	var service := ad_service()
	if service != null and service.has_signal("banner_inset_changed"):
		service.banner_inset_changed.connect(refresh)
	if layer.has_signal("visibility_changed"):
		layer.visibility_changed.connect(refresh)
	inset.tree_exiting.connect(func():
		if is_instance_valid(viewport) and viewport.size_changed.is_connected(refresh):
			viewport.size_changed.disconnect(refresh)
		if is_instance_valid(service) and service.has_signal("banner_inset_changed") and service.banner_inset_changed.is_connected(refresh):
			service.banner_inset_changed.disconnect(refresh)
		if is_instance_valid(layer) and layer.has_signal("visibility_changed") and layer.visibility_changed.is_connected(refresh):
			layer.visibility_changed.disconnect(refresh)
	, CONNECT_ONE_SHOT)
	refresh.call()
	var content := VBoxContainer.new()
	var compact := layer.get_viewport().get_visible_rect().size.y >= layer.get_viewport().get_visible_rect().size.x and layer.get_viewport().get_visible_rect().size.x < 600.0
	content.add_theme_constant_override("separation", 8 if compact else 14)
	make_margin(panel, 12 if compact else 20).add_child(content)
	if not title.is_empty():
		content.add_child(make_title(title, 31))
		divider(content)
	return content

static func hide_scrollbars(scroll: ScrollContainer) -> void:
	if scroll == null:
		return
	# Keep touch/mouse scrolling, but hide the default scrollbar grips.
	if scroll.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	if scroll.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER


static func scroll_column(parent: Control) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus = true
	scroll.scroll_deadzone = 12
	hide_scrollbars(scroll)
	parent.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var viewport_size := parent.get_viewport().get_visible_rect().size
	var compact := viewport_size.y >= viewport_size.x and viewport_size.x < 600.0
	column.add_theme_constant_override("separation", 8 if compact else 12)
	scroll.add_child(column)
	return column

static func color_panel() -> Color:
	return INK

static func panel_style(
	bg: Color = INK,
	border: Color = STEEL,
	border_width: int = 2
) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(bg.r, bg.g, bg.b, minf(bg.a, 0.97))
	style.border_color = Color(border.r, border.g, border.b, minf(border.a, 0.92))
	var trim := clampi(border_width, 0, 2)
	style.border_width_left = trim
	style.border_width_top = trim
	style.border_width_right = trim
	style.border_width_bottom = trim
	style.set_corner_radius_all(10)
	style.corner_detail = 4
	style.shadow_color = Color.TRANSPARENT
	style.shadow_size = 0
	return style

static func text_panel_style(edge: Color = RUST, border_width: int = 1) -> StyleBoxFlat:
	var style := panel_style(TEXT_SURFACE, edge, border_width)
	style.shadow_size = 3
	return style

static func sub_panel_style() -> StyleBoxFlat:
	return panel_style(INK_SOFT, STEEL_DARK, 1)

static func apply_button(button: Button, accent: bool = false):
	if button == null:
		return
	skin_button(button, CTA if accent else INK_SOFT, CTA_EDGE if accent else STEEL, IVORY)
	button.add_theme_color_override("font_disabled_color", MUTED.darkened(0.22))
	button.add_theme_font_size_override("font_size", scaled_font_size(15))
	button.focus_mode = Control.FOCUS_NONE if touch_ui_enabled() else Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bind_press_feedback(button)
	if not button.has_meta("_sfx_click_bound"):
		button.pressed.connect(func(): play_sfx("ui_click"))
		button.set_meta("_sfx_click_bound", true)

static func bind_press_feedback(button: Button) -> void:
	if button == null or button.has_meta("_ui_press_feedback_bound"):
		return
	button.pivot_offset = button.size * 0.5
	button.resized.connect(func(): button.pivot_offset = button.size * 0.5)
	button.button_down.connect(func(): press_feedback(button, true))
	button.button_up.connect(func(): press_feedback(button, false))
	button.set_meta("_ui_press_feedback_bound", true)

static func press_feedback(control: Control, pressed: bool) -> void:
	if not is_instance_valid(control):
		return
	var base_scale: Vector2 = control.get_meta("_ui_press_base_scale", control.scale)
	control.set_meta("_ui_press_base_scale", base_scale)
	var previous: Variant = control.get_meta("_ui_press_tween") if control.has_meta("_ui_press_tween") else null
	if previous is Tween and previous.is_running():
		previous.kill()
	var tween := control.create_tween()
	control.set_meta("_ui_press_tween", tween)
	var target_scale := base_scale * (0.98 if pressed else 1.0)
	tween.tween_property(control, "scale", target_scale, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

static func polish_screen_in(control: Control) -> void:
	if not is_instance_valid(control):
		return
	control.modulate.a = 0.84
	var tween := control.create_tween()
	tween.tween_property(control, "modulate:a", 1.0, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

static func polish_popup_in(control: Control, backdrop: Control = null) -> void:
	if not is_instance_valid(control):
		return
	var tree := control.get_tree()
	if is_instance_valid(backdrop):
		var old_backdrop_tween: Variant = backdrop.get_meta("_popup_entry_tween") if backdrop.has_meta("_popup_entry_tween") else null
		if old_backdrop_tween is Tween and old_backdrop_tween.is_running():
			old_backdrop_tween.kill()
		backdrop.modulate.a = 1.0
	if control.size.x <= 1.0 or control.size.y <= 1.0:
		if tree:
			await tree.process_frame
	if not is_instance_valid(control):
		return
	center_popup_control(control)
	# Container children do not receive their final centered position until the
	# parent sorts. Read the position after that layout pass so the entry tween
	# does not pin a popup to the default (0, 0) position.
	if control.get_parent() is CenterContainer and tree:
		(control.get_parent() as Container).queue_sort()
		await tree.process_frame
		if not is_instance_valid(control):
			return
	var previous: Variant = control.get_meta("_popup_entry_tween") if control.has_meta("_popup_entry_tween") else null
	var rest_position := control.position
	if previous is Tween and previous.is_running():
		rest_position = control.get_meta("_popup_rest_position", rest_position)
		previous.kill()
	control.set_meta("_popup_rest_position", rest_position)
	control.pivot_offset = control.size * 0.5
	control.modulate.a = 0.0
	control.scale = Vector2(0.985, 0.985)
	control.position = rest_position + Vector2(0.0, 3.0)
	var tween := control.create_tween()
	control.set_meta("_popup_entry_tween", tween)
	tween.set_parallel(true)
	tween.tween_property(control, "modulate:a", 1.0, 0.17).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(control, "scale", Vector2.ONE, 0.17).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(control, "position", rest_position, 0.17).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

static func play_sfx(sound_id: String, volume_db: float = 0.0) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	if sound_id == "ui_click":
		var feedback := tree.root.get_node_or_null("UiFeedback")
		if feedback and feedback.has_method("play_button_click"):
			feedback.play_button_click()
			return
	var sfx := tree.root.get_node_or_null("SfxManager")
	if sfx and sfx.has_method("play"):
		sfx.play(sound_id, volume_db)

static func make_label(text: String, size: int = 14, color: Color = IVORY) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", scaled_font_size(size))
	label.add_theme_color_override("font_color", color)
	return label

static func make_title(text: String, size: int = 26) -> Label:
	var label := make_label(text, size, IVORY)
	label.add_theme_color_override("font_outline_color", ASPHALT)
	label.add_theme_constant_override("outline_size", 2)
	return label

static func make_button(text: String, min_size: Vector2 = Vector2(140, 44), accent: bool = false) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = min_size
	apply_button(button, accent)
	return button

static func make_clean_button(text: String, min_size: Vector2 = Vector2(140, 44), selected: bool = false, accent: bool = false) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = min_size
	button.focus_mode = Control.FOCUS_NONE if touch_ui_enabled() else Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", scaled_font_size(18))
	style_clean_button(button, selected, accent)
	if not button.has_meta("_sfx_click_bound"):
		button.pressed.connect(func(): play_sfx("ui_click"))
		button.set_meta("_sfx_click_bound", true)
	return button

static func style_clean_button(button: Button, selected: bool = false, accent: bool = false) -> void:
	bind_press_feedback(button)
	var face := CTA if accent else (SELECTED if selected else INK_SOFT)
	var edge := CTA_EDGE if accent else (AMBER if selected else STEEL)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		var state_face := face
		if state == "hover":
			state_face = face.lightened(0.10)
		elif state == "pressed":
			state_face = face.darkened(0.12)
		elif state == "disabled":
			state_face = face.darkened(0.35)
		var style := fantasy_texture_style(FANTASY_BUTTON_TEXTURE, state_face.lerp(edge, 0.18), Vector2(10, 6))
		button.add_theme_stylebox_override(state, style)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, IVORY)
	button.add_theme_color_override("font_disabled_color", MUTED)

static func attention_badge(diameter: float = 30.0) -> PanelContainer:
	var badge := PanelContainer.new()
	badge.custom_minimum_size = Vector2(diameter, diameter)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := frame(Color(EVENT, 0.16), EVENT, 99, 2)
	style.content_margin_left = 0
	style.content_margin_top = 0
	style.content_margin_right = 0
	style.content_margin_bottom = 0
	style.shadow_size = 0
	badge.add_theme_stylebox_override("panel", style)
	var label := make_label("!", maxi(15, roundi(diameter * 0.62)), EVENT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(label)
	return badge

static func attention_button(diameter: float = 30.0) -> Button:
	var button := Button.new()
	button.text = "!"
	diameter = maxf(32.0, diameter)
	button.custom_minimum_size = Vector2(diameter, diameter)
	button.tooltip_text = "설명 보기"
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_font_size_override(
		"font_size", scaled_font_size(maxi(17, roundi(diameter * 0.58)))
	)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var face := Color("#20262d") if state != "hover" else Color("#2b353e")
		var state_style := frame(face, EVENT, 99, 1)
		state_style.content_margin_left = 0
		state_style.content_margin_top = 0
		state_style.content_margin_right = 0
		state_style.content_margin_bottom = 0
		state_style.shadow_size = 0
		button.add_theme_stylebox_override(state, state_style)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		button.add_theme_color_override(state, EVENT)
	bind_press_feedback(button)
	return button

	## Adds a persistent call-to-action state with a ring, pointer, and compact badge.
	## The original button styles, colors, tooltip, and modulate are restored on exit.
static func set_attention(button: Button, active: bool, marker_text: String = "!", tooltip: String = "") -> void:
	if button == null:
		return
	var badge := button.get_node_or_null("AttentionBadge") as PanelContainer
	var ring := button.get_node_or_null("AttentionRing") as Panel
	var pointer := button.get_node_or_null("AttentionPointer") as PanelContainer
	var legacy_arrow := button.get_node_or_null("AttentionArrow") as Label
	if active:
		if not button.has_meta("_attention_base_styles"):
			var base_styles: Dictionary = {}
			for state in ["normal", "hover", "pressed", "focus", "disabled"]:
				base_styles[state] = button.get_theme_stylebox(state, "Button")
			button.set_meta("_attention_base_styles", base_styles)
			button.set_meta("_attention_base_colors", {
				"font_color": button.get_theme_color("font_color", "Button"),
				"font_hover_color": button.get_theme_color("font_hover_color", "Button"),
				"font_pressed_color": button.get_theme_color("font_pressed_color", "Button"),
				"font_focus_color": button.get_theme_color("font_focus_color", "Button"),
				"font_disabled_color": button.get_theme_color("font_disabled_color", "Button"),
			})
			button.set_meta("_attention_base_tooltip", button.tooltip_text)
			button.set_meta("_attention_base_modulate", button.modulate)
		if not tooltip.is_empty():
			button.tooltip_text = tooltip
		button.modulate = Color.WHITE
		# Promote the target to a bright CTA instead of tinting the whole button red.
		var normal := frame(Color("#e3a13a"), Color("#ffe29a"), 11, 2)
		var hover := frame(Color("#f1b653"), Color("#fff0bd"), 11, 2)
		var pressed := frame(Color("#c98225"), Color("#ffd477"), 11, 2)
		var focus := frame(Color("#e3a13a"), Color("#fff4c7"), 11, 2)
		var disabled := frame(Color("#8b672f"), Color("#b99b62"), 11, 2)
		for style in [normal, hover, pressed, focus, disabled]:
			style.shadow_color = Color(1.0, 0.58, 0.12, 0.26)
			style.shadow_size = 7
			style.shadow_offset = Vector2(0, 2)
		button.add_theme_stylebox_override("normal", normal)
		button.add_theme_stylebox_override("hover", hover)
		button.add_theme_stylebox_override("pressed", pressed)
		button.add_theme_stylebox_override("focus", focus)
		button.add_theme_stylebox_override("disabled", disabled)
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			button.add_theme_color_override(state, IVORY)
		button.add_theme_color_override("font_disabled_color", Color("#f5e5c0"))
		if legacy_arrow != null:
			legacy_arrow.hide()
		# A soft ring pulses around the button; the button itself stays readable.
		if ring == null:
			ring = Panel.new()
			ring.name = "AttentionRing"
			ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			ring.offset_left = -8.0
			ring.offset_top = -7.0
			ring.offset_right = 8.0
			ring.offset_bottom = 7.0
			ring.z_index = -1
			ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var ring_style := frame(Color(1.0, 0.68, 0.18, 0.05), Color(1.0, 0.73, 0.25, 0.86), 14, 2)
			ring_style.shadow_color = Color(1.0, 0.55, 0.08, 0.34)
			ring_style.shadow_size = 10
			ring_style.shadow_offset = Vector2(0, 2)
			ring.add_theme_stylebox_override("panel", ring_style)
			button.add_child(ring)
			ring.pivot_offset = button.size * 0.5
		var old_ring_tween := button.get_meta("_attention_ring_tween") as Tween if button.has_meta("_attention_ring_tween") else null
		if old_ring_tween != null and old_ring_tween.is_valid():
			old_ring_tween.kill()
		var ring_tween := ring.create_tween().set_loops()
		ring_tween.tween_property(ring, "scale", Vector2(1.15, 1.15), 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		ring_tween.parallel().tween_property(ring, "modulate:a", 0.18, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		ring_tween.tween_property(ring, "scale", Vector2.ONE, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		ring_tween.parallel().tween_property(ring, "modulate:a", 1.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		button.set_meta("_attention_ring_tween", ring_tween)
		# A small capsule pointer makes the tap target explicit.
		if pointer == null:
			pointer = PanelContainer.new()
			pointer.name = "AttentionPointer"
			pointer.custom_minimum_size = Vector2(38, 24)
			pointer.set_anchors_preset(Control.PRESET_CENTER_TOP)
			pointer.offset_left = -19.0
			pointer.offset_top = -31.0
			pointer.offset_right = 19.0
			pointer.offset_bottom = -7.0
			pointer.z_index = 4
			pointer.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var pointer_style := frame(Color("#3b2b16"), Color("#ffd477"), 999, 1)
			pointer_style.shadow_color = Color(1.0, 0.55, 0.08, 0.30)
			pointer_style.shadow_size = 5
			pointer.add_theme_stylebox_override("panel", pointer_style)
			var pointer_label := make_label("▼", 15, IVORY)
			pointer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			pointer_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			pointer_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pointer.add_child(pointer_label)
			button.add_child(pointer)
		var old_pointer_tween := button.get_meta("_attention_pointer_tween") as Tween if button.has_meta("_attention_pointer_tween") else null
		if old_pointer_tween != null and old_pointer_tween.is_valid():
			old_pointer_tween.kill()
		var pointer_tween := pointer.create_tween().set_loops()
		pointer_tween.tween_property(pointer, "position:y", pointer.position.y + 4.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		pointer_tween.tween_property(pointer, "position:y", pointer.position.y, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		button.set_meta("_attention_pointer_tween", pointer_tween)
		# Keep the exclamation as a compact secondary status marker.
		if badge == null:
			badge = attention_badge(30.0)
			badge.name = "AttentionBadge"
			badge.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
			badge.offset_left = -38.0
			badge.offset_top = -15.0
			badge.offset_right = -8.0
			badge.offset_bottom = 15.0
			button.add_child(badge)
		var badge_style := frame(EVENT, EVENT.lightened(0.18), 99, 1)
		badge_style.content_margin_left = 0
		badge_style.content_margin_top = 0
		badge_style.content_margin_right = 0
		badge_style.content_margin_bottom = 0
		badge.add_theme_stylebox_override("panel", badge_style)
		var badge_label := badge.get_child(0) as Label
		if badge_label != null:
			badge_label.text = "!"
			badge_label.add_theme_color_override("font_color", Color.WHITE)
		badge.show()
		var old_badge_tween := button.get_meta("_attention_badge_tween") as Tween if button.has_meta("_attention_badge_tween") else null
		if old_badge_tween != null and old_badge_tween.is_valid():
			old_badge_tween.kill()
		var badge_tween := badge.create_tween().set_loops()
		badge_tween.tween_property(badge, "scale", Vector2(1.06, 1.06), 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		badge_tween.tween_property(badge, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		button.set_meta("_attention_badge_tween", badge_tween)
		return
	for tween_key in ["_attention_ring_tween", "_attention_pointer_tween", "_attention_badge_tween"]:
		if not button.has_meta(tween_key):
			continue
		var tween := button.get_meta(tween_key) as Tween
		if tween != null and tween.is_valid():
			tween.kill()
		button.remove_meta(tween_key)
	if ring != null:
		button.remove_child(ring)
		ring.queue_free()
	if pointer != null:
		button.remove_child(pointer)
		pointer.queue_free()
	if badge != null:
		badge.scale = Vector2.ONE
		badge.hide()
	if legacy_arrow != null:
		legacy_arrow.hide()
	button.modulate = button.get_meta("_attention_base_modulate", Color.WHITE)
	if button.has_meta("_attention_base_styles"):
		var base_styles: Dictionary = button.get_meta("_attention_base_styles", {})
		for state in ["normal", "hover", "pressed", "focus", "disabled"]:
			var original_style = base_styles.get(state, null)
			if original_style is StyleBox:
				button.add_theme_stylebox_override(state, original_style)
			else:
				button.remove_theme_stylebox_override(state)
		var base_colors: Dictionary = button.get_meta("_attention_base_colors", {})
		if not base_colors.is_empty():
			for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
				button.add_theme_color_override(state, base_colors.get(state, IVORY))
		if button.has_meta("_attention_base_tooltip"):
			button.tooltip_text = str(button.get_meta("_attention_base_tooltip", ""))
static func make_panel(bg: Color = INK) -> PanelContainer:
	var panel := PanelContainer.new()
	if bg in [INK, INK_SOFT, ASPHALT, WOOD]:
		panel.add_theme_stylebox_override("panel", art_panel(RUST, Vector2(2, 2)))
	else:
		panel.add_theme_stylebox_override("panel", panel_style(bg))
	return panel

static func make_margin(panel: Control, amount: int = 24) -> MarginContainer:
	var margin := MarginContainer.new()
	var update_margins := func() -> void:
		var compact_amount := amount
		if margin.is_inside_tree():
			var viewport_size := margin.get_viewport().get_visible_rect().size
			if viewport_size.y >= viewport_size.x and viewport_size.x < 600.0:
				compact_amount = mini(amount, 14)
		if margin.has_theme_constant_override("margin_left") and margin.get_theme_constant("margin_left") == compact_amount:
			return
		margin.add_theme_constant_override("margin_left", compact_amount)
		margin.add_theme_constant_override("margin_top", compact_amount)
		margin.add_theme_constant_override("margin_right", compact_amount)
		margin.add_theme_constant_override("margin_bottom", compact_amount)
	margin.tree_entered.connect(func():
		var viewport := margin.get_viewport()
		viewport.size_changed.connect(update_margins)
		margin.tree_exiting.connect(func():
			if is_instance_valid(viewport) and viewport.size_changed.is_connected(update_margins):
				viewport.size_changed.disconnect(update_margins)
		, CONNECT_ONE_SHOT)
		update_margins.call()
	)
	panel.add_child(margin)
	if not margin.is_inside_tree():
		update_margins.call()
	return margin

static func fit_modal(panel: Control, maximum_size: Vector2, padding: Vector2 = Vector2(16, 24)) -> bool:
	var viewport_size := panel.get_viewport().get_visible_rect().size
	var portrait := viewport_size.y >= viewport_size.x
	var target := Vector2(
		minf(maximum_size.x, viewport_size.x - padding.x * 2.0),
		minf(maximum_size.y, viewport_size.y - padding.y * 2.0)
	)
	target = Vector2(maxf(1.0, target.x), maxf(1.0, target.y))
	panel.custom_minimum_size = target
	if panel.get_parent() is CanvasLayer:
		# CanvasLayer 직속 Control은 씬에 저장된 좌상단/중앙 앵커가
		# 섞여 있을 수 있으므로, 매번 중앙 앵커를 명시해 좌상단으로
		# 튀는 팝업을 방지합니다.
		panel.anchor_left = 0.5
		panel.anchor_top = 0.5
		panel.anchor_right = 0.5
		panel.anchor_bottom = 0.5
		panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
		panel.grow_vertical = Control.GROW_DIRECTION_BOTH
		var center_shift := safe_center_offset(panel.get_viewport())
		panel.offset_left = center_shift.x - target.x * 0.5
		panel.offset_right = center_shift.x + target.x * 0.5
		panel.offset_top = center_shift.y - target.y * 0.5
		panel.offset_bottom = center_shift.y + target.y * 0.5
	return portrait

static func fit_centered_panel(panel: Control, maximum_size: Vector2, padding: Vector2 = Vector2(16, 16)) -> bool:
	var viewport_size := panel.get_viewport().get_visible_rect().size
	var safe := safe_insets(panel.get_viewport())
	var target := Vector2(
		minf(maximum_size.x, viewport_size.x - safe.x - safe.z - padding.x * 2.0),
		minf(maximum_size.y, viewport_size.y - safe.y - safe.w - padding.y * 2.0)
	)
	panel.custom_minimum_size = Vector2(maxf(1.0, target.x), maxf(1.0, target.y))
	if panel.get_parent() is CanvasLayer:
		panel.anchor_left = 0.5
		panel.anchor_top = 0.5
		panel.anchor_right = 0.5
		panel.anchor_bottom = 0.5
		panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
		panel.grow_vertical = Control.GROW_DIRECTION_BOTH
		var center_shift := safe_center_offset(panel.get_viewport())
		panel.offset_left = center_shift.x - target.x * 0.5
		panel.offset_right = center_shift.x + target.x * 0.5
		panel.offset_top = center_shift.y - target.y * 0.5
		panel.offset_bottom = center_shift.y + target.y * 0.5
	return viewport_size.y >= viewport_size.x

static func center_popup_control(control: Control, padding: Vector2 = Vector2(12, 12)) -> void:
	if not is_instance_valid(control):
		return
	var parent := control.get_parent()
	if parent is CenterContainer:
		center_modal(parent as CenterContainer, padding)
		return
	if not parent is CanvasLayer:
		return
	var viewport := control.get_viewport()
	if viewport == null:
		return
	var target := control.size
	if target.x <= 1.0 or target.y <= 1.0:
		target = control.custom_minimum_size
	if target.x <= 1.0 or target.y <= 1.0:
		return
	fit_centered_panel(control, target, padding)
