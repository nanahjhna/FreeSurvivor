extends Node

const CHARACTER_FOLDER := "res://data/characters"
const CHARACTER_MANIFEST_PATH := "res://data/characters/character_manifest.tres"
var _by_id: Dictionary = {}
var _aliases: Dictionary = {}


func _ready() -> void:
	_scan_folder()
	validate_refs()


func _scan_folder() -> void:
	_by_id.clear()
	_aliases.clear()
	var file_set: Dictionary = {}
	for file_name in ResourceLoader.list_directory(CHARACTER_FOLDER):
		file_set[str(file_name)] = true
	# ResourceLoader.list_directory() can use a stale editor/PCK listing for
	# newly added .tres files. DirAccess sees the project directory directly
	# during editor, desktop and exported runtime scans.
	var directory := DirAccess.open(CHARACTER_FOLDER)
	if directory != null:
		directory.list_dir_begin()
		var directory_file := directory.get_next()
		while not directory_file.is_empty():
			if not directory.current_is_dir():
				file_set[directory_file] = true
			directory_file = directory.get_next()
		directory.list_dir_end()
	var files: Array = file_set.keys()
	files.sort()
	for file_name in files:
		if file_name.get_extension().to_lower() != "tres" or str(file_name).ends_with("_augments.tres"):
			continue
		var path := CHARACTER_FOLDER.path_join(file_name)
		if path == CHARACTER_MANIFEST_PATH:
			continue
		_register_path(path)
	# Exported PCKs may not expose directory entries at runtime. The manifest
	# keeps the resource search data-driven without duplicating character IDs in
	# gameplay code.
	var manifest := ResourceLoader.load(CHARACTER_MANIFEST_PATH) as Resource
	if manifest != null:
		var manifest_characters: Variant = manifest.get("characters")
		if manifest_characters is Array:
			for character_value in manifest_characters:
				var character := character_value as CharacterData
				if character != null and not _by_id.has(character.id):
					register(character)
	# Some Android/PCK and headless runtime environments can load a resource by
	# its exact path but do not expose directory entries to list_directory().
	# Use the canonical runtime character IDs as a fallback manifest so registry
	# data (including animation aliases) is still available without hardcoding
	# character IDs in gameplay code.
	if _by_id.is_empty():
		var data_node := get_node_or_null("/root/GameData")
		var definitions: Variant = data_node.get("characters") if data_node != null else {}
		if definitions is Dictionary:
			var ids: Array = definitions.keys()
			ids.sort()
			for character_id in ids:
				_register_path(CHARACTER_FOLDER.path_join(str(character_id) + ".tres"))

func _register_path(path: String) -> void:
	if not ResourceLoader.exists(path):
		return
	var character := ResourceLoader.load(path) as CharacterData
	if character == null:
		push_warning("CharacterRegistry가 CharacterData를 읽지 못했습니다: " + path)
		return
	register(character)


func register(character: CharacterData) -> bool:
	if character == null or character.id.strip_edges().is_empty():
		push_warning("CharacterRegistry: ID가 비어 있는 리소스는 등록할 수 없습니다.")
		return false
	if _by_id.has(character.id):
		push_warning("CharacterRegistry: 중복 ID " + character.id)
		return false
	_by_id[character.id] = character
	if not character.legacy_id.is_empty():
		if _aliases.has(character.legacy_id):
			push_warning("CharacterRegistry: 중복 legacy_id " + character.legacy_id)
		else:
			_aliases[character.legacy_id] = character.id
	return true


func get_by_id(character_id: String) -> CharacterData:
	var canonical_id := str(_aliases.get(character_id, character_id))
	var resource: Variant = _by_id.get(canonical_id)
	return resource as CharacterData if resource is CharacterData else null


func all() -> Array[CharacterData]:
	var result: Array[CharacterData] = []
	var ids: Array = _by_id.keys()
	ids.sort()
	for canonical_id in ids:
		result.append(_by_id[canonical_id] as CharacterData)
	return result


func has(character_id: String) -> bool:
	return get_by_id(character_id) != null


func get_legacy_dictionary() -> Dictionary:
	var result: Dictionary = {}
	for character in all():
		var key := character.legacy_id if not character.legacy_id.is_empty() else character.id
		result[key] = character.to_legacy_dictionary()
	return result


func validate_refs() -> Array[String]:
	var issues: Array[String] = []
	for character in all():
		if character.model_scene == null:
			issues.append("%s: model_scene 누락" % character.id)
		if not character.skills.is_empty():
			for skill in character.skills:
				if skill == null:
					issues.append("%s: 비어 있는 내장 스킬 항목" % character.id)
				elif skill.implemented and skill.cast_type not in ["heal", "passive"] and skill.effect_scene == null:
					issues.append("%s/%s: 효과 씬 누락" % [character.id, skill.legacy_id])
				elif skill.implemented and not skill.animation_key.is_empty() and not character.animation_aliases.has(skill.animation_key):
					issues.append("%s/%s: animation_key '%s'가 animation_aliases에 없습니다" % [character.id, skill.legacy_id, skill.animation_key])
		else:
			for skill_id in character.skill_ids:
				if not SkillRegistry.has(skill_id):
					issues.append("%s: 등록되지 않은 스킬 참조 %s" % [character.id, skill_id])
	for issue in issues:
		push_warning("CharacterRegistry 참조 오류: " + issue)
	return issues
