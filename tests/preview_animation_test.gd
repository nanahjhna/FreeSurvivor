extends Node

var _failures: Array[String] = []


func _ready() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
		push_error("PREVIEW ANIMATION TEST: " + message)


func _wait_frames(count: int = 2) -> void:
	for _index in range(count):
		await get_tree().process_frame


func _check_player(player: PlayerCharacter, label: String) -> void:
	_check(player != null and is_instance_valid(player.model_animation_player), "%s AnimationPlayer missing" % label)
	if player == null or not is_instance_valid(player.model_animation_player):
		return
	var animation_player := player.model_animation_player
	var idle := str(player.model_clips.get("Idle", ""))
	_check(not idle.is_empty() and animation_player.has_animation(idle), "%s idle alias missing" % label)
	_check(animation_player.is_playing(), "%s idle animation is not playing" % label)
	_check(animation_player.process_mode == Node.PROCESS_MODE_ALWAYS, "%s AnimationPlayer is not always processing" % label)
	_check(player.model_clips.has("FlyingKick"), "%s FlyingKick alias missing" % label)
	_check(player.model_clips.has("PunchCombo"), "%s PunchCombo alias missing" % label)
	for key in ["Idle", "Walk", "Run", "FlyingKick", "HurricaneKick", "InsideCrescent", "FlyingKneePunch", "PunchCombo", "PunchElbow", "Hit", "Death"]:
		var clip_name := str(player.model_clips.get(key, ""))
		var clip := animation_player.get_animation(clip_name) if animation_player.has_animation(clip_name) else null
		var has_motion := false
		if clip != null:
			for track in clip.get_track_count():
				if clip.track_get_type(track) != Animation.TYPE_ROTATION_3D:
					continue
				var path := clip.track_get_path(track)
				var skeleton := animation_player.get_node(animation_player.root_node).get_node_or_null(NodePath(path.get_concatenated_names())) as Skeleton3D
				if skeleton == null or skeleton.find_bone(path.get_subname(0)) < 0:
					continue
				for sample in range(1, clip.track_get_key_count(track)):
					var first: Quaternion = clip.track_get_key_value(track, 0)
					var next: Quaternion = clip.track_get_key_value(track, sample)
					if absf(first.dot(next)) < 0.9999:
						has_motion = true
						break
				if has_motion:
					break
		_check(has_motion, "%s %s has no changing skeleton track" % [label, key])


