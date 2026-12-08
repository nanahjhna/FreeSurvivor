extends Node

signal skill_cooldown_updated(skill_key: String, current_cd: float, max_cd: float)
signal skill_auto_cast(skill_key: String)
signal ultimate_charge_updated(current: float, max_charge: float)

enum CastResult {
	SUCCESS,
	QUEUED,
	COOLDOWN,
	OUT_OF_RANGE,
	INVALID_TARGET,
	INSUFFICIENT_TARGETS,
	INSUFFICIENT_GAUGE,
	BUSY,
	DISABLED,
	FAILED,
}

enum CastPriority {
	NORMAL_ATTACK = 10,
	NORMAL_HEAL = 20,
	ULTIMATE = 30,
	EMERGENCY_HEAL = 40,
	MANUAL = 50,
}

var cooldowns: Dictionary = {
	"q": 0.0,
	"w": 0.0,
	"e": 0.0,
	"r": 0.0,
	"d": 0.0,
	"f": 0.0
}

var player: Node3D = null
var auto_battle_enabled: bool = true
## Per-slot switches are intentionally runtime-only; the global auto switch still gates all of them.
var skill_auto_enabled: Dictionary = {
	"q": true, "w": true, "e": true, "r": true, "d": true, "f": true
}
var _auto_battle_timer: float = 0.0
var ultimate_charge: float = 0.0
var _cooldown_ui_timer: float = 0.0
var _ultimate_ui_timer: float = 0.0
var _manual_priority_timer: float = 0.0
var _manual_action_active := false
var _queued_skill_key: String = ""
var _queued_skill_is_auto := false
var _queued_skill_priority: int = 0
var _queued_skill_expires_at: int = 0
var _ultimate_target_count_cache: int = 0
var _ultimate_target_count_cached_at: int = -100000
var _debug_enabled := OS.is_debug_build()
var _last_debug_state: Dictionary = {}
var _auto_cast_counts: Dictionary = {}
var _ultimate_cast_count: int = 0
const AUTO_BATTLE_INTERVAL := 0.10
const MANUAL_INPUT_GRACE_SECONDS := 0.15
const AUTO_QUEUE_LIFETIME_SECONDS := 1.0
## R is the charged ultimate slot. Auto-casting also requires a useful combat condition.
const ULTIMATE_SLOT := "r"
const ULTIMATE_CHARGE_MAX := 100.0
const ULTIMATE_CHARGE_PER_SECOND := 2.0
const ULTIMATE_CHARGE_PER_KILL := 10.0
const ULTIMATE_AUTO_MIN_TARGETS := 3
const ULTIMATE_EMERGENCY_HP_RATIO := 0.35
const ENEMY_SCAN_INTERVAL := 0.10
const BASE_SKILL_RANGE_MULTIPLIER := 1.15
## Damage augments also make the impact volume read larger in combat.
const DAMAGE_TO_RANGE_SCALE := 0.60
var _enemy_scan_timer := 0.0
var _enemy_snapshot: Array[Node3D] = []
var _effect_scene_cache: Dictionary = {}
var _skill_sound_streams: Dictionary = {}
var _missing_skill_sounds: Dictionary = {}
## These slots sound better at the moment of impact. W/F use the cast start.
const CHARACTER_SKILL_AUDIO := preload("res://scripts/character_skill_audio.gd")
const MARTIAL_VFX := preload("res://scenes/skills/martial_skill_visual.gd")

func _ready():
	player = get_parent() as Node3D
	if GameManager.has_signal("kill_count_changed"):
		GameManager.kill_count_changed.connect(_on_kill_count_changed)
	if GameManager.has_signal("state_changed"):
		GameManager.state_changed.connect(_on_game_state_changed)
	if GameManager.has_signal("location_changed"):
		GameManager.location_changed.connect(_on_location_changed)
	if player != null and player.has_signal("died"):
		player.died.connect(_clear_skill_queue)

func _process(delta: float):
	if GameManager.current_location != GameManager.Location.BATTLE:
		return
	if GameManager.current_state != GameManager.GameState.PLAYING:
		return
	
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
		return
	if player.is_dead:
		return
	if ultimate_charge < ULTIMATE_CHARGE_MAX:
		ultimate_charge = minf(ULTIMATE_CHARGE_MAX, ultimate_charge + ULTIMATE_CHARGE_PER_SECOND * delta)
	_ultimate_ui_timer += delta
	if _ultimate_ui_timer >= 0.10:
		_ultimate_ui_timer = 0.0
		emit_signal("ultimate_charge_updated", ultimate_charge, ULTIMATE_CHARGE_MAX)
	_refresh_enemy_snapshot(delta)
	_manual_priority_timer = maxf(0.0, _manual_priority_timer - delta)
	# Manual grace starts after the manual action ends, not at keypress time.
	if _manual_action_active:
		if player == null or not is_instance_valid(player) or not player.is_skill_animation_busy():
			_manual_action_active = false
			_manual_priority_timer = MANUAL_INPUT_GRACE_SECONDS
	
	# Update cooldown values every frame but refresh the HUD at 10 Hz.
	_cooldown_ui_timer += delta
	var refresh_cooldown_ui := _cooldown_ui_timer >= 0.10
	if refresh_cooldown_ui:
		_cooldown_ui_timer = 0.0
	for key in cooldowns:
		if cooldowns[key] > 0.0:
			cooldowns[key] = max(0.0, cooldowns[key] - delta)
			if refresh_cooldown_ui or cooldowns[key] <= 0.0:
				var max_cd := get_max_cooldown(key)
				emit_signal("skill_cooldown_updated", key, cooldowns[key], max_cd)
	# Keyboard shortcuts still go through the exact same public function as buttons.
	for key in cooldowns:
		if Input.is_action_just_pressed("skill_" + str(key)):
			press_skill(key)
	if _process_queued_skill():
		return
	
	if auto_battle_enabled:
		_run_auto_battle(delta)

