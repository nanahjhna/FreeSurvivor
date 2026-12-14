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
	DEFENSIVE_PREP = 25,
	ULTIMATE = 30,
	EMERGENCY_HEAL = 40,
	MANUAL = 50,
}

var cooldowns: Dictionary = {
	"q": 0.0,
	"w": 0.0,
	"e": 0.0,
	"r": 0.0
}

const REINA_BRANCHES := preload("res://scripts/reina_skill_branches.gd")
const REINA_BRANCH_HIT := preload("res://scenes/skills/reina_branch_hit.gd")
const MARIA_VISUAL := preload("res://scenes/skills/maria_skill_visual.gd")
const MARIA_BRANCHES := preload("res://scripts/maria_skill_branches.gd")
const MARIA_BRANCH_HIT := preload("res://scenes/skills/maria_branch_hit.gd")

var player: Node3D = null
var auto_battle_enabled: bool = true
## Per-slot switches are intentionally runtime-only; the global auto switch still gates all of them.
var skill_auto_enabled: Dictionary = {
	"q": true, "w": true, "e": true, "r": true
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
const ULTIMATE_AUTO_MIN_TARGETS := 6
const ULTIMATE_EMERGENCY_HP_RATIO := 0.35
const AUTO_CLOSE_RADIUS := 3.5
const AUTO_THREAT_RADIUS := 6.0
const AUTO_PLAYER_GUARD_HP_RATIO := 0.65
const AUTO_PLAYER_DANGER_HP_RATIO := 0.45
const AUTO_PLAYER_HEAL_HP_RATIO := 0.35
const AUTO_PLAYER_CRITICAL_HP_RATIO := 0.25
const AUTO_WEAK_ENEMY_HP_RATIO := 0.35
const AUTO_HEALTHY_ENEMY_HP_RATIO := 0.70
const AUTO_EMERGENCY_TTD_SECONDS := 2.5
const AUTO_DANGER_TTD_SECONDS := 4.0
const AUTO_PACK_TARGETS := 4
const AUTO_ULTIMATE_PACK_TARGETS := 6
const ENEMY_SCAN_INTERVAL := 0.10
const SKILL_RANGE := preload("res://scripts/skill_range.gd")
const SKILL_EFFECT_BASE := preload("res://scenes/skills/skill_effect_base.gd")
## Damage augments also make the impact volume read larger in combat.

var _enemy_scan_timer := 0.0
var _enemy_snapshot: Array[Node3D] = []
var _effect_scene_cache: Dictionary = {}
var _skill_sound_streams: Dictionary = {}
var _missing_skill_sounds: Dictionary = {}
## These slots sound better at the moment of impact. W/F use the cast start.
const CHARACTER_SKILL_AUDIO := preload("res://scripts/character_skill_audio.gd")
const MARTIAL_VFX := preload("res://scenes/skills/martial_skill_visual.gd")
const AUGMENT_COMBAT := preload("res://scenes/skills/augment_combat.gd")
var _augment_combat: AUGMENT_COMBAT
var _augment_cast_id := 0
var _maria_dash_context: Dictionary = {}
var _slot_cast_ids: Dictionary = {}

func _augment_branch_tint(branch: String) -> Color:
	match branch:
		"area": return Color("#ffbe64")
		"focus": return Color("#82caff")
		"utility": return Color("#8ae2a5")
	return Color.WHITE

func _ready():
	player = get_parent() as Node3D
	_augment_combat = AUGMENT_COMBAT.new()
	_augment_combat.manager = self
	add_child(_augment_combat)
	if GameManager.has_signal("kill_count_changed"):
		GameManager.kill_count_changed.connect(_on_kill_count_changed)
	if GameManager.has_signal("state_changed"):
		GameManager.state_changed.connect(_on_game_state_changed)
	if GameManager.has_signal("location_changed"):
		GameManager.location_changed.connect(_on_location_changed)
	if player != null and player.has_signal("died"):
		player.died.connect(_on_player_died)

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
		add_augment_ultimate_charge(ULTIMATE_CHARGE_PER_SECOND * delta * _ultimate_gain_multiplier())
	_ultimate_ui_timer += delta
	if _ultimate_ui_timer >= 0.10:
		_ultimate_ui_timer = 0.0
		emit_signal("ultimate_charge_updated", ultimate_charge, ULTIMATE_CHARGE_MAX)
	_refresh_enemy_snapshot(delta)
	_augment_combat.advance(delta)
	if GameManager.current_state != GameManager.GameState.PLAYING:
		return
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
			if cooldowns[key] <= 0.0 and key in ["w", "e"] and GameData.has_augment_pack():
				var ready_id := GameData.get_equipped_skill(key)
				var style := str(GameData.skill_meta.get(ready_id, {}).get("effect_visual", ""))
				if style in [MARIA_VISUAL.COMBO, MARIA_VISUAL.DASH] and GameData.augment_run.has_shortened_branch_cooldown(ready_id):
					MARIA_VISUAL.ready_glint(player, style)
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
		UiFeedback.show_info("서바이벌 Lv.%d에 해금됩니다." % GameData.get_skill_unlock_level(skill))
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
		var situation := _build_combat_situation()
		var auto_role := _get_auto_role(skill_key, meta)
		var branch := str(GameData.augment_run.get_state(ability_id).get("branch", ""))
		if not branch.is_empty():
			target = _pick_augment_target(ability_id, meta, situation)
			if target == null:
				return CastResult.INSUFFICIENT_TARGETS
		if auto_role == "heal":
			if not _can_auto_cast_heal(situation):
				return CastResult.INSUFFICIENT_TARGETS
		elif auto_role == "defense":
			if not _can_auto_cast_defense(meta, situation):
				return CastResult.INSUFFICIENT_TARGETS
		elif auto_role == "ultimate":
			if not _can_auto_cast_ultimate(meta, situation):
				_debug_log("R: AUTO_GATE_BLOCKED")
				return CastResult.INSUFFICIENT_TARGETS
		elif auto_role in ["area", "burst", "escape"]:
			if not _can_auto_cast_damage_skill(skill_key, meta, auto_role, situation):
				return CastResult.INSUFFICIENT_TARGETS
		elif auto_role not in ["heal", "defense"]:
			var live_target := _get_auto_attack_target(target, _get_skill_effect_range(meta, ability_id))
			if live_target == null:
				return CastResult.OUT_OF_RANGE
			target = live_target
	if player.is_skill_animation_busy() or _augment_combat.reina.followup_pending:
		var priority := _get_cast_priority(skill_key, meta, is_automatic)
		if _register_skill_queue(skill_key, is_automatic, priority) >= 0:
			return CastResult.QUEUED
		return CastResult.BUSY
	if skill_key == ULTIMATE_SLOT:
		# Refresh the informational target count for the HUD after the final gate.
		var ultimate_reach := _get_skill_effect_range(meta, ability_id)
		var live_targets := _count_live_nearby_enemies(ultimate_reach)
		_ultimate_target_count_cache = live_targets
		_ultimate_target_count_cached_at = Time.get_ticks_msec()
	_clear_skill_queue()
	_augment_cast_id += 1
	_maria_dash_context = {}
	_slot_cast_ids[skill_key] = _augment_cast_id
	cooldowns[skill_key] = get_max_cooldown(skill_key)
	emit_signal("skill_cooldown_updated", skill_key, cooldowns[skill_key], get_max_cooldown(skill_key))
	if skill_key == ULTIMATE_SLOT:
		ultimate_charge = 0.0
		_ultimate_cast_count += 1
		emit_signal("ultimate_charge_updated", ultimate_charge, ULTIMATE_CHARGE_MAX)
		_debug_log("R: CAST_SUCCESS")
	if not is_automatic:
		_manual_action_active = true
	var playback_rate: float = player.get_skill_playback_rate()
	var effects: Dictionary = GameData.augment_run.combat_effects(ability_id)
	playback_rate *= float(effects.get("speed", 1.0))
	if cast_type == "heal":
		player.play_skill_animation(skill_key, ability_id, PackedFloat32Array(), Callable(), playback_rate, Vector3.ZERO, {}, skill_key == ULTIMATE_SLOT)
		if skill_key == ULTIMATE_SLOT and player.is_skill_animation_busy() and player.camera_node != null:
			player.camera_node.set_ultimate_zoom(true)
		player.heal(player.max_hp * float(meta.get("heal_ratio", 0.2)))
		if is_automatic:
			_auto_cast_counts[skill_key] = int(_auto_cast_counts.get(skill_key, 0)) + 1
			skill_auto_cast.emit(skill_key)
		return CastResult.SUCCESS
	_play_attack_skill(skill_key, ability_id, meta, target, playback_rate, is_automatic)
	if skill_key == ULTIMATE_SLOT and player.is_skill_animation_busy() and player.camera_node != null:
		player.camera_node.set_ultimate_zoom(true)
	if is_automatic:
		_auto_cast_counts[skill_key] = int(_auto_cast_counts.get(skill_key, 0)) + 1
		skill_auto_cast.emit(skill_key)
	return CastResult.SUCCESS


func _play_attack_skill(skill_key: String, ability_id: String, meta: Dictionary, target: Node3D, playback_rate: float, automatic := false) -> void:
	var definition := _prepare_skill_definition(ability_id, meta)
	var maria := bool(definition.get("maria_branching", false))
	var reina := bool(definition.get("reina_branching", false))
	if reina:
		playback_rate = AUGMENT_COMBAT.REINA_COMBAT.configure_animation(player, definition, playback_rate)
	if GameData.active_character_id == "char02" and skill_key == "q":
		playback_rate *= 2.2
	var damage_multiplier := _get_skill_total_multiplier(ability_id, definition)
	var impact_times := PackedFloat32Array(definition.get("effect_sequence_delays", PackedFloat32Array()))
	var impacts: Array[Dictionary] = []
	if impact_times.is_empty():
		impact_times.append(maxf(0.0, float(definition.get("impact_delay", 0.0))))
		impacts.append(definition)
	else:
		var ratios := PackedFloat32Array(definition.get("effect_sequence_damage_ratios", PackedFloat32Array()))
		var base_ratio := maxf(0.001, float(definition.get("base_dmg_ratio", 1.0)))
		for index in impact_times.size():
			var impact := definition.duplicate()
			impact["effect_sequence_index"] = index
			if index < ratios.size():
				impact["resolved_damage"] = float(definition["resolved_damage"]) * ratios[index] / base_ratio
			impacts.append(impact)

	var directional := str(definition.get("cast_type", "")) in ["wave", "volley", "flame", "burst", "projectile"]
	var run_effects: Dictionary = definition.get("run_augment", {})
	directional = directional or run_effects.has("quake_distance")
	var reach := float(definition["effect_range"])
	if maria:
		reach = AUGMENT_COMBAT.maria_target_reach(definition, reach)
	elif reina:
		reach = AUGMENT_COMBAT.REINA_COMBAT.reach_for(definition, reach)
	else:
		reach *= SKILL_EFFECT_BASE.slot_hitbox_scale(definition)
	if definition.get("augment_branch", "") == "focus" and not is_instance_valid(target):
		target = _select_auto_target(_build_combat_situation(), _get_skill_effect_range(meta, ability_id))
	if directional and not is_instance_valid(target):
		target = _nearest_enemy(reach)
	var direction := _get_cast_direction(target)
	var dash_distance := maxf(0.0, float(definition.get("dash_distance", 0.0)))
	var dash_duration := maxf(0.0, float(definition.get("dash_duration", 0.0)))
	# Longer focus rolls must still place the selected enemy in the arrival slash.
	var maria_focus_dash := maria and skill_key == "e" and str(definition.get("augment_branch", "")) == "focus"
	if definition.get("reina_branch") == "entry" and is_instance_valid(target):
		var target_distance := (target.global_position - player.global_position).slide(Vector3.UP).length()
		dash_distance = minf(dash_distance, maxf(0.0, target_distance - 0.8))
	elif definition.has("run_augment") and is_instance_valid(target) and (not maria or automatic or maria_focus_dash):
		dash_distance = minf(dash_distance, maxf(0.0, (target.global_position - player.global_position).slide(Vector3.UP).length() - 0.85))
	if dash_distance > 0.0 and dash_duration > 0.0:
		impact_times[0] = maxf(impact_times[0], dash_duration)
		# Match the animation clock so the hit lands at the dash destination.
		var duration := maxf(0.01, dash_duration / maxf(0.01, playback_rate))
		var started: bool = player.start_skill_dash(direction, dash_distance, duration, false,
			(0.22 if skill_key == "q" else 0.12) if reina else 0.0)
		if started and definition.get("effect_visual", "") == MARIA_VISUAL.DASH:
			var width := 1.05
			if run_effects.has("trail"):
				width = float(run_effects.get("trail_width", 1.1)) * SKILL_EFFECT_BASE.HITBOX_WIDTH_SCALE * SKILL_EFFECT_BASE.slot_width_scale(definition)
			MARIA_VISUAL.dash_front(player, direction, duration, width)
	_play_character_skill_sound(skill_key, {"impact_delay": impact_times[0]}, playback_rate)
	var shield_ratio := maxf(0.0, float(definition.get("shield_magic_ratio", 0.0)))
	var shield_duration := maxf(0.0, float(definition.get("shield_duration", 0.0)))
	if shield_ratio > 0.0 and shield_duration > 0.0 and player.has_method("grant_skill_shield"):
		var magic_power := _get_skill_attack_power(definition)
		player.grant_skill_shield(magic_power * shield_ratio, shield_duration)
	var defense_buff_ratio := maxf(0.0, float(definition.get("defense_buff_ratio", 0.0)))
	var defense_buff_duration := maxf(0.0, float(definition.get("defense_buff_duration", 0.0)))
	if defense_buff_ratio > 0.0 and defense_buff_duration > 0.0 and player.has_method("grant_defense_buff"):
		player.grant_defense_buff(defense_buff_ratio, defense_buff_duration)
	var facing := direction if directional else Vector3.ZERO
	var aim := {
		"target": weakref(target) if is_instance_valid(target) else null,
		"direction": direction,
		"origin": player.global_position,
		"hits": {},
	}
	var on_finished := Callable()
	if definition.has("run_augment"):
		var branch := str(definition["augment_branch"])
		var context := {
			"fx": definition["run_augment"], "slot": skill_key, "skill_id": ability_id,
			"cast_id": _augment_cast_id, "branch": branch, "color": _augment_branch_tint(branch),
			"visual_style": str(definition.get("motion_vfx", "")),
			"maria_visual": str(definition.get("effect_visual", "")),
			"visual_color": Color.from_string(str(definition.get("visual_color", "")), Color.WHITE),
			"visual_tier": int(definition.get("augment_tier", 0)),
			"playback_rate": playback_rate,
			"reina_branching": reina,
			"direction": direction,
			"full_damage": definition["resolved_damage"], "origin": player.global_position,
			"cooldown": get_max_cooldown(skill_key),
			"damage_ratios": definition["augment_damage_ratios"],
			"reach": reach, "healed": 0.0, "sparks": 0,
			"push": definition.get("knockback_distance", 0.0), "push_time": definition.get("knockback_duration", 0.22)
		}
		aim["augment_context"] = context
		if skill_key == "e" and maria:
			context["dash_route"] = PackedVector3Array([player.global_position])
			context["dash_hits"] = {}
			_maria_dash_context = context
		on_finished = _augment_combat.finish_cast.bind(context)
		player.augment_cast_protection = context["fx"].duplicate()
		if skill_key == "e" and context["fx"].has("dash_immune"):
			player.augment_cast_protection["cast_id"] = _augment_cast_id
	var on_impact := _release_skill_impact.bind(ability_id, impacts, aim, damage_multiplier)
	# Reina's Q is a moving shot; leave movement input active while its animation plays.
	var lock_movement := skill_key == ULTIMATE_SLOT or (reina and bool(run_effects.get("rooted", false)))
	if player.play_skill_animation(skill_key, ability_id, impact_times, on_impact, playback_rate, facing, definition, lock_movement, on_finished):
		if aim.has("augment_context"):
			_augment_combat.begin_cast(aim["augment_context"])
		var visual_times := PackedFloat32Array(definition.get("motion_vfx_times", PackedFloat32Array()))
		MARTIAL_VFX.start(player, player.character_model, player.model_animation_player,
			str(definition.get("motion_vfx", "")), visual_times,
			Color.from_string(str(definition.get("visual_color", "")), Color.WHITE), int(definition["visual_tier"]), direction, str(definition.get("cast_type", "")) in ["wave", "flame"], impact_times)
		return
	if aim.has("augment_context"):
		_augment_combat.begin_cast(aim["augment_context"])
		var fallback_duration := maxf(0.05, impact_times[-1] / playback_rate + 0.02)
		_augment_combat._later(fallback_duration, _finish_fallback_augment.bind(_augment_cast_id, on_finished))
	# Allow data-only skills or missing model clips to keep their registered effects.
	for index in impact_times.size():
		var delay := maxf(0.0, impact_times[index]) / playback_rate
		if aim.has("augment_context") and delay > 0.0:
			_augment_combat._later(delay, on_impact.bind(index))
		elif delay > 0.0:
			get_tree().create_timer(delay, false).timeout.connect(on_impact.bind(index))
		else:
			on_impact.call(index)


func _prepare_skill_definition(skill_id: String, definition: Dictionary) -> Dictionary:
	var prepared := _apply_skill_evolution(definition, skill_id)
	prepared["skill_id"] = skill_id
	prepared["skill_slot"] = _get_skill_slot_for_id(skill_id)
	prepared["augment_count"] = int(prepared.get("augment_tier", _augment_count(definition, skill_id)))
	prepared["visual_tier"] = mini(2, int(prepared["augment_count"]))
	prepared["resolved_damage"] = _get_skill_attack_power(prepared) * GameData.get_skill_damage_multiplier(skill_id) * GameData.attack_damage_mult * _get_survival_skill_multiplier(skill_id, prepared)
	prepared["range_multiplier"] = _get_skill_range_multiplier(prepared, skill_id)
	prepared["effect_range"] = maxf(0.1, float(prepared.get("range", 1.0))) * float(prepared["range_multiplier"])
	return prepared


func _apply_skill_evolution(definition: Dictionary, skill_id: String) -> Dictionary:
	if GameData.has_augment_pack():
		var augmented: Dictionary = GameData.augment_run.definition(skill_id, definition)
		return SKILL_RANGE.scale_effective_distances(augmented)
	var evolved := definition.duplicate(true)
	var branch := GameData.get_skill_evolution_branch(skill_id)
	var stage := GameData.get_skill_evolution_level(skill_id)
	var canonical_id := CharacterSkillDatabase.get_canonical_skill_id(GameData.get_leader_id(), skill_id)
	if SurvivalCardDatabase.uses_linear_skill_levels():
		preload("res://scripts/reina_skill_levels.gd").configure(evolved, canonical_id, clampi(SurvivalCardDatabase.get_reina_skill_rank(skill_id), 1, 3))
		return SKILL_RANGE.scale_effective_distances(evolved)
	if branch.is_empty() or stage <= 0:
		return SKILL_RANGE.scale_effective_distances(evolved)
	if branch == "base":
		return SKILL_RANGE.scale_effective_distances(evolved)
	var alternate := int(GameData.skill_evolution_specializations.get(skill_id, 0)) == 2
	var effect_stage := 2 if stage == 3 and not alternate else 1
	evolved["skill_branch"] = branch
	evolved["skill_alternate"] = alternate
	evolved["skill_evolution_stage"] = effect_stage
	var maria_paths: Dictionary = MARIA_BRANCHES.BRANCHES.get(canonical_id, {})
	if maria_paths.has(branch):
		evolved["maria_branch"] = branch
		MARIA_BRANCHES.configure_hit_beats(evolved, branch, effect_stage)
		return SKILL_RANGE.scale_effective_distances(evolved)
	var reina_paths: Dictionary = REINA_BRANCHES.BRANCHES.get(canonical_id, {})
	if reina_paths.has(branch):
		evolved["reina_branch"] = branch
		REINA_BRANCHES.configure_hit_beats(evolved, branch, 2 if alternate and branch == "chase" else effect_stage)
		return SKILL_RANGE.scale_effective_distances(evolved)
	var evolution_animation_keys: Dictionary = evolved.get("evolution_animation_keys", {})
	var branch_animation_key := str(evolution_animation_keys.get(branch, ""))
	if not branch_animation_key.is_empty():
		evolved["animation_key"] = branch_animation_key
		evolved["animation_sequence"] = PackedStringArray()
	match branch:
		"piercing":
			# Reuse the registered travelling wave effect, but make the branch a
			# longer, narrower attack that can push enemies at stage 2.
			evolved["effect_scene"] = "res://scenes/skills/sword_wave.tscn"
			evolved["cast_type"] = "wave"
			evolved["range"] = float(evolved.get("range", 8.0)) * (1.12 if stage == 1 else 1.24)
			evolved["hitbox_range_multiplier"] = float(evolved.get("hitbox_range_multiplier", 1.0)) * (1.18 if stage == 1 else 1.32)
			evolved["hitbox_width_multiplier"] = float(evolved.get("hitbox_width_multiplier", 1.0)) * (0.92 if stage == 1 else 1.02)
			evolved["wave_width_multiplier"] = 1.12 if stage == 1 else 1.28
			if stage >= 2:
				evolved["knockback_distance"] = 1.6
				evolved["knockback_duration"] = 0.20
		"burst":
			# Reuse the registered explosion effect and convert the branch into a
			# close-range area attack. Stage 2 adds a delayed second shockwave.
			evolved["effect_scene"] = "res://scenes/skills/explosion.tscn"
			evolved["cast_type"] = "burst"
			evolved["bonus_type"] = "area"
			evolved["range"] = float(evolved.get("range", 8.0)) * (0.92 if stage == 1 else 1.08)
			evolved["hitbox_range_multiplier"] = float(evolved.get("hitbox_range_multiplier", 1.0)) * (1.12 if stage == 1 else 1.30)
			if stage >= 2:
				evolved["effect_sequence_delays"] = PackedFloat32Array([0.0, 0.28])
				evolved["effect_sequence_damage_ratios"] = PackedFloat32Array([1.0, 0.55])
	return evolved


func _augment_count(definition: Dictionary, skill_id: String = "") -> int:
	var stats := ["damage", "skill_damage", "damage_reckless", "skill_evolution"]
	stats.append("magic_damage" if definition.get("uses_magic_power", false) else "physical_damage")
	if definition.get("bonus_type", "") in ["fire", "area"]:
		stats.append(str(definition["bonus_type"]) + "_damage")
	if SKILL_RANGE.supports_range_upgrade(definition):
		stats.append("attack_range")
	if definition.get("cast_type", "") == "buff":
		stats = ["damage_reduction", "magic_reduction", "low_hp_reduction", "shield_regen"]
	var total := 0
	var skill_slot := ""
	if not skill_id.is_empty():
		for slot in CharacterSkillDatabase.COMBAT_SLOTS:
			if GameData.get_equipped_skill(slot) == skill_id:
				skill_slot = slot
				break
	for id in GameData.survival_card_counts:
		var card := SurvivalCardDatabase.get_card(str(id))
		if card.get("stat", "") == "skill_evolution" and str(card.get("slot", "")) != skill_slot:
			continue
		if card.get("stat", "") in stats:
			total += int(GameData.survival_card_counts[id])
	return total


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


func _get_skill_range_multiplier(definition: Dictionary, skill_id: String = "") -> float:
	# All active skills get the requested base range increase. Existing run
	# bonuses still multiply on top of it.
	var attack_range_bonus := GameData.get_survival_bonus("attack_range") if SKILL_RANGE.supports_range_upgrade(definition) else 0.0
	if SKILL_RANGE.supports_range_upgrade(definition) and not skill_id.is_empty():
		attack_range_bonus += GameData.get_survival_bonus("skill_%s_range" % skill_id)
	var fixed_range := bool(definition.get("maria_branching", false)) or bool(definition.get("reina_branching", false))
	var damage_bonus := 0.0 if fixed_range else _get_skill_damage_bonus(definition, skill_id)
	return SKILL_RANGE.multiplier(attack_range_bonus, damage_bonus)


func _get_skill_damage_bonus(definition: Dictionary, skill_id: String = "") -> float:
	var bonus := GameData.get_survival_bonus("damage")
	bonus += GameData.get_survival_bonus("damage_reckless")
	bonus += GameData.get_survival_bonus("skill_damage")
	if not skill_id.is_empty():
		bonus += GameData.get_survival_bonus("skill_%s_damage" % skill_id)
	var uses_magic: bool = (not not (definition.get("uses_magic_power", false)))
	bonus += GameData.get_survival_bonus("magic_damage") if uses_magic else GameData.get_survival_bonus("physical_damage")
	if str(definition.get("bonus_type", "")) == "fire":
		bonus += GameData.get_survival_bonus("fire_damage")
	if str(definition.get("bonus_type", "")) == "area":
		bonus += GameData.get_survival_bonus("area_damage")
	return maxf(0.0, bonus)


func _release_skill_impact(
	index: int, skill_id: String, impacts: Array[Dictionary], aim: Dictionary,
	damage_multiplier: float
) -> void:
	if not is_instance_valid(player) or player.is_dead:
		return
	if GameManager.current_location != GameManager.Location.BATTLE or GameManager.current_state != GameManager.GameState.PLAYING:
		return
	var definition := impacts[index]
	# The animation clock can reach contact a frame ahead of physics.
	if float(definition.get("dash_duration", 0.0)) > 0.0:
		while is_instance_valid(player) and not player.is_dead and player.is_skill_dashing():
			await get_tree().physics_frame
		if not is_instance_valid(player) or player.is_dead:
			return
		if GameManager.current_location != GameManager.Location.BATTLE or GameManager.current_state != GameManager.GameState.PLAYING:
			return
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
	if aim.has("augment_context"):
		_augment_combat.impact(definition, aim["augment_context"], target, direction, index, index == impacts.size() - 1)
		return
	if definition.has("reina_branch") or definition.has("maria_branch"):
		var strike: SkillEffectBase = MARIA_BRANCH_HIT.new() if definition.has("maria_branch") else REINA_BRANCH_HIT.new()
		strike.damage_source = skill_id
		strike.collision_layer = 0
		strike.collision_mask = 0
		strike.monitoring = false
		strike.monitorable = false
		var world := player.get_parent()
		world.add_child(strike)
		strike.call("strike", player, direction.slide(Vector3.UP).normalized(), definition, aim)
		strike.get_tree().create_timer(0.25, false).timeout.connect(strike.queue_free)
		return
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
		effect.configure_footprint(definition)
		effect.set_meta("resolved_damage", float(definition.get("resolved_damage", 0.0)))
		effect.set_meta("range_multiplier", float(definition.get("range_multiplier", 1.0)))
		effect.set_meta("effect_range", float(definition.get("effect_range", 0.0)))
		effect.set_meta("hitbox_width_multiplier", float(definition.get("hitbox_width_multiplier", 1.0)))
		effect.set_meta("hitbox_range_multiplier", float(definition.get("hitbox_range_multiplier", 1.0)))
		effect.set_meta("skill_slot", str(definition.get("skill_slot", "")))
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
	var voice_path := character.skill_voice_layer_path
	var voice_slots := character.skill_voice_layer_slots
	var normalized_skill_key := skill_key.to_lower()
	var voice_allowed := voice_slots.is_empty() or voice_slots.has(normalized_skill_key)
	if voice_allowed and voice_path.is_empty() and not voice_slot.is_empty() and voice_slot != normalized_skill_key:
		voice_path = CHARACTER_SKILL_AUDIO.get_sound_path(character, voice_slot)
	if voice_allowed and not voice_path.is_empty() and voice_path != sound_path:
		var voice_stream := _get_skill_sound_stream(voice_path)
		if voice_stream != null:
			streams.append(voice_stream)
	if streams.is_empty():
		return
	var delay := CHARACTER_SKILL_AUDIO.get_meta_delay(skill_key, meta, playback_rate, character)
	if delay <= 0.0:
		_spawn_skill_sounds(streams, _augment_cast_id)
		return
	get_tree().create_timer(delay, false).timeout.connect(_spawn_skill_sounds.bind(streams, _augment_cast_id))


func _spawn_skill_sounds(streams: Array[AudioStream], cast_id: int) -> void:
	if cast_id != _augment_cast_id:
		return
	for stream in streams:
		_spawn_skill_sound(stream)

func _get_active_character_data() -> CharacterData:
	var character_id := GameData.get_leader_id()
	if character_id.is_empty():
		character_id = GameData.active_character_id
	if character_id.is_empty():
		return null
	return CharacterRegistry.get_by_id(character_id)

func play_reina_followup_sound(slot: String, index: int) -> void:
	var character := _get_active_character_data()
	if character == null:
		return
	var path := CHARACTER_SKILL_AUDIO.get_sound_path(character, slot)
	if not path.is_empty():
		_spawn_skill_sound(_get_skill_sound_stream(path), 1.1 + 0.12 * float(index), -5.0)


func _spawn_skill_sound(stream: AudioStream, pitch := 1.0, volume_offset := 0.0) -> void:
	if stream == null or not is_inside_tree() or not is_instance_valid(player) or player.is_dead:
		return
	if GameManager.current_location != GameManager.Location.BATTLE or GameManager.current_state != GameManager.GameState.PLAYING:
		return
	var audio := AudioStreamPlayer.new()
	audio.stream = stream
	audio.volume_db = CHARACTER_SKILL_AUDIO.VOLUME_DB + volume_offset
	audio.pitch_scale = pitch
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
	return GameData.get_effective_skill_cooldown(skill_key)


func rescale_augment_cooldown(slot: String, old_max: float) -> void:
	var next := get_max_cooldown(slot)
	cooldowns[slot] = float(cooldowns.get(slot, 0.0)) * next / maxf(old_max, 0.01)
	skill_cooldown_updated.emit(slot, cooldowns[slot], next)


func refund_augment_cooldown(slot: String, fraction: float, cast_id: int) -> bool:
	if _slot_cast_ids.get(slot, -1) != cast_id:
		return false
	var before := float(cooldowns[slot])
	cooldowns[slot] = before * (1.0 - clampf(fraction, 0.0, 1.0))
	if is_equal_approx(before, float(cooldowns[slot])):
		return false
	skill_cooldown_updated.emit(slot, cooldowns[slot], get_max_cooldown(slot))
	return true


func on_augment_dash_blocked() -> void:
	var protection: Dictionary = player.augment_cast_protection
	if not protection.has("evade_refund") or not protection.has("cast_id"):
		return
	if refund_augment_cooldown("e", float(protection["evade_refund"]), int(protection["cast_id"])):
		MARIA_VISUAL.cooldown_refund(player, float(protection["evade_refund"]))
		protection.erase("evade_refund")


func on_maria_dash_moved(from: Vector3, to: Vector3) -> void:
	if _maria_dash_context.is_empty() or from.is_equal_approx(to):
		return
	var ctx := _maria_dash_context
	var route: PackedVector3Array = ctx["dash_route"]
	var travel := (to - from).slide(Vector3.UP)
	if travel.is_zero_approx():
		return
	var last := route.size() - 1
	if last >= 1 and route[last].is_equal_approx(from) and (from - route[last - 1]).slide(Vector3.UP).normalized().dot(travel.normalized()) > 0.9999:
		route[last] = to
	else:
		if not route[last].is_equal_approx(from):
			route.append(from)
		route.append(to)
	ctx["dash_route"] = route
	var fx: Dictionary = ctx["fx"]
	if fx.has("trail"):
		_augment_combat._projectile_segment(from, to, float(ctx["full_damage"]) * float(fx["trail"]),
			ctx, ctx["dash_hits"], float(fx.get("trail_width", 1.1)))


func add_augment_ultimate_charge(amount: float) -> void:
	ultimate_charge = minf(ULTIMATE_CHARGE_MAX, ultimate_charge + amount)


func _ultimate_gain_multiplier() -> float:
	var id := GameData.get_equipped_skill(ULTIMATE_SLOT)
	var effects: Dictionary = GameData.augment_run.get_state(id).get("effects", {})
	return 1.0 + float(effects.get("charge_gain", 0.0))


func is_augment_cast_current(cast_id: int) -> bool:
	return _augment_cast_id == cast_id


func on_reina_immune_blocked() -> void:
	_augment_combat.reina.blocked()


func _finish_fallback_augment(cast_id: int, on_finished: Callable) -> void:
	if is_augment_cast_current(cast_id):
		player.augment_cast_protection = {}
		on_finished.call()


func get_augment_enemy_snapshot() -> Array[Node3D]:
	return _enemy_snapshot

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
		add_augment_ultimate_charge(ULTIMATE_CHARGE_PER_KILL * _ultimate_gain_multiplier())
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
	var target := best.get("target", null) as Node3D
	if target == null:
		target = _nearest_enemy()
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
	var situation := _build_combat_situation()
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
		var candidate := _evaluate_auto_candidate(key, ability_id, meta, situation)
		if candidate.is_empty():
			continue
		var candidate_priority := int(candidate.get("priority", CastPriority.NORMAL_ATTACK))
		var candidate_score := float(candidate.get("score", 0.0))
		if best.is_empty() or candidate_priority > int(best.get("priority", 0)) or (candidate_priority == int(best.get("priority", 0)) and candidate_score > float(best.get("score", 0.0))):
			best = candidate
	return best


func _build_combat_situation() -> Dictionary:
	var hp_ratio := float(player.current_hp) / maxf(1.0, float(player.max_hp))
	var targets: Array = []
	var nearby_count := 0
	var close_count := 0
	var weak_count := 0
	var healthy_count := 0
	var elite_count := 0
	var boss_count := 0
	var incoming_dps := 0.0
	for enemy in _enemy_snapshot:
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or _is_enemy_dead(enemy):
			continue
		var enemy_node := enemy as Node3D
		if enemy_node == null:
			continue
		var distance := player.global_position.distance_to(enemy_node.global_position)
		var enemy_hp_ratio := _get_enemy_hp_ratio(enemy)
		var is_boss := _is_enemy_boss(enemy)
		var is_elite := _is_enemy_elite(enemy)
		var attack_range := _get_enemy_float(enemy, "attack_range", 1.5)
		var threat_radius := maxf(AUTO_CLOSE_RADIUS, attack_range + 1.0)
		var is_close := distance <= AUTO_CLOSE_RADIUS
		var is_threatening := distance <= maxf(AUTO_THREAT_RADIUS, threat_radius)
		if distance <= AUTO_THREAT_RADIUS:
			nearby_count += 1
		if is_close:
			close_count += 1
		if enemy_hp_ratio <= AUTO_WEAK_ENEMY_HP_RATIO:
			weak_count += 1
		if enemy_hp_ratio >= AUTO_HEALTHY_ENEMY_HP_RATIO:
			healthy_count += 1
		if is_boss:
			boss_count += 1
		elif is_elite:
			elite_count += 1
		if is_threatening:
			var attack_damage := maxf(1.0, _get_enemy_float(enemy, "attack_damage", 6.0))
			var attack_interval := maxf(0.25, _get_enemy_float(enemy, "attack_interval", 1.0))
			var distance_factor := clampf(1.0 - distance / 12.0, 0.15, 1.0)
			var threat_multiplier := 4.0 if is_boss else 2.0 if is_elite else 1.0
			incoming_dps += attack_damage / attack_interval * distance_factor * threat_multiplier
		targets.append({
			"enemy": enemy_node,
			"distance": distance,
			"hp_ratio": enemy_hp_ratio,
			"is_boss": is_boss,
			"is_elite": is_elite,
			"is_close": is_close,
			"is_threatening": is_threatening
		})
	var time_to_death := INF
	if incoming_dps > 0.0:
		time_to_death = float(player.current_hp) / incoming_dps
	return {
		"player_hp_ratio": hp_ratio,
		"nearby_count": nearby_count,
		"close_count": close_count,
		"weak_count": weak_count,
		"healthy_count": healthy_count,
		"elite_count": elite_count,
		"boss_count": boss_count,
		"incoming_dps": incoming_dps,
		"time_to_death": time_to_death,
		"targets": targets,
		"critical": hp_ratio <= AUTO_PLAYER_CRITICAL_HP_RATIO or time_to_death <= AUTO_EMERGENCY_TTD_SECONDS,
		"danger": hp_ratio <= AUTO_PLAYER_DANGER_HP_RATIO or time_to_death <= AUTO_DANGER_TTD_SECONDS
	}


func _evaluate_auto_candidate(key: String, ability_id: String, meta: Dictionary, situation: Dictionary) -> Dictionary:
	var role := _get_auto_role(key, meta)
	var priority := CastPriority.NORMAL_ATTACK
	var reach := _get_skill_effect_range(meta, ability_id)
	var target := _select_auto_target(situation, reach)
	if int(GameData.augment_run.get_state(ability_id).get("tier", 0)) > 0:
		target = _pick_augment_target(ability_id, meta, situation)
		if target == null:
			return {}
	var nearby_count := _count_situation_targets(situation, reach)
	var hp_ratio := float(situation.get("player_hp_ratio", 1.0))
	if role == "heal":
		if not _can_auto_cast_heal(situation):
			return {}
		priority = CastPriority.EMERGENCY_HEAL if bool(situation.get("critical", false)) or hp_ratio <= AUTO_PLAYER_HEAL_HP_RATIO else CastPriority.NORMAL_HEAL
	elif role == "defense":
		if not _can_auto_cast_defense(meta, situation):
			return {}
		priority = CastPriority.DEFENSIVE_PREP
	elif role == "ultimate":
		if ultimate_charge < ULTIMATE_CHARGE_MAX - 0.001 or not _can_auto_cast_ultimate(meta, situation):
			return {}
		priority = CastPriority.ULTIMATE
	elif role in ["area", "burst", "escape"]:
		if not _can_auto_cast_damage_skill(key, meta, role, situation):
			return {}
	else:
		if target == null:
			return {}
	var distance := player.global_position.distance_to(target.global_position) if target != null else INF
	var score := _get_auto_skill_score(key, meta, distance, reach, nearby_count, situation, ability_id)
	return {
		"key": key,
		"ability_id": ability_id,
		"priority": priority,
		"score": score,
		"target": target,
		"role": role,
		"nearby_count": nearby_count
	}


func _get_auto_role(skill_key: String, meta: Dictionary) -> String:
	var ability_id := GameData.get_equipped_skill(skill_key)
	var effective_meta := _apply_skill_evolution(meta, ability_id) if not ability_id.is_empty() else meta
	if effective_meta.get("reina_branching", false):
		match skill_key:
			"q": return "filler"
			"w": return "area"
			"e": return "burst" if effective_meta["run_augment"].has("blades") else "filler"
			"r": return "ultimate"
	if effective_meta.has("run_augment"):
		if skill_key == ULTIMATE_SLOT:
			return "ultimate"
		match str(effective_meta["augment_branch"]):
			"area": return "area"
			"focus": return "filler"
			"utility": return "escape"
	var configured := str(effective_meta.get("auto_role", "")).strip_edges()
	if not configured.is_empty():
		return configured
	var cast_type := str(effective_meta.get("cast_type", ""))
	if cast_type == "heal":
		return "heal"
	if cast_type == "buff" or float(meta.get("defense_buff_ratio", 0.0)) > 0.0 or float(meta.get("shield_duration", 0.0)) > 0.0:
		return "defense"
	if skill_key == ULTIMATE_SLOT:
		return "ultimate"
	if float(effective_meta.get("dash_distance", 0.0)) > 0.0:
		return "escape"
	if _is_area_skill(effective_meta):
		return "area"
	return "filler"


func _can_auto_cast_heal(situation: Dictionary) -> bool:
	var hp_ratio := float(situation.get("player_hp_ratio", 1.0))
	var close_count := int(situation.get("close_count", 0))
	var time_to_death := float(situation.get("time_to_death", INF))
	return hp_ratio <= AUTO_PLAYER_HEAL_HP_RATIO \
		or time_to_death <= AUTO_DANGER_TTD_SECONDS \
		or (hp_ratio <= 0.55 and close_count >= 2)


func _can_auto_cast_defense(meta: Dictionary, situation: Dictionary) -> bool:
	if player == null or not is_instance_valid(player) or player.is_dead:
		return false
	var active_timer := float(player.get("defense_buff_timer"))
	var configured_duration := maxf(0.1, float(meta.get("defense_buff_duration", 0.0)))
	if active_timer > configured_duration * 0.35:
		return false
	var hp_ratio := float(situation.get("player_hp_ratio", 1.0))
	var close_count := int(situation.get("close_count", 0))
	var elite_count := int(situation.get("elite_count", 0))
	var boss_count := int(situation.get("boss_count", 0))
	var time_to_death := float(situation.get("time_to_death", INF))
	return (hp_ratio <= AUTO_PLAYER_GUARD_HP_RATIO and (close_count >= 3 or elite_count > 0 or boss_count > 0)) \
		or (time_to_death <= AUTO_DANGER_TTD_SECONDS and close_count >= 2)


func _can_auto_cast_damage_skill(skill_key: String, meta: Dictionary, role: String, situation: Dictionary) -> bool:
	var reach := _get_skill_effect_range(meta, GameData.get_equipped_skill(skill_key))
	var nearby_count := _count_situation_targets(situation, reach)
	var close_count := int(situation.get("close_count", 0))
	var boss_nearby := _has_boss_in_situation(situation, reach)
	var elite_nearby := _has_elite_in_situation(situation, reach)
	var effective := _apply_skill_evolution(meta, GameData.get_equipped_skill(skill_key))
	var critical := bool(situation.get("critical", false))
	# 공격 동작 중에는 이동이 제한되므로, 죽기 직전에는 공격을 더 넣지
	# 않고 회복·방어·탈출형만 자동으로 허용합니다.
	if critical and role not in ["escape"]:
		return false
	if effective.get("reina_branching", false):
		return nearby_count > 0 if skill_key == "w" else nearby_count >= 2 or boss_nearby or elite_nearby
	var branch := str(GameData.augment_run.get_state(GameData.get_equipped_skill(skill_key)).get("branch", ""))
	if branch == "focus":
		return nearby_count > 0
	if branch == "utility":
		return nearby_count > 0 and (close_count > 0 or boss_nearby or float(situation.get("player_hp_ratio", 1.0)) <= AUTO_PLAYER_GUARD_HP_RATIO)
	if role == "escape":
		return close_count >= 2 or elite_nearby or boss_nearby or (critical and nearby_count >= 1)
	var minimum_targets := _get_auto_area_min_targets(skill_key, meta)
	if branch == "area":
		minimum_targets = maxi(2, minimum_targets)
	if boss_nearby or (elite_nearby and nearby_count >= 2):
		return true
	if critical and nearby_count >= 1:
		return true
	if nearby_count < minimum_targets:
		return false
	if role == "burst" and _all_targets_weak_in_range(situation, reach):
		return false
	return true


func _select_auto_target(situation: Dictionary, reach: float) -> Node3D:
	var best: Node3D = null
	var best_score := -INF
	var targets: Array = situation.get("targets", [])
	for target_data in targets:
		var target := target_data.get("enemy", null) as Node3D
		if target == null or not is_instance_valid(target):
			continue
		var distance := float(target_data.get("distance", INF))
		if distance > reach:
			continue
		var score := (1.0 - float(target_data.get("hp_ratio", 1.0))) * 2.0
		score += clampf(1.0 - distance / maxf(0.1, reach), 0.0, 1.0)
		if bool(target_data.get("is_elite", false)):
			score += 4.0
		if bool(target_data.get("is_boss", false)):
			score += 8.0
		if score > best_score:
			best_score = score
			best = target
	return best


func _count_situation_targets(situation: Dictionary, reach: float) -> int:
	var count := 0
	var targets: Array = situation.get("targets", [])
	for target_data in targets:
		if float(target_data.get("distance", INF)) <= reach:
			count += 1
	return count


func _has_boss_in_situation(situation: Dictionary, reach: float) -> bool:
	var targets: Array = situation.get("targets", [])
	for target_data in targets:
		if float(target_data.get("distance", INF)) <= reach and bool(target_data.get("is_boss", false)):
			return true
	return false


func _has_elite_in_situation(situation: Dictionary, reach: float) -> bool:
	var targets: Array = situation.get("targets", [])
	for target_data in targets:
		if float(target_data.get("distance", INF)) <= reach and bool(target_data.get("is_elite", false)):
			return true
	return false


func _all_targets_weak_in_range(situation: Dictionary, reach: float) -> bool:
	var count := 0
	var targets: Array = situation.get("targets", [])
	for target_data in targets:
		if float(target_data.get("distance", INF)) > reach:
			continue
		count += 1
		if float(target_data.get("hp_ratio", 1.0)) > AUTO_WEAK_ENEMY_HP_RATIO:
			return false
	return count > 0


func _get_enemy_float(enemy: Node, property_name: String, fallback: float) -> float:
	var value: Variant = enemy.get(property_name)
	return fallback if value == null else float(value)


func _get_enemy_hp_ratio(enemy: Node) -> float:
	var max_hp := _get_enemy_float(enemy, "max_hp", 1.0)
	var current_hp := _get_enemy_float(enemy, "current_hp", max_hp)
	return clampf(current_hp / maxf(1.0, max_hp), 0.0, 1.0)


func _is_enemy_elite(enemy: Node) -> bool:
	if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
		return false
	if enemy.is_in_group("elite") or enemy.is_in_group("elites"):
		return true
	if enemy.has_meta("elite_variant"):
		return not str(enemy.get_meta("elite_variant", "")).is_empty()
	var variant: Variant = enemy.get("elite_variant")
	return variant != null and not str(variant).is_empty()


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


func _get_auto_skill_score(
	key: String,
	meta: Dictionary,
	distance: float,
	reach: float,
	nearby_count: int,
	situation: Dictionary = {},
	ability_id: String = ""
) -> float:
	if situation.is_empty():
		situation = _build_combat_situation()
	var role := _get_auto_role(key, meta)
	var hp_ratio := float(situation.get("player_hp_ratio", 1.0))
	var incoming_dps := float(situation.get("incoming_dps", 0.0))
	if role == "heal":
		return (1.0 - hp_ratio) * 55.0 + incoming_dps * 1.5
	if role == "defense":
		return incoming_dps * maxf(1.0, float(meta.get("auto_threat_weight", 1.0))) + (1.0 - hp_ratio) * 20.0

	var projected_damage := _estimate_skill_damage(ability_id, meta)
	var effective_damage := 0.0
	var overkill_damage := 0.0
	var kill_count := 0
	var elite_hits := 0
	var boss_hits := 0
	var targets: Array = situation.get("targets", [])
	var hit_factor := 1.0 if role in ["area", "burst", "ultimate"] else 0.70
	var consumed_targets := 0
	for target_data in targets:
		var target_distance := float(target_data.get("distance", INF))
		if target_distance > reach:
			continue
		if role == "filler" and consumed_targets > 0:
			continue
		consumed_targets += 1
		var target_hp := maxf(1.0, _get_enemy_float(target_data.get("enemy") as Node, "current_hp", 1.0))
		var damage := projected_damage * hit_factor
		effective_damage += minf(damage, target_hp)
		overkill_damage += maxf(0.0, damage - target_hp)
		if damage >= target_hp * 0.85:
			kill_count += 1
		if bool(target_data.get("is_elite", false)):
			elite_hits += 1
		if bool(target_data.get("is_boss", false)):
			boss_hits += 1
	var cooldown_cost := maxf(0.5, get_max_cooldown(key)) + maxf(0.15, float(meta.get("impact_delay", 0.25))) * 0.5
	var score := effective_damage / cooldown_cost
	score += float(kill_count) * 2.5
	score += float(elite_hits) * 3.0
	score += float(boss_hits) * float(meta.get("auto_boss_bonus", 0.0))
	score += float(situation.get("close_count", 0)) * float(meta.get("auto_threat_weight", 0.0))
	score -= overkill_damage * (1.0 - clampf(float(meta.get("auto_overkill_tolerance", 0.15)), 0.0, 1.0)) * 0.08
	score += clampf(1.0 - distance / maxf(0.1, reach), 0.0, 1.0) * 0.5
	score += minf(6.0, float(nearby_count)) * (1.35 if role in ["area", "burst", "ultimate"] else 0.25)
	score += float(meta.get("auto_priority", 0.0)) * 2.0
	return score


func _estimate_skill_damage(ability_id: String, meta: Dictionary) -> float:
	var cast_type := str(meta.get("cast_type", ""))
	if cast_type in ["heal", "buff", "passive"]:
		return 0.0
	var definition := _prepare_skill_definition(ability_id, meta)
	var resolved_damage := maxf(0.0, float(definition.get("resolved_damage", 0.0)))
	var base_ratio := maxf(0.001, float(meta.get("base_dmg_ratio", 1.0)))
	var sequence_ratios: PackedFloat32Array = meta.get("effect_sequence_damage_ratios", PackedFloat32Array())
	if sequence_ratios.is_empty():
		return resolved_damage
	var total_ratio := 0.0
	for ratio in sequence_ratios:
		total_ratio += maxf(0.0, float(ratio))
	return resolved_damage * total_ratio / base_ratio

func _is_area_skill(meta: Dictionary) -> bool:
	return str(meta.get("bonus_type", "")) == "area" or str(meta.get("cast_type", "")) in ["spin", "burst", "flame"]


func _get_auto_area_min_targets(skill_key: String, meta: Dictionary) -> int:
	# Long cooldown and ultimate skills require a larger pack unless an elite
	# or boss creates a high-value exception in the situation evaluator.
	var role := _get_auto_role(skill_key, meta)
	var configured := int(meta.get("auto_min_targets", 2))
	if role == "ultimate":
		return maxi(ULTIMATE_AUTO_MIN_TARGETS, configured)
	if role == "burst":
		return maxi(3, configured)
	if get_max_cooldown(skill_key) >= 8.0:
		return maxi(3, configured)
	return maxi(2, configured)


func _can_auto_cast_area_skill(skill_key: String, meta: Dictionary, situation: Dictionary = {}) -> bool:
	if situation.is_empty():
		situation = _build_combat_situation()
	return _can_auto_cast_damage_skill(skill_key, meta, _get_auto_role(skill_key, meta), situation)


func _can_auto_cast_ultimate(meta: Dictionary, situation: Dictionary = {}) -> bool:
	if meta.is_empty() or player == null or not is_instance_valid(player) or player.is_dead:
		return false
	if situation.is_empty():
		situation = _build_combat_situation()
	if bool(situation.get("critical", false)):
		return false
	var reach := _get_skill_effect_range(meta, GameData.get_equipped_skill(ULTIMATE_SLOT))
	var nearby_count := _count_situation_targets(situation, reach)
	_ultimate_target_count_cache = nearby_count
	_ultimate_target_count_cached_at = Time.get_ticks_msec()
	if _has_boss_in_situation(situation, reach):
		return true
	var branch := str(GameData.augment_run.get_state(GameData.get_equipped_skill(ULTIMATE_SLOT)).get("branch", ""))
	if _apply_skill_evolution(meta, GameData.get_equipped_skill(ULTIMATE_SLOT)).get("reina_branching", false):
		match branch:
			"focus":
				return nearby_count > 0
			"utility":
				var surrounded := int(situation.get("close_count", 0)) >= 2
				var low_hp := float(situation.get("player_hp_ratio", 1.0)) <= AUTO_PLAYER_GUARD_HP_RATIO
				return nearby_count >= 1 and (surrounded or low_hp)
			"area":
				return nearby_count >= 3 or _has_elite_in_situation(situation, reach)
	if branch == "focus":
		return nearby_count >= 1
	if branch == "utility":
		return nearby_count >= 2 or (nearby_count >= 1 and float(situation.get("player_hp_ratio", 1.0)) <= AUTO_PLAYER_GUARD_HP_RATIO)
	if _has_elite_in_situation(situation, reach) and nearby_count >= 2:
		return true
	if nearby_count >= maxi(ULTIMATE_AUTO_MIN_TARGETS, int(meta.get("auto_min_targets", 0))) \
		and not _all_targets_weak_in_range(situation, reach):
		return true
	var hp_ratio := float(situation.get("player_hp_ratio", 1.0))
	var time_to_death := float(situation.get("time_to_death", INF))
	return (hp_ratio <= AUTO_PLAYER_CRITICAL_HP_RATIO or time_to_death <= AUTO_EMERGENCY_TTD_SECONDS) and nearby_count >= 1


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


func _get_skill_effect_range(meta: Dictionary, skill_id: String = "") -> float:
	var effective_meta := _apply_skill_evolution(meta, skill_id) if not skill_id.is_empty() else meta
	if not skill_id.is_empty():
		effective_meta["skill_slot"] = _get_skill_slot_for_id(skill_id)
	var reach := maxf(0.1, float(effective_meta.get("range", 8.0))) * _get_skill_range_multiplier(effective_meta, skill_id)
	if effective_meta.get("maria_branching", false):
		return AUGMENT_COMBAT.maria_target_reach(effective_meta, reach)
	if effective_meta.get("reina_branching", false):
		return AUGMENT_COMBAT.REINA_COMBAT.reach_for(effective_meta, reach)
	reach *= SKILL_EFFECT_BASE.slot_hitbox_scale(effective_meta)
	match str(effective_meta.get("augment_shape", "")):
		"circle": reach *= SKILL_EFFECT_BASE.HITBOX_RANGE_SCALE
		# Preserve the legacy card pack's auto-targeting allowance.
		"line": reach *= SKILL_EFFECT_BASE.HITBOX_RANGE_SCALE * float(effective_meta.get("hitbox_range_multiplier", 1.0))
	var fx: Dictionary = effective_meta.get("run_augment", {})
	if fx.has("quake_distance"):
		reach *= 2.65 * float(fx["quake_distance"]) + 0.88 * float(fx.get("quake_final_size", 1.0))
	return reach + float(effective_meta.get("dash_distance", 0.0)) if effective_meta.has("run_augment") else reach


func _get_skill_slot_for_id(skill_id: String) -> String:
	for slot in CharacterSkillDatabase.COMBAT_SLOTS:
		if GameData.get_equipped_skill(slot) == skill_id:
			return slot
	return ""


func _pick_augment_target(ability_id: String, meta: Dictionary, situation: Dictionary) -> Node3D:
	var reach := _get_skill_effect_range(meta, ability_id)
	var effective := _apply_skill_evolution(meta, ability_id)
	if effective.get("reina_branching", false):
		var fx: Dictionary = effective["run_augment"]
		if fx.has("blades"):
			return _pick_reina_blade_target(reach, fx)
		if fx.has("combo_blast") or fx.has("leaps"):
			var center := get_augment_dense_target(player.global_position, reach, 3.8)
			if is_instance_valid(center):
				return center
		if not (fx.has("armor") or fx.has("rapid") or fx.has("repeat")):
			return _nearest_enemy(reach)
		return _select_auto_target(situation, reach)
	var branch := str(GameData.augment_run.get_state(ability_id).get("branch", ""))
	if branch == "area":
		var area_target := get_augment_dense_target(player.global_position, reach, maxf(1.2, reach * 0.43))
		if is_instance_valid(area_target):
			return area_target
	if branch == "utility":
		var target := _nearest_enemy(reach)
		var dash := float(effective.get("dash_distance", 0.0))
		# The target itself is expected to occupy the dash path. Calling
		# CharacterBody3D.test_move() here treats that enemy collision as an
		# obstacle and returns null, which silently blocks automatic Q utility
		# casts. Obstacle handling remains in the dash movement code, while the
		# auto planner keeps the valid enemy target.
		if is_instance_valid(target) and dash > 0.0:
			return target
		return target
	return _select_auto_target(situation, reach)


func _pick_reina_blade_target(reach: float, fx: Dictionary) -> Node3D:
	var origin := player.global_position
	var combat_targets := _augment_combat._near(origin, reach)
	var winner: BaseMonster
	var best := -INF
	var probes := mini(combat_targets.size(), 24)
	for index in probes:
		var target := combat_targets[floori(float(index * combat_targets.size()) / float(probes))]
		var heading := (target.global_position - origin).slide(Vector3.UP).normalized()
		var score := -origin.distance_to(target.global_position) * 0.025
		for enemy in combat_targets:
			var offset := (enemy.global_position - origin).slide(Vector3.UP)
			var forward := offset.dot(heading)
			if forward <= 0.0:
				continue
			var in_cone := offset.normalized().dot(heading) >= cos(float(fx.get("fan_angle", 0.0)) + 0.08)
			if (fx.has("fan_angle") and in_cone) or (not fx.has("fan_angle") and offset.slide(heading).length() <= 0.85):
				score += 1.0 + (1.0 if _is_enemy_boss(enemy) else 0.0)
		if score > best:
			best = score
			winner = target
	return winner


func get_augment_dense_target(origin: Vector3, reach: float, cluster_radius: float) -> Node3D:
	var best: Node3D
	var best_score := -INF
	var candidates: Array[Node3D] = []
	var neighbors: Array[Node3D] = []
	for enemy in _enemy_snapshot:
		if _is_enemy_dead(enemy):
			continue
		var point := enemy.global_position
		if absf(point.y - origin.y) > 2.5:
			continue
		if origin.distance_squared_to(point) <= pow(reach + cluster_radius, 2):
			neighbors.append(enemy)
		if origin.distance_squared_to(point) <= reach * reach:
			candidates.append(enemy)
	candidates.sort_custom(func(a: Node3D, b: Node3D): return origin.distance_squared_to(a.global_position) < origin.distance_squared_to(b.global_position))
	var radius_squared := cluster_radius * cluster_radius
	for index in range(mini(16, candidates.size())):
		var enemy := candidates[index]
		var point := enemy.global_position
		var score := -origin.distance_to(point) * 0.1
		for neighbor in neighbors:
			if neighbor.global_position.distance_squared_to(point) <= radius_squared:
				score += 1.0
		if score > best_score:
			best_score = score
			best = enemy
	return best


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
	var count := _count_nearby_enemies(_get_skill_effect_range(meta, GameData.get_equipped_skill(ULTIMATE_SLOT)), ULTIMATE_AUTO_MIN_TARGETS)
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
	if new_state in [GameManager.GameState.GAME_OVER, GameManager.GameState.VICTORY]:
		_clear_cast_presentation()


func _on_player_died() -> void:
	_clear_skill_queue()
	_clear_cast_presentation()


func _clear_cast_presentation() -> void:
	_augment_cast_id += 1
	if is_instance_valid(_augment_combat):
		_augment_combat.clear()
	for child in get_children():
		if child is AudioStreamPlayer and not child.is_queued_for_deletion():
			child.stop()
			child.queue_free()


func _on_location_changed(new_location) -> void:
	_clear_skill_queue()
	if new_location != GameManager.Location.BATTLE:
		_clear_cast_presentation()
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
	if player.is_skill_animation_busy() or _augment_combat.reina.followup_pending:
		return false
	var key := _queued_skill_key
	var was_auto := _queued_skill_is_auto
	var expires_at := _queued_skill_expires_at
	_clear_skill_queue()
	if was_auto and (not auto_battle_enabled or not is_skill_auto_enabled(key)):
		return false
	if was_auto:
		var queued_meta: Dictionary = GameData.skill_meta.get(GameData.get_equipped_skill(key), {})
		var queued_role := _get_auto_role(key, queued_meta)
		var situation := _build_combat_situation()
		if bool(situation.get("critical", false)) and queued_role not in ["heal", "defense", "escape"]:
			_debug_log("QUEUE_CANCELLED: %s (SURVIVAL_LOCKOUT)" % key.to_upper())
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
	if not skill_id.is_empty():
		multiplier += GameData.get_survival_bonus("skill_%s_damage" % skill_id)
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