func _run() -> void:
	var player_scene := load("res://scenes/player/player.tscn") as PackedScene
	_check(player_scene != null, "player scene unavailable")
	if player_scene != null:
		var player := player_scene.instantiate() as PlayerCharacter
		player.preview_only = true
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		player.is_combat_enabled = false
		add_child(player)
		player.set_character_appearance("char02")
		await _wait_frames(2)
		_check_player(player, "direct char02 preview")
		player.queue_free()

	var portrait_script := load("res://scenes/ui/character_portrait.gd")
	var portrait: Node = portrait_script.new()
	add_child(portrait)
	await _wait_frames(2)
	portrait.show_character("char02")
	await _wait_frames(3)
	var portrait_actor: PlayerCharacter = portrait.actor
	_check_player(portrait_actor, "character detail portrait")
	_check(portrait_actor != null and portrait_actor.current_appearance == "char02", "character detail did not load char02")
	portrait.queue_free()

	var select_scene := load("res://scenes/ui/character_select.tscn") as PackedScene
	var select := select_scene.instantiate() as Node
	add_child(select)
	await _wait_frames(2)
	var preview_parent := Control.new()
	select.add_child(preview_parent)
	select.call("_build_preview", preview_parent)
	select.call("_set_preview_class", "char02", {"color": Color(0.3, 0.52, 0.72)})
	await _wait_frames(3)
	var select_player: PlayerCharacter = select.preview_player
	_check_player(select_player, "hero detail preview")
	_check(select_player != null and select_player.current_appearance == "char02", "hero detail did not load char02")
	var char02: CharacterData = CharacterRegistry.get_by_id("char02")
	var skill_audio := preload("res://scripts/character_skill_audio.gd")
	if char02 != null:
		var char02_defaults := CharacterSkillDatabase.get_default_loadout("char02")
		_check(str(char02_defaults.get("e", "")) == "char02_arcane_burst", "char02 default E is Inside Crescent")
		var migrated_char02 := GameData.resolve_profile_loadout("char02", {
			"d": "char02_arcane_burst", "f": "char02_mana_recovery",
			"e": "char02_arcane_burst",
		}, {"d": true, "f": true})
		_check(not migrated_char02.has("d") and not migrated_char02.has("f") and str(migrated_char02.get("e", "")) == "char02_arcane_burst",
			"char02 old D/F values are ignored")
		for slot in CharacterSkillDatabase.COMBAT_SLOTS:
			var path := skill_audio.get_sound_path(char02, slot)
			_check(not path.is_empty() and load(path) is AudioStream, "char02 missing audio for " + slot)
		_check(char02.skill_voice_layer_slot.is_empty(), "char02 F sound must stay on its own slot")
		_check(is_equal_approx(skill_audio.get_meta_delay("e", {}, 2.0, char02), 0.25), "char02 E sound must follow animation speed")
	var flying_kick: SkillData = char02.skills[0] if char02 != null and not char02.skills.is_empty() else null
	select.call("_play_skill_preview", flying_kick, "char02_flying_kick", "q")
	await _wait_frames(1)
	_check(select_player.model_animation_player.current_animation == "InsideCrescent", "hero detail InsideCrescent did not start")
	_check(select_player.model_animation_player.is_playing(), "hero detail skill animation is not playing")
	if flying_kick != null:
		await get_tree().create_timer(flying_kick.impact_delay + 0.03, false).timeout
		_check_preview_stroke(select_player, "char02 q")
		select.call("_clear_preview_skill_effects")
	for hero in ["char01", "char02"]:
		select.call("_set_preview_class", hero, {})
		await _wait_frames(2)
		var loadout := CharacterSkillDatabase.get_starting_loadout(hero)
		var resources: Dictionary = select.call("_get_skill_resource_map", hero)
		for slot in CharacterSkillDatabase.COMBAT_SLOTS:
			var skill := resources[loadout[slot]] as SkillData
			select.call("_play_skill_preview", skill, loadout[slot], slot)
			var pack: Dictionary = select.call("_preview_pack_skill", skill, slot)
			_check(not pack.is_empty(), "%s %s preview pack missing" % [hero, slot])
			var times: PackedFloat32Array = pack.get("effect_sequence_delays", PackedFloat32Array())
			var at := skill.impact_delay if times.is_empty() else times[-1]
			await get_tree().create_timer(maxf(at, float(pack.get("dash_duration", 0.0))) + 0.065, false).timeout
			_check_preview_stroke(select_player, hero + " " + slot)
			select.call("_clear_preview_skill_effects")
	var test_profile_id := "preview-char02"
	GameData.character_profiles[test_profile_id] = {
		"id": test_profile_id,
		"class_id": "char02",
		"state": {}
	}
	select.selected_character_id = test_profile_id
	var skill_row := GridContainer.new()
	skill_row.columns = 3
	select.add_child(skill_row)
	select.call("_fill_skill_row", skill_row)
	var skill_card := skill_row.get_child(0) as Control if skill_row.get_child_count() > 0 else null
	var preview_button := skill_card.find_child("PreviewButton", true, false) as Button if skill_card != null else null
	_check(preview_button != null, "char02 skill preview button is missing")
	if preview_button != null:
		preview_button.emit_signal("pressed")
		await _wait_frames(1)
		_check(select_player.model_animation_player.current_animation == "InsideCrescent", "char02 skill preview button did not start InsideCrescent")
	var skill_card_button := skill_card.get_node_or_null("SkillCardButton") as Button if skill_card != null else null
	_check(skill_card_button != null, "char02 skill card button is missing")
	if skill_card_button != null:
		skill_card_button.emit_signal("pressed")
		await _wait_frames(1)
		_check(select_player.model_animation_player.current_animation == "InsideCrescent", "char02 skill card did not start InsideCrescent")
	GameData.character_profiles.erase(test_profile_id)
	select.queue_free()

	GameData.ensure_fixed_character_profiles()
	var actual_select := select_scene.instantiate() as Node
	add_child(actual_select)
	await _wait_frames(4)
	var roster_card_player: PlayerCharacter
	for candidate in actual_select.find_children("*", "PlayerCharacter", true, false):
		var candidate_player := candidate as PlayerCharacter
		if candidate_player != null and candidate_player.current_appearance == "char02":
			roster_card_player = candidate_player
			break
	_check_player(roster_card_player, "char02 roster card preview")
	var roster_viewport: SubViewport = null
	if roster_card_player != null:
		roster_viewport = roster_card_player.get_parent() as SubViewport
	var roster_camera: Camera3D = roster_viewport.get_camera_3d() if roster_viewport != null else null
	_check(roster_camera != null and roster_camera.name == "CardCamera", "roster card camera was replaced by the player camera")
	_check(roster_camera != null and roster_camera.projection == Camera3D.PROJECTION_ORTHOGONAL, "roster card camera is not orthographic")
	if roster_card_player != null:
		_check(not roster_card_player.camera_node.current, "roster card player camera is still current")
	actual_select.selected_character_id = "char02"
	actual_select.call("_show_intro")
	await _wait_frames(4)
	var actual_player: PlayerCharacter = actual_select.preview_player
	_check_player(actual_player, "actual char02 hero detail flow")
	_check(actual_player != null and actual_player.current_appearance == "char02", "actual hero detail did not load char02")
	if actual_player != null and is_instance_valid(actual_player.model_animation_player):
		_check(actual_player.model_animation_player.current_animation == "Idle", "actual hero detail Idle was not selected")
		var actual_button := actual_select.detail_skill_row.get_node("SkillCard_Q/SkillCardButton") as Button
		actual_button.pressed.emit()
		await get_tree().create_timer(0.46).timeout
		var preview_audio := actual_select.get("_preview_skill_audio") as AudioStreamPlayer
		_check(preview_audio != null and preview_audio.stream.resource_path == skill_audio.get_sound_path(char02, "q"), "char02 detail did not trigger Q audio")
		for skill in char02.skills:
			if skill.slot_key not in CharacterSkillDatabase.COMBAT_SLOTS:
				continue
			var card_path := "SkillCard_%s/SkillCardButton" % skill.slot_key.to_upper()
			var card_button := actual_select.detail_skill_row.get_node(card_path) as Button
			card_button.pressed.emit()
			var visual := actual_player.get_node_or_null("MartialSkillVisual") as MeshInstance3D
			_check(visual != null, "char02 %s did not mount motion VFX" % skill.slot_key)
			if visual == null:
				continue
			var clip_player := actual_player.model_animation_player
			_check(clip_player.current_animation_length > skill.motion_vfx_times[-1], "motion VFX exceeds clip length")
			var bones: PackedInt32Array = visual.get("_bones")
			_check(bones.size() == skill.motion_vfx_times.size() and not bones.has(-1), "motion VFX limb missing")
			var first_beat: float = skill.motion_vfx_times[0]
			for lead in [0.09, 0.05, 0.01]:
				clip_player.seek(first_beat - lead, true)
				visual.call("_process", 0.0)
			if skill.slot_key in ["w", "e", "r"]:
				_check(visual.mesh.get_surface_count() > 0, "motion VFX did not draw a moving limb trail")
			for beat in skill.motion_vfx_times:
				clip_player.seek(beat + 0.001, true)
				visual.call("_process", 0.0)
			_check(int(visual.get("_next_cue")) == skill.motion_vfx_times.size(), "motion VFX missed combo cues")
			var hitbox := skill.effect_scene.instantiate() as SkillEffectBase
			hitbox.apply_definition_visual(skill.to_game_dictionary())
			_check(not (hitbox.get_node("MeshInstance3D") as MeshInstance3D).visible, "legacy skill effect still visible")
			hitbox.free()
	actual_select.queue_free()
	if char02 != null:
		_check_combat_footprints(char02)
		await _check_char02_manual_ultimate()

	print("PREVIEW_ANIMATION_TEST_OK" if _failures.is_empty() else "PREVIEW_ANIMATION_TEST_FAILED: %s" % [_failures])
	get_tree().quit(0 if _failures.is_empty() else 1)