func press_skill(key: String):
	var skill := GameData.get_equipped_skill(key)
	if not GameData.skill_meta.has(skill):
		return
	if key == ULTIMATE_SLOT and not _is_manual_ultimate(GameData.skill_meta[skill]):
		return
	if not GameData.is_survival_skill_unlocked(skill):
		UiFeedback.show_info("서바이벌 Lv.%d에 해금됩니다." % GameData.skill_meta[skill].unlock_level)
		return
	var result := cast_skill(key, null, false)
	if result not in [CastResult.SUCCESS, CastResult.QUEUED]:
		var cd := get_cooldown(key)
		if cd > 0.05:
			UiFeedback.show_info("%s 스킬 쿨타임이 %.1f초 남았습니다." % [key.to_upper(), cd])
		elif player and is_instance_valid(player):
			if str(GameData.skill_meta.get(skill, {}).get("cast_type", "")) == "heal" and player.current_hp >= player.max_hp:
				UiFeedback.show_info("체력이 가득 찼습니다.")

## Compatibility wrapper for older callers. New decision code uses cast_skill().
func try_cast(skill_key: String, target: Node3D = null, is_automatic: bool = false) -> bool:
	var result := cast_skill(skill_key, target, is_automatic)
	return result in [CastResult.SUCCESS, CastResult.QUEUED]


func cast_skill(skill_key: String, target: Node3D = null, is_automatic: bool = false) -> CastResult:
	if GameManager.current_location != GameManager.Location.BATTLE:
		return CastResult.DISABLED
	if GameManager.current_state != GameManager.GameState.PLAYING:
		return CastResult.DISABLED
	if not cooldowns.has(skill_key):
		return CastResult.FAILED
	if is_automatic and (not auto_battle_enabled or not is_skill_auto_enabled(skill_key)):
		return CastResult.DISABLED
	var ability_id := GameData.get_equipped_skill(skill_key)
	if not GameData.is_survival_skill_unlocked(ability_id):
		return CastResult.DISABLED
	var meta: Dictionary = GameData.skill_meta.get(ability_id, {})
	if skill_key == ULTIMATE_SLOT and not is_automatic and not _is_manual_ultimate(meta):
		return CastResult.DISABLED
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player")
	if player == null or not is_instance_valid(player) or player.is_dead:
		return CastResult.DISABLED
	if cooldowns[skill_key] > 0.0:
		return CastResult.COOLDOWN
	if skill_key == ULTIMATE_SLOT and ultimate_charge < ULTIMATE_CHARGE_MAX - 0.001:
		if not is_automatic:
			UiFeedback.show_info("필살 게이지 %d%% — 가득 차면 사용할 수 있습니다." % int(ultimate_charge))
		_debug_log("R: GAUGE_NOT_FULL (%d/100)" % int(ultimate_charge))
		return CastResult.INSUFFICIENT_GAUGE
	if meta.is_empty():
		return CastResult.FAILED
	var cast_type := str(meta.get("cast_type", ""))
	if cast_type == "heal" and player.current_hp >= player.max_hp:
		return CastResult.FAILED
	if cast_type != "heal" and str(meta.get("effect_scene", "")).is_empty():
		push_warning("스킬 효과 씬이 등록되지 않았습니다: %s" % ability_id)
		return CastResult.FAILED
	if is_automatic:
		# Automatic casts are checked again after queue delay. Manual casts keep
		# their existing behavior and intentionally bypass these safety gates.
		if skill_key == ULTIMATE_SLOT:
			if not _can_auto_cast_ultimate(meta):
				_debug_log("R: AUTO_GATE_BLOCKED")
				return CastResult.INSUFFICIENT_TARGETS
		elif _is_area_skill(meta):
			if not _can_auto_cast_area_skill(skill_key, meta):
				return CastResult.INSUFFICIENT_TARGETS
		elif cast_type not in ["heal", "buff", "passive"]:
			var live_target := _get_auto_attack_target(target, _get_skill_effect_range(meta))
			if live_target == null:
				return CastResult.OUT_OF_RANGE
			target = live_target
	if player.is_skill_animation_busy():
		var priority := _get_cast_priority(skill_key, meta, is_automatic)
		if _register_skill_queue(skill_key, is_automatic, priority) >= 0:
			return CastResult.QUEUED
		return CastResult.BUSY
	if skill_key == ULTIMATE_SLOT:
		# Refresh the informational target count for the HUD after the final gate.
		var ultimate_reach := _get_skill_effect_range(meta)
		var live_targets := _count_live_nearby_enemies(ultimate_reach)
		_ultimate_target_count_cache = live_targets
		_ultimate_target_count_cached_at = Time.get_ticks_msec()
	_clear_skill_queue()
	cooldowns[skill_key] = float(GameData.skill_cooldowns.get(ability_id, meta.get("base_cd", 1.0)))
	emit_signal("skill_cooldown_updated", skill_key, cooldowns[skill_key], get_max_cooldown(skill_key))
	if skill_key == ULTIMATE_SLOT:
		ultimate_charge = 0.0
		_ultimate_cast_count += 1
		emit_signal("ultimate_charge_updated", ultimate_charge, ULTIMATE_CHARGE_MAX)
		_debug_log("R: CAST_SUCCESS")
	if not is_automatic:
		_manual_action_active = true
	var playback_rate: float = player.get_skill_playback_rate()
	if cast_type == "heal":
		player.play_skill_animation(skill_key, ability_id, PackedFloat32Array(), Callable(), playback_rate, Vector3.ZERO)
		player.heal(player.max_hp * float(meta.get("heal_ratio", 0.2)))
		if is_automatic:
			_auto_cast_counts[skill_key] = int(_auto_cast_counts.get(skill_key, 0)) + 1
			skill_auto_cast.emit(skill_key)
		return CastResult.SUCCESS
	_play_character_skill_sound(skill_key, meta, playback_rate)
	_play_attack_skill(skill_key, ability_id, meta, target, playback_rate)
	if is_automatic:
		_auto_cast_counts[skill_key] = int(_auto_cast_counts.get(skill_key, 0)) + 1
		skill_auto_cast.emit(skill_key)
	return CastResult.SUCCESS


