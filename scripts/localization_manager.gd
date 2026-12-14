extends Node

signal locale_changed(locale: String)

const SETTINGS_PATH := "user://freesurvivor_preferences.cfg"
const SETTINGS_SECTION := "preferences"
const LANGUAGE_KEY := "language"
const SUPPORTED_LOCALES := ["ko", "en", "zh_CN"]

var current_locale: String = "ko"


func _ready() -> void:
	var config := ConfigFile.new()
	var load_error := config.load(SETTINGS_PATH)
	if load_error == OK and config.has_section_key(SETTINGS_SECTION, LANGUAGE_KEY):
		current_locale = _normalize_locale(str(config.get_value(SETTINGS_SECTION, LANGUAGE_KEY, "ko")))
	else:
		current_locale = _locale_from_system(OS.get_locale())
	TranslationServer.set_locale(current_locale)


func set_locale(locale: String) -> void:
	var normalized := _normalize_locale(locale)
	var changed := normalized != current_locale
	current_locale = normalized
	TranslationServer.set_locale(current_locale)
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value(SETTINGS_SECTION, LANGUAGE_KEY, current_locale)
	var save_error := config.save(SETTINGS_PATH)
	if save_error != OK:
		push_warning("Could not save language preference: %s" % error_string(save_error))
	if changed:
		locale_changed.emit(current_locale)


func translate_content(prefix: String, identifier: String, content_field: String, fallback: String) -> String:
	var key := "%s_%s_%s" % [prefix, identifier.to_upper(), content_field.to_upper()]
	var translated := TranslationServer.translate(key, current_locale)
	return fallback if translated == key else translated


func _locale_from_system(system_locale: String) -> String:
	var locale := system_locale.replace("-", "_").to_lower()
	if locale.begins_with("ko"):
		return "ko"
	if locale.begins_with("en"):
		return "en"
	if locale.begins_with("zh"):
		return "zh_CN"
	return "en"


func _normalize_locale(locale: String) -> String:
	var normalized := locale.replace("-", "_")
	if normalized in SUPPORTED_LOCALES:
		return normalized
	return _locale_from_system(normalized)