func _check_preview_stroke(player: Node, label: String) -> void:
	for child in player.get_children():
		if not child.get_meta("_preview_skill_effect", false) or child.is_queued_for_deletion():
			continue
		_check(not child is CollisionObject3D and child.find_children("*", "CollisionObject3D", true, false).is_empty(),
			label + " preview contains a collider")
		var stroke := child.get_node_or_null("ImpactStroke") as MeshInstance3D
		if stroke != null:
			var material := stroke.material_override as ShaderMaterial
			_check(float(material.get_shader_parameter("phase")) > 0.0, label + " stroke did not animate")
			return
	_check(false, label + " missing battle stroke")


func _check_combat_footprints(character: CharacterData) -> void:
	var world := Node3D.new()
	add_child(world)
	var caster := Node3D.new()
	caster.position = Vector3(3.0, 0.7, -2.0)
	world.add_child(caster)
	const REINA_VISUAL := preload("res://scenes/skills/reina_skill_visual.gd")
	var patterns := {"q": REINA_VISUAL.Shape.AIR_RING, "w": REINA_VISUAL.Shape.SPIN,
		"e": REINA_VISUAL.Shape.CRESCENT, "r": REINA_VISUAL.Shape.DASH}
	for skill in character.skills:
		var effect := skill.effect_scene.instantiate() as SkillEffectBase
		var definition := skill.to_game_dictionary()
		if skill.slot_key == "q":
			_check(is_equal_approx(skill.impact_delay, skill.motion_vfx_times[-1]),
				"char02 Q air burst is out of sync with the finishing hit")
		effect.configure_footprint(definition)
		effect.set_meta("effect_range", skill.range)
		effect.set_meta("range_multiplier", 1.2)
		world.add_child(effect)
		effect.cast(caster, null, Vector3.RIGHT, 1.0, definition)
		if patterns.has(skill.slot_key):
			var accent := effect.get_node_or_null("ReinaSkillVisual")
			_check(accent != null, "char02 %s missing dedicated cast VFX" % skill.slot_key)
			if accent != null:
				var quad := accent.get_child(0) as MeshInstance3D
				var shader := quad.material_override as ShaderMaterial
				_check(shader.get_shader_parameter("pattern") == patterns[skill.slot_key],
					"char02 %s cast VFX pattern mismatch" % skill.slot_key)
				if skill.slot_key == "q":
					_check(accent.global_basis.get_scale().is_equal_approx(Vector3.ONE),
						"char02 Q inherited the explosion collider's startup scale")
					_check(is_equal_approx(quad.scale.x, skill.range * SkillEffectBase.HITBOX_VISUAL_SCALE)
						and accent.global_position.y > caster.global_position.y,
						"char02 Q air burst is not at the world-space attack radius")
		var footprint := effect.get_node_or_null("DamageFootprint") as MeshInstance3D
		var guide := effect.get_node_or_null("DamageFootprintGuide") as MeshInstance3D
		var label := "char02 %s footprint" % skill.slot_key
		_check(footprint != null and footprint.visible, label + " did not mount")
		if footprint == null:
			effect.queue_free()
			continue
		var is_round := skill.slot_key in ["w", "q"]
		var material := footprint.material_override as ShaderMaterial
		_check(bool(material.get_shader_parameter("round_footprint")) == is_round, label + " shape mismatch")
		_check(guide == null, label + " still has a geometric guide")
		_check(is_equal_approx(footprint.global_position.y, caster.global_position.y + 0.055), label + " off ground")
		if skill.slot_key in ["r", "d", "f"]:
			var start := footprint.global_position
			effect.call("_physics_process", 1.0 / 60.0)
			var query: PhysicsShapeQueryParameters3D = effect.get("_hit_query")
			_check(footprint.global_position.x > start.x, label + " did not advance")
			_check(is_equal_approx(footprint.global_position.x, query.transform.origin.x), label + " did not follow swept query")
			_check(is_equal_approx(footprint.global_basis.z.length(), (query.shape as BoxShape3D).size.z), label + " did not match swept length")
		else:
			var collider := effect.get_node("CollisionShape3D") as CollisionShape3D
			_check(footprint.global_position.slide(Vector3.UP).is_equal_approx(collider.global_position.slide(Vector3.UP)), label + " collider center mismatch")
			if is_round:
				var radius := float(collider.shape.get("radius"))
				_check(is_equal_approx(footprint.global_basis.x.length(), radius * 2.0 * collider.global_basis.x.length()), label + " collider radius mismatch")
			else:
				_check(is_equal_approx(footprint.global_basis.z.length(), (collider.shape as BoxShape3D).size.z * collider.global_basis.z.length()), label + " collider box mismatch")
		effect.queue_free()
	world.queue_free()