func _play_attack_skill(skill_key: String, ability_id: String, meta: Dictionary, target: Node3D, playback_rate: float) -> void:
	var definition := _prepare_skill_definition(ability_id, meta)
	var damage_multiplier := _get_skill_total_multiplier(ability_id, definition)
	var impact_times := PackedFloat32Array(meta.get("effect_sequence_delays", PackedFloat32Array()))
	var impacts: Array[Dictionary] = []
	if impact_times.is_empty():
		impact_times.append(maxf(0.0, float(meta.get("impact_delay", 0.0))))
		impacts.append(definition)
	else:
		var ratios := PackedFloat32Array(meta.get("effect_sequence_damage_ratios", PackedFloat32Array()))
		var base_ratio := maxf(0.001, float(meta.get("base_dmg_ratio", 1.0)))
		for index in impact_times.size():
			var impact := definition.duplicate()
			impact["effect_sequence_index"] = index
			if index < ratios.size():
				impact["resolved_damage"] = float(definition["resolved_damage"]) * ratios[index] / base_ratio
			impacts.append(impact)

	var directional := str(meta.get("cast_type", "")) in ["wave", "volley", "flame", "burst", "projectile"]
	var reach := float(definition["effect_range"])
	if directional and not is_instance_valid(target):
		target = _nearest_enemy(reach)
	var direction := _get_cast_direction(target)
	var dash_distance := maxf(0.0, float(meta.get("dash_distance", 0.0)))
	var dash_duration := maxf(0.0, float(meta.get("dash_duration", 0.0)))
	if dash_distance > 0.0 and dash_duration > 0.0:
		# Match the animation clock so the hit lands at the dash destination.
		player.start_skill_dash(direction, dash_distance, maxf(0.01, dash_duration / maxf(0.01, playback_rate)))
	var shield_ratio := maxf(0.0, float(meta.get("shield_magic_ratio", 0.0)))
	var shield_duration := maxf(0.0, float(meta.get("shield_duration", 0.0)))
	if shield_ratio > 0.0 and shield_duration > 0.0 and player.has_method("grant_skill_shield"):
		var magic_power := _get_skill_attack_power(definition)
		player.grant_skill_shield(magic_power * shield_ratio, shield_duration)
	var defense_buff_ratio := maxf(0.0, float(meta.get("defense_buff_ratio", 0.0)))
	var defense_buff_duration := maxf(0.0, float(meta.get("defense_buff_duration", 0.0)))
	if defense_buff_ratio > 0.0 and defense_buff_duration > 0.0 and player.has_method("grant_defense_buff"):
		player.grant_defense_buff(defense_buff_ratio, defense_buff_duration)
	var facing := direction if directional else Vector3.ZERO
	var aim := {
		"target": weakref(target) if is_instance_valid(target) else null,
		"direction": direction,
		"update_facing": false,
	}
	var on_impact := _release_skill_impact.bind(ability_id, impacts, aim, damage_multiplier, directional)
	if player.play_skill_animation(skill_key, ability_id, impact_times, on_impact, playback_rate, facing):
		aim["update_facing"] = directional
		MARTIAL_VFX.start(player, player.character_model, player.model_animation_player,
			str(meta.get("motion_vfx", "")), meta.get("motion_vfx_times", PackedFloat32Array()),
			Color.from_string(str(meta.get("visual_color", "")), Color.WHITE))
		return
	# Allow data-only skills or missing model clips to keep their registered effects.
	for index in impact_times.size():
		var delay := maxf(0.0, impact_times[index]) / playback_rate
		if delay > 0.0:
			get_tree().create_timer(delay, false).timeout.connect(on_impact.bind(index))
		else:
			on_impact.call(index)


func _prepare_skill_definition(skill_id: String, definition: Dictionary) -> Dictionary:
	var prepared := definition.duplicate(true)
	prepared["skill_id"] = skill_id
	prepared["resolved_damage"] = _get_skill_attack_power(prepared) * GameData.get_skill_damage_multiplier(skill_id) * GameData.attack_damage_mult * _get_survival_skill_multiplier(skill_id, prepared)
	prepared["range_multiplier"] = _get_skill_range_multiplier(prepared)
	prepared["effect_range"] = maxf(0.1, float(prepared.get("range", 1.0))) * float(prepared["range_multiplier"])
	return prepared


func _get_skill_attack_power(definition: Dictionary) -> float:
	var stats := player.get("stat_manager") as StatManager
	if stats == null:
		return float(player.get("base_attack_damage"))
	if (not not (definition.get("uses_magic_power", false))):
		return stats.mag_atk()
	return stats.phys_atk()


func _get_skill_total_multiplier(_skill_id: String, definition: Dictionary) -> float:
	var attack_power := maxf(1.0, _get_skill_attack_power(definition))
	var resolved_damage := maxf(0.0, float(definition.get("resolved_damage", attack_power)))
	return resolved_damage / attack_power


func _get_skill_range_multiplier(definition: Dictionary) -> float:
	# All active skills get the requested base range increase. Existing run
	# bonuses still multiply on top of it.
	var cast_type := str(definition.get("cast_type", ""))
	var is_area := cast_type in ["spin", "burst", "flame"] or str(definition.get("bonus_type", "")) == "area"
	var attack_range_bonus := GameData.get_survival_bonus("attack_range") if is_area else 0.0
	var damage_range_bonus := _get_skill_damage_bonus(definition) * DAMAGE_TO_RANGE_SCALE
	var bonus_multiplier := clampf((1.0 + attack_range_bonus) * (1.0 + damage_range_bonus), 1.0, 2.5)
	return BASE_SKILL_RANGE_MULTIPLIER * bonus_multiplier


func _get_skill_damage_bonus(definition: Dictionary) -> float:
	var bonus := GameData.get_survival_bonus("damage")
	bonus += GameData.get_survival_bonus("damage_reckless")
	bonus += GameData.get_survival_bonus("skill_damage")
	var uses_magic: bool = (not not (definition.get("uses_magic_power", false)))
	bonus += GameData.get_survival_bonus("magic_damage") if uses_magic else GameData.get_survival_bonus("physical_damage")
	if str(definition.get("bonus_type", "")) == "fire":
		bonus += GameData.get_survival_bonus("fire_damage")
	if str(definition.get("bonus_type", "")) == "area":
		bonus += GameData.get_survival_bonus("area_damage")
	return maxf(0.0, bonus)


