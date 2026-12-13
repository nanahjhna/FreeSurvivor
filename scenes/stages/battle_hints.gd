extends Node

const CHECK_INTERVAL := 0.35
var player: Node3D
var _remaining := 0.0
var _cooldowns := {}
var _boss_seen := {}
var _low_hp := false

var _panel: PanelContainer
var _label: Label
var _display_remaining := 0.0

func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 15
	add_child(layer)
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#191d27f5")
	style.border_color = Color("#d7a953")
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	_panel.add_theme_stylebox_override("panel", style)
	layer.add_child(_panel)
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_font_size_override("font_size", 23)
	_panel.add_child(_label)
	_panel.hide()
	get_viewport().size_changed.connect(_on_viewport_resized)
	_layout_banner()

func _on_viewport_resized() -> void:
	if _panel.visible:
		_layout_banner.call_deferred()

func _layout_banner() -> void:
	var viewport := get_viewport()
	var safe := UiStyle.safe_insets(viewport)
	var size := viewport.get_visible_rect().size
	var style := _panel.get_theme_stylebox("panel")
	var font := _label.get_theme_font("font")
	var font_size := _label.get_theme_font_size("font_size")
	var padding := style.get_minimum_size()
	var available := maxf(1.0, size.x - safe.x - safe.z - 32.0)
	var max_width := minf(540.0, available)
	var text_width := ceilf(font.get_string_size(_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	var width := minf(text_width + padding.x, max_width)
	var wrap_width := maxi(1, floori(width - padding.x))
	var paragraph := TextParagraph.new()
	paragraph.width = wrap_width
	paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	paragraph.add_string(_label.text, font, font_size)
	var text_height := paragraph.get_size().y
	var top := safe.y + 96.0
	var stage := get_parent()
	if stage != null:
		var hud := stage.get_node_or_null("HUD")
		if hud != null:
			var timer := hud.get("timer_plate") as Control
			if timer != null and timer.is_visible_in_tree():
				top = maxf(top, timer.get_global_rect().end.y + 12.0)
	_panel.position = Vector2(safe.x + (size.x - safe.x - safe.z - width) * 0.5, top)
	var desired_size := Vector2(width, ceilf(text_height + padding.y))
	_label.size = Vector2(wrap_width, 0.0)
	_panel.size = desired_size
	_panel.set_deferred("size", desired_size)


func _process(delta: float) -> void:
	if GameManager.current_location != GameManager.Location.BATTLE or GameManager.current_state != GameManager.GameState.PLAYING:
		_panel.hide()
		return
	_display_remaining -= delta
	if _display_remaining <= 0.0:
		_panel.hide()
	if not is_instance_valid(player) or player.get("is_dead"):
		return
	_remaining -= delta
	if _remaining > 0.0:
		return
	_remaining = CHECK_INTERVAL
	_check_conditions()

func _check_conditions() -> void:
	var elapsed := GameManager.battle_time
	if GameData.current_selected_stage_id == "stage_1":
		if elapsed >= 5.0 and elapsed < 15.0:
			if _show("intro_move", "적이 몰리기 전에 빈 길로 이동하세요.", 60.0):
				return
		if elapsed >= 25.0 and elapsed < 40.0:
			if _show("intro_shrine", "미니맵의 !는 성소입니다. 가까이 가면 전투에 도움이 됩니다.", 60.0):
				return
	var hp := float(player.get("current_hp")) / maxf(1.0, float(player.get("max_hp")))
	if hp >= 0.45:
		_low_hp = false
	var recovery: Node3D
	var xp: Node3D
	var shrine: BuffShrine
	var heal_shrine: BuffShrine
	var defense_shrine: BuffShrine
	var boss: BaseMonster
	var close := 0
	var pressure := Vector2.ZERO
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as BaseMonster
		if enemy == null or enemy.is_dead:
			continue
		var offset := enemy.global_position - player.global_position
		if offset.length_squared() < 36.0:
			close += 1
			pressure += Vector2(offset.x, offset.z).normalized()
		if enemy.has_meta("boss_reward_multiplier") and not _boss_seen.has(enemy.get_instance_id()):
			boss = enemy
	if hp <= 0.30 and not _low_hp or GameData.player_current_xp >= GameData.player_xp_to_next * 0.8:
		for node in get_tree().get_nodes_in_group("xp_gems"):
			var gem := node as PickupGem
			if gem == null or not gem.can_merge_reward():
				continue
			if gem.reward_type == "회복":
				recovery = _nearer(gem, recovery)
			elif gem.reward_type == "경험치":
				xp = _nearer(gem, xp)
	for node in get_tree().get_nodes_in_group("buff_shrines"):
		var candidate := node as BuffShrine
		if candidate == null or not candidate.is_available_for_hint():
			continue
		if candidate.buff_id == "heal":
			heal_shrine = _nearer(candidate, heal_shrine) as BuffShrine
		else:
			shrine = _nearer(candidate, shrine) as BuffShrine
			if candidate.buff_id == "defense":
				defense_shrine = _nearer(candidate, defense_shrine) as BuffShrine
	if hp <= 0.30 and not _low_hp:
		var aid := _nearer(heal_shrine, recovery) if heal_shrine != null else recovery
		if aid != null:
			var name_text := "회복 성소가" if aid is BuffShrine else "회복 아이템이"
			if _show("heal", "HP가 낮아요! %s에 %s 있어요." % [_direction(aid.global_position), name_text], 12.0, Color("#ffaf9c")):
				_low_hp = true
				return
		elif defense_shrine != null:
			if _show("heal", "HP가 낮아요! %s에 방어 성소가 있어요." % _direction(defense_shrine.global_position), 12.0, Color("#ffaf9c")):
				_low_hp = true
				return
		elif _show("heal", "HP가 낮아요! 적과 거리를 벌리세요.", 12.0, Color("#ffaf9c")):
			_low_hp = true
			return
	if boss != null and _show("boss", "보스가 %s에 나타났어요!" % _direction(boss.global_position), 2.5, Color("#ffae78")):
		_boss_seen[boss.get_instance_id()] = true
		return
	var skills := player.get_node_or_null("SkillManager")
	if close >= 4 and skills != null and skills.is_ultimate_ready():
		if _show("ultimate", "적이 모였어요. 필살기를 사용할 수 있어요!", 18.0):
			return
	if close >= 5 and pressure.length() >= close * 0.58:
		var gap := player.global_position - Vector3(pressure.x, 0, pressure.y).normalized() * 4.0
		if absf(gap.x) < 62.0 and absf(gap.z) < 62.0 and _show("escape", "적이 몰렸어요. %s로 거리를 벌리세요." % _direction(gap), 20.0):
			return
	if xp != null and GameData.player_level % 2 == 0 and GameData.player_current_xp >= GameData.player_xp_to_next * 0.8:
		if _show("xp", "다음 증강이 가까워요. %s의 경험치를 모으세요." % _direction(xp.global_position), 20.0):
			return
	if shrine != null:
		var name_text := str(GameData.get_shrine_buff_definition(shrine.buff_id).get("name", "버프 성소"))
		_show("shrine", "%s에 %s 성소가 있어요." % [_direction(shrine.global_position), name_text], 25.0)

func announce_boss_phase(message: String) -> void:
	_show("boss_phase", message, 0.0, Color("#ffbb79"), true)


func warn_boss_attack() -> void:
	_show("danger", "보스 공격! 붉은 범위 밖으로 피하세요.", 3.0, Color("#ff9078"), true)

func _show(key: String, message: String, cooldown: float, color := Color("#fff0bd"), urgent := false) -> bool:
	var now := GameManager.battle_time
	if now < float(_cooldowns.get(key, 0.0)):
		return false
	if not urgent and now < float(_cooldowns.get("global", 0.0)):
		return false
	_cooldowns[key] = now + cooldown
	_cooldowns["global"] = now + 5.0
	_label.text = message
	_label.add_theme_color_override("font_color", color)
	_display_remaining = 3.5
	_layout_banner()
	_panel.show()
	return true

func _nearer(candidate: Node3D, current: Node3D) -> Node3D:
	var distance := player.global_position.distance_squared_to(candidate.global_position)
	if distance > 324.0:
		return current
	if current == null or distance < player.global_position.distance_squared_to(current.global_position):
		return candidate
	return current

func _direction(point: Vector3) -> String:
	var camera := player.get_viewport().get_camera_3d()
	if camera == null:
		return "주변"
	var offset := point - player.global_position
	var right := camera.global_basis.x.slide(Vector3.UP).normalized().dot(offset)
	var up := -camera.global_basis.z.slide(Vector3.UP).normalized().dot(offset)
	if maxf(absf(right), absf(up)) < 0.6:
		return "바로 근처"
	if absf(right) > absf(up):
		return "왼쪽" if right < 0.0 else "오른쪽"
	return "화면 아래쪽" if up < 0.0 else "화면 위쪽"

