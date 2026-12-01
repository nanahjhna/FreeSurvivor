extends Control
## Places user-approved art and live controls in a common 552 × 940 space.

const SIZE := Vector2(552, 940)
const INK := UiStyle.TEXT_SURFACE
const IVORY := UiStyle.IVORY
const AMBER := UiStyle.GOLD_BRIGHT
const BACKGROUND_BLEND := preload("res://scripts/reference_background.gdshader")
const STAT_LABELS := {
	"STR": "힘", "AGI": "민첩", "VIT": "체력", "INT": "지능", "DEX": "손재주", "LUK": "행운",
}
const PAGE_TITLES := {
	"select": "캐릭터 선택", "create": "캐릭터 생성", "profile": "캐릭터 정보",
	"growth": "캐릭터 성장", "skills": "내 스킬", "quest": "퀘스트",
	"settings": "환경 설정", "stage": "던전 선택", "result": "전투 결과",
}

var page: Control
var screen_id := ""
var updates: Array[Callable] = []
var update_elapsed := 0.0

func build(parent: Node, id: String, whole_page: bool = true) -> void:
	screen_id = id
	name = "Approved_" + id
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(self)
	if whole_page:
		var backdrop := TextureRect.new()
		backdrop.texture = UiStyle.tint_gradient(Color("#191613"), Color("#35291f"))
		backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		backdrop.stretch_mode = TextureRect.STRETCH_SCALE
		backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(backdrop)
	page = Control.new()
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.size = SIZE
	add_child(page)
	if PAGE_TITLES.has(id):
		var heading_rect := Rect2(24, 16, 444, 54)
		if id == "create":
			heading_rect = Rect2(82, 16, 386, 54)
		elif id == "pause":
			heading_rect = Rect2(105, 235, 359, 55)
		page_heading(str(PAGE_TITLES[id]), heading_rect)
	resized.connect(_fit)
	_fit()

func _fit() -> void:
	var safe := UiStyle.safe_insets(get_viewport())
	var insets := Vector2(safe.x + safe.z, safe.y + safe.w)
	var available := size - insets
	var zoom := maxf(0.01, minf(available.x / SIZE.x, available.y / SIZE.y))
	var remaining := available - SIZE * zoom
	var vertical_inset := remaining.y * 0.5
	if screen_id == "title":
		vertical_inset = 0.0
	page.position = Vector2(safe.x + remaining.x * 0.5, safe.y + vertical_inset)
	page.scale = Vector2.ONE * zoom

func _process(delta: float) -> void:
	if not is_visible_in_tree() or (get_parent() is CanvasLayer and not get_parent().visible):
		return
	update_elapsed += delta
	if update_elapsed < 0.05:
		return
	update_elapsed = 0.0
	for callback in updates:
		callback.call()

func place(control: Control, rect: Rect2) -> void:
	control.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	control.position = rect.position
	control.size = rect.size

func native(control: Control, rect: Rect2) -> void:
	control.reparent(page, false)
	control.custom_minimum_size = Vector2.ZERO
	place(control, rect)

func image(rect: Rect2, _source: Rect2) -> Panel:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := UiStyle.frame(UiStyle.TEXT_SURFACE_DARK, UiStyle.STEEL_DARK, 10, 1)
	style.shadow_size = 0
	panel.add_theme_stylebox_override("panel", style)
	page.add_child(panel)
	place(panel, rect)
	return panel

func page_heading(caption: String, rect: Rect2) -> Label:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame := UiStyle.frame(UiStyle.TEXT_SURFACE_DARK, UiStyle.RUST, 8, 1)
	frame.shadow_size = 0
	panel.add_theme_stylebox_override("panel", frame)
	page.add_child(panel)
	place(panel, rect)
	var label_rect := Rect2(rect.position + Vector2(12, 0), rect.size - Vector2(24, 0))
	var label := text(label_rect, caption, 28, HORIZONTAL_ALIGNMENT_CENTER, AMBER)
	return label

func trim(_source: Rect2, margin: float = 16.0, fill_center: bool = true) -> StyleBoxFlat:
	var style := UiStyle.frame(UiStyle.TEXT_SURFACE_DARK, UiStyle.STEEL_DARK, 10, 1)
	style.draw_center = fill_center
	style.content_margin_left = margin
	style.content_margin_top = margin
	style.content_margin_right = margin
	style.content_margin_bottom = margin
	return style

func artwork(rect: Rect2, texture: Texture2D) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = texture
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(picture)
	place(picture, rect)
	return picture