func _release_skill_impact(
	index: int, skill_id: String, impacts: Array[Dictionary], aim: Dictionary,
	damage_multiplier: float, directional: bool
) -> void:
	if not is_instance_valid(player) or player.is_dead:
		return
	if GameManager.current_location != GameManager.Location.BATTLE or GameManager.current_state != GameManager.GameState.PLAYING:
		return
	var definition := impacts[index]
	var target_ref := aim["target"] as WeakRef
	var target: Node3D = target_ref.get_ref() as Node3D if target_ref != null else null
	var target_dead := false
	if is_instance_valid(target):
		var dead_value: Variant = target.get("is_dead")
		target_dead = dead_value is bool and dead_value
	if target_ref != null and (not is_instance_valid(target) or target_dead):
		target = _nearest_enemy(float(definition["effect_range"]))
		if is_instance_valid(target):
			aim["target"] = weakref(target)
	var direction: Vector3 = aim["direction"]
	if directional and is_instance_valid(target):
		direction = _get_cast_direction(target)
		aim["direction"] = direction
		if aim["update_facing"]:
			player.set_skill_facing_direction(direction)
	_spawn_registered_effect(skill_id, definition, target, direction, damage_multiplier)


func _spawn_registered_effect(
	skill_id: String,
	definition: Dictionary,
	target: Node3D,
	direction: Vector3,
	damage_multiplier: float
) -> void:
	var scene_path := str(definition.get("effect_scene", ""))
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		push_warning("등록된 스킬 효과 씬을 찾을 수 없습니다: %s (%s)" % [skill_id, scene_path])
		return
	var effect_scene := _get_effect_scene(scene_path)
	if effect_scene == null:
		push_warning("스킬 효과 씬을 불러오지 못했습니다: %s" % scene_path)
		return
	var count := 1
	if str(definition.get("cast_pattern", "")) == "fan":
		count = maxi(1, int(definition.get("projectile_count", 3)))
	var spread := float(definition.get("spread_radians", 0.0))
	for index in range(count):
		var angle := (float(index) - float(count - 1) * 0.5) * spread
		var effect := effect_scene.instantiate() as SkillEffectBase
		if effect == null:
			push_warning("효과 씬은 SkillEffectBase를 상속해야 합니다: %s" % scene_path)
			return
		effect.damage_source = skill_id
		effect.set_meta("resolved_damage", float(definition.get("resolved_damage", 0.0)))
		effect.set_meta("range_multiplier", float(definition.get("range_multiplier", 1.0)))
		effect.set_meta("effect_range", float(definition.get("effect_range", 0.0)))
		get_tree().current_scene.add_child(effect)
		effect.cast(player, target, direction.rotated(Vector3.UP, angle), damage_multiplier, definition)

func _play_character_skill_sound(skill_key: String, meta: Dictionary, playback_rate: float) -> void:
	var character := _get_active_character_data()
	if character == null or character.skill_sounds.is_empty():
		return
	var streams: Array[AudioStream] = []
	var sound_path := CHARACTER_SKILL_AUDIO.get_sound_path(character, skill_key)
	if not sound_path.is_empty():
		var stream := _get_skill_sound_stream(sound_path)
		if stream != null:
			streams.append(stream)
	var voice_slot := character.skill_voice_layer_slot
	if not voice_slot.is_empty() and voice_slot != skill_key.to_lower():
		var voice_path := CHARACTER_SKILL_AUDIO.get_sound_path(character, voice_slot)
		if not voice_path.is_empty() and voice_path != sound_path:
			var voice_stream := _get_skill_sound_stream(voice_path)
			if voice_stream != null:
				streams.append(voice_stream)
	if streams.is_empty():
		return
	var delay := CHARACTER_SKILL_AUDIO.get_meta_delay(skill_key, meta, playback_rate, character)
	if delay <= 0.0:
		_spawn_skill_sounds(streams)
		return
	get_tree().create_timer(delay, false).timeout.connect(_spawn_skill_sounds.bind(streams))


func _spawn_skill_sounds(streams: Array[AudioStream]) -> void:
	for stream in streams:
		_spawn_skill_sound(stream)

func _get_active_character_data() -> CharacterData:
	var character_id := GameData.get_leader_id()
	if character_id.is_empty():
		character_id = GameData.active_character_id
	if character_id.is_empty():
		return null
	return CharacterRegistry.get_by_id(character_id)

func _spawn_skill_sound(stream: AudioStream) -> void:
	if stream == null or not is_inside_tree():
		return
	var audio := AudioStreamPlayer.new()
	audio.stream = stream
	audio.volume_db = CHARACTER_SKILL_AUDIO.VOLUME_DB
	audio.bus = CHARACTER_SKILL_AUDIO.get_bus_name()
	add_child(audio)
	audio.finished.connect(audio.queue_free)
	audio.play()

func _get_skill_sound_stream(sound_path: String) -> AudioStream:
	if _skill_sound_streams.has(sound_path):
		return _skill_sound_streams[sound_path] as AudioStream
	if not ResourceLoader.exists(sound_path):
		if not _missing_skill_sounds.has(sound_path):
			_missing_skill_sounds[sound_path] = true
			push_warning("캐릭터 스킬 사운드를 찾을 수 없습니다: %s" % sound_path)
		return null
	var stream := ResourceLoader.load(sound_path) as AudioStream
	if stream == null:
		if not _missing_skill_sounds.has(sound_path):
			_missing_skill_sounds[sound_path] = true
			push_warning("캐릭터 스킬 사운드를 불러오지 못했습니다: %s" % sound_path)
		return null
	_skill_sound_streams[sound_path] = stream
	return stream

func get_cooldown(skill_key: String) -> float:
	return float(cooldowns.get(skill_key, 0.0))

func get_passive_regen_amount(elapsed: float) -> float:
	if player == null or not is_instance_valid(player):
		return 0.0
	var total := 0.0
	for skill_id in GameData.skill_meta:
		var meta: Dictionary = GameData.skill_meta[skill_id]
		if str(meta.get("cast_type", "")) != "passive":
			continue
		if GameData.player_level < int(meta.get("unlock_level", 1)):
			continue
		if str(meta.get("passive_handler", "")) == "regen_after_damage":
			if float(player.get("_time_since_last_damage")) >= float(meta.get("regen_delay", 0.0)):
				total += player.max_hp * float(meta.get("hp_regen_ratio", 0.0)) * elapsed
	return total

