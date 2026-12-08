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
		for slot in CharacterSkillDatabase.COMBAT_SLOTS:
			var path := skill_audio.get_sound_path(char02, slot)
			_check(not path.is_empty() and load(path) is AudioStreamMP3, "char02 missing audio for " + slot)
		_check(char02.skill_voice_layer_slot.is_empty(), "char02 F sound must stay on its own slot")
		_check(is_equal_approx(skill_audio.get_meta_delay("e", {}, 2.0, char02), 0.685), "char02 E sound must follow animation speed")
	var flying_kick: SkillData = char02.skills[0] if char02 != null and not char02.skills.is_empty() else null
	select.call("_play_skill_preview", flying_kick, "char02_flying_kick", "q")
	await _wait_frames(1)
	_check(select_player.model_animation_player.current_animation == "FlyingKick", "hero detail FlyingKick did not start")
	_check(select_player.model_animation_player.is_playing(), "hero detail skill animation is not playing")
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
		_check(select_player.model_animation_player.current_animation == "FlyingKick", "char02 skill preview button did not start FlyingKick")
	var skill_card_button := skill_card.get_node_or_null("SkillCardButton") as Button if skill_card != null else null
	_check(skill_card_button != null, "char02 skill card button is missing")
	if skill_card_button != null:
		skill_card_button.emit_signal("pressed")
		await _wait_frames(1)
		_check(select_player.model_animation_player.current_animation == "FlyingKick", "char02 skill card did not start FlyingKick")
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
			var card_path := "SkillCard_%s/SkillCardButton" % skill.slot_key.to_upper()
			var card_button := actual_select.detail_skill_row.get_node(card_path) as Button
			if skill.slot_key in ["d", "f"]:
				card_button = card_button.find_child("PreviewButton", true, false) as Button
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
			if skill.slot_key in ["w", "d", "f"]:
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

	print("PREVIEW_ANIMATION_TEST_OK" if _failures.is_empty() else "PREVIEW_ANIMATION_TEST_FAILED: %s" % _failures)
	get_tree().quit(0 if _failures.is_empty() else 1)