func mask(rect: Rect2, sample: Rect2) -> void:
	image(rect, sample)

func smithy(rect: Rect2, concealed: Rect2) -> void:
	var patch := solid(rect, UiStyle.WOOD)
	var material := ShaderMaterial.new()
	material.shader = BACKGROUND_BLEND
	var top_left := (concealed.position - rect.position) / rect.size
	var bottom_right := (concealed.end - rect.position) / rect.size
	material.set_shader_parameter("concealed", Vector4(top_left.x, top_left.y, bottom_right.x, bottom_right.y))
	patch.material = material

func field(rect: Rect2, value: Callable, font_size: int, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, backing: Color = INK, color: Color = IVORY) -> Label:
	solid(rect, backing)
	return live_text(rect, value, font_size, align, color)

func show_label(source: Control, rect: Rect2, font_size: int, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, backing: Color = INK) -> Label:
	return field(rect, func(): return str(source.get("text")), font_size, align, backing)

func styled_button(rect: Rect2, title: String, action: Callable, primary: bool = false) -> Button:
	var button := UiStyle.make_clean_button(title, Vector2.ZERO, false, primary)
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(20 if rect.size.x < 160.0 else 22))
	button.pressed.connect(action)
	page.add_child(button)
	place(button, rect)
	return button

func solid(rect: Rect2, color: Color = INK) -> ColorRect:
	var fill := ColorRect.new()
	fill.color = color
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(fill)
	place(fill, rect)
	return fill

func text(rect: Rect2, caption: String, font_size: int, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, color: Color = IVORY) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", UiStyle.scaled_font_size(font_size))
	label.add_theme_constant_override("outline_size", 1)
	label.add_theme_color_override("font_outline_color", color)
	label.text = caption
	page.add_child(label)
	place(label, rect)
	return label

func live_text(rect: Rect2, value: Callable, font_size: int, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, color: Color = IVORY) -> Label:
	var label := text(rect, str(value.call()), font_size, align, color)
	updates.append(func():
		var current := str(value.call())
		if label.text != current:
			label.text = current
	)
	return label

func hit(rect: Rect2, caption: String, action: Callable, visual_button: bool = true) -> Button:
	if visual_button:
		var shown_caption := "×" if caption == "닫기" else caption
		var primary := caption.contains("시작") or caption.contains("입장") or caption.contains("완료") or caption.contains("선택") or caption.contains("구매") or caption.contains("복귀")
		var visible_button := styled_button(rect, shown_caption, action, primary)
		visible_button.tooltip_text = UiStyle.single_line_text(caption)
		visible_button.accessibility_name = caption
		return visible_button
	var button := Button.new()
	button.tooltip_text = UiStyle.single_line_text(caption)
	button.accessibility_name = caption
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.focus_mode = Control.FOCUS_ALL
	button.action_mode = BaseButton.ACTION_MODE_BUTTON_RELEASE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var focus := UiStyle.frame(Color.TRANSPARENT, UiStyle.AMBER)
	focus.shadow_size = 0
	button.add_theme_stylebox_override("focus", focus)
	button.pressed.connect(action)
	page.add_child(button)
	place(button, rect)
	return button

func relay(rect: Rect2, source: Button) -> Button:
	var caption := source.text
	if caption.is_empty() and source.icon == null:
		caption = source.tooltip_text if not source.tooltip_text.is_empty() else "선택"
	var primary := caption.contains("시작") or caption.contains("입장") or caption.contains("완료") or caption.contains("장착") or caption.contains("구매") or caption.contains("복귀")
	var hit_target := styled_button(rect, caption, func(): source.pressed.emit(), primary)
	hit_target.tooltip_text = UiStyle.single_line_text(source.tooltip_text)
	hit_target.accessibility_name = source.accessibility_name if not source.accessibility_name.is_empty() else caption
	hit_target.icon = source.icon
	hit_target.expand_icon = source.expand_icon
	hit_target.disabled = source.disabled
	updates.append(func():
		if hit_target.text != source.text and not source.text.is_empty():
			hit_target.text = source.text
		if hit_target.icon != source.icon:
			hit_target.icon = source.icon
		if hit_target.disabled != source.disabled:
			hit_target.disabled = source.disabled
	)
	return hit_target

func bar(rect: Rect2, ratio: Callable, color: Color) -> void:
	solid(rect, UiStyle.TEXT_SURFACE_DARK)
	var fill := solid(rect, color)
	var fit := func(): fill.size.x = rect.size.x * clampf(float(ratio.call()), 0, 1)
	fit.call()
	updates.append(fit)