func get_max_cooldown(skill_key: String) -> float:
	var ability_id := GameData.get_equipped_skill(skill_key)
	return float(GameData.skill_cooldowns.get(ability_id, 1.0))

func set_auto_battle(enabled: bool):
	auto_battle_enabled = enabled
	if not enabled and _queued_skill_is_auto:
		_debug_log("QUEUE_CLEARED: AUTO_OFF")
		_clear_skill_queue()
	UiFeedback.show_info("자동 스킬 시전 %s" % ("ON" if enabled else "OFF"))

func set_skill_auto_enabled(skill_key: String, enabled: bool) -> void:
	if not skill_auto_enabled.has(skill_key) or skill_key == ULTIMATE_SLOT:
		return
	skill_auto_enabled[skill_key] = enabled
	if not enabled and _queued_skill_is_auto and _queued_skill_key == skill_key:
		_debug_log("QUEUE_CLEARED: SLOT_OFF %s" % skill_key.to_upper())
		_clear_skill_queue()

func toggle_skill_auto(skill_key: String) -> bool:
	if not skill_auto_enabled.has(skill_key) or skill_key == ULTIMATE_SLOT:
		return false
	var enabled: bool = not (not not (skill_auto_enabled[skill_key]))
	set_skill_auto_enabled(skill_key, enabled)
	UiFeedback.show_info("%s 자동 사용 %s" % [skill_key.to_upper(), "ON" if enabled else "OFF"])
	return enabled

func is_skill_auto_enabled(skill_key: String) -> bool:
	if skill_key == ULTIMATE_SLOT:
		return true
	return (not not (skill_auto_enabled.get(skill_key, true)))


func get_ultimate_charge() -> float:
	return ultimate_charge


func get_ultimate_charge_max() -> float:
	return ULTIMATE_CHARGE_MAX


func _on_kill_count_changed(count: int) -> void:
	if count <= 0:
		ultimate_charge = 0.0
	elif ultimate_charge < ULTIMATE_CHARGE_MAX:
		ultimate_charge = minf(ULTIMATE_CHARGE_MAX, ultimate_charge + ULTIMATE_CHARGE_PER_KILL)
	emit_signal("ultimate_charge_updated", ultimate_charge, ULTIMATE_CHARGE_MAX)

func _run_auto_battle(delta: float):
	_auto_battle_timer += delta
	if _auto_battle_timer < AUTO_BATTLE_INTERVAL:
		return
	_auto_battle_timer = 0.0
	if _manual_priority_timer > 0.0 or _manual_action_active:
		return
	# A queued R must be dropped as soon as its live conditions no longer hold,
	# even while the current animation is still running.
	if _queued_skill_is_auto and _queued_skill_key == ULTIMATE_SLOT and not _is_ultimate_auto_ready():
		_debug_log("QUEUE_CANCELLED: R (CONDITIONS_LOST)")
		_clear_skill_queue()
		return
	var best := _select_best_auto_candidate()
	if best.is_empty():
		return
	var key := str(best.get("key", ""))
	var priority := int(best.get("priority", 0))
	if not _queued_skill_key.is_empty():
		if _queued_skill_key == key and _queued_skill_is_auto:
			return
		if _queued_skill_priority >= priority:
			return
	var target := _nearest_enemy()
	var result := cast_skill(key, target, true)
	if result == CastResult.QUEUED and key == ULTIMATE_SLOT:
		_debug_log("R: QUEUED")
	elif result == CastResult.SUCCESS and key == ULTIMATE_SLOT:
		_debug_log("R: CAST_SUCCESS")
	elif result not in [CastResult.SUCCESS, CastResult.QUEUED]:
		_debug_log("%s: %s" % [key.to_upper(), _cast_result_name(result)])


func _select_best_auto_candidate() -> Dictionary:
	var best: Dictionary = {}
	if player == null or not is_instance_valid(player) or player.is_dead:
		return best
	var hp_ratio: float = float(player.current_hp) / maxf(1.0, float(player.max_hp))
	var nearest := _nearest_enemy()
	var has_target := nearest != null and is_instance_valid(nearest)
	var distance := player.global_position.distance_to(nearest.global_position) if has_target else INF
	for key in CharacterSkillDatabase.COMBAT_SLOTS:
		if not is_skill_auto_enabled(key):
			continue
		if cooldowns[key] > 0.0:
			continue
		var ability_id := GameData.get_equipped_skill(key)
		if not GameData.is_survival_skill_unlocked(ability_id):
			continue
		var meta: Dictionary = GameData.skill_meta.get(ability_id, {})
		if meta.is_empty():
			continue
		var cast_type := str(meta.get("cast_type", ""))
		if cast_type == "passive":
			continue
		var priority := CastPriority.NORMAL_ATTACK
		var nearby_count := 0
		var reach := _get_skill_effect_range(meta)
		if cast_type == "heal":
			if hp_ratio > 0.7:
				continue
			priority = CastPriority.EMERGENCY_HEAL if hp_ratio <= 0.3 else CastPriority.NORMAL_HEAL
		elif key == ULTIMATE_SLOT:
			if ultimate_charge < ULTIMATE_CHARGE_MAX - 0.001:
				continue
			if not _can_auto_cast_ultimate(meta):
				continue
			# _can_auto_cast_ultimate() already counted the current snapshot.
			# Reusing it avoids a second full enemy scan for the same candidate.
			nearby_count = _ultimate_target_count_cache
			priority = CastPriority.ULTIMATE
		else:
			if not has_target:
				continue
			if distance > reach:
				continue
			if _is_area_skill(meta):
				nearby_count = _count_live_nearby_enemies(reach)
				var minimum_targets := _get_auto_area_min_targets(key, meta)
				var boss_nearby := _has_boss_nearby(reach)
				var emergency_defense := hp_ratio <= ULTIMATE_EMERGENCY_HP_RATIO and nearby_count >= 1
				if nearby_count < minimum_targets and not boss_nearby and not emergency_defense:
					continue
		var score := _get_auto_skill_score(key, meta, distance, reach, nearby_count)
		var candidate := {"key": key, "priority": priority, "score": score}
		if best.is_empty() or priority > int(best["priority"]) or (priority == int(best["priority"]) and score > float(best["score"])):
			best = candidate
	return best