func _check_char02_manual_ultimate() -> void:
	GameData.party_slots.assign(["char02"])
	GameData.call("_set_character_skill_set", "char02")
	GameData.player_level = GameData.get_skill_unlock_level_for_slot("r")
	GameManager.current_location = GameManager.Location.BATTLE
	GameManager.current_state = GameManager.GameState.PLAYING
	var actor := preload("res://scenes/player/player.tscn").instantiate() as PlayerCharacter
	add_child(actor)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 10.0
	add_child(camera)
	camera.look_at_from_position(Vector3(4, 7, 6), Vector3.ZERO)
	camera.make_current()
	var manager := preload("res://scenes/skills/skill_manager.gd").new()
	actor.add_child(manager)
	manager.auto_battle_enabled = false
	var skill_id := GameData.get_equipped_skill("r")
	_check(GameData.is_survival_skill_unlocked(skill_id), "char02 ultimate unavailable at unlock level")
	manager.ultimate_charge = 99.0
	_check(not manager.try_cast("r"), "char02 ultimate cast before full gauge")
	manager.ultimate_charge = manager.get_ultimate_charge_max()
	_check(manager.get_ultimate_status().get("ready", false), "char02 manual ultimate HUD unavailable")
	_check(not manager.get_ultimate_status().get("auto_cast_ready", true), "auto ultimate ready while auto battle is off")
	manager.press_skill("r")
	_check(is_zero_approx(manager.ultimate_charge), "char02 manual R did not consume gauge")
	_check(manager.get_cooldown("r") > 0.0, "char02 manual R did not start cooldown")
	_check(actor.model_animation_player.current_animation == actor.model_clips["FlyingKick"], "char02 manual R did not start its clip")
	_check(actor.get_node_or_null("MartialSkillVisual") != null, "char02 manual R did not start martial VFX")
	var found_impact := false
	for _index in range(300):
		await get_tree().physics_frame
		for effect in get_children():
			if effect is SkillEffectBase and effect.damage_source == skill_id:
				found_impact = effect.get_node_or_null("DamageFootprint") != null
				break
		if found_impact:
			break
	_check(found_impact, "char02 manual R did not release its damage effect and footprint")
	await _wait_frames(3)
	camera.queue_free()
	actor.queue_free()
