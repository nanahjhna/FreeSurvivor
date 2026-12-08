extends RefCounted

## Shared skill-audio rules used by stage combat and hero-detail previews.
## Keeping the slot map, impact timing and level consistent prevents previews
## from drifting away from the sound heard during an actual cast.
const IMPACT_SLOTS := ["q", "e", "d", "r"]
const BUS_NAME := "SkillSFX"
const VOLUME_DB := -9.0
const HIGH_CUTOFF_HZ := 6000.0


static func get_bus_name() -> String:
	_ensure_bus()
	return BUS_NAME if AudioServer.get_bus_index(BUS_NAME) >= 0 else "SFX"


static func _ensure_bus() -> void:
	var bus_index := AudioServer.get_bus_index(BUS_NAME)
	if bus_index < 0:
		AudioServer.add_bus()
		bus_index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus_index, BUS_NAME)
	var send_bus := "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	AudioServer.set_bus_send(bus_index, send_bus)
	for effect_index in range(AudioServer.get_bus_effect_count(bus_index)):
		if AudioServer.get_bus_effect(bus_index, effect_index) is AudioEffectLowPassFilter:
			return
	var low_pass := AudioEffectLowPassFilter.new()
	low_pass.cutoff_hz = HIGH_CUTOFF_HZ
	low_pass.resonance = 0.25
	AudioServer.add_bus_effect(bus_index, low_pass, 0)


static func get_sound_path(character: CharacterData, slot_key: String) -> String:
	if character == null or character.skill_sounds.is_empty():
		return ""
	var slot := slot_key.to_lower()
	return str(character.skill_sounds.get(slot, ""))


static func get_meta_delay(slot_key: String, meta: Dictionary, playback_rate: float = 1.0, character: CharacterData = null) -> float:
	if character != null and character.skill_sound_delays.has(slot_key.to_lower()):
		return maxf(0.0, float(character.skill_sound_delays[slot_key.to_lower()])) / maxf(0.01, playback_rate)
	if not IMPACT_SLOTS.has(slot_key.to_lower()):
		return 0.0
	var impact_times := PackedFloat32Array(meta.get("effect_sequence_delays", PackedFloat32Array()))
	var impact_delay := float(meta.get("impact_delay", 0.0))
	if not impact_times.is_empty():
		impact_delay = impact_times[0]
	return maxf(0.0, impact_delay) / maxf(0.01, playback_rate)


static func get_skill_delay(slot_key: String, skill: SkillData, playback_rate: float = 1.0, character: CharacterData = null) -> float:
	if skill == null:
		return get_meta_delay(slot_key, {}, playback_rate, character)
	var impact_delay := float(skill.impact_delay)
	if not skill.effect_sequence_delays.is_empty():
		impact_delay = skill.effect_sequence_delays[0]
	return get_meta_delay(slot_key, {
		"impact_delay": impact_delay,
		"effect_sequence_delays": PackedFloat32Array(),
	}, playback_rate, character)