func _cast_result_name(result: CastResult) -> String:
	match result:
		CastResult.SUCCESS:
			return "SUCCESS"
		CastResult.QUEUED:
			return "QUEUED"
		CastResult.COOLDOWN:
			return "COOLDOWN"
		CastResult.OUT_OF_RANGE:
			return "OUT_OF_RANGE"
		CastResult.INVALID_TARGET:
			return "INVALID_TARGET"
		CastResult.INSUFFICIENT_TARGETS:
			return "INSUFFICIENT_TARGETS"
		CastResult.INSUFFICIENT_GAUGE:
			return "INSUFFICIENT_GAUGE"
		CastResult.BUSY:
			return "BUSY"
		CastResult.DISABLED:
			return "DISABLED"
		_:
			return "FAILED"


func _get_auto_skill_score(key: String, meta: Dictionary, distance: float, reach: float, nearby_count: int) -> float:
	var slot_priority := float({"r": 5.0, "q": 3.0, "w": 2.2, "e": 2.0, "d": 1.8, "f": 1.5}.get(key, 1.0))
	var score := float(meta.get("auto_priority", 0.0))
	if score <= 0.0:
		score = float(slot_priority)
	score += float(meta.get("base_dmg_ratio", 1.0)) * 0.65
	score += clampf(1.0 - distance / maxf(0.1, reach), 0.0, 1.0) * 0.5
	if _is_area_skill(meta):
		score += minf(6.0, float(nearby_count)) * 1.35
	return score

func _is_area_skill(meta: Dictionary) -> bool:
	return str(meta.get("bonus_type", "")) == "area" or str(meta.get("cast_type", "")) in ["spin", "burst", "flame"]


func _get_auto_area_min_targets(skill_key: String, meta: Dictionary) -> int:
	# An explicit skill value wins. Otherwise long cooldown area skills use a
	# more conservative default so they are not spent on a small pack.
	if meta.has("auto_min_targets"):
		return maxi(1, int(meta.get("auto_min_targets", 2)))
	if get_max_cooldown(skill_key) >= 8.0:
		return 3
	return 2


func _can_auto_cast_area_skill(skill_key: String, meta: Dictionary) -> bool:
	if player == null or not is_instance_valid(player) or player.is_dead:
		return false
	var reach := _get_skill_effect_range(meta)
	var nearby_count := _count_live_nearby_enemies(reach)
	var minimum_targets := _get_auto_area_min_targets(skill_key, meta)
	if nearby_count >= minimum_targets:
		return true
	if _has_boss_nearby(reach):
		return true
	var hp_ratio := float(player.current_hp) / maxf(1.0, float(player.max_hp))
	return hp_ratio <= ULTIMATE_EMERGENCY_HP_RATIO and nearby_count >= 1


func _can_auto_cast_ultimate(meta: Dictionary) -> bool:
	if meta.is_empty() or player == null or not is_instance_valid(player) or player.is_dead:
		return false
	var reach := _get_skill_effect_range(meta)
	var nearby_count := _count_live_nearby_enemies(reach)
	_ultimate_target_count_cache = nearby_count
	_ultimate_target_count_cached_at = Time.get_ticks_msec()
	if _has_boss_nearby(reach):
		return true
	if nearby_count >= ULTIMATE_AUTO_MIN_TARGETS:
		return true
	var hp_ratio := float(player.current_hp) / maxf(1.0, float(player.max_hp))
	return hp_ratio <= ULTIMATE_EMERGENCY_HP_RATIO and nearby_count >= 1


func _is_ultimate_auto_ready() -> bool:
	if not auto_battle_enabled or not is_ultimate_ready():
		return false
	var meta: Dictionary = GameData.skill_meta.get(GameData.get_equipped_skill(ULTIMATE_SLOT), {})
	return not meta.is_empty() and _can_auto_cast_ultimate(meta)


func _get_auto_attack_target(target: Node3D, reach: float) -> Node3D:
	if player == null or not is_instance_valid(player):
		return null
	var max_range := reach * 1.05
	if is_instance_valid(target) and not _is_enemy_dead(target):
		if player.global_position.distance_to(target.global_position) <= max_range:
			return target
	var nearest := _nearest_enemy(max_range)
	if is_instance_valid(nearest) and not _is_enemy_dead(nearest):
		return nearest
	return null


func _is_enemy_boss(enemy: Node) -> bool:
	if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
		return false
	var direct_boss: Variant = enemy.get("is_boss")
	if (not not (direct_boss)):
		return true
	if enemy.is_in_group("boss") or enemy.is_in_group("bosses"):
		return true
	var definition_value: Variant = enemy.get("monster_definition")
	if definition_value is Dictionary and (not not (definition_value.get("is_boss", false))):
		return true
	if definition_value is Resource and (not not ((definition_value as Resource).get("is_boss"))):
		return true
	var monster_id: Variant = enemy.get("monster_id")
	if monster_id == null:
		return false
	var monster_definition: Dictionary = MonsterManager.get_definition(str(monster_id))
	return (not not (monster_definition.get("is_boss", false)))


func _has_boss_nearby(radius: float) -> bool:
	if player == null or not is_instance_valid(player):
		return false
	var origin := player.global_position
	var radius_squared := radius * radius
	for enemy in _enemy_snapshot:
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or not enemy is Node3D:
			continue
		if _is_enemy_dead(enemy) or not _is_enemy_boss(enemy):
			continue
		var enemy_position := (enemy as Node3D).global_position
		if absf(enemy_position.y - origin.y) > 2.0:
			continue
		var dx := enemy_position.x - origin.x
		var dz := enemy_position.z - origin.z
		if dx * dx + dz * dz <= radius_squared:
			return true
	return false

