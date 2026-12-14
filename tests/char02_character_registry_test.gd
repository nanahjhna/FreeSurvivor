extends SceneTree

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("CHAR02 CHARACTER TEST: " + message)


func _run() -> void:
	var registry := root.get_node("CharacterRegistry")
	var character = registry.get_by_id("char02")
	_check(character != null, "char02가 CharacterRegistry에 등록되지 않았습니다.")
	if character == null:
		quit(1)
		return

	_check(registry.get_by_id("mage") == character, "char02 legacy_id 별칭 mage가 끊겼습니다.")
	_check(character.display_name == "레이나", "char02 표시 이름이 레이나가 아닙니다.")
	_check(character.model_scene != null, "char02 모델 씬이 비어 있습니다.")
	_check(CharacterSkillDatabase.get_skill_ids("char02").size() == 4, "char02 전투 스킬이 Q/W/E/R 4개가 아닙니다.")
	_check(not registry.validate_refs().has("char02: 모델 씬 누락"), "char02 모델 참조 검증에 실패했습니다.")
	var slot_names: Dictionary = {}
	for skill in character.skills:
		slot_names[str(skill.slot_key)] = str(skill.display_name)
	_check(str(slot_names.get("q", "")) == "인사이드 크레센트", "char02 Q가 인사이드 크레센트가 아닙니다.")
	_check(str(slot_names.get("r", "")) == "날아차기", "char02 R이 날아차기가 아닙니다.")
	_check(str(slot_names.get("e", "")) == "뒤돌려차기", "char02 E가 뒤돌려차기가 아닙니다.")
	var char02_defaults := CharacterSkillDatabase.get_default_loadout("char02")
	_check(str(char02_defaults.get("e", "")) == "char02_arcane_burst", "char02 E 기본 ID가 인사이드 크레센트가 아닙니다.")
	_check(not char02_defaults.has("d") and not char02_defaults.has("f"), "char02 기본 장착에 D/F가 남아 있습니다.")

	var loader := preload("res://scripts/character_animation_source.gd")
	var source = loader.get_source_library(character.animation_source_path)
	_check(source != null, "char02 공유 애니메이션 원본을 읽지 못했습니다.")
	for clip_name in [
		"Standing_Idle",
		"Standing_Walk_Forward",
		"Standing_Run_Forward",
		"Flying_Kick",
		"Hurricane_Kick",
		"Inside_Crescent_Kick",
		"Flying_Knee_Punch_Combo",
		"Punch_Combo",
		"Punch_To_Elbow_Combo",
		"Punch_Jab",
		"Punch_Cross",
		"Standing_Melee_Kick",
		"Hit_Chest",
		"Death_D"
	]:
		_check(source != null and source.has_animation(clip_name), "공유 애니메이션 클립 누락: %s" % clip_name)

	var model := character.model_scene.instantiate() as Node3D
	_check(model != null, "char02 모델 인스턴스를 만들지 못했습니다.")
	if model != null:
		root.add_child(model)
		var animation_player := AnimationPlayer.new()
		animation_player.root_node = NodePath("..")
		model.add_child(animation_player)
		loader.apply_to(model, animation_player, character)
		for alias in ["Idle", "Walk", "Run", "FlyingKick", "HurricaneKick", "InsideCrescent", "FlyingKneePunch", "PunchCombo", "PunchElbow", "PunchJab", "PunchCross", "StandingMeleeKick", "Hit", "Death"]:
			_check(animation_player.has_animation(alias), "리타게팅 애니메이션 alias 누락: %s" % alias)
		model.free()

	print("CHAR02_CHARACTER_TEST_OK" if _failures == 0 else "CHAR02_CHARACTER_TEST_FAILED")
	quit(0 if _failures == 0 else 1)