func _count_nearby_enemies(radius: float, limit: int = 0) -> int:
	return _count_enemies_in_radius(_enemy_snapshot, radius, limit)


func _count_live_nearby_enemies(radius: float, limit: int = 0) -> int:
	if player == null or not is_instance_valid(player):
		return 0
	# The snapshot is refreshed at ENEMY_SCAN_INTERVAL and is also used by
	# automatic targeting. Keep all automatic checks on the same bounded scan.
	return _count_enemies_in_radius(_enemy_snapshot, radius, limit)


func _is_enemy_dead(enemy: Node) -> bool:
	var dead_value: Variant = enemy.get("is_dead")
	if dead_value is bool:
		return dead_value
	if enemy.has_meta("is_dead"):
		var meta_value: Variant = enemy.get_meta("is_dead")
		return meta_value is bool and meta_value
	return false


func _count_enemies_in_radius(enemies: Array, radius: float, limit: int = 0) -> int:
	if player == null or not is_instance_valid(player):
		return 0
	var count := 0
	var radius_squared := radius * radius
	var origin := player.global_position
	for enemy in enemies:
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			continue
		if _is_enemy_dead(enemy):
			continue
		var enemy_position: Vector3 = enemy.global_position
		# Area impacts are horizontal 360-degree cylinders. Ignore targets that
		# are vertically separated far beyond the impact volume, then compare
		# horizontal distance so height differences do not shrink the radius.
		if absf(enemy_position.y - origin.y) > 2.0:
			continue
		var dx := enemy_position.x - origin.x
		var dz := enemy_position.z - origin.z
		if dx * dx + dz * dz <= radius_squared:
			count += 1
			if limit > 0 and count >= limit:
				return count
	return count


func _get_skill_effect_range(meta: Dictionary) -> float:
	return maxf(0.1, float(meta.get("range", 8.0))) * _get_skill_range_multiplier(meta)


func _clear_skill_queue() -> void:
	_queued_skill_key = ""
	_queued_skill_is_auto = false
	_queued_skill_priority = 0
	_queued_skill_expires_at = 0


func _get_cast_priority(skill_key: String, meta: Dictionary, is_automatic: bool) -> int:
	if not is_automatic:
		return CastPriority.MANUAL
	var cast_type := str(meta.get("cast_type", ""))
	if cast_type == "heal":
		if player != null and is_instance_valid(player) and player.current_hp <= player.max_hp * 0.3:
			return CastPriority.EMERGENCY_HEAL
		return CastPriority.NORMAL_HEAL
	if skill_key == ULTIMATE_SLOT:
		return CastPriority.ULTIMATE
	return CastPriority.NORMAL_ATTACK


## Returns 1 when registered/replaced, 0 for a duplicate, -1 when the existing
## queue has equal or higher priority.
func _register_skill_queue(skill_key: String, is_automatic: bool, priority: int) -> int:
	var now := Time.get_ticks_msec()
	if _queued_skill_expires_at > 0 and now > _queued_skill_expires_at:
		_clear_skill_queue()
	if not _queued_skill_key.is_empty():
		if _queued_skill_key == skill_key and _queued_skill_is_auto == is_automatic:
			return 0
		if priority <= _queued_skill_priority:
			return -1
	var previous := _queued_skill_key
	_queued_skill_key = skill_key
	_queued_skill_is_auto = is_automatic
	_queued_skill_priority = priority
	_queued_skill_expires_at = now + int(AUTO_QUEUE_LIFETIME_SECONDS * 1000.0) if is_automatic else 0
	if not previous.is_empty():
		_debug_log("QUEUE_REPLACED: %s -> %s" % [previous.to_upper(), skill_key.to_upper()])
	return 1


func get_ultimate_target_count() -> int:
	if player == null or not is_instance_valid(player):
		return 0
	var now := Time.get_ticks_msec()
	if now - _ultimate_target_count_cached_at <= 100:
		return _ultimate_target_count_cache
	var meta: Dictionary = GameData.skill_meta.get(GameData.get_equipped_skill(ULTIMATE_SLOT), {})
	if meta.is_empty():
		return 0
	var count := _count_nearby_enemies(_get_skill_effect_range(meta), ULTIMATE_AUTO_MIN_TARGETS)
	_ultimate_target_count_cache = count
	_ultimate_target_count_cached_at = now
	return count


func _is_manual_ultimate(meta: Dictionary) -> bool:
	return bool(meta.get("manual_ultimate", false))


func is_ultimate_ready() -> bool:
	var ability_id := GameData.get_equipped_skill(ULTIMATE_SLOT)
	var meta: Dictionary = GameData.skill_meta.get(ability_id, {})
	if not auto_battle_enabled and not _is_manual_ultimate(meta):
		return false
	if player == null or not is_instance_valid(player) or player.is_dead:
		return false
	if GameManager.current_location != GameManager.Location.BATTLE:
		return false
	if GameManager.current_state != GameManager.GameState.PLAYING:
		return false
	if not GameData.is_survival_skill_unlocked(ability_id):
		return false
	if cooldowns[ULTIMATE_SLOT] > 0.0:
		return false
	if ultimate_charge < ULTIMATE_CHARGE_MAX - 0.001:
		return false
	return true


func get_ultimate_status() -> Dictionary:
	var ability_id := GameData.get_equipped_skill(ULTIMATE_SLOT)
	var unlocked := not ability_id.is_empty() and GameData.is_survival_skill_unlocked(ability_id)
	var target_count := get_ultimate_target_count() if unlocked else 0
	var cooldown := float(cooldowns.get(ULTIMATE_SLOT, 0.0))
	var playing := GameManager.current_location == GameManager.Location.BATTLE and GameManager.current_state == GameManager.GameState.PLAYING
	var player_alive: bool = player != null and is_instance_valid(player) and not (not not (player.is_dead))
	var meta: Dictionary = GameData.skill_meta.get(ability_id, {})
	return {
		"charge": ultimate_charge,
		"charge_max": ULTIMATE_CHARGE_MAX,
		"charge_ratio": clampf(ultimate_charge / ULTIMATE_CHARGE_MAX, 0.0, 1.0),
		"target_count": target_count,
		"required_targets": ULTIMATE_AUTO_MIN_TARGETS,
		"ready": is_ultimate_ready(),
		"auto_cast_ready": _is_ultimate_auto_ready(),
		"cooldown": cooldown,
		"queued": _queued_skill_key == ULTIMATE_SLOT,
		"auto_enabled": auto_battle_enabled,
		"manual_enabled": _is_manual_ultimate(meta),
		"unlocked": unlocked,
		"player_alive": player_alive,
		"playing": playing,
	}


func get_auto_debug_state() -> Dictionary:
	var status := get_ultimate_status()
	status["queue_key"] = _queued_skill_key
	status["queue_priority"] = _queued_skill_priority
	status["queue_is_auto"] = _queued_skill_is_auto
	status["queue_expires_at"] = _queued_skill_expires_at
	status["manual_grace"] = _manual_priority_timer
	status["manual_action_active"] = _manual_action_active
	status["auto_cast_counts"] = _auto_cast_counts.duplicate()
	status["ultimate_cast_count"] = _ultimate_cast_count
	return status


func _debug_log(message: String) -> void:
	if not _debug_enabled:
		return
	var now := Time.get_ticks_msec()
	var last_time := int(_last_debug_state.get(message, -100000))
	if now - last_time < 1000:
		return
	_last_debug_state[message] = now
	print("[AUTO_SKILL] ", message)


func _on_game_state_changed(new_state) -> void:
	if new_state != GameManager.GameState.PLAYING:
		_clear_skill_queue()


func _on_location_changed(_new_location) -> void:
	_clear_skill_queue()
	_enemy_snapshot.clear()
	_ultimate_target_count_cache = 0
	_ultimate_target_count_cached_at = -100000

func _process_queued_skill() -> bool:
	if _queued_skill_key.is_empty():
		return false
	if _queued_skill_is_auto and _queued_skill_key == ULTIMATE_SLOT and not _is_ultimate_auto_ready():
		_debug_log("QUEUE_CANCELLED: R (CONDITIONS_LOST)")
		_clear_skill_queue()
		return false
	if player.is_skill_animation_busy():
		return false
	var key := _queued_skill_key
	var was_auto := _queued_skill_is_auto
	var expires_at := _queued_skill_expires_at
	_clear_skill_queue()
	if was_auto and (not auto_battle_enabled or not is_skill_auto_enabled(key)):
		return false
	if was_auto and expires_at > 0 and Time.get_ticks_msec() > expires_at:
		_debug_log("QUEUE_EXPIRED: %s" % key.to_upper())
		_auto_battle_timer = AUTO_BATTLE_INTERVAL
		return false
	if was_auto:
		# Retry queued automatic casts after the current animation ends.
		# Previously the queued automatic skill was cleared and silently dropped.
		var target := _nearest_enemy()
		var result := cast_skill(key, target, true)
		if result in [CastResult.SUCCESS, CastResult.QUEUED]:
			return true
		_debug_log("QUEUE_CANCELLED: %s (%s)" % [key.to_upper(), _cast_result_name(result)])
		_auto_battle_timer = AUTO_BATTLE_INTERVAL
		return false
	return try_cast(key)

func should_use_basic_attack() -> bool:
	# 기본공격은 제거되었습니다. 자동 전투도 액티브 스킬만 사용합니다.
	return false

func _nearest_enemy(max_range: float = INF) -> Node3D:
	var nearest: Node3D = null
	var best_distance := max_range * max_range
	for enemy in _enemy_snapshot:
		if is_instance_valid(enemy) and not _is_enemy_dead(enemy):
			var distance := player.global_position.distance_squared_to(enemy.global_position)
			if distance < best_distance:
				nearest = enemy
				best_distance = distance
	if nearest == null:
		# A manual cast can happen before the periodic snapshot sees a newly
		# spawned enemy, so perform one live lookup before falling back to facing.
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(enemy) or _is_enemy_dead(enemy) or not enemy is Node3D:
				continue
			var distance := player.global_position.distance_squared_to(enemy.global_position)
			if distance < best_distance:
				nearest = enemy as Node3D
				best_distance = distance
	return nearest

func _refresh_enemy_snapshot(delta: float) -> void:
	_enemy_scan_timer -= delta
	if _enemy_scan_timer > 0.0:
		return
	_enemy_scan_timer = ENEMY_SCAN_INTERVAL
	_enemy_snapshot.clear()
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(enemy) and not _is_enemy_dead(enemy):
			_enemy_snapshot.append(enemy as Node3D)

func _get_effect_scene(scene_path: String) -> PackedScene:
	if _effect_scene_cache.has(scene_path):
		return _effect_scene_cache[scene_path] as PackedScene
	var effect_scene := load(scene_path) as PackedScene
	_effect_scene_cache[scene_path] = effect_scene
	return effect_scene

func _get_cast_direction(target: Node3D) -> Vector3:
	if is_instance_valid(target):
		var direction := (target.global_position - player.global_position).slide(Vector3.UP)
		if not direction.is_zero_approx():
			return direction.normalized()
	return player.get_facing_direction()

func _get_magic_power_multiplier() -> float:
	var stats := player.get("stat_manager") as StatManager
	if stats == null:
		return 1.0
	return clampf(stats.mag_atk() / 20.0, 0.7, 1.6)

func _get_survival_skill_multiplier(skill_id: String = "", definition: Dictionary = {}) -> float:
	var multiplier := 1.0 + GameData.get_survival_bonus("damage") + GameData.get_survival_bonus("damage_reckless") + GameData.get_survival_bonus("skill_damage")
	var skill_meta: Dictionary = definition if not definition.is_empty() else GameData.skill_meta.get(skill_id, {})
	var bonus_type := str(skill_meta.get("bonus_type", ""))
	if (not not (skill_meta.get("uses_magic_power", false))):
		multiplier += GameData.get_survival_bonus("magic_damage")
	else:
		multiplier += GameData.get_survival_bonus("physical_damage")
	if bonus_type == "fire":
		multiplier += GameData.get_survival_bonus("fire_damage")
	if bonus_type == "area":
		multiplier += GameData.get_survival_bonus("area_damage")
	return multiplier
