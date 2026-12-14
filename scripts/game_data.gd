extends Node

# ==========================================
# GameData: Central Persistent Data Store
# ==========================================

signal data_updated()
signal currency_changed(gold: int, gems: int)
signal play_coin_wallet_changed()
signal skill_shop_updated()
signal party_updated()
signal save_status_changed(status: String)
signal xp_magnet_range_changed(radius: float)
signal survival_modifiers_changed()
signal skill_points_changed(points: int)
signal augment_changed(slot: String, tier: int)

const SAVE_FILE_PATH = "user://freesurvivor_save.json"
const SAVE_TEMP_PATH = "user://freesurvivor_save.tmp"
const SAVE_BACKUP_PATH = "user://freesurvivor_save.backup.json"
const SAVE_BACKUP_TEMP_PATH = "user://freesurvivor_save.backup.tmp"
const SAVE_SCHEMA_VERSION = 7
const MIN_SUPPORTED_SAVE_SCHEMA_VERSION = 4
const SKILL_LOADOUT_VERSION = 2
const DEFAULT_CAMERA_SHOULDER_ELEVATION_DEGREES := 28.0
const DEFAULT_CAMERA_SHOULDER_AZIMUTH_DEGREES := 0.0
const DEFAULT_CAMERA_SHOULDER_DISTANCE := 4.6
const DEFAULT_CAMERA_ELEVATION_DEGREES := 40.0
const DEFAULT_CAMERA_AZIMUTH_DEGREES := -5.0
const DEFAULT_CAMERA_DISTANCE := 24.0
const FIGHTER_ID := "char01"
const PLAY_COIN_CAP := 5
const PLAY_COIN_REGEN_SECONDS := 1800
const REWARDED_AD_COIN_REWARD := 3
const REWARDED_AD_GEM_REWARD := 5
const REWARDED_AD_BATTLE_CONTINUE := "battle_continue"
const SKILL_SLOT_AD_GEM_REWARD := 100
const CHARACTER_UNLOCK_AD_GEM_REWARD := 100
const CHARACTER_EXPERIENCE_AD_DAILY_LIMIT := 5
const CHARACTER_SKILL_SLOT_PRICE := 150
const CURRENCY_MIGRATION_VERSION := 1
const DAILY_LOGIN_REWARD_PLAY_COINS := 1
const DAILY_LOGIN_REWARD_DIAMONDS := 20
const KST_UTC_OFFSET_SECONDS := 9 * 60 * 60
const CHARACTER_SKILL_DATABASE = preload("res://scripts/character_skill_database.gd")
const AUGMENT_RUN_PATH := "res://scripts/augment_run.gd"
const COMBAT_SKILL_UNLOCK_LEVELS := {"q": 1, "w": 3, "e": 5, "r": 7}
const CHARACTER_NAME_MAX_LENGTH = 20
const DEFAULT_CHARACTER_STATS := {
	"char01": {"base_hp": 210.0, "base_atk": 37.0, "base_def": 20.0}
}
# char01 (마리아) 전사형 기본 능력치. 기존 궁수형 분포에서 STR/VIT 중심으로 이동.
const CHAR01_WARRIOR_STATS_VERSION := 2
const CHAR01_WARRIOR_BASE := {"STR": 9, "AGI": 6, "VIT": 9, "INT": 2, "DEX": 4, "LUK": 4}
const CHAR01_WARRIOR_COMBAT := {"base_hp": 210.0, "base_atk": 37.0, "base_def": 20.0, "base_spd": 7.1}
const CHAR01_LEGACY_BASE := {"STR": 4, "AGI": 8, "VIT": 4, "INT": 3, "DEX": 9, "LUK": 5}
const DEFAULT_CHARACTER_NAMES := {"fighter": "무도가", "fighter_2d": "화염권객", "char01": "마리아", "char02": "레이나"}
const CHARACTER_XP_CURVE_VERSION := 3
const HERO_BATTLE_XP_OVERFLOW_RATE := 0.20
const SURVIVAL_XP_THRESHOLDS: Array[int] = [8, 11, 15, 20, 26, 34, 44, 57, 73, 92]
const HERO_BATTLE_XP_CAP_RATIO_START := 1.20
const HERO_BATTLE_XP_CAP_RATIO_END := 1.80
const STAGE_FIRST_CLEAR_XP: Array[int] = [120, 260, 450, 650, 850, 1050, 1300, 1550, 1850, 2200]
const STAGE_REPEAT_CLEAR_XP_RATIO := 0.50
const EXPERIENCE_PURCHASE_CONFIG := {
	"base_xp_to_next": 300
}
const HERO_LEVEL_PURCHASE_BASE_GOLD := 800
const HERO_LEVEL_PURCHASE_GOLD_PER_LEVEL := 200

# -------------------------------------------------------------
# SHOP CATALOG & BESTIARY
# -------------------------------------------------------------

const SKILL_SHOP_SOURCE := "res://assets/rig/exported-model.glb"
const SKILL_MOTION_PRICE := 100
const SKILL_SHOP_MOTIONS := preload("res://data/skill_shop_motions.gd").MOTIONS
const CHARACTER_ANIMATION_SOURCE := preload("res://scripts/character_animation_source.gd")

const MONSTER_BESTIARY: Dictionary = {
	"infected": {
		"name": "감염자", "icon": "🧟", "grade": "일반",
		"desc": "스테이지에 무리를 지어 나타나는 감염자."
	},
	"infected_boss": {
		"name": "거대 감염자", "icon": "🧟", "grade": "보스",
		"desc": "전투 중 일정 시간이 지나면 나타나는 거대한 감염자."
	},
	"boss01": {
		"name": "바이킹 정복자", "icon": "👑", "grade": "보스",
		"desc": "전투 초반의 길을 막아서는 바이킹 정복자. 내려찍기로 넓은 충격을 일으킵니다."
	}
}

# --- Survival run state (never persisted as permanent growth) ---
var player_level: int = 1
var survival_level_start: int = 1
var run_hero_stats_before: Dictionary = {}
var run_hero_skills_before: Dictionary = {}
var player_current_xp: int = 0
var player_xp_to_next: int = SURVIVAL_XP_THRESHOLDS[0]
var player_gold: int = 1500
var player_gems: int = 100
var play_coins: int = PLAY_COIN_CAP
var play_coin_last_regen_at: int = 0
var rewarded_ad_day_key: String = ""
var rewarded_ad_views_today: int = 0
var character_ad_day_key: String = ""
var character_ad_views_today: int = 0
var daily_login_last_claim_day: String = ""
var daily_login_last_claim_at: int = 0
var currency_migration_version: int = CURRENCY_MIGRATION_VERSION
var pending_battle_entry_id: String = ""
var skill_coins: int = 0
var _owned_skill_motions: Dictionary = {}
var _skill_shop_clips := PackedStringArray()
var _built_in_motions: Dictionary = {}
var _starting_combat_skills: Dictionary = {}
var _shop_combat_skills: Dictionary = {}
var player_current_hp: float = 100.0
var survival_bonuses: Dictionary = {}
var survival_card_counts: Dictionary = {}
## Run-only canonical SkillData.id selected as the build's main skill.
## This intentionally never stores Q/W/E/R or a legacy alias.
var main_skill_id: String = ""
## Run-only skill evolution state. Keys are runtime skill IDs; values are the
## selected branch and its current stage.
var skill_evolution_branches: Dictionary = {}
var skill_evolution_levels: Dictionary = {}
## Runtime-only augment state. Loaded dynamically so an editor class-cache refresh
## cannot break the GameData autoload parser.
var augment_run
var run_skill_points := 0
var skill_evolution_specializations: Dictionary = {}
var survival_kills: int = 0
var battle_damage_by_source: Dictionary = {}
var shrine_buffs: Dictionary = {}
var _shrine_bonus_totals: Dictionary[String, float] = {}
var _intro_xp_magnet_range: float = 0.0

func _init() -> void:
	augment_run = _new_augment_run()

func _new_augment_run():
	var script: Script = load(AUGMENT_RUN_PATH) as Script
	return script.new() if script != null else null

# --- UI / Tutorial / Meta state ---
var input_mode: String = "auto" # auto, pc, mobile
var camera_view_mode: String = "quarter"
var screen_orientation_mode: String = "portrait" # portrait, landscape


func get_screen_orientation_mode() -> String:
	return "landscape" if screen_orientation_mode == "landscape" else "portrait"


func reset_camera_view_settings() -> void:
	if camera_view_mode == "shoulder":
		camera_shoulder_elevation_degrees = DEFAULT_CAMERA_SHOULDER_ELEVATION_DEGREES
		camera_shoulder_azimuth_degrees = DEFAULT_CAMERA_SHOULDER_AZIMUTH_DEGREES
		camera_shoulder_distance = DEFAULT_CAMERA_SHOULDER_DISTANCE
	else:
		camera_elevation_degrees = DEFAULT_CAMERA_ELEVATION_DEGREES
		camera_azimuth_degrees = DEFAULT_CAMERA_AZIMUTH_DEGREES
		camera_distance = DEFAULT_CAMERA_DISTANCE


func _apply_screen_orientation(mode: String) -> void:
	var target := DisplayServer.SCREEN_LANDSCAPE if mode == "landscape" else DisplayServer.SCREEN_PORTRAIT
	if DisplayServer.screen_get_orientation() == target:
		return
	DisplayServer.screen_set_orientation(target)


func apply_screen_orientation_for_stage() -> void:
	_apply_screen_orientation(get_screen_orientation_mode())


func apply_screen_orientation_for_title() -> void:
	_apply_screen_orientation("portrait")
var camera_elevation_degrees: float = DEFAULT_CAMERA_ELEVATION_DEGREES
var camera_azimuth_degrees: float = DEFAULT_CAMERA_AZIMUTH_DEGREES
var camera_distance: float = DEFAULT_CAMERA_DISTANCE
var camera_shoulder_elevation_degrees: float = DEFAULT_CAMERA_SHOULDER_ELEVATION_DEGREES
var camera_shoulder_azimuth_degrees: float = DEFAULT_CAMERA_SHOULDER_AZIMUTH_DEGREES
var camera_shoulder_distance: float = DEFAULT_CAMERA_SHOULDER_DISTANCE
var tutorial_flags: Dictionary = {
	"seen_character": false,
	"seen_party": false,
	"seen_skill": false,
	"battle_prep": false,
	"first_xp": false,
	"first_shrine": false,
	"first_card": false,
	"first_elite": false,
	"first_boss": false,
	"first_battle_done": false,
	"post_battle_pending": false
}
var monster_kill_counts: Dictionary = {}

# --- Stat Multipliers (Applied in combat) ---
var attack_damage_mult: float = 1.0
var attack_speed_mult: float = 1.0
var move_speed_mult: float = 1.0
var max_hp_bonus: float = 0.0

# --- Combat Skill Cooldowns (Base Seconds) ---
var skill_cooldowns: Dictionary = {
	"q": 2.5,
	"w": 4.5,
	"e": 3.5,
	"r": 8.0
}

# --- Skill Progression ---
var skill_levels: Dictionary = {
	"q": 1,
	"w": 1,
	"e": 1,
	"r": 1
}
var skill_loadout: Dictionary = CHARACTER_SKILL_DATABASE.get_starting_loadout(FIGHTER_ID)
var skill_meta: Dictionary = CHARACTER_SKILL_DATABASE.get_skill_set(FIGHTER_ID)

# Runtime definitions may include legacy templates. Playable lists enumerate
# CharacterRegistry so each playable character is backed by a CharacterData resource.
var characters: Dictionary = {
		"char01": {
			"id": "char01", "name": "마리아", "title": "황야의 마리아", "role": "근접 전투가",
			"grade": "R", "icon": "⚔️", "color": Color(0.35, 0.66, 0.39), "unlocked": true,
		"model_scene": "res://assets/char/char01/char01.glb", "model_scale": Vector3.ONE, "animation_profile": "swordsman",
		"base_attributes": {"STR": 8, "AGI": 5, "VIT": 8, "INT": 2, "DEX": 4, "LUK": 4},
		"base_hp": 150.0, "base_atk": 26.0, "base_def": 13.0, "base_spd": 6.8,
		"signature_skill": "검기 난무", "weapon_name": "검", "combat_style": "근접 검술",
			"desc": "char01 모델을 사용하는 마리아."
	},
}

var party_slots: Array[String] = [FIGHTER_ID]
var leader_index: int = 0

# --- Inventory & Equipment ---

	# Character equipped slots: { char_id: { "weapon": null, "armor": null, "accessory": null, "boots": null } }

# --- Stage Database ---
# stage_1 remains the safe default for new and legacy saves. The remaining
# entries are selectable once their level and clear requirements are met.
const SINGLE_STAGE_ID: String = "stage_1"
const SHRINE_BUFF_DEFINITIONS: Dictionary = {
	"attack": {
		"name": "광전의 성소",
		"effect_text": "공격력 +20% · 30초",
		"stat": "damage",
		"value": 0.20,
		"duration": 30.0,
		"color": Color(1.0, 0.28, 0.12)
	},
	"speed": {
		"name": "질풍의 성소",
		"effect_text": "이동 속도 +25% · 30초",
		"stat": "move_speed",
		"value": 0.25,
		"duration": 30.0,
		"color": Color(0.22, 0.78, 1.0)
	},
	"xp_magnet": {
		"name": "자석 성소",
		"effect_text": "주변 경험치 보석 흡수 · 25초",
		"stat": "xp_magnet_range",
		"value": 18.0,
		"duration": 25.0,
		"color": Color(0.34, 0.94, 1.0)
	},
	"defense": {
		"name": "수호의 성소",
		"effect_text": "받는 피해 -20% · 30초",
		"stat": "damage_reduction",
		"value": 0.20,
		"duration": 30.0,
		"color": Color(0.35, 0.62, 1.0)
	},
	"heal": {
		"name": "회복의 성소",
		"effect_text": "체력 30% 회복",
		"type": "heal",
		"heal_ratio": 0.30,
		"duration": 0.0,
		"color": Color(0.25, 1.0, 0.42)
	}
}
var stages: Dictionary = {
	"stage_1": {
		"briefing_hint": "감염자 무리를 피하고 미니맵에서 성소를 찾으세요.",
		"id": "stage_1",
		"name": "평화로운 초원 외곽",
		"art_key": "grassland",
		"chapter": "제 1장 : 모험의 서막",
		"stage_number": 1,
		"level_req": 1,
		"difficulty": "★☆☆☆☆",
		"desc": "마을 북쪽 성문 밖 초원에 몬스터들이 출몰하기 시작했습니다. 성문 밖으로 나가 침략을 저지하세요.",
		"monster_types": ["감염자", "창 투척자", "광폭형 정예", "바이킹 정복자 (보스)"],
		"monster_pool": ["infected"],
		"monster_pool_phases": [
			{"until": 60.0, "pool": ["infected"]},
			{"until": 120.0, "pool": ["infected", "spear_thrower"]},
			{"until": 180.0, "pool": ["infected", "spear_thrower"]},
			{"pool": ["infected", "spear_thrower"]}
		],
		"boss_id": "boss01",
		"boss_xp_value": 18,
		"director": {
			"intro_spawn_time": 0.0,
			"intro_spawn_distance": 14.0,
			"intro_spawn_arc_width_degrees": 0.0,
			"first_elite_time": 45.0,
			"elite_min_player_level": 1,
			"elite_interval": 35.0,
			"boss_warning_lead_seconds": 15.0,
			"boss_freeze_lead_seconds": 8.0,
			"post_boss_relief_seconds": 20.0,
			"acts": [
				{"until": 30.0, "spawn_enabled": true, "interval_start": 1.10, "interval_end": 1.00, "burst_size_start": 2, "burst_size_end": 2, "max_active": 14, "ranged_start": 0.0, "ranged_end": 0.0, "arc_width_degrees": 180.0, "min_distance": 12.0, "max_distance": 20.0},
				{"until": 75.0, "spawn_enabled": true, "interval_start": 1.00, "interval_end": 0.82, "burst_size_start": 2, "burst_size_end": 3, "max_active": 20, "ranged_start": 0.08, "ranged_end": 0.16, "arc_width_degrees": 270.0, "min_distance": 12.0, "max_distance": 23.0},
				{"until": 150.0, "spawn_enabled": true, "interval_start": 0.82, "interval_end": 0.68, "burst_size_start": 3, "burst_size_end": 3, "max_active": 26, "ranged_start": 0.16, "ranged_end": 0.22, "arc_width_degrees": 360.0, "min_distance": 12.0, "max_distance": 25.0},
				{"until": 180.0, "spawn_enabled": true, "interval_start": 0.68, "interval_end": 0.62, "burst_size_start": 3, "burst_size_end": 4, "max_active": 30, "ranged_start": 0.22, "ranged_end": 0.24, "arc_width_degrees": 360.0, "min_distance": 12.0, "max_distance": 26.0},
				{"spawn_enabled": true, "interval_start": 0.62, "interval_end": 0.62, "burst_size_start": 4, "burst_size_end": 4, "max_active": 34, "ranged_start": 0.24, "ranged_end": 0.24, "arc_width_degrees": 360.0, "min_distance": 12.0, "max_distance": 26.0}
			]
		},
		"pressure_warmup_seconds": 0.0,
		"pressure_ramp_seconds": 180.0,
		"late_pressure_per_30s": 0.06,
		"enemy_hp_start_multiplier": 1.00,
		"enemy_hp_multiplier": 1.30,
		"enemy_attack_start_multiplier": 0.90,
		"enemy_attack_multiplier": 1.00,
		"enemy_speed_multiplier": 1.00,
		"spawn_warmup_seconds": 0.0,
		"spawn_interval_start": 1.10,
		"spawn_interval_min": 0.62,
		"spawn_ramp_seconds": 240.0,
		"burst_size": 1,
		"burst_size_max": 3,
		"burst_growth_enabled": true,
		"max_active_monsters": 18,
		"boss_hp_multiplier": 1.00,
		"boss_attack_multiplier": 0.85,
		"first_boss_time": 180.0,
		"boss_interval": 90.0,
		"buff_shrine_count": 14,
		"ranged_spawn_chance": 0.20,
		"rewards": {"xp": 120},
		"first_clear_rewarded": false,
		"scene": "res://scenes/stages/stage_grassland.tscn",
		"preview_scene": "res://scenes/stages/stage_grassland.tscn",
		"cleared": false
	},
	"stage_2": {
		"briefing_hint": "창 투척자가 측면에서 압박하고 공격 방향이 바뀝니다.",
		"id": "stage_2",
		"name": "초원 외곽 · 2단계",
		"art_key": "grassland",
		"requires_clear": "stage_1",
		"chapter": "제 1장 : 초원 수색",
		"stage_number": 2,
		"level_req": 3,
		"difficulty": "★★☆☆☆",
		"desc": "창 투척자가 구간마다 다른 방향에서 압박합니다. 옆으로 빠져나가며 투척자를 먼저 노리세요.",
		"monster_types": ["감염자", "창 투척자", "거대 감염자 (보스)"],
		"monster_pool": ["infected", "spear_thrower"],
		"boss_id": "infected_boss",
		"boss_xp_value": 21,
		"director": {
			"first_elite_time": 60.0, "elite_min_player_level": 1, "elite_interval": 40.0,
			"ranged_start_time": 15.0, "ranged_chance": 0.20,
			"boss_warning_lead_seconds": 15.0, "boss_freeze_lead_seconds": 8.0, "post_boss_relief_seconds": 20.0,
			"acts": [
				{"until": 25.0, "spawn_enabled": true, "interval_start": 1.25, "interval_end": 1.10, "burst_size_start": 2, "burst_size_end": 2, "max_active": 16, "arc_width_degrees": 270.0, "min_distance": 12.0, "max_distance": 22.0},
				{"until": 90.0, "spawn_enabled": true, "interval_start": 1.10, "interval_end": 0.95, "burst_size_start": 2, "burst_size_end": 2, "max_active": 22, "ranged_start": 0.32, "ranged_end": 0.48, "arc_center_degrees": -20.0, "arc_width_degrees": 130.0, "min_distance": 12.0, "max_distance": 24.0},
				{"until": 180.0, "spawn_enabled": true, "interval_start": 0.95, "interval_end": 0.78, "burst_size_start": 2, "burst_size_end": 3, "max_active": 28, "ranged_start": 0.42, "ranged_end": 0.28, "arc_center_degrees": 150.0, "arc_width_degrees": 160.0, "min_distance": 12.0, "max_distance": 26.0},
				{"spawn_enabled": true, "interval_start": 0.78, "interval_end": 0.78, "burst_size_start": 3, "burst_size_end": 3, "max_active": 32, "arc_width_degrees": 360.0, "min_distance": 12.0, "max_distance": 26.0}
			]
		},
		"first_boss_time": 180.0,
		"boss_interval": 58.0,
		"buff_shrine_count": 13,
		"ranged_spawn_chance": 0.20,
		"pressure_warmup_seconds": 0.0,
		"pressure_ramp_seconds": 210.0,
		"late_pressure_per_30s": 0.06,
		"enemy_hp_start_multiplier": 1.05,
		"enemy_hp_multiplier": 1.45,
		"enemy_attack_start_multiplier": 0.95,
		"enemy_attack_multiplier": 1.10,
		"enemy_speed_multiplier": 1.02,
		"spawn_warmup_seconds": 0.0,
		"spawn_interval_start": 1.25,
		"spawn_interval_min": 0.78,
		"spawn_ramp_seconds": 240.0,
		"burst_size": 1,
		"burst_size_max": 3,
		"boss_hp_multiplier": 1.30,
		"boss_attack_multiplier": 0.95,
		"rewards": {"xp": 260},
		"first_clear_rewarded": false,
		"scene": "res://scenes/stages/stage_grassland.tscn",
		"cleared": false
	},
	"stage_3": {
		"briefing_hint": "잠시 숨을 돌린 뒤 후방에서 창 투척자가 몰려옵니다.",
		"id": "stage_3",
		"name": "초원 외곽 · 3단계",
		"art_key": "grassland",
		"requires_clear": "stage_2",
		"chapter": "제 1장 : 초원 수색",
		"stage_number": 3,
		"level_req": 5,
		"difficulty": "★★★☆☆",
		"desc": "짧은 휴지기 뒤 근접 무리가 한 방향에서 몰려옵니다. 적을 모으고 광역 스킬로 길을 여세요.",
		"monster_types": ["감염자", "창 투척자", "거대 감염자 (보스)"],
		"monster_pool": ["infected", "spear_thrower"],
		"boss_id": "infected_boss",
		"boss_xp_value": 24,
		"director": {
			"first_elite_time": 55.0, "elite_min_player_level": 1, "elite_interval": 38.0,
			"ranged_start_time": 66.0, "ranged_chance": 0.14,
			"boss_warning_lead_seconds": 15.0, "boss_freeze_lead_seconds": 8.0, "post_boss_relief_seconds": 20.0,
			"acts": [
				{"until": 25, "interval_start": 1.32, "interval_end": 1.25, "burst_size": 2, "max_active": 18, "arc_center_degrees": -90, "arc_width_degrees": 160, "min_distance": 13, "max_distance": 24},
				{"until": 58, "interval_start": 1.55, "interval_end": 1.35, "burst_size": 4, "max_active": 24, "arc_center_degrees": 25, "arc_width_degrees": 100, "min_distance": 13, "max_distance": 24},
				{"until": 66, "spawn_enabled": false, "max_active": 24},
				{"until": 110, "interval_start": 1.45, "interval_end": 1.3, "burst_size": 4, "max_active": 26, "ranged_start": 0.24, "ranged_end": 0.14, "arc_center_degrees": 195, "arc_width_degrees": 110, "min_distance": 13, "max_distance": 24},
				{"until": 118, "spawn_enabled": false, "max_active": 26},
				{"until": 180, "interval_start": 1.38, "interval_end": 1.12, "burst_size": 4, "max_active": 30, "arc_center_degrees": -30, "arc_width_degrees": 150, "min_distance": 13, "max_distance": 24},
				{"interval_start": 0.72, "interval_end": 0.72, "burst_size": 3, "max_active": 34, "arc_center_degrees": 0, "arc_width_degrees": 360, "min_distance": 13, "max_distance": 24}
			]
		},
		"first_boss_time": 180.0,
		"boss_interval": 56.0,
		"buff_shrine_count": 12,
		"ranged_spawn_chance": 0.20,
		"pressure_warmup_seconds": 0.0,
		"pressure_ramp_seconds": 205.0,
		"late_pressure_per_30s": 0.06,
		"enemy_hp_start_multiplier": 1.10,
		"enemy_hp_multiplier": 1.65,
		"enemy_attack_start_multiplier": 1.00,
		"enemy_attack_multiplier": 1.20,
		"enemy_speed_multiplier": 1.04,
		"spawn_warmup_seconds": 0.0,
		"spawn_interval_start": 1.15,
		"spawn_interval_min": 0.72,
		"spawn_ramp_seconds": 240.0,
		"burst_size": 1,
		"burst_size_max": 4,
		"boss_hp_multiplier": 1.70,
		"boss_attack_multiplier": 1.10,
		"rewards": {"xp": 450},
		"first_clear_rewarded": false,
		"scene": "res://scenes/stages/stage_grassland.tscn",
		"cleared": false
	},
	"stage_4": {
		"id": "stage_4",
		"name": "초원 외곽 · 4단계",
		"art_key": "grassland",
		"requires_clear": "stage_3",
		"chapter": "제 1장 : 초원 수색",
		"stage_number": 4,
		"level_req": 7,
		"difficulty": "★★★☆☆",
		"desc": "초원 외곽의 먼 구역에서 감염자와 창 투척자가 길을 막습니다.",
		"monster_types": ["감염자", "창 투척자", "바이킹 정복자 (보스)"],
		"monster_pool": ["infected", "spear_thrower"],
		"boss_id": "boss01",
		"boss_xp_value": 27,
		"director": {
			"first_elite_time": 50.0, "elite_min_player_level": 1, "elite_interval": 36.0,
			"ranged_start_time": 45.0, "ranged_chance": 0.15,
			"boss_warning_lead_seconds": 15.0, "boss_freeze_lead_seconds": 8.0, "post_boss_relief_seconds": 20.0,
			"acts": [
				{"until": 15.0, "spawn_enabled": true, "interval_start": 1.05, "interval_end": 0.92, "burst_size_start": 2, "burst_size_end": 3, "max_active": 20, "arc_width_degrees": 300.0, "min_distance": 12.0, "max_distance": 24.0},
				{"until": 90.0, "spawn_enabled": true, "interval_start": 0.92, "interval_end": 0.78, "burst_size_start": 3, "burst_size_end": 3, "max_active": 26, "arc_width_degrees": 360.0, "min_distance": 12.0, "max_distance": 26.0},
				{"until": 180.0, "spawn_enabled": true, "interval_start": 0.78, "interval_end": 0.66, "burst_size_start": 3, "burst_size_end": 4, "max_active": 32, "arc_width_degrees": 360.0, "min_distance": 12.0, "max_distance": 28.0},
				{"spawn_enabled": true, "interval_start": 0.66, "interval_end": 0.66, "burst_size_start": 4, "burst_size_end": 4, "max_active": 36, "arc_width_degrees": 360.0, "min_distance": 12.0, "max_distance": 28.0}
			]
		},
		"first_boss_time": 180.0,
		"boss_interval": 54.0,
		"buff_shrine_count": 11,
		"ranged_spawn_chance": 0.20,
		"pressure_warmup_seconds": 0.0,
		"pressure_ramp_seconds": 200.0,
		"late_pressure_per_30s": 0.06,
		"enemy_hp_start_multiplier": 1.15,
		"enemy_hp_multiplier": 1.85,
		"enemy_attack_start_multiplier": 1.05,
		"enemy_attack_multiplier": 1.30,
		"enemy_speed_multiplier": 1.06,
		"spawn_warmup_seconds": 0.0,
		"spawn_interval_start": 1.05,
		"spawn_interval_min": 0.66,
		"spawn_ramp_seconds": 240.0,
		"burst_size": 2,
		"burst_size_max": 4,
		"boss_hp_multiplier": 2.10,
		"boss_attack_multiplier": 1.25,
		"rewards": {"xp": 650},
		"first_clear_rewarded": false,
		"scene": "res://scenes/stages/stage_grassland.tscn",
		"cleared": false
	},
	"stage_5": {
		"id": "stage_5",
		"name": "초원 외곽 · 5단계",
		"art_key": "grassland",
		"requires_clear": "stage_4",
		"chapter": "제 1장 : 초원 수색",
		"stage_number": 5,
		"level_req": 9,
		"difficulty": "★★★☆☆",
		"desc": "초원 외곽의 넓은 공터에 광폭형 감염자와 창 투척자가 합류합니다. 움직임을 멈추지 마세요.",
		"monster_types": ["감염자", "창 투척자", "광폭형 정예", "바이킹 정복자 (보스)"],
		"monster_pool": ["infected", "spear_thrower"],
		"boss_id": "boss01",
		"boss_xp_value": 30,
		"director": {
			"first_elite_time": 45.0, "elite_min_player_level": 1, "elite_interval": 34.0,
			"ranged_start_time": 0.0, "ranged_chance": 0.15,
			"boss_warning_lead_seconds": 15.0, "boss_freeze_lead_seconds": 8.0, "post_boss_relief_seconds": 20.0,
			"acts": [
				{"until": 10.0, "spawn_enabled": true, "interval_start": 0.95, "interval_end": 0.84, "burst_size_start": 3, "burst_size_end": 3, "max_active": 24, "arc_width_degrees": 360.0, "min_distance": 12.0, "max_distance": 25.0},
				{"until": 75.0, "spawn_enabled": true, "interval_start": 0.84, "interval_end": 0.72, "burst_size_start": 3, "burst_size_end": 4, "max_active": 32, "arc_width_degrees": 360.0, "min_distance": 12.0, "max_distance": 28.0},
				{"until": 180.0, "spawn_enabled": true, "interval_start": 0.72, "interval_end": 0.58, "burst_size_start": 4, "burst_size_end": 4, "max_active": 38, "arc_width_degrees": 360.0, "min_distance": 12.0, "max_distance": 30.0},
				{"spawn_enabled": true, "interval_start": 0.58, "interval_end": 0.58, "burst_size_start": 4, "burst_size_end": 4, "max_active": 40, "arc_width_degrees": 360.0, "min_distance": 12.0, "max_distance": 30.0}
			]
		},
		"first_boss_time": 180.0,
		"boss_interval": 52.0,
		"buff_shrine_count": 10,
		"ranged_spawn_chance": 0.20,
		"pressure_warmup_seconds": 0.0,
		"pressure_ramp_seconds": 190.0,
		"late_pressure_per_30s": 0.06,
		"enemy_hp_start_multiplier": 1.20,
		"enemy_hp_multiplier": 2.10,
		"enemy_attack_start_multiplier": 1.10,
		"enemy_attack_multiplier": 1.45,
		"enemy_speed_multiplier": 1.08,
		"spawn_warmup_seconds": 0.0,
		"spawn_interval_start": 0.95,
		"spawn_interval_min": 0.58,
		"spawn_ramp_seconds": 240.0,
		"burst_size": 2,
		"burst_size_max": 5,
		"boss_hp_multiplier": 2.50,
		"boss_attack_multiplier": 1.40,
		"rewards": {"xp": 850},
		"first_clear_rewarded": false,
		"scene": "res://scenes/stages/stage_grassland.tscn",
		"cleared": false
	},
	"stage_6": {
		"id": "stage_6",
		"name": "초원 외곽 · 6단계",
		"art_key": "grassland",
		"requires_clear": "stage_5",
		"chapter": "제 1장 : 초원 수색",
		"stage_number": 6,
		"level_req": 11,
		"difficulty": "★★★★☆",
		"desc": "초원 외곽의 좁은 통로로 감염자와 창 투척자가 동시에 몰려옵니다.",
		"monster_types": ["감염자", "창 투척자", "광폭형 정예", "바이킹 정복자 (보스)"],
		"monster_pool": ["infected", "spear_thrower"],
		"boss_id": "boss01",
		"boss_xp_value": 34,
		"director": {
			"first_elite_time": 40.0, "elite_min_player_level": 1, "elite_interval": 32.0,
			"ranged_start_time": 0.0, "ranged_chance": 0.15,
			"boss_warning_lead_seconds": 15.0, "boss_freeze_lead_seconds": 8.0, "post_boss_relief_seconds": 20.0,
			"acts": [
				{"until": 10.0, "spawn_enabled": true, "interval_start": 0.88, "interval_end": 0.78, "burst_size_start": 3, "burst_size_end": 3, "max_active": 28, "arc_width_degrees": 360.0, "min_distance": 12.0, "max_distance": 27.0},
				{"until": 75.0, "spawn_enabled": true, "interval_start": 0.78, "interval_end": 0.66, "burst_size_start": 3, "burst_size_end": 4, "max_active": 36, "arc_width_degrees": 360.0, "min_distance": 12.0, "max_distance": 30.0},
				{"until": 180.0, "spawn_enabled": true, "interval_start": 0.66, "interval_end": 0.52, "burst_size_start": 4, "burst_size_end": 5, "max_active": 42, "arc_width_degrees": 360.0, "min_distance": 12.0, "max_distance": 32.0},
				{"spawn_enabled": true, "interval_start": 0.52, "interval_end": 0.52, "burst_size_start": 5, "burst_size_end": 5, "max_active": 44, "arc_width_degrees": 360.0, "min_distance": 12.0, "max_distance": 32.0}
			]
		},
		"first_boss_time": 180.0,
		"boss_interval": 50.0,
		"buff_shrine_count": 9,
		"ranged_spawn_chance": 0.20,
		"pressure_warmup_seconds": 0.0,
		"pressure_ramp_seconds": 180.0,
		"late_pressure_per_30s": 0.06,
		"enemy_hp_start_multiplier": 1.30,
		"enemy_hp_multiplier": 2.40,
		"enemy_attack_start_multiplier": 1.15,
		"enemy_attack_multiplier": 1.60,
		"enemy_speed_multiplier": 1.10,
		"spawn_warmup_seconds": 0.0,
		"spawn_interval_start": 0.88,
		"spawn_interval_min": 0.52,
		"spawn_ramp_seconds": 240.0,
		"burst_size": 2,
		"burst_size_max": 5,
		"boss_hp_multiplier": 2.90,
		"boss_attack_multiplier": 1.60,
		"rewards": {"xp": 1050},
		"first_clear_rewarded": false,
		"scene": "res://scenes/stages/stage_grassland.tscn",
		"cleared": false
	},
	"stage_7": {
		"id": "stage_7",
		"name": "초원 외곽 · 7단계",
		"art_key": "grassland",
		"requires_clear": "stage_6",
		"chapter": "제 1장 : 초원 수색",
		"stage_number": 7,
		"level_req": 13,
		"difficulty": "★★★★☆",
		"desc": "초원 외곽의 바위 주변에서 광폭형 감염자와 창 투척자의 공격을 피해야 합니다.",
		"monster_types": ["감염자", "창 투척자", "광폭형 정예", "바이킹 정복자 (보스)"],
		"monster_pool": ["infected", "spear_thrower"],
		"boss_id": "boss01",
		"boss_xp_value": 37,
		"director": {
			"first_elite_time": 35.0, "elite_min_player_level": 1, "elite_interval": 30.0,
			"ranged_start_time": 0.0, "ranged_chance": 0.15,
			"boss_warning_lead_seconds": 15.0, "boss_freeze_lead_seconds": 8.0, "post_boss_relief_seconds": 20.0,
			"acts": [
				{"until": 75.0, "spawn_enabled": true, "interval_start": 0.70, "interval_end": 0.58, "burst_size_start": 3, "burst_size_end": 3, "max_active": 35, "arc_width_degrees": 360.0, "min_distance": 12.0, "max_distance": 29.0},
				{"until": 180.0, "spawn_enabled": true, "interval_start": 0.58, "interval_end": 0.44, "burst_size_start": 3, "burst_size_end": 4, "max_active": 37, "arc_width_degrees": 360.0, "min_distance": 14.0, "max_distance": 31.0},
				{"spawn_enabled": true, "interval_start": 0.44, "interval_end": 0.44, "burst_size_start": 4, "burst_size_end": 4, "max_active": 37, "arc_width_degrees": 360.0, "min_distance": 14.0, "max_distance": 31.0}
			]
		},
		"first_boss_time": 180.0,
		"boss_interval": 48.0,
		"buff_shrine_count": 8,
		"ranged_spawn_chance": 0.20,
		"pressure_warmup_seconds": 0.0,
		"pressure_ramp_seconds": 180.0,
		"enemy_hp_start_multiplier": 1.35,
		"enemy_hp_multiplier": 1.70,
		"enemy_attack_start_multiplier": 1.20,
		"enemy_attack_multiplier": 1.36,
		"enemy_speed_multiplier": 1.12,
		"spawn_interval_start": 0.70,
		"spawn_interval_min": 0.44,
		"spawn_ramp_seconds": 150.0,
		"burst_size": 3,
		"boss_hp_multiplier": 2.45,
		"boss_attack_multiplier": 1.68,
		"rewards": {"xp": 1300},
		"first_clear_rewarded": false,
		"scene": "res://scenes/stages/stage_grassland.tscn",
		"cleared": false
	},
	"stage_8": {
		"id": "stage_8",
		"name": "초원 외곽 · 8단계",
		"art_key": "grassland",
		"requires_clear": "stage_7",
		"chapter": "제 1장 : 초원 수색",
		"stage_number": 8,
		"level_req": 15,
		"difficulty": "★★★★☆",
		"desc": "초원 외곽의 고밀도 구역에서 감염자와 창 투척자가 접근합니다.",
		"monster_types": ["감염자", "창 투척자", "광폭형 정예", "바이킹 정복자 (보스)"],
		"monster_pool": ["infected", "spear_thrower"],
		"boss_id": "boss01",
		"boss_xp_value": 41,
		"director": {
			"first_elite_time": 30.0, "elite_min_player_level": 1, "elite_interval": 28.0,
			"ranged_start_time": 0.0, "ranged_chance": 0.25,
			"boss_warning_lead_seconds": 15.0, "boss_freeze_lead_seconds": 8.0, "post_boss_relief_seconds": 20.0,
			"acts": [
				{"until": 45.0, "spawn_enabled": true, "interval_start": 0.66, "interval_end": 0.55, "burst_size_start": 4, "burst_size_end": 4, "max_active": 30, "arc_width_degrees": 360.0, "min_distance": 14.0, "max_distance": 30.0},
				{"until": 180.0, "spawn_enabled": true, "interval_start": 0.55, "interval_end": 0.41, "burst_size_start": 4, "burst_size_end": 5, "max_active": 34, "arc_width_degrees": 360.0, "min_distance": 14.0, "max_distance": 32.0},
				{"spawn_enabled": true, "interval_start": 0.41, "interval_end": 0.41, "burst_size_start": 5, "burst_size_end": 5, "max_active": 34, "arc_width_degrees": 360.0, "min_distance": 14.0, "max_distance": 32.0}
			]
		},
		"first_boss_time": 180.0,
		"boss_interval": 46.0,
		"buff_shrine_count": 7,
		"ranged_spawn_chance": 0.20,
		"pressure_warmup_seconds": 0.0,
		"pressure_ramp_seconds": 175.0,
		"enemy_hp_start_multiplier": 1.45,
		"enemy_hp_multiplier": 1.90,
		"enemy_attack_start_multiplier": 1.25,
		"enemy_attack_multiplier": 1.45,
		"enemy_speed_multiplier": 1.15,
		"spawn_interval_start": 0.66,
		"spawn_interval_min": 0.41,
		"spawn_ramp_seconds": 145.0,
		"burst_size": 4,
		"boss_hp_multiplier": 2.85,
		"boss_attack_multiplier": 1.85,
		"rewards": {"xp": 1550},
		"first_clear_rewarded": false,
		"scene": "res://scenes/stages/stage_grassland.tscn",
		"cleared": false
	},
	"stage_9": {
		"id": "stage_9",
		"name": "초원 외곽 · 9단계",
		"art_key": "grassland",
		"requires_clear": "stage_8",
		"chapter": "제 1장 : 초원 수색",
		"stage_number": 9,
		"level_req": 17,
		"difficulty": "★★★★★",
		"desc": "초원 외곽 전역에서 강화된 광폭형 감염자와 창 투척자가 쉬지 않고 등장합니다.",
		"monster_types": ["감염자", "창 투척자", "광폭형 정예", "바이킹 정복자 (보스)"],
		"monster_pool": ["infected", "spear_thrower"],
		"boss_id": "boss01",
		"boss_xp_value": 44,
		"director": {
			"first_elite_time": 25.0, "elite_min_player_level": 1, "elite_interval": 26.0,
			"ranged_start_time": 0.0, "ranged_chance": 0.28,
			"boss_warning_lead_seconds": 15.0, "boss_freeze_lead_seconds": 8.0, "post_boss_relief_seconds": 20.0,
			"acts": [
				{"until": 45.0, "spawn_enabled": true, "interval_start": 0.62, "interval_end": 0.52, "burst_size_start": 4, "burst_size_end": 4, "max_active": 34, "arc_width_degrees": 360.0, "min_distance": 14.0, "max_distance": 31.0},
				{"until": 180.0, "spawn_enabled": true, "interval_start": 0.52, "interval_end": 0.38, "burst_size_start": 4, "burst_size_end": 5, "max_active": 38, "arc_width_degrees": 360.0, "min_distance": 14.0, "max_distance": 33.0},
				{"spawn_enabled": true, "interval_start": 0.38, "interval_end": 0.38, "burst_size_start": 5, "burst_size_end": 5, "max_active": 38, "arc_width_degrees": 360.0, "min_distance": 14.0, "max_distance": 33.0}
			]
		},
		"first_boss_time": 180.0,
		"boss_interval": 44.0,
		"buff_shrine_count": 6,
		"ranged_spawn_chance": 0.20,
		"pressure_warmup_seconds": 0.0,
		"pressure_ramp_seconds": 170.0,
		"enemy_hp_start_multiplier": 1.55,
		"enemy_hp_multiplier": 2.10,
		"enemy_attack_start_multiplier": 1.30,
		"enemy_attack_multiplier": 1.55,
		"enemy_speed_multiplier": 1.18,
		"spawn_interval_start": 0.62,
		"spawn_interval_min": 0.38,
		"spawn_ramp_seconds": 140.0,
		"burst_size": 4,
		"boss_hp_multiplier": 3.30,
		"boss_attack_multiplier": 2.05,
		"rewards": {"xp": 1850},
		"first_clear_rewarded": false,
		"scene": "res://scenes/stages/stage_grassland.tscn",
		"cleared": false
	},
	"stage_10": {
		"id": "stage_10",
		"name": "초원 외곽 · 10단계",
		"art_key": "grassland",
		"requires_clear": "stage_9",
		"chapter": "제 1장 : 초원 수색",
		"stage_number": 10,
		"level_req": 20,
		"difficulty": "★★★★★",
		"desc": "같은 초원 외곽에서 강화된 광폭형 군단과 바이킹 정복자를 돌파하는 최종 시험입니다.",
		"monster_types": ["감염자", "창 투척자", "광폭형 정예", "바이킹 정복자 (보스)"],
		"monster_pool": ["infected", "spear_thrower"],
		"boss_id": "boss01",
		"boss_xp_value": 48,
		"director": {
			"first_elite_time": 20.0, "elite_min_player_level": 1, "elite_interval": 24.0,
			"ranged_start_time": 0.0, "ranged_chance": 0.30,
			"boss_warning_lead_seconds": 15.0, "boss_freeze_lead_seconds": 8.0, "post_boss_relief_seconds": 20.0,
			"acts": [
				{"until": 45.0, "spawn_enabled": true, "interval_start": 0.58, "interval_end": 0.50, "burst_size_start": 4, "burst_size_end": 4, "max_active": 38, "arc_width_degrees": 360.0, "min_distance": 14.0, "max_distance": 32.0},
				{"until": 180.0, "spawn_enabled": true, "interval_start": 0.50, "interval_end": 0.35, "burst_size_start": 4, "burst_size_end": 5, "max_active": 38, "arc_width_degrees": 360.0, "min_distance": 14.0, "max_distance": 34.0},
				{"spawn_enabled": true, "interval_start": 0.35, "interval_end": 0.35, "burst_size_start": 5, "burst_size_end": 5, "max_active": 38, "arc_width_degrees": 360.0, "min_distance": 14.0, "max_distance": 34.0}
			]
		},
		"first_boss_time": 180.0,
		"boss_interval": 42.0,
		"buff_shrine_count": 6,
		"ranged_spawn_chance": 0.20,
		"pressure_warmup_seconds": 0.0,
		"pressure_ramp_seconds": 165.0,
		"enemy_hp_start_multiplier": 1.65,
		"enemy_hp_multiplier": 2.35,
		"enemy_attack_start_multiplier": 1.40,
		"enemy_attack_multiplier": 1.70,
		"enemy_speed_multiplier": 1.22,
		"spawn_interval_start": 0.58,
		"spawn_interval_min": 0.35,
		"spawn_ramp_seconds": 135.0,
		"burst_size": 4,
		"boss_hp_multiplier": 3.85,
		"boss_attack_multiplier": 2.30,
		"rewards": {"xp": 2200},
		"first_clear_rewarded": false,
		"scene": "res://scenes/stages/stage_grassland.tscn",
		"cleared": false
	}
}

var current_selected_stage_id: String = SINGLE_STAGE_ID

func normalize_stage_id(_stage_id: String = "") -> String:
	var candidate := str(_stage_id).strip_edges()
	if candidate.is_empty():
		candidate = current_selected_stage_id
	return candidate if stages.has(candidate) else SINGLE_STAGE_ID

func get_survival_xp_to_next_level(survival_level: int) -> int:
	var target_level := maxi(1, survival_level)
	var index := target_level - 1
	if index < SURVIVAL_XP_THRESHOLDS.size():
		return SURVIVAL_XP_THRESHOLDS[index]
	var value := float(SURVIVAL_XP_THRESHOLDS.back())
	for _level in range(SURVIVAL_XP_THRESHOLDS.size(), target_level):
		value = ceili(value * 1.24)
	return maxi(1, ceili(value))

func get_stage_director_profile(stage_id: String = "", time_sec: float = 0.0) -> Dictionary:
	var normalized := normalize_stage_id(stage_id)
	var stage: Dictionary = stages.get(normalized, {})
	var director_value: Variant = stage.get("director", {})
	var director: Dictionary = director_value if director_value is Dictionary else {}
	var acts_value: Variant = director.get("acts", [])
	var acts: Array = acts_value if acts_value is Array else []
	var selected: Dictionary = {}
	var previous_until := 0.0
	var found_act := false
	for act_value in acts:
		if not act_value is Dictionary:
			continue
		var act: Dictionary = act_value
		var until := float(act.get("until", -1.0))
		if until < 0.0 or time_sec < until:
			selected = act
			found_act = true
			break
		previous_until = until
	if not found_act:
		if not acts.is_empty() and acts.back() is Dictionary:
			selected = acts.back()
		else:
			selected = {"spawn_enabled": true}
	if selected.is_empty():
		selected = {"spawn_enabled": true}
	var span := maxf(0.001, float(selected.get("until", previous_until + 1.0)) - previous_until)
	var progress := clampf((time_sec - previous_until) / span, 0.0, 1.0)
	var interval_start := float(selected.get("interval_start", stage.get("spawn_interval_start", 1.0)))
	var interval_end := float(selected.get("interval_end", interval_start))
	var burst_start := int(selected.get("burst_size_start", selected.get("burst_size", stage.get("burst_size", 1))))
	var burst_end := int(selected.get("burst_size_end", burst_start))
	var ranged_start := float(selected.get("ranged_start", director.get("ranged_chance", stage.get("ranged_spawn_chance", 0.0))))
	var ranged_end := float(selected.get("ranged_end", ranged_start))
	var profile := selected.duplicate(true)
	profile["interval"] = lerpf(interval_start, interval_end, progress)
	profile["burst_size"] = maxi(1, roundi(lerpf(float(burst_start), float(burst_end), progress)))
	profile["ranged_chance"] = clampf(lerpf(ranged_start, ranged_end, progress), 0.0, 1.0)
	profile["max_active"] = maxi(1, int(selected.get("max_active", stage.get("max_active_monsters", 56))))
	profile["arc_center_degrees"] = float(selected.get("arc_center_degrees", -90.0))
	profile["arc_width_degrees"] = float(selected.get("arc_width_degrees", 360.0))
	profile["min_distance"] = float(selected.get("min_distance", stage.get("min_spawn_distance", 18.0)))
	profile["max_distance"] = float(selected.get("max_distance", stage.get("max_spawn_distance", 26.0)))
	var ranged_unlock_time := float(director.get("ranged_start_time", -1.0))
	if ranged_unlock_time >= 0.0 and time_sec < ranged_unlock_time:
		profile["ranged_chance"] = 0.0
	return profile

func get_stage_pressure_multipliers(stage_id: String = "", time_sec: float = 0.0) -> Dictionary:
	var stage: Dictionary = stages.get(normalize_stage_id(stage_id), {})
	var warmup := maxf(0.0, float(stage.get("pressure_warmup_seconds", 0.0)))
	var ramp := maxf(1.0, float(stage.get("pressure_ramp_seconds", 240.0)))
	var progress := clampf((time_sec - warmup) / ramp, 0.0, 1.0)
	var late_start := float(stage.get("late_pressure_start_seconds", 300.0))
	var late_steps := floorf(maxf(0.0, time_sec - late_start) / 30.0)
	var late_multiplier := 1.0 + late_steps * float(stage.get("late_pressure_per_30s", 0.06))
	return {
		"hp": lerpf(float(stage.get("enemy_hp_start_multiplier", 1.0)), float(stage.get("enemy_hp_multiplier", 1.0)), progress) * late_multiplier,
		"attack": lerpf(float(stage.get("enemy_attack_start_multiplier", 1.0)), float(stage.get("enemy_attack_multiplier", 1.0)), progress) * late_multiplier,
		"speed": float(stage.get("enemy_speed_multiplier", 1.0))
	}

func get_stage_boss_xp_gem_value(stage_id: String = "") -> int:
	var stage: Dictionary = stages.get(normalize_stage_id(stage_id), {})
	return maxi(1, roundi(float(stage.get("boss_xp_value", 18)) * 8.0 * 0.25))

func get_stage_clear_experience(stage_id: String = "") -> int:
	var stage: Dictionary = stages.get(normalize_stage_id(stage_id), {})
	var configured: Dictionary = stage.get("rewards", {})
	var fallback_index := clampi(int(stage.get("stage_number", 1)) - 1, 0, STAGE_FIRST_CLEAR_XP.size() - 1)
	return maxi(0, int(configured.get("xp", STAGE_FIRST_CLEAR_XP[fallback_index])))

func get_stage_repeat_clear_experience(stage_id: String = "") -> int:
	return roundi(float(get_stage_clear_experience(stage_id)) * STAGE_REPEAT_CLEAR_XP_RATIO)

func get_hero_xp_for_level(level: int) -> int:
	return _hero_xp_for_level(level)


func _hero_xp_for_level(level: int) -> int:
	var steps := float(maxi(1, level) - 1)
	return roundi(minf(1.0e12, float(EXPERIENCE_PURCHASE_CONFIG.base_xp_to_next) + 55.0 * steps + 4.0 * steps * steps))


func _hero_xp_contribution(raw: int, threshold: int) -> int:
	return mini(raw, threshold) + floori(float(maxi(0, raw - threshold)) * HERO_BATTLE_XP_OVERFLOW_RATE)


func calculate_battle_experience(kills: int, time_sec: float, stage_id: String = "", successful: bool = false, first_clear: bool = false) -> Dictionary:
	var normalized := normalize_stage_id(stage_id)
	var stage: Dictionary = stages.get(normalized, {})
	var stage_number := maxi(1, int(stage.get("stage_number", 1)))
	var target_id := get_leader_id()
	var contribution_rate := 8 + stage_number * 2
	var time_rate := 2.0 + float(stage_number) * 0.2
	var raw_contribution := maxi(0, maxi(0, kills) * contribution_rate + floori(maxf(0.0, time_sec) * time_rate))
	var cap_ratio := lerpf(
		HERO_BATTLE_XP_CAP_RATIO_START,
		HERO_BATTLE_XP_CAP_RATIO_END,
		clampf(float(stage_number - 1) / 9.0, 0.0, 1.0)
	)
	var cap := maxi(1, ceili(float(get_character_xp_to_next(target_id)) * cap_ratio))
	var contribution := _hero_xp_contribution(raw_contribution, cap)
	if not successful:
		contribution = floori(float(contribution) * 0.70)
	var clear_bonus := 0
	if successful:
		clear_bonus = get_stage_clear_experience(normalized) if first_clear else get_stage_repeat_clear_experience(normalized)
	return {
		"raw_contribution": raw_contribution,
		"contribution": contribution,
		"cap": cap,
		"cap_ratio": cap_ratio,
		"clear_bonus": clear_bonus,
		"total": contribution + clear_bonus,
		"stage_id": normalized,
		"stage_number": stage_number,
		"successful": successful,
		"first_clear": first_clear
	}

func get_shrine_buff_definition(buff_id: String) -> Dictionary:
	return (SHRINE_BUFF_DEFINITIONS.get(buff_id, {}) as Dictionary).duplicate(true)

func activate_shrine_buff(buff_id: String, player: Node = null) -> Dictionary:
	var definition := get_shrine_buff_definition(buff_id)
	if definition.is_empty():
		return {"message": "알 수 없는 버프 성소입니다."}
	var name := str(definition.get("name", "버프 성소"))
	var target := player if player != null else get_tree().get_first_node_in_group("player")
	var shield_ratio := get_survival_bonus("shrine_shield")
	if shield_ratio > 0.0 and is_instance_valid(target) and target.has_method("grant_skill_shield"):
		target.call("grant_skill_shield", float(target.get("max_hp")) * shield_ratio, 8.0)
	if str(definition.get("type", "timed")) == "heal":
		var restored := 0.0
		if target != null and is_instance_valid(target) and target.has_method("heal"):
			restored = float(target.call("heal", float(target.get("max_hp")) * float(definition.get("heal_ratio", 0.3)), true))
		if restored > 0.0:
			return {"message": "%s · HP +%d" % [name, roundi(restored)]}
		return {"message": "%s · HP가 이미 가득 참" % name}

	shrine_buffs[buff_id] = {
		"stat": str(definition.get("stat", "")),
		"value": float(definition.get("value", 0.0)),
		"remaining": maxf(0.0, float(definition.get("duration", 30.0)))
	}
	_rebuild_shrine_bonus_totals()
	survival_modifiers_changed.emit()
	return {"message": "%s · %s" % [name, str(definition.get("effect_text", "버프 적용"))]}

func tick_shrine_buffs(delta: float) -> void:
	if shrine_buffs.is_empty():
		return
	var expired: Array[String] = []
	for buff_id in shrine_buffs.keys():
		var entry: Dictionary = shrine_buffs[buff_id]
		entry["remaining"] = float(entry.get("remaining", 0.0)) - delta
		if float(entry.get("remaining", 0.0)) <= 0.0:
			expired.append(str(buff_id))
		else:
			shrine_buffs[buff_id] = entry
	for buff_id in expired:
		shrine_buffs.erase(buff_id)
	if not expired.is_empty():
		_rebuild_shrine_bonus_totals()
		survival_modifiers_changed.emit()

# --- In-Game Roguelite Upgrade Pool ---
var all_upgrades: Array[Dictionary] = [
	{
		"id": "atk_up",
		"name": "공격력 강화",
		"description": "기본 및 스킬 공격력이 20% 증가합니다.",
		"type": "stat",
		"stat": "attack_damage_mult",
		"value": 0.2
	},
	{
		"id": "aspd_up",
		"name": "스킬 시전 가속",
		"description": "스킬 시전 애니메이션과 타격 시점이 20% 가속됩니다.",
		"type": "stat",
		"stat": "attack_speed_mult",
		"value": 0.2
	},
	{
		"id": "mspd_up",
		"name": "이동속도 증가",
		"description": "캐릭터 이동속도가 15% 증가합니다.",
		"type": "stat",
		"stat": "move_speed_mult",
		"value": 0.15
	},
	{
		"id": "max_hp_up",
		"name": "최대 체력 증가",
		"description": "최대 HP가 30 증가하고 체력을 30 회복합니다.",
		"type": "hp",
		"value": 30.0
	},
	{
		"id": "q_cd",
		"name": "검기 쿨타임 감소",
		"description": "Q 스킬 검기 쿨타임이 20% 감소합니다.",
		"type": "cd",
		"skill": "q",
		"value": 0.2
	},
	{
		"id": "r_cd",
		"name": "대폭발 쿨타임 감소",
		"description": "R 스킬 대폭발 쿨타임이 25% 감소합니다.",
		"type": "cd",
		"skill": "r",
		"value": 0.25
	}
]

# --- Quests & Achievements ---
var quests: Array[Dictionary] = [
	{"id": "q_first_battle", "title": "첫 출격 준비", "desc": "전투 스테이지에 1회 출격하여 몬스터 10마리 처치", "target": 10, "current": 0, "reward_gems": 50, "claimed": false},
	{"id": "q_slay_50", "title": "몬스터 사냥꾼", "desc": "누적 몬스터 50마리 처치", "target": 50, "current": 0, "reward_gems": 120, "claimed": false},
	{"id": "q_upgrade_char", "title": "성장의 첫걸음", "desc": "캐릭터 1회 레벨업 진행하기", "target": 1, "current": 0, "reward_gems": 80, "claimed": false},
	{"id": "q_reach_time", "title": "생존의 달인", "desc": "전투에서 2분 이상 생존하기", "target": 120, "current": 0, "reward_gems": 150, "claimed": false}
]

# --- Last Battle Summary Cache ---
var last_battle_result: Dictionary = {
	"won": false,
	"time": 0.0,
	"kills": 0,
	"survival_level": 1,
	"survival_level_before": 1,
	"hero_stats_before": {},
	"hero_stats_after": {},
	"hero_skills_before": {},
	"hero_skills_after": {},
	"hero_id": FIGHTER_ID,
	"hero_xp_earned": 0,
	"hero_level_before": 1,
	"hero_xp_before": 0,
	"hero_xp_to_next_before": EXPERIENCE_PURCHASE_CONFIG.base_xp_to_next,
	"hero_level_after": 1,
	"hero_xp_after": 0,
	"hero_xp_to_next_after": EXPERIENCE_PURCHASE_CONFIG.base_xp_to_next,
	"hero_level_ups": 0
}

# --- One-account, multi-character profiles ---
# Character profiles are keyed by the registered CharacterData ID. The account
# owns shared currencies, while each profile owns a complete snapshot of the
# legacy runtime state so combat, growth and skills remain isolated
# per character. The old slot manager remains only so stale internal callers do
# not crash; it is not serialized or restored in the new save schema.
var character_slot_manager: CharacterSlotManager = CharacterSlotManager.new()
var character_profiles: Dictionary = {}
## Account-wide character ownership. Values are true for purchased characters.
## CharacterData.unlocked remains the default/free roster state.
var _unlocked_characters: Dictionary = {}
var last_selected_character_id: String = ""
var active_character_id: String = ""
var _default_runtime_template: Dictionary = {}
var _profile_playtime_accumulator: float = 0.0
var _save_in_progress := false
var _primary_save_valid := false
var _economy_migration_pending := false
var _char01_stats_migration_pending := false
var _character_xp_curve_migration_pending := false
var _character_unlock_migration_pending := false
var _processed_rewarded_ad_requests: Dictionary = {}
var _pending_rewarded_ad_requests: Dictionary = {}
var _pending_rewarded_ad_contexts: Dictionary = {}
var last_character_ad_result: Dictionary = {}

func _ready():
	for character in CharacterRegistry.all():
		if not characters.has(character.id):
			var definition := character.to_legacy_dictionary()
			definition["id"] = character.id
			characters[character.id] = definition
	_migrate_character_attributes()
	_migrate_character_progress()
	_set_character_skill_set(get_leader_id())
	play_coin_last_regen_at = _now_unix()
	rewarded_ad_day_key = _get_kst_day_key(play_coin_last_regen_at)
	character_ad_day_key = rewarded_ad_day_key
	_refresh_hero_base_combat()
	_default_runtime_template = _serialize_runtime_state()
	add_child(character_slot_manager)
	var loaded_existing_save := load_from_disk()
	_migrate_character_attributes()
	_migrate_character_progress()
	if loaded_existing_save:
		_migrate_char01_warrior_stats()
		_refresh_hero_base_combat()
	_migrate_skill_loadout(skill_loadout)
	recalculate_party_stats()
	if loaded_existing_save and (_economy_migration_pending or _char01_stats_migration_pending or _character_xp_curve_migration_pending or _character_unlock_migration_pending):
		call_deferred("save_to_disk")

func _process(delta: float):
	if active_character_id.is_empty() or not character_profiles.has(active_character_id):
		return
	if not is_instance_valid(GameManager):
		return
	if GameManager.current_location not in [GameManager.Location.DEPLOY, GameManager.Location.BATTLE]:
		return
	_profile_playtime_accumulator += delta
	if _profile_playtime_accumulator >= 1.0:
		var whole_seconds := int(_profile_playtime_accumulator)
		_profile_playtime_accumulator -= whole_seconds
		var profile: Dictionary = character_profiles[active_character_id]
		profile["play_time_seconds"] = int(profile.get("play_time_seconds", 0)) + whole_seconds

func _notification(what: int):
	if active_character_id.is_empty():
		return
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_to_disk()

func _migrate_character_attributes():
	for char_id in characters:
		var character: Dictionary = characters[char_id]
		var defaults := StatManager.get_default_stats(str(char_id), character)
		var attributes: Dictionary = character.get("attributes", {})
		for stat_name in StatManager.STAT_KEYS:
			attributes[stat_name] = max(1, int(attributes.get(stat_name, defaults[stat_name])))
		character["attributes"] = attributes
		character["stat_points"] = max(0, int(character.get("stat_points", 0)))
		character["stat_points_spent"] = max(0, int(character.get("stat_points_spent", 0)))
		var skill_slot_unlocks: Dictionary = character.get("skill_slot_unlocks", {})
		for slot in ["d", "f"]:
			skill_slot_unlocks[slot] = (not not (skill_slot_unlocks.get(slot, false)))
		character["skill_slot_unlocks"] = skill_slot_unlocks
		# Legacy character levels granted raw base stats. Convert each old level
		# into one unspent permanent attribute point exactly once.
		if not (not not (character.get("growth_migration_v2", false))):
			character["stat_points"] += max(0, int(character.get("level", 1)) - 1)
			character["growth_migration_v2"] = true
		character["level"] = maxi(1, int(character.get("level", 1)))

## char01을 궁수형 분포에서 전사형 분포로 한 번만 이전한다.
## 기존 저장의 능력치에서 이미 투자한 포인트(현재값 - 당시 기본값)는 그대로 보존한다.
func _migrate_char01_warrior_stats() -> void:
	var migrated := false
	if characters.has("char01") and characters["char01"] is Dictionary:
		if _apply_char01_warrior_stats(characters["char01"]):
			migrated = true
	for profile_id in character_profiles:
		var profile_value: Variant = character_profiles[profile_id]
		if not profile_value is Dictionary:
			continue
		var profile: Dictionary = profile_value
		var state_value: Variant = profile.get("state", {})
		if not state_value is Dictionary:
			continue
		var state: Dictionary = state_value
		var state_characters_value: Variant = state.get("characters", {})
		if not state_characters_value is Dictionary:
			continue
		var state_characters: Dictionary = state_characters_value
		if not state_characters.has("char01") or not state_characters["char01"] is Dictionary:
			continue
		if _apply_char01_warrior_stats(state_characters["char01"]):
			migrated = true
	if migrated:
		_char01_stats_migration_pending = true


func _apply_char01_warrior_stats(character: Dictionary) -> bool:
	if int(character.get("warrior_stats_version", 0)) >= CHAR01_WARRIOR_STATS_VERSION:
		return false
	var stored_base_value: Variant = character.get("base_attributes", {})
	var stored_base: Dictionary = stored_base_value if stored_base_value is Dictionary else {}
	var attributes_value: Variant = character.get("attributes", {})
	var attributes: Dictionary = attributes_value if attributes_value is Dictionary else {}
	for stat_name in StatManager.STAT_KEYS:
		var previous_base := int(stored_base.get(stat_name, CHAR01_LEGACY_BASE.get(stat_name, 1)))
		var invested := maxi(0, int(attributes.get(stat_name, previous_base)) - previous_base)
		attributes[stat_name] = int(CHAR01_WARRIOR_BASE[stat_name]) + invested
	character["attributes"] = attributes
	character["base_attributes"] = CHAR01_WARRIOR_BASE.duplicate(true)
	character.merge(CHAR01_WARRIOR_COMBAT.duplicate(true), true)
	character["warrior_stats_version"] = CHAR01_WARRIOR_STATS_VERSION
	return true

func _refresh_hero_base_combat() -> void:
	var collections: Array[Dictionary] = [characters]
	for profile in character_profiles.values():
		if profile is Dictionary:
			var state: Variant = profile.get("state", {})
			if state is Dictionary and state.get("characters") is Dictionary:
				collections.append(state["characters"])
	for collection in collections:
		for id in ["char01", "char02"]:
			if not collection.get(id) is Dictionary:
				continue
			var definition := CharacterRegistry.get_by_id(id)
			if definition == null:
				continue
			var character: Dictionary = collection[id]
			var defaults := definition.to_legacy_dictionary()
			for key in ["base_hp", "base_atk", "base_def", "base_spd"]:
				if character.get(key) != defaults[key]:
					character[key] = defaults[key]
					_char01_stats_migration_pending = true


func _migrate_character_progress() -> void:
	var base_xp := maxi(1, int(EXPERIENCE_PURCHASE_CONFIG.base_xp_to_next))
	for char_id in characters:
		var character: Dictionary = characters[char_id]
		if (not not (character.get("character_progress_v1", false))):
			character["level"] = maxi(1, int(character.get("level", 1)))
			character["character_xp"] = clampi(int(character.get("character_xp", 0)), 0, maxi(0, int(character.get("character_xp_to_next", base_xp)) - 1))
			character["character_xp_to_next"] = maxi(1, int(character.get("character_xp_to_next", base_xp)))
			character["growth_level"] = maxi(0, int(character.get("level", 1)) - 1)
			_apply_character_xp_curve_migration(character)
			continue
		# Keep existing stat growth and purchases intact. Older saves used either
		# `level` or `growth_level`, so use the greatest known progression value.
		var stat_count := maxi(1, get_character_growth_stats(str(char_id)).size())
		var legacy_levels := [
			maxi(0, int(character.get("level", 1)) - 1),
			maxi(0, int(character.get("growth_level", 0))),
			floori(float(character.get("stat_points_spent", 0)) / float(stat_count))
		]
		var legacy_growth := maxi(legacy_levels[0], maxi(legacy_levels[1], legacy_levels[2]))
		character["level"] = legacy_growth + 1
		character["growth_level"] = legacy_growth
		character["character_xp"] = 0
		character["character_xp_to_next"] = _hero_xp_for_level(legacy_growth + 1)
		character["character_progress_v1"] = true
		character["character_xp_curve_version"] = CHARACTER_XP_CURVE_VERSION
	for profile_id in character_profiles:
		var profile_value: Variant = character_profiles[profile_id]
		if not profile_value is Dictionary:
			continue
		var profile: Dictionary = profile_value
		var state_value: Variant = profile.get("state", {})
		if not state_value is Dictionary:
			continue
		var state: Dictionary = state_value
		var state_characters_value: Variant = state.get("characters", {})
		if not state_characters_value is Dictionary:
			continue
		var state_characters: Dictionary = state_characters_value
		for state_char_id in state_characters:
			var character_value: Variant = state_characters[state_char_id]
			if character_value is Dictionary:
				_apply_character_xp_curve_migration(character_value)

func _apply_character_xp_curve_migration(character: Dictionary) -> void:
	if int(character.get("character_xp_curve_version", 0)) >= CHARACTER_XP_CURVE_VERSION:
		return
	var level := maxi(maxi(1, int(character.get("level", 1))), int(character.get("growth_level", 0)) + 1)
	var old_requirement := maxi(1, int(character.get("character_xp_to_next", EXPERIENCE_PURCHASE_CONFIG.base_xp_to_next)))
	var new_requirement := _hero_xp_for_level(level)
	var old_progress := clampf(float(character.get("character_xp", 0)) / old_requirement, 0.0, 1.0)
	character["character_xp"] = clampi(roundi(old_progress * new_requirement), 0, new_requirement - 1)
	character["character_xp_to_next"] = new_requirement
	character["character_xp_curve_version"] = CHARACTER_XP_CURVE_VERSION
	_character_xp_curve_migration_pending = true

# -------------------------------------------------------------
# ACTIVE CHARACTER STATS
# -------------------------------------------------------------

func get_party_combat_power() -> int:
	var class_id := get_leader_id()
	var character: Dictionary = characters[class_id]
	var stats := get_character_stat_manager(class_id)
	var power := int(character.base_hp * 0.5 + character.base_atk * 3.0 + character.base_def * 2.0)
	power += int(character_stat_delta(stats, class_id) * 10.0)
	return power

func recalculate_party_stats():
	max_hp_bonus = 0.0
	attack_damage_mult = 1.0
	var player = get_tree().get_first_node_in_group("player")
	if player and player.has_method("refresh_persistent_stats"):
		player.refresh_persistent_stats()

func character_stat_delta(stats: StatManager, class_id: String) -> float:
	var defaults := StatManager.get_default_stats(class_id, characters.get(class_id, {}))
	var total := 0.0
	for stat_name in StatManager.STAT_KEYS:
		total += max(0, stats.get_stat(stat_name) - int(defaults[stat_name]))
	return total

func set_party_member(_slot_idx: int, _char_id: String) -> bool:
	return false

func get_character_growth_profile(char_id: String) -> Dictionary:
	var character: Dictionary = characters.get(char_id, {})
	var role := str(character.get("role", ""))
	var attack_style := str(character.get("attack_style", ""))
	if char_id in ["char01", "char02"]:
		return {"STR": 1, "VIT": 1, "AGI": 1, "DEX": 1}
	if role in ["무도가", "fighter"]:
		return {"STR": 2, "VIT": 1, "AGI": 1, "DEX": 1}
	if role in ["마법사", "mage"]:
		return {"INT": 2, "VIT": 1, "DEX": 1, "AGI": 1}
	if attack_style == "ranged" or char_id in ["archer", "ranger"]:
		return {"DEX": 2, "AGI": 1, "VIT": 1, "LUK": 1}
	# Melee classes scale primarily with strength and vitality.
	return {"STR": 2, "VIT": 1, "AGI": 1, "DEX": 1}

func get_character_growth_stats(char_id: String) -> Array[String]:
	var stats: Array[String] = []
	for stat_name in get_character_growth_profile(char_id).keys():
		stats.append(str(stat_name))
	return stats

func is_recommended_growth_stat(char_id: String, stat_name: String) -> bool:
	return stat_name in get_character_growth_stats(char_id)

func get_character_stat_level(char_id: String, stat_name: String) -> int:
	if not characters.has(char_id) or not StatManager.STAT_KEYS.has(stat_name):
		return 1
	var defaults := StatManager.get_default_stats(char_id, characters.get(char_id, {}))
	var stats := get_character_stat_manager(char_id)
	return maxi(1, stats.get_stat(stat_name) - int(defaults.get(stat_name, 1)) + 1)

func get_character_growth_level(char_id: String) -> int:
	if not characters.has(char_id):
		return 0
	return maxi(0, int(characters[char_id].get("level", characters[char_id].get("growth_level", 0) + 1)) - 1)

func get_character_total_level(char_id: String = "") -> int:
	var target_id := char_id if not char_id.is_empty() else get_leader_id()
	if not characters.has(target_id):
		return 1
	return maxi(1, int(characters[target_id].get("level", 1)))

func get_character_current_xp(char_id: String = "") -> int:
	var target_id := char_id if not char_id.is_empty() else get_leader_id()
	if not characters.has(target_id):
		return 0
	return maxi(0, int(characters[target_id].get("character_xp", 0)))

func get_character_xp_to_next(char_id: String = "") -> int:
	var target_id := char_id if not char_id.is_empty() else get_leader_id()
	if not characters.has(target_id):
		return maxi(1, int(EXPERIENCE_PURCHASE_CONFIG.base_xp_to_next))
	return maxi(1, int(characters[target_id].get("character_xp_to_next", EXPERIENCE_PURCHASE_CONFIG.base_xp_to_next)))

func get_character_experience_upgrade_xp(char_id: String = "") -> int:
	# Hero enhancement grants the complete EXP requirement for the current
	# level. It is intentionally not reduced by the EXP already on the bar.
	var target_id := char_id if not char_id.is_empty() else get_leader_id()
	if not characters.has(target_id):
		return maxi(1, int(EXPERIENCE_PURCHASE_CONFIG.base_xp_to_next))
	return maxi(1, get_character_xp_to_next(target_id))


func get_character_experience_ad_xp(char_id: String = "") -> int:
	# Keep the public ad-reward API name for save/UI compatibility while using
	# the same complete current-level EXP amount as the gold purchase.
	return get_character_experience_upgrade_xp(char_id)

## Permanent character growth purchases use the same progression path as
## result/ad XP.  Keeping the amount and price here prevents the growth popup
## from displaying a value that is different from the committed profile data.
func get_character_xp_per_purchase() -> int:
	return get_character_experience_upgrade_xp()

func get_character_experience_purchase_cost(char_id: String = "") -> int:
	var target_id := char_id if not char_id.is_empty() else get_leader_id()
	if not characters.has(target_id):
		return 0
	var total_level := get_character_total_level(target_id)
	return HERO_LEVEL_PURCHASE_BASE_GOLD + maxi(0, total_level - 1) * HERO_LEVEL_PURCHASE_GOLD_PER_LEVEL

func purchase_character_experience(char_id: String = "") -> bool:
	var target_id := char_id if not char_id.is_empty() else get_leader_id()
	if not characters.has(target_id):
		return false
	var cost: int = get_character_experience_purchase_cost(target_id)
	var amount: int = get_character_experience_upgrade_xp(target_id)
	if cost <= 0 or amount <= 0 or player_gold < cost:
		return false
	var previous_gold: int = player_gold
	var previous_character: Dictionary = characters[target_id].duplicate(true)
	var previous_quests: Array[Dictionary] = quests.duplicate(true)
	var previous_profile_state: Dictionary = {}
	if not active_character_id.is_empty() and character_profiles.has(active_character_id):
		var profile: Dictionary = character_profiles[active_character_id]
		var state_value: Variant = profile.get("state", {})
		if state_value is Dictionary:
			previous_profile_state = state_value.duplicate(true)
	player_gold -= cost
	grant_character_experience(target_id, amount)
	currency_changed.emit(player_gold, player_gems)
	if not save_to_disk():
		player_gold = previous_gold
		characters[target_id] = previous_character
		quests = previous_quests
		if not previous_profile_state.is_empty() and character_profiles.has(active_character_id):
			character_profiles[active_character_id]["state"] = previous_profile_state
		recalculate_party_stats()
		data_updated.emit()
		currency_changed.emit(player_gold, player_gems)
		return false
	return true

## Result-screen progression is based only on the player's contribution during
## the run.  Keep this separate from the gold formula so first-clear rewards,
## item rewards, and gold bonuses never inflate hero experience.
func get_battle_contribution_experience(kills: int, time_sec: float, char_id: String = "") -> int:
	var target_id := char_id if not char_id.is_empty() else get_leader_id()
	var previous_leader := get_leader_id()
	if target_id != previous_leader and characters.has(target_id):
		# Keep the compatibility API side-effect free while allowing tests and
		# legacy callers to query a character-specific cap.
		var stage: Dictionary = stages.get(normalize_stage_id(current_selected_stage_id), {})
		var stage_number := maxi(1, int(stage.get("stage_number", 1)))
		var rate := 8 + stage_number * 2
		var time_rate := 2.0 + float(stage_number) * 0.2
		var raw := maxi(0, maxi(0, kills) * rate + floori(maxf(0.0, time_sec) * time_rate))
		var ratio := lerpf(HERO_BATTLE_XP_CAP_RATIO_START, HERO_BATTLE_XP_CAP_RATIO_END, clampf(float(stage_number - 1) / 9.0, 0.0, 1.0))
		return _hero_xp_contribution(raw, maxi(1, ceili(float(get_character_xp_to_next(target_id)) * ratio)))
	return int(calculate_battle_experience(kills, time_sec, current_selected_stage_id, true, false).get("contribution", 0))

func _character_progress_snapshot(char_id: String) -> Dictionary:
	return {
		"level": get_character_total_level(char_id),
		"xp": get_character_current_xp(char_id),
		"xp_to_next": get_character_xp_to_next(char_id)
	}

## Applies result XP to the persistent hero profile.  Runtime survival levels
## intentionally remain separate and are reset by begin_survival_run().
func grant_character_experience(char_id: String, amount: int) -> Dictionary:
	var before := _character_progress_snapshot(char_id)
	var earned := maxi(0, amount)
	var applied := earned
	if applied <= 0 or not characters.has(char_id):
		var unchanged: Dictionary = before.duplicate(true)
		unchanged["level_before"] = before.level
		unchanged["xp_before"] = before.xp
		unchanged["xp_to_next_before"] = before.xp_to_next
		unchanged["level_ups"] = 0
		unchanged["xp_earned"] = 0
		unchanged["level_after"] = before.level
		unchanged["xp_after"] = before.xp
		unchanged["xp_to_next_after"] = before.xp_to_next
		return unchanged
	var character: Dictionary = characters[char_id]
	var current_xp: int = int(before.get("xp", 0))
	var xp_to_next: int = maxi(1, int(before.get("xp_to_next", 1)))
	var total_level: int = maxi(1, int(before.get("level", 1)))
	var level_ups: int = 0
	while current_xp + applied >= xp_to_next:
		var needed: int = xp_to_next - current_xp
		applied -= needed
		current_xp = 0
		total_level += 1
		level_ups += 1
		xp_to_next = _hero_xp_for_level(total_level)
		_apply_character_level_growth(char_id, character)
	current_xp += applied
	character["level"] = total_level
	character["growth_level"] = total_level - 1
	character["character_xp"] = current_xp
	character["character_xp_to_next"] = xp_to_next
	character["character_progress_v1"] = true
	if level_ups > 0:
		_update_quest_progress("q_upgrade_char", level_ups)
	recalculate_party_stats()
	_sync_active_profile_character(char_id)
	# Notify every open screen immediately; callers may still persist the
	# transaction and publish their specialized result payload afterward.
	data_updated.emit()
	return {
		"level_before": before.level,
		"xp_before": before.xp,
		"xp_to_next_before": before.xp_to_next,
		"level_ups": level_ups,
		"xp_earned": earned,
		"level_after": total_level,
		"xp_after": current_xp,
		"xp_to_next_after": xp_to_next
	}

func _sync_active_profile_character(char_id: String) -> void:
	if active_character_id.is_empty() or not character_profiles.has(active_character_id):
		return
	var profile: Dictionary = character_profiles[active_character_id]
	if str(profile.get("class_id", "")) != char_id or not characters.has(char_id):
		return
	var state_value: Variant = profile.get("state", {})
	var state: Dictionary = state_value if state_value is Dictionary else {}
	var state_characters_value: Variant = state.get("characters", {})
	var state_characters: Dictionary = state_characters_value if state_characters_value is Dictionary else {}
	state_characters[char_id] = characters[char_id].duplicate(true)
	state["characters"] = state_characters
	profile["state"] = state

func has_permanent_upgrade_available(char_id: String = "") -> bool:
	var target_id := char_id if not char_id.is_empty() else get_leader_id()
	return characters.has(target_id) and character_ad_views_today < CHARACTER_EXPERIENCE_AD_DAILY_LIMIT

func _apply_character_level_growth(char_id: String, character: Dictionary) -> void:
	var attributes: Dictionary = character.get("attributes", StatManager.get_default_stats(char_id, character)).duplicate(true)
	var growth_profile := get_character_growth_profile(char_id)
	var gained_points := 0
	for stat_name in growth_profile.keys():
		var gain := maxi(0, int(growth_profile.get(stat_name, 0)))
		attributes[stat_name] = int(attributes.get(stat_name, 1)) + gain
		gained_points += gain
	character["attributes"] = attributes
	character["stat_points"] = 0
	character["stat_points_spent"] = int(character.get("stat_points_spent", 0)) + gained_points

func has_claimable_quest() -> bool:
	for quest in quests:
		if not (not not (quest.get("claimed", false))) and int(quest.get("current", 0)) >= int(quest.get("target", 1)):
			return true
	return false

func create_selected_character(char_id: String, character_name: String) -> bool:
	var clean_name := character_name.strip_edges()
	if not characters.has(char_id) or not is_character_unlocked(char_id):
		return false
	if not PlayerManager.has_model_definition(char_id) or not CHARACTER_SKILL_DATABASE.has_skill_assignment(char_id):
		return false
	if clean_name.is_empty() or clean_name.length() > 20:
		return false
	var party_index := party_slots.find(char_id)
	if party_index < 0:
		return false
	characters[char_id]["name"] = clean_name
	leader_index = party_index
	player_current_hp = get_max_player_hp()
	recalculate_party_stats()
	party_updated.emit()
	data_updated.emit()
	save_to_disk()
	return true

func get_character_stat_manager(char_id: String) -> StatManager:
	var stats := StatManager.new()
	if characters.has(char_id):
		stats.setup_from_class(char_id, characters[char_id])
	return stats


func _set_character_skill_set(character_class_id: String):
	skill_meta = CHARACTER_SKILL_DATABASE.get_skill_set(character_class_id)
	skill_levels = CHARACTER_SKILL_DATABASE.get_default_levels(character_class_id)
	skill_loadout = CHARACTER_SKILL_DATABASE.get_starting_loadout(character_class_id)
	_built_in_motions.clear()
	_starting_combat_skills.clear()
	_shop_combat_skills.clear()
	var character := CharacterRegistry.get_by_id(character_class_id)
	if character != null:
		var starting_ids := skill_loadout.values()
		for skill_id in skill_meta:
			var meta: Dictionary = skill_meta[skill_id]
			var clip := CHARACTER_SKILL_DATABASE.get_source_clip(character, str(meta.get("animation_key", "")))
			if str(meta.get("cast_type", "")) == "unassigned":
				continue
			if starting_ids.has(skill_id) or str(meta.get("cast_type", "")) == "passive":
				_starting_combat_skills[skill_id] = true
				if not clip.is_empty():
					_built_in_motions[clip] = true
			elif character.animation_source_path == SKILL_SHOP_SOURCE and not character.role.is_empty() and get_skill_shop_motion_role(clip) == character.role:
				_shop_combat_skills[skill_id] = clip
	skill_cooldowns.clear()
	for skill_id in skill_meta:
		skill_cooldowns[skill_id] = float(skill_meta[skill_id].get("base_cd", 1.0))

func get_equipped_skill(slot: String) -> String:
	var raw_id := str(skill_loadout.get(slot, ""))
	var id := CHARACTER_SKILL_DATABASE.normalize_saved_skill_id(get_leader_id(), slot, raw_id)
	return id if is_combat_skill_owned(id) else ""

func is_combat_skill_owned(skill_id: String) -> bool:
	if _starting_combat_skills.has(skill_id):
		return true
	var clip := str(_shop_combat_skills.get(skill_id, ""))
	return not clip.is_empty() and owns_skill_motion(clip)

func is_survival_skill_unlocked(skill_id: String) -> bool:
	if not is_combat_skill_owned(skill_id) or not skill_meta.has(skill_id):
		return false
	return player_level >= get_skill_unlock_level(skill_id)


func get_skill_unlock_level(skill_id: String) -> int:
	for slot in CHARACTER_SKILL_DATABASE.COMBAT_SLOTS:
		if get_equipped_skill(slot) == skill_id:
			return get_skill_unlock_level_for_slot(slot)
	return int(skill_meta.get(skill_id, {}).get("unlock_level", 1))


func get_skill_unlock_level_for_slot(slot: String) -> int:
	return int(COMBAT_SKILL_UNLOCK_LEVELS.get(str(slot).to_lower(), 1))

func equip_skill(slot: String, skill_id: String) -> bool:
	var slots: Array = CHARACTER_SKILL_DATABASE.COMBAT_SLOTS
	if not slots.has(slot) or not is_combat_skill_owned(skill_id):
		return false
	if str(skill_meta[skill_id].get("cast_type", "passive")) == "passive":
		return false
	if GameManager.current_location == GameManager.Location.BATTLE:
		return false
	if get_equipped_skill(slot) == skill_id:
		return true
	var other_slot := ""
	for equipped_slot in slots:
		if equipped_slot != slot and get_equipped_skill(equipped_slot) == skill_id:
			other_slot = equipped_slot
			break
	if other_slot != "":
		skill_loadout[other_slot] = get_equipped_skill(slot)
	skill_loadout[slot] = skill_id
	data_updated.emit()
	save_to_disk()
	return true

func resolve_profile_loadout(character_class_id: String, saved_loadout: Dictionary, unlocked_slots: Dictionary = {}) -> Dictionary:
	var slots: Array = CHARACTER_SKILL_DATABASE.COMBAT_SLOTS
	var defaults := CHARACTER_SKILL_DATABASE.get_default_loadout(character_class_id)
	var class_skill_set := CHARACTER_SKILL_DATABASE.get_skill_set(character_class_id)
	var source := saved_loadout.duplicate(true)
	# char01's E/R defaults were swapped: E is the basic dash, R is the charged
	# ultimate. Old saves keep E=jump and R=dash, so convert only that known
	# legacy combination. The save schema version stays unchanged.
	if character_class_id in ["char01", "archer"]:
		var saved_e := CHARACTER_SKILL_DATABASE.normalize_saved_skill_id(
			character_class_id, "e", str(source.get("e", "")))
		var saved_r := CHARACTER_SKILL_DATABASE.normalize_saved_skill_id(
			character_class_id, "r", str(source.get("r", "")))
		if saved_e == "Sword_Attack_Air_Vertical" and saved_r == "Sword_Dash_RM":
			source["e"] = "Sword_Dash_RM"
			source["r"] = "Sword_Attack_Air_Vertical"
	var result: Dictionary = {}
	var assigned: Dictionary = {}
	for slot in slots:
		result[str(slot)] = ""
	for slot in slots:
		var key := str(slot)
		var normalized := CHARACTER_SKILL_DATABASE.normalize_saved_skill_id(
			character_class_id, key, str(source.get(key, "")))
		if _is_skill_equippable_for_class(character_class_id, normalized, class_skill_set) and not assigned.has(normalized):
			result[key] = normalized
			assigned[normalized] = true
	for slot in slots:
		var key := str(slot)
		if not result[key].is_empty():
			continue
		var default_skill := CHARACTER_SKILL_DATABASE.normalize_saved_skill_id(
			character_class_id, key, str(defaults.get(key, "")))
		if _is_skill_equippable_for_class(character_class_id, default_skill, class_skill_set) and not assigned.has(default_skill):
			result[key] = default_skill
			assigned[default_skill] = true
	return result


func _is_skill_equippable_for_class(character_class_id: String, skill_id: String, class_skill_set: Dictionary) -> bool:
	if skill_id.is_empty() or not class_skill_set.has(skill_id):
		return false
	var meta: Dictionary = class_skill_set[skill_id]
	if str(meta.get("cast_type", "passive")) in ["passive", "unassigned"]:
		return false
	var defaults := CHARACTER_SKILL_DATABASE.get_starting_loadout(character_class_id)
	if defaults.values().has(skill_id):
		return true
	var character := CharacterRegistry.get_by_id(character_class_id)
	if character == null:
		return false
	if character.animation_source_path != SKILL_SHOP_SOURCE or character.role.is_empty():
		return false
	var clip := CHARACTER_SKILL_DATABASE.get_source_clip(character, str(meta.get("animation_key", "")))
	return not clip.is_empty() and _owned_skill_motions.has(clip) and get_skill_shop_motion_role(clip) == character.role


func _migrate_skill_loadout(saved_loadout: Dictionary):
	var active_character: Dictionary = characters.get(get_leader_id(), {})
	var unlocked_slots: Dictionary = active_character.get("skill_slot_unlocks", {})
	skill_loadout = resolve_profile_loadout(get_leader_id(), saved_loadout, unlocked_slots)

func get_skill_damage_multiplier(skill_key: String) -> float:
	if not skill_meta.has(skill_key):
		return 1.0
	var meta = skill_meta[skill_key]
	var level = skill_levels.get(skill_key, 1)
	var current_ratio = meta.base_dmg_ratio + meta.dmg_step * (level - 1)
	return current_ratio

# -------------------------------------------------------------
# BATTLE RESULT & REWARDS
# -------------------------------------------------------------

func record_battle_result(won: bool, time_sec: float, kills: int, collected_gold: int = -1) -> Dictionary:
	var new_stage_record := time_sec > get_stage_best_survival(current_selected_stage_id)
	var completed_stage_id := normalize_stage_id(current_selected_stage_id)
	var stage: Dictionary = stages.get(completed_stage_id, stages["stage_1"])
	var first_clear: bool = won and not (not not (stage.get("first_clear_rewarded", false)))

	var base_gold = int(round((kills * 12 + int(time_sec * 3.0)) * (1.0 + get_survival_bonus("gold"))))
	if collected_gold >= 0:
		base_gold = collected_gold
	var hero_id := get_leader_id()
	var xp_settlement := calculate_battle_experience(kills, time_sec, completed_stage_id, won, first_clear)
	var hero_progress := grant_character_experience(hero_id, int(xp_settlement.get("total", 0)))
	var hero_stats_after := _snapshot_hero_stats(hero_id)
	var hero_skills_after := get_profile_skill_loadout(hero_id).duplicate(true)
	if won:
		# Boss defeat unlocks the next stage immediately, but the first-clear EXP
		# flag is only consumed when the result is actually settled as a win.
		stage["cleared"] = true
		if first_clear:
			stage["first_clear_rewarded"] = true

	# Apply currencies
	player_gold += base_gold

	# Update Quests
	_update_quest_progress("q_first_battle", kills)
	_update_quest_progress("q_slay_50", kills)
	if int(time_sec) >= 120:
		_update_quest_progress("q_reach_time", int(time_sec))

	var previous_best_time := 0.0
	var previous_best_level := 1
	if not active_character_id.is_empty() and character_profiles.has(active_character_id):
		var active_profile: Dictionary = character_profiles[active_character_id]
		previous_best_time = float(active_profile.get("best_survival_time", 0.0))
		previous_best_level = int(active_profile.get("best_survival_level", 1))
		active_profile["best_survival_time"] = max(previous_best_time, time_sec)
		active_profile["best_survival_level"] = max(previous_best_level, player_level)
	_record_stage_survival(time_sec)
	# Keep the completed stage selected so result and retry screens refer to the
	# same difficulty entry instead of falling back to stage_1.
	current_selected_stage_id = normalize_stage_id(current_selected_stage_id)
	last_battle_result = {
		"won": won,
		"time": time_sec,
		"kills": kills,
		"survival_level": player_level,
		"survival_level_before": survival_level_start,
		"hero_stats_before": run_hero_stats_before.duplicate(true),
		"hero_stats_after": hero_stats_after,
		"hero_skills_before": run_hero_skills_before.duplicate(true),
		"hero_skills_after": hero_skills_after,
		"gold_earned": base_gold,
		"hero_id": hero_id,
		"hero_xp_earned": int(hero_progress.get("xp_earned", 0)),
		"hero_xp_contribution": int(xp_settlement.get("contribution", 0)),
		"hero_xp_cap": int(xp_settlement.get("cap", 0)),
		"hero_xp_clear_bonus": int(xp_settlement.get("clear_bonus", 0)),
		"hero_xp_first_clear": first_clear,
		"hero_level_before": int(hero_progress.get("level_before", 1)),
		"hero_xp_before": int(hero_progress.get("xp_before", 0)),
		"hero_xp_to_next_before": int(hero_progress.get("xp_to_next_before", 1)),
		"hero_level_after": int(hero_progress.get("level_after", 1)),
		"hero_xp_after": int(hero_progress.get("xp_after", 0)),
		"hero_xp_to_next_after": int(hero_progress.get("xp_to_next_after", 1)),
		"hero_level_ups": int(hero_progress.get("level_ups", 0)),
		"cards_earned": augment_run.history.duplicate(),
		"augment_cards": augment_run.result_cards(),
		"augment_seed": augment_run.seed_text(),
		"stage_name": stage.name,
		"difficulty": stage.get("difficulty", ""),
		"damage_by_source": battle_damage_by_source.duplicate(),
		"new_stage_record": new_stage_record,
		"new_best_time": time_sec > previous_best_time,
		"new_best_level": player_level > previous_best_level
	}

	tutorial_flags["first_battle_done"] = true
	tutorial_flags["post_battle_pending"] = true

	currency_changed.emit(player_gold, player_gems)
	data_updated.emit()
	save_to_disk()
	return last_battle_result

func record_infinite_dungeon_result(time_sec: float, kills: int, paid_gold: int, returned_to_town: bool) -> Dictionary:
	var new_stage_record := time_sec > get_stage_best_survival(current_selected_stage_id)
	var previous_best := 0.0
	var previous_level := 1
	if not active_character_id.is_empty() and character_profiles.has(active_character_id):
		var profile: Dictionary = character_profiles[active_character_id]
		previous_best = float(profile.get("best_survival_time", 0.0))
		previous_level = int(profile.get("best_survival_level", 1))
		profile["best_survival_time"] = maxf(previous_best, time_sec)
		profile["best_survival_level"] = maxi(previous_level, player_level)
	_record_stage_survival(time_sec)
	var stage_id := normalize_stage_id(current_selected_stage_id)
	var stage: Dictionary = stages.get(stage_id, {})
	var hero_id := get_leader_id()
	# Returning or dying ends an infinite run without a clear bonus. Both use
	# the same contribution threshold and the same 70% partial-result multiplier.
	var xp_settlement := calculate_battle_experience(kills, time_sec, stage_id, false, false)
	var hero_progress := grant_character_experience(hero_id, int(xp_settlement.get("total", 0)))
	var hero_stats_after := _snapshot_hero_stats(hero_id)
	var hero_skills_after := get_profile_skill_loadout(hero_id).duplicate(true)
	player_gold += paid_gold
	last_battle_result = {
		"won": returned_to_town, "returned": returned_to_town, "time": time_sec,
		"kills": kills, "survival_level": player_level, "survival_level_before": survival_level_start, "gold_earned": paid_gold,
		"hero_stats_before": run_hero_stats_before.duplicate(true), "hero_stats_after": hero_stats_after,
		"hero_skills_before": run_hero_skills_before.duplicate(true), "hero_skills_after": hero_skills_after,
		"hero_id": hero_id,
		"hero_xp_earned": int(hero_progress.get("xp_earned", 0)),
		"hero_level_before": int(hero_progress.get("level_before", 1)),
		"hero_xp_before": int(hero_progress.get("xp_before", 0)),
		"hero_xp_to_next_before": int(hero_progress.get("xp_to_next_before", 1)),
		"hero_level_after": int(hero_progress.get("level_after", 1)),
		"hero_xp_after": int(hero_progress.get("xp_after", 0)),
		"hero_xp_to_next_after": int(hero_progress.get("xp_to_next_after", 1)),
		"hero_level_ups": int(hero_progress.get("level_ups", 0)),
		"gold_found": GameManager.dungeon_gold,
		"hero_xp_contribution": int(xp_settlement.get("contribution", 0)),
		"hero_xp_cap": int(xp_settlement.get("cap", 0)),
		"hero_xp_clear_bonus": 0,
		"hero_xp_first_clear": false,
		"cards_earned": augment_run.history.duplicate(),
		"augment_cards": augment_run.result_cards(),
		"augment_seed": augment_run.seed_text(),
		"stage_name": stage.get("name", "무한 던전"),
		"difficulty": stage.get("difficulty", ""),
		"damage_by_source": battle_damage_by_source.duplicate(),
		"new_stage_record": new_stage_record,
		"new_best_time": time_sec > previous_best, "new_best_level": player_level > previous_level
	}
	_update_quest_progress("q_first_battle", kills)
	_update_quest_progress("q_slay_50", kills)
	currency_changed.emit(player_gold, player_gems)
	data_updated.emit()
	save_to_disk()
	return last_battle_result

func is_stage_unlocked(stage_id: String) -> bool:
	var normalized := normalize_stage_id(stage_id)
	if not stages.has(normalized):
		return false
	var stage: Dictionary = stages[normalized]
	if get_character_total_level() < int(stage.get("level_req", 1)):
		return false
	var required_stage := str(stage.get("requires_clear", ""))
	if not required_stage.is_empty() and not (not not (stages.get(required_stage, {}).get("cleared", false))):
		return false
	return true

func get_next_stage_id(stage_id: String) -> String:
	var normalized := normalize_stage_id(stage_id)
	var current_number := int(stages.get(normalized, {}).get("stage_number", 0))
	for candidate in stages:
		if int(stages[candidate].get("stage_number", 0)) == current_number + 1:
			return str(candidate)
	return ""

func get_stage_lock_reason(stage_id: String) -> String:
	var normalized := normalize_stage_id(stage_id)
	var stage: Dictionary = stages.get(normalized, {})
	var required_level := int(stage.get("level_req", 1))
	if get_character_total_level() < required_level:
		return "캐릭터 Lv.%d 필요" % required_level
	var required_stage := str(stage.get("requires_clear", ""))
	if not required_stage.is_empty() and not (not not (stages.get(required_stage, {}).get("cleared", false))):
		return "%s 클리어 필요" % str(stages.get(required_stage, {}).get("name", required_stage))
	return "입장 가능"

func get_stage_best_survival(stage_id: String) -> float:
	var profile := get_character_profile(active_character_id)
	return float(profile.get("stage_survival_records", {}).get(stage_id, 0.0))

func _record_stage_survival(time_sec: float) -> void:
	if not character_profiles.has(active_character_id):
		return
	var profile: Dictionary = character_profiles[active_character_id]
	var records: Dictionary = profile.get("stage_survival_records", {})
	records[current_selected_stage_id] = maxf(get_stage_best_survival(current_selected_stage_id), time_sec)
	profile["stage_survival_records"] = records

func _add_player_xp(amount: int):
	player_current_xp += amount
	while player_current_xp >= player_xp_to_next:
		player_current_xp -= player_xp_to_next
		player_level += 1
		player_xp_to_next = int(player_xp_to_next * 1.4) + 20
		player_gold += 150

func _update_quest_progress(quest_id: String, amount: int):
	for q in quests:
		if q.id == quest_id and not q.claimed:
			q.current = min(q.target, q.current + amount)

func claim_quest(quest_id: String) -> bool:
	for q in quests:
		if q.id == quest_id and not q.claimed:
			if q.current >= q.target:
				q.claimed = true
				player_gold += q.reward_gold
				player_gold += int(q.get("reward_gems", 0)) * 10
				currency_changed.emit(player_gold, player_gems)
				data_updated.emit()
				save_to_disk()
				return true
	return false

# -------------------------------------------------------------
# SHOP / INN / TUTORIAL / BESTIARY
# -------------------------------------------------------------

func get_leader_id() -> String:
	if party_slots.is_empty():
		return ""
	var idx = clampi(leader_index, 0, party_slots.size() - 1)
	return party_slots[idx]

func get_max_player_hp(stats: StatManager = null) -> float:
	if stats == null:
		stats = get_character_stat_manager(get_leader_id())
	return (stats.max_hp() + max_hp_bonus) * (1.0 + get_survival_bonus("max_hp_percent"))

func mark_tutorial(flag: String):
	tutorial_flags[flag] = true
	if flag == "seen_character":
		tutorial_flags["post_battle_pending"] = false
	save_to_disk()

func is_tutorial_done(flag: String) -> bool:
	return (not not (tutorial_flags.get(flag, false)))

func get_skill_shop_library() -> AnimationLibrary:
	var library := CHARACTER_ANIMATION_SOURCE.get_source_library(SKILL_SHOP_SOURCE)
	if library != null:
		_skill_shop_clips = library.get_animation_list()
	return library

func owns_skill_motion(clip_name: String) -> bool:
	return _owned_skill_motions.has(clip_name)

func has_skill_shop_motion(clip_name: String) -> bool:
	return owns_skill_motion(clip_name) or _built_in_motions.has(clip_name)

func has_skill_shop_purchase_available() -> bool:
	if player_gems < SKILL_MOTION_PRICE:
		return false
	if _skill_shop_clips.is_empty():
		get_skill_shop_library()
	var role := get_skill_shop_player_role()
	for clip_name in _skill_shop_clips:
		if get_skill_shop_motion_role(clip_name) == role and not has_skill_shop_motion(clip_name):
			return true
	return false

func get_skill_shop_motion_name(clip_name: String) -> String:
	return str(SKILL_SHOP_MOTIONS.get(clip_name, ["이름 미등록", ""])[0])

func get_skill_shop_motion_role(clip_name: String) -> String:
	return str(SKILL_SHOP_MOTIONS.get(clip_name, ["", ""])[1])

func get_skill_shop_player_role() -> String:
	var character := CharacterRegistry.get_by_id(get_leader_id())
	return character.role if character != null else ""

func get_skill_shop_purchase_error(clip_name: String) -> String:
	if has_skill_shop_motion(clip_name):
		return "이미 보유한 동작입니다."
	var role := get_skill_shop_motion_role(clip_name)
	if role.is_empty():
		return "미리보기용 동작입니다."
	if role != get_skill_shop_player_role():
		return "%s만 구매할 수 있습니다." % role
	if player_gems < SKILL_MOTION_PRICE:
		return "다이아가 부족합니다."
	return ""

func buy_skill_motion(clip_name: String) -> String:
	if _skill_shop_clips.is_empty():
		get_skill_shop_library()
	if not _skill_shop_clips.has(clip_name):
		return "판매 목록에 없는 동작입니다."
	var blocked := get_skill_shop_purchase_error(clip_name)
	if not blocked.is_empty():
		return blocked

	var previous_gems := player_gems
	player_gems -= SKILL_MOTION_PRICE
	_owned_skill_motions[clip_name] = true
	if not save_to_disk():
		_owned_skill_motions.erase(clip_name)
		player_gems = previous_gems
		return "구매를 저장하지 못했습니다."
	currency_changed.emit(player_gold, player_gems)
	skill_shop_updated.emit()
	return ""

func record_monster_kill(monster_id: String):
	monster_kill_counts[monster_id] = int(monster_kill_counts.get(monster_id, 0)) + 1

func get_bestiary_entry(monster_id: String) -> Dictionary:
	return MONSTER_BESTIARY.get(monster_id, {})

func is_bestiary_unlocked(monster_id: String) -> bool:
	return int(monster_kill_counts.get(monster_id, 0)) > 0


# -------------------------------------------------------------
# UPGRADE CARDS (ROGUELITE)
# -------------------------------------------------------------

func begin_survival_run():
	reset_augment_run()
	battle_damage_by_source.clear()
	_capture_run_hero_snapshot()
	player_level = 1
	survival_level_start = player_level
	player_current_xp = 0
	player_xp_to_next = get_survival_xp_to_next_level(player_level)
	attack_damage_mult = 1.0
	attack_speed_mult = 1.0
	move_speed_mult = 1.0
	max_hp_bonus = 0.0
	survival_bonuses.clear()
	survival_card_counts.clear()
	main_skill_id = ""
	skill_evolution_branches.clear()
	skill_evolution_levels.clear()
	run_skill_points = 0
	skill_points_changed.emit(run_skill_points)
	skill_evolution_specializations.clear()
	shrine_buffs.clear()
	_shrine_bonus_totals.clear()
	_intro_xp_magnet_range = 0.0
	survival_kills = 0
	xp_magnet_range_changed.emit(0.0)
	for skill_key in skill_meta:
		var meta = skill_meta[skill_key]
		skill_levels[skill_key] = 1
		skill_cooldowns[skill_key] = float(meta.base_cd)
	recalculate_party_stats()
	survival_modifiers_changed.emit()

func _capture_run_hero_snapshot() -> void:
	var hero_id := get_leader_id()
	run_hero_stats_before = _snapshot_hero_stats(hero_id)
	run_hero_skills_before = get_profile_skill_loadout(hero_id).duplicate(true)

func _snapshot_hero_stats(hero_id: String) -> Dictionary:
	var profile := get_character_profile(hero_id)
	if profile.is_empty():
		return {}
	var stats := get_profile_stat_manager(profile)
	var snapshot: Dictionary = {}
	for stat_key in StatManager.STAT_KEYS:
		snapshot[str(stat_key)] = stats.get_stat(str(stat_key))
	return snapshot

func end_survival_run():
	begin_survival_run()
	player_current_hp = get_max_player_hp()


func reset_augment_run() -> void:
	augment_run = _new_augment_run()


func start_augment_run() -> void:
	augment_run.start(CharacterRegistry.get_by_id(get_leader_id()), skill_loadout)
	augment_run.queue_level(1)

func has_augment_pack() -> bool:
	return augment_run != null and augment_run.get("pack") != null


func get_augment_offers() -> Array[Dictionary]:
	return augment_run.offers(skill_loadout, COMBAT_SKILL_UNLOCK_LEVELS, skill_meta)


func get_effective_skill_cooldown(slot: String) -> float:
	var id := get_equipped_skill(slot)
	return augment_run.cooldown(id, float(skill_cooldowns.get(id, 1.0)), slot)

func reset_data():
	# Compatibility entry point used by older scenes.
	begin_survival_run()

func get_random_upgrades(count: int = 3, run_deck: Array = []) -> Array[Dictionary]:
	var offer_count := count + int(get_survival_bonus("extra_offer"))
	return SurvivalCardDatabase.draw_augment_offers(offer_count, survival_card_counts, get_survival_bonus("rare_weight"))


## Selects the run's main skill by slot, runtime ID, legacy ID, or canonical ID.
## Only a currently equipped combat skill can become the main skill.
func set_main_skill(skill_or_slot: String) -> bool:
	var candidate := str(skill_or_slot).to_lower()
	if CharacterSkillDatabase.COMBAT_SLOTS.has(candidate):
		candidate = get_equipped_skill(candidate)
	if candidate.is_empty():
		return false
	var canonical := CharacterSkillDatabase.get_canonical_skill_id(get_leader_id(), candidate)
	if canonical.is_empty():
		return false
	for slot in CharacterSkillDatabase.COMBAT_SLOTS:
		var equipped := get_equipped_skill(slot)
		if equipped.is_empty():
			continue
		if CharacterSkillDatabase.get_canonical_skill_id(get_leader_id(), equipped) == canonical:
			main_skill_id = canonical
			survival_modifiers_changed.emit()
			return true
	return false


func get_main_skill_id() -> String:
	return main_skill_id


func is_main_skill(skill_id: String) -> bool:
	if main_skill_id.is_empty():
		return false
	return CharacterSkillDatabase.get_canonical_skill_id(get_leader_id(), skill_id) == main_skill_id

func get_skill_evolution_branch(skill_id: String) -> String:
	return str(skill_evolution_branches.get(skill_id, ""))

func get_skill_evolution_level(skill_id: String) -> int:
	return int(skill_evolution_levels.get(skill_id, 0))


func grant_run_skill_points(amount: int) -> int:
	var remaining := 0
	for slot in CharacterSkillDatabase.COMBAT_SLOTS:
		var skill_id := get_equipped_skill(slot)
		if not skill_id.is_empty():
			remaining += 3 - get_skill_evolution_level(skill_id)
	var next := mini(remaining, run_skill_points + maxi(0, amount))
	var granted := maxi(0, next - run_skill_points)
	if granted > 0:
		run_skill_points = next
		skill_points_changed.emit(run_skill_points)
	return granted


func invest_run_skill_point(slot: String, node_id: String) -> bool:
	if run_skill_points <= 0 or GameManager.current_state != GameManager.GameState.LEVEL_UP:
		return false
	if not CharacterSkillDatabase.COMBAT_SLOTS.has(slot):
		return false
	for upgrade in SurvivalCardDatabase._get_slot_evolution_offers(slot):
		if upgrade.id != node_id:
			continue
		run_skill_points -= 1
		apply_upgrade(upgrade)
		skill_points_changed.emit(run_skill_points)
		return true
	return false

func get_survival_bonus(stat: String) -> float:
	var temporary := _intro_xp_magnet_range if stat == "xp_magnet_range" else 0.0
	return float(survival_bonuses.get(stat, 0.0)) + _shrine_bonus_totals.get(stat, 0.0) + temporary

func set_intro_xp_magnet_range(radius: float) -> void:
	var next_radius := maxf(0.0, radius)
	if is_equal_approx(_intro_xp_magnet_range, next_radius):
		return
	_intro_xp_magnet_range = next_radius
	xp_magnet_range_changed.emit(get_survival_bonus("xp_magnet_range"))
	survival_modifiers_changed.emit()

func _rebuild_shrine_bonus_totals() -> void:
	var previous_xp_magnet_range := get_survival_bonus("xp_magnet_range")
	_shrine_bonus_totals.clear()
	for buff_id in shrine_buffs:
		var entry: Dictionary = shrine_buffs[buff_id]
		var stat := str(entry.get("stat", ""))
		_shrine_bonus_totals[stat] = _shrine_bonus_totals.get(stat, 0.0) + float(entry.get("value", 0.0))
	var next_xp_magnet_range := get_survival_bonus("xp_magnet_range")
	if not is_equal_approx(previous_xp_magnet_range, next_xp_magnet_range):
		xp_magnet_range_changed.emit(next_xp_magnet_range)

func apply_upgrade(upgrade: Dictionary):
	var player = get_tree().get_first_node_in_group("player")
	match upgrade.get("type", ""):
		"skill_augment":
			var augment_id := str(upgrade.get("id", ""))
			var augment_skill_id := str(upgrade.get("skill_id", ""))
			var effect_kind := str(upgrade.get("effect_kind", ""))
			if augment_id.is_empty() or augment_skill_id.is_empty():
				return
			if int(survival_card_counts.get(augment_id, 0)) >= (1 if effect_kind == "branch" else 3):
				return
			if effect_kind == "branch":
				var augment_branch := str(upgrade.get("branch", ""))
				var current_augment_branch := get_skill_evolution_branch(augment_skill_id)
				if augment_branch.is_empty() or (not current_augment_branch.is_empty() and current_augment_branch != augment_branch):
					return
				skill_evolution_branches[augment_skill_id] = augment_branch
				skill_evolution_levels[augment_skill_id] = 3
				skill_evolution_specializations[augment_skill_id] = 1
			elif effect_kind == "damage":
				var damage_key := "skill_%s_damage" % augment_skill_id
				survival_bonuses[damage_key] = float(survival_bonuses.get(damage_key, 0.0)) + float(upgrade.get("value", 0.0))
			elif effect_kind == "range":
				var range_key := "skill_%s_range" % augment_skill_id
				survival_bonuses[range_key] = float(survival_bonuses.get(range_key, 0.0)) + float(upgrade.get("value", 0.0))
			elif effect_kind == "cooldown":
				if skill_cooldowns.has(augment_skill_id):
					skill_cooldowns[augment_skill_id] = maxf(0.5, float(skill_cooldowns[augment_skill_id]) * (1.0 - float(upgrade.get("value", 0.0))))
			survival_card_counts[augment_id] = int(survival_card_counts.get(augment_id, 0)) + 1
		"skill_branch_evolution":
			var evolution_id := str(upgrade.get("id", ""))
			var slot := str(upgrade.get("slot", "")).to_lower()
			var skill_id := str(upgrade.get("skill_id", ""))
			var branch := str(upgrade.get("branch", ""))
			var stage := int(upgrade.get("stage", 1))
			if skill_id.is_empty() and not slot.is_empty():
				skill_id = get_equipped_skill(slot)
			if evolution_id.is_empty() or skill_id.is_empty() or branch.is_empty():
				return
			var current_branch := get_skill_evolution_branch(skill_id)
			if stage != get_skill_evolution_level(skill_id) + 1 or stage > 3:
				return
			if not is_survival_skill_unlocked(skill_id):
				return
			if stage == 1 and branch != "base":
				return
			if stage == 2 and current_branch != "base":
				return
			if stage == 3 and current_branch != branch:
				return
			if stage == 3:
				skill_evolution_specializations[skill_id] = int(upgrade.get("specialization", 1))
			skill_evolution_branches[skill_id] = branch
			skill_evolution_levels[skill_id] = maxi(get_skill_evolution_level(skill_id), stage)
			survival_card_counts[evolution_id] = int(survival_card_counts.get(evolution_id, 0)) + 1
			var damage_key := "skill_%s_damage" % skill_id
			var range_key := "skill_%s_range" % skill_id
			survival_bonuses[damage_key] = float(survival_bonuses.get(damage_key, 0.0)) + float(upgrade.get("skill_damage_bonus", 0.0))
			survival_bonuses[range_key] = float(survival_bonuses.get(range_key, 0.0)) + float(upgrade.get("range_bonus", 0.0))
			var cooldown_reduction := float(upgrade.get("cooldown_reduction", 0.0))
			if cooldown_reduction > 0.0 and skill_cooldowns.has(skill_id):
				skill_cooldowns[skill_id] = maxf(0.5, float(skill_cooldowns[skill_id]) * (1.0 - cooldown_reduction))
		"skill_evolution":
			var evolution_id := str(upgrade.get("id", ""))
			var slot := str(upgrade.get("slot", "")).to_lower()
			var skill_id := str(upgrade.get("skill_id", ""))
			if skill_id.is_empty() and not slot.is_empty():
				skill_id = get_equipped_skill(slot)
			if evolution_id.is_empty() or skill_id.is_empty():
				return
			survival_card_counts[evolution_id] = int(survival_card_counts.get(evolution_id, 0)) + 1
			var damage_key := "skill_%s_damage" % skill_id
			var range_key := "skill_%s_range" % skill_id
			survival_bonuses[damage_key] = float(survival_bonuses.get(damage_key, 0.0)) + float(upgrade.get("skill_damage_bonus", 0.0))
			survival_bonuses[range_key] = float(survival_bonuses.get(range_key, 0.0)) + float(upgrade.get("range_bonus", 0.0))
			var cooldown_reduction := float(upgrade.get("cooldown_reduction", 0.0))
			if cooldown_reduction > 0.0 and skill_cooldowns.has(skill_id):
				skill_cooldowns[skill_id] = maxf(0.5, float(skill_cooldowns[skill_id]) * (1.0 - cooldown_reduction))
		"survival_bonus":
			var id := str(upgrade.get("id", ""))
			var stat := str(upgrade.get("stat", "damage"))
			var value := float(upgrade.get("value", 0.0))
			survival_card_counts[id] = int(survival_card_counts.get(id, 0)) + 1
			survival_bonuses[stat] = float(survival_bonuses.get(stat, 0.0)) + value
			if stat == "xp_magnet_range":
				xp_magnet_range_changed.emit(get_survival_bonus(stat))
			if stat == "damage_reckless":
				survival_bonuses["damage_reduction"] = float(survival_bonuses.get("damage_reduction", 0.0)) - 0.15
			if stat in ["last_stand", "revive"]:
				survival_bonuses[stat] = 1.0
			if stat == "max_hp_percent" and player and player.has_method("refresh_persistent_stats"):
				player.refresh_persistent_stats()
			if stat == "cooldown":
				for skill in skill_cooldowns:
					skill_cooldowns[skill] = maxf(0.5, float(skill_cooldowns[skill]) * (1.0 - value))
			if stat == "instant_xp" and player and player.has_method("gain_xp"):
				player.gain_xp(maxi(1, int(player.xp_to_next_level * value)))
		"stat":
			var stat_name = upgrade.get("stat", "")
			var val = upgrade.get("value", 0.0)
			if stat_name == "attack_damage_mult":
				attack_damage_mult += val
			elif stat_name == "attack_speed_mult":
				attack_speed_mult += val
			elif stat_name == "move_speed_mult":
				move_speed_mult += val
		"hp":
			max_hp_bonus += upgrade.get("value", 0.0)
			if player:
				player.refresh_persistent_stats()
		"on_hit":
			if player:
				var id := str(upgrade.id)
				player.card_hit_bonuses[id] = float(player.card_hit_bonuses.get(id, 0.0)) + float(upgrade.value)
		"all_cd":
			for skill in skill_cooldowns:
				skill_cooldowns[skill] = maxf(0.5, float(skill_cooldowns[skill]) * (1.0 - float(upgrade.value)))
		"cd":
			var skill = upgrade.get("skill", "")
			var red = upgrade.get("value", 0.0)
			if skill_cooldowns.has(skill):
				skill_cooldowns[skill] = max(0.5, skill_cooldowns[skill] * (1.0 - red))
	survival_modifiers_changed.emit()

# -------------------------------------------------------------
# SAVE & LOAD
# -------------------------------------------------------------

func _serialize_runtime_state() -> Dictionary:
	var state := {
		"player_gold": player_gold,
		"player_gems": player_gems,
		"skill_loadout_version": SKILL_LOADOUT_VERSION,
		"class_id": get_leader_id(),
		"skill_loadout": skill_loadout,
		"characters": characters,
		"quests": quests,
		"stages": stages,
		"current_selected_stage_id": current_selected_stage_id,
		"last_battle_result": last_battle_result,
		"input_mode": input_mode,
		"camera_view_mode": camera_view_mode,
		"screen_orientation_mode": screen_orientation_mode,
		"camera_elevation_degrees": camera_elevation_degrees,
		"camera_azimuth_degrees": camera_azimuth_degrees,
		"camera_distance": camera_distance,
		"camera_shoulder_elevation_degrees": camera_shoulder_elevation_degrees,
		"camera_shoulder_azimuth_degrees": camera_shoulder_azimuth_degrees,
		"camera_shoulder_distance": camera_shoulder_distance,
		"tutorial_flags": tutorial_flags,
		"monster_kill_counts": monster_kill_counts
	}
	return state.duplicate(true)

func _now_unix() -> int:
	return int(Time.get_unix_time_from_system())

func _get_kst_day_key(unix_time: int) -> String:
	var date := Time.get_datetime_dict_from_unix_time(unix_time + KST_UTC_OFFSET_SECONDS)
	return "%04d-%02d-%02d" % [date.year, date.month, date.day]

func _advance_play_coin_wallet(now_unix: int) -> bool:
	var changed := false
	var clamped_coins := clampi(play_coins, 0, PLAY_COIN_CAP)
	if clamped_coins != play_coins:
		play_coins = clamped_coins
		changed = true
	if play_coin_last_regen_at <= 0:
		play_coin_last_regen_at = now_unix
		changed = true

	var reserved_coin_rewards := 0
	for reward_type in _pending_rewarded_ad_requests.values():
		if str(reward_type) == "play_coin":
			reserved_coin_rewards += REWARDED_AD_COIN_REWARD
	var effective_cap := maxi(0, PLAY_COIN_CAP - reserved_coin_rewards)
	if play_coins >= effective_cap or now_unix <= play_coin_last_regen_at:
		return changed

	var elapsed := now_unix - play_coin_last_regen_at
	var recovered := floori(float(elapsed) / float(PLAY_COIN_REGEN_SECONDS))
	if recovered <= 0:
		return changed
	play_coins = mini(effective_cap, play_coins + recovered)
	if effective_cap == PLAY_COIN_CAP and play_coins == PLAY_COIN_CAP:
		play_coin_last_regen_at = now_unix
	else:
		play_coin_last_regen_at += recovered * PLAY_COIN_REGEN_SECONDS
	changed = true
	return changed

func _refresh_account_economy(now_unix: int) -> bool:
	var changed := _advance_play_coin_wallet(now_unix)
	var today_key := _get_kst_day_key(now_unix)
	if rewarded_ad_day_key != today_key:
		rewarded_ad_day_key = today_key
		rewarded_ad_views_today = 0
		changed = true
	if character_ad_day_key != today_key:
		character_ad_day_key = today_key
		character_ad_views_today = 0
		changed = true
	return changed

func _save_refreshed_account_economy(now_unix: int) -> void:
	if _refresh_account_economy(now_unix):
		play_coin_wallet_changed.emit()
		if not save_to_disk():
			push_error("Could not persist refreshed currency wallet.")

func get_play_coin_wallet_info(now_unix: int = -1) -> Dictionary:
	var timestamp := _now_unix() if now_unix < 0 else now_unix
	_save_refreshed_account_economy(timestamp)
	var seconds_to_next := 0
	if play_coins < PLAY_COIN_CAP:
		seconds_to_next = maxi(0, PLAY_COIN_REGEN_SECONDS - (timestamp - play_coin_last_regen_at))
	return {
		"balance": play_coins,
		"cap": PLAY_COIN_CAP,
		"seconds_to_next": seconds_to_next,
		"ads_used": rewarded_ad_views_today,
		"ads_limit": -1,
		"ads_remaining": -1
	}

func get_character_experience_ad_info(now_unix: int = -1) -> Dictionary:
	var timestamp := _now_unix() if now_unix < 0 else now_unix
	_save_refreshed_account_economy(timestamp)
	return {
		"ads_used": character_ad_views_today,
		"ads_limit": CHARACTER_EXPERIENCE_AD_DAILY_LIMIT,
		"ads_remaining": maxi(0, CHARACTER_EXPERIENCE_AD_DAILY_LIMIT - character_ad_views_today)
	}

func get_daily_login_reward_info(now_unix: int = -1) -> Dictionary:
	var timestamp := _now_unix() if now_unix < 0 else now_unix
	_save_refreshed_account_economy(timestamp)
	var today_key := _get_kst_day_key(timestamp)
	var claimed_today := daily_login_last_claim_day == today_key
	return {
		"claimable": not claimed_today,
		"claimed_today": claimed_today,
		"day_key": today_key,
		"last_claim_day": daily_login_last_claim_day,
		"play_coins": DAILY_LOGIN_REWARD_PLAY_COINS,
		"diamonds": DAILY_LOGIN_REWARD_DIAMONDS
	}

func can_claim_daily_login_reward(now_unix: int = -1) -> bool:
	return (not not (get_daily_login_reward_info(now_unix).get("claimable", false)))

func claim_daily_login_reward(now_unix: int = -1) -> Dictionary:
	var timestamp := _now_unix() if now_unix < 0 else now_unix
	_save_refreshed_account_economy(timestamp)
	var today_key := _get_kst_day_key(timestamp)
	if daily_login_last_claim_day == today_key:
		return {
			"success": false,
			"reason": "already_claimed",
			"play_coins_granted": 0,
			"diamonds_granted": 0
		}

	var previous_coins := play_coins
	var previous_last_regen := play_coin_last_regen_at
	var previous_gems := player_gems
	var previous_claim_day := daily_login_last_claim_day
	var previous_claim_at := daily_login_last_claim_at

	var coins_granted := mini(DAILY_LOGIN_REWARD_PLAY_COINS, maxi(0, PLAY_COIN_CAP - play_coins))
	play_coins = mini(PLAY_COIN_CAP, play_coins + DAILY_LOGIN_REWARD_PLAY_COINS)
	player_gems += DAILY_LOGIN_REWARD_DIAMONDS
	daily_login_last_claim_day = today_key
	daily_login_last_claim_at = timestamp

	play_coin_wallet_changed.emit()
	currency_changed.emit(player_gold, player_gems)
	data_updated.emit()
	if not save_to_disk():
		play_coins = previous_coins
		play_coin_last_regen_at = previous_last_regen
		player_gems = previous_gems
		daily_login_last_claim_day = previous_claim_day
		daily_login_last_claim_at = previous_claim_at
		play_coin_wallet_changed.emit()
		currency_changed.emit(player_gold, player_gems)
		data_updated.emit()
		return {
			"success": false,
			"reason": "save_failed",
			"play_coins_granted": 0,
			"diamonds_granted": 0
		}

	return {
		"success": true,
		"reason": "",
		"play_coins_granted": coins_granted,
		"diamonds_granted": DAILY_LOGIN_REWARD_DIAMONDS,
		"day_key": today_key
	}

func can_enter_dungeon() -> bool:
	get_play_coin_wallet_info()
	return play_coins > 0

func spend_play_coin() -> bool:
	get_play_coin_wallet_info()
	if play_coins <= 0:
		return false
	var previous_coins := play_coins
	var previous_last_regen := play_coin_last_regen_at
	play_coins -= 1
	if previous_coins == PLAY_COIN_CAP:
		play_coin_last_regen_at = _now_unix()
	play_coin_wallet_changed.emit()
	if not save_to_disk():
		play_coins = previous_coins
		play_coin_last_regen_at = previous_last_regen
		play_coin_wallet_changed.emit()
		return false
	return true

func reserve_rewarded_ad_reward(reward_type: String, request_id: int, context_id: String = "") -> bool:
	var now_unix := _now_unix()
	_save_refreshed_account_economy(now_unix)
	if request_id <= 0 or _processed_rewarded_ad_requests.has(request_id):
		return false
	if _pending_rewarded_ad_requests.has(request_id):
		return false
	if reward_type not in [
		"play_coin",
		"diamonds",
		"skill_slot_diamonds",
		"character_unlock_diamonds",
		"character_experience",
		REWARDED_AD_BATTLE_CONTINUE,
	]:
		return false
	if reward_type == "play_coin" and play_coins >= PLAY_COIN_CAP:
		return false
	if reward_type == "character_experience":
		if context_id.is_empty() or not characters.has(context_id):
			return false
		if character_ad_views_today >= CHARACTER_EXPERIENCE_AD_DAILY_LIMIT:
			return false
	_pending_rewarded_ad_requests[request_id] = reward_type
	if not context_id.is_empty():
		_pending_rewarded_ad_contexts[request_id] = context_id
	play_coin_wallet_changed.emit()
	return true

func cancel_rewarded_ad_reward(request_id: int) -> void:
	if not _pending_rewarded_ad_requests.erase(request_id):
		return
	_pending_rewarded_ad_contexts.erase(request_id)
	_save_refreshed_account_economy(_now_unix())
	play_coin_wallet_changed.emit()

func grant_rewarded_ad_reward(reward_type: String, request_id: int) -> bool:
	if _processed_rewarded_ad_requests.has(request_id):
		return false
	if str(_pending_rewarded_ad_requests.get(request_id, "")) != reward_type:
		return false
	var now_unix := _now_unix()
	_save_refreshed_account_economy(now_unix)
	if reward_type == "play_coin" and play_coins >= PLAY_COIN_CAP:
		cancel_rewarded_ad_reward(request_id)
		return false

	var previous_coins := play_coins
	var previous_last_regen := play_coin_last_regen_at
	var previous_gems := player_gems
	var previous_views := rewarded_ad_views_today
	var previous_character_views := character_ad_views_today
	var character_id := str(_pending_rewarded_ad_contexts.get(request_id, ""))
	var previous_character: Dictionary = characters.get(character_id, {}).duplicate(true) if characters.has(character_id) else {}
	var previous_active_profile_state: Dictionary = {}
	if reward_type == "character_experience" and not active_character_id.is_empty() and character_profiles.has(active_character_id):
		var active_profile: Dictionary = character_profiles[active_character_id]
		var active_state_value: Variant = active_profile.get("state", {})
		if active_state_value is Dictionary:
			previous_active_profile_state = active_state_value.duplicate(true)
	var previous_quests: Array[Dictionary] = quests.duplicate(true)
	var previous_character_result: Dictionary = last_character_ad_result.duplicate(true)
	_pending_rewarded_ad_requests.erase(request_id)
	_pending_rewarded_ad_contexts.erase(request_id)
	if reward_type == "play_coin":
		play_coins = mini(PLAY_COIN_CAP, play_coins + REWARDED_AD_COIN_REWARD)
	elif reward_type == "diamonds":
		player_gems += REWARDED_AD_GEM_REWARD
	elif reward_type == "skill_slot_diamonds":
		player_gems += SKILL_SLOT_AD_GEM_REWARD
	elif reward_type == "character_unlock_diamonds":
		player_gems += CHARACTER_UNLOCK_AD_GEM_REWARD
	elif reward_type == "character_experience":
		if character_id.is_empty() or not characters.has(character_id) or character_ad_views_today >= CHARACTER_EXPERIENCE_AD_DAILY_LIMIT:
			return false
		last_character_ad_result = grant_character_experience(character_id, get_character_experience_ad_xp(character_id))
	elif reward_type == REWARDED_AD_BATTLE_CONTINUE:
		pass
	else:
		push_error("Unsupported rewarded-ad reward type: %s" % reward_type)
		return false
	if reward_type != "character_experience":
		rewarded_ad_views_today += 1
	else:
		character_ad_views_today += 1
	_processed_rewarded_ad_requests[request_id] = true
	play_coin_wallet_changed.emit()
	if reward_type in ["diamonds", "skill_slot_diamonds", "character_unlock_diamonds"]:
		currency_changed.emit(player_gold, player_gems)
	if reward_type == "character_experience":
		data_updated.emit()
	if not save_to_disk():
		play_coins = previous_coins
		play_coin_last_regen_at = previous_last_regen
		player_gems = previous_gems
		rewarded_ad_views_today = previous_views
		character_ad_views_today = previous_character_views
		if reward_type == "character_experience" and characters.has(character_id):
			characters[character_id] = previous_character
			if not previous_active_profile_state.is_empty() and character_profiles.has(active_character_id):
				character_profiles[active_character_id]["state"] = previous_active_profile_state
			quests = previous_quests
			last_character_ad_result = previous_character_result
			recalculate_party_stats()
		_processed_rewarded_ad_requests.erase(request_id)
		play_coin_wallet_changed.emit()
		currency_changed.emit(player_gold, player_gems)
		return false
	return true

func begin_battle_entry_transaction(transaction_id: String) -> bool:
	if transaction_id.is_empty() or not pending_battle_entry_id.is_empty():
		return false
	var now_unix := _now_unix()
	_save_refreshed_account_economy(now_unix)
	if play_coins <= 0:
		return false
	var previous_coins := play_coins
	var previous_last_regen := play_coin_last_regen_at
	play_coins -= 1
	if previous_coins == PLAY_COIN_CAP:
		play_coin_last_regen_at = now_unix
	pending_battle_entry_id = transaction_id
	play_coin_wallet_changed.emit()
	if not save_to_disk():
		play_coins = previous_coins
		play_coin_last_regen_at = previous_last_regen
		pending_battle_entry_id = ""
		play_coin_wallet_changed.emit()
		return false
	return true

func finish_battle_entry_transaction(transaction_id: String, succeeded: bool) -> bool:
	if transaction_id.is_empty() or pending_battle_entry_id != transaction_id:
		return false
	pending_battle_entry_id = ""
	if not succeeded:
		play_coins = mini(PLAY_COIN_CAP, play_coins + 1)
	play_coin_wallet_changed.emit()
	if not save_to_disk():
		push_error("Could not persist battle-entry transaction completion.")
		return false
	return true

func _apply_runtime_state(data: Dictionary):
	begin_survival_run()
	player_gold = int(data.get("player_gold", player_gold))
	player_gems = int(data.get("player_gems", player_gems))
	player_current_hp = get_max_player_hp()

	party_slots.assign([str(data.get("class_id", FIGHTER_ID))])
	leader_index = 0
	_set_character_skill_set(get_leader_id())

	if int(data.get("skill_loadout_version", 1)) >= SKILL_LOADOUT_VERSION and data.has("skill_loadout") and data["skill_loadout"] is Dictionary:
		skill_loadout = data["skill_loadout"].duplicate(true)
	var saved_loadout_for_migration: Dictionary = data.get("skill_loadout", {}) if data.get("skill_loadout", {}) is Dictionary else {}

	if data.has("characters") and data["characters"] is Dictionary:
		for character_id in data["characters"]:
			if characters.has(character_id) and data["characters"][character_id] is Dictionary:
				var saved_character_state: Dictionary = data["characters"][character_id]
				if not saved_character_state.has("skill_slot_unlocks"):
					var inferred_unlocks: Dictionary = {}
					var character_default_loadout: Dictionary = CHARACTER_SKILL_DATABASE.get_default_loadout(str(character_id))
					for slot in ["d", "f"]:
						inferred_unlocks[slot] = str(saved_loadout_for_migration.get(slot, "")) == str(character_default_loadout.get(slot, "")) and not str(saved_loadout_for_migration.get(slot, "")).is_empty()
					saved_character_state["skill_slot_unlocks"] = inferred_unlocks
				if not data["characters"][character_id].has("growth_migration_v2"):
					characters[character_id].erase("growth_migration_v2")
				if not data["characters"][character_id].has("character_progress_v1"):
					characters[character_id].erase("character_progress_v1")
				characters[character_id].merge(data["characters"][character_id], true)
				if str(character_id) == "char01":
					_refresh_swordsman_identity(characters[character_id])

	if data.has("quests") and data["quests"] is Array:
		var loaded_quests: Array = data["quests"]
		for i in range(min(quests.size(), loaded_quests.size())):
			quests[i]["current"] = int(loaded_quests[i].get("current", 0))
			quests[i]["claimed"] = (not not (loaded_quests[i].get("claimed", false)))
	if data.has("stages") and data["stages"] is Dictionary:
		for stage_id in data["stages"]:
			if stages.has(stage_id):
				var saved_stage: Variant = data["stages"][stage_id]
				if saved_stage is Dictionary:
					stages[stage_id]["cleared"] = (not not (saved_stage.get("cleared", false)))
					# Saves created before first_clear_rewarded existed may already
					# contain a cleared stage. Mark it migrated so the reward is not
					# paid retroactively.
					stages[stage_id]["first_clear_rewarded"] = (
						(not not (saved_stage.get("first_clear_rewarded", false)))
						if saved_stage.has("first_clear_rewarded")
						else (not not (saved_stage.get("cleared", false)))
					)
	# Older saves may contain a 1-2 ... 1-10 selection. Keep valid selections
	# while falling back safely for saves that never stored one.
	current_selected_stage_id = normalize_stage_id(str(data.get("current_selected_stage_id", SINGLE_STAGE_ID)))
	if data.has("last_battle_result") and data["last_battle_result"] is Dictionary:
		last_battle_result = data["last_battle_result"].duplicate(true)
		var card_ids: Array = last_battle_result.get("cards_earned", [])
		if not card_ids.is_empty() and not last_battle_result.has("augment_cards"):
			var result_hero := CharacterRegistry.get_by_id(str(last_battle_result.get("hero_id", get_leader_id())))
			if result_hero != null and not result_hero.augment_card_pack_path.is_empty():
				var card_pack := load(result_hero.augment_card_pack_path)
				last_battle_result["augment_cards"] = augment_run.legacy_result_cards(card_pack, card_ids)
		var recorded_augments: Variant = last_battle_result.get("augment_cards")
		if recorded_augments is Array:
			augment_run.restore_result_counts(recorded_augments)
	last_battle_result.erase("items_earned")
	last_battle_result.erase("earned_items")

	input_mode = str(data.get("input_mode", input_mode))
	camera_view_mode = str(data.get("camera_view_mode", "quarter"))
	if camera_view_mode != "shoulder":
		camera_view_mode = "quarter"
	screen_orientation_mode = str(data.get("screen_orientation_mode", "portrait"))
	if screen_orientation_mode != "landscape":
		screen_orientation_mode = "portrait"
	camera_elevation_degrees = clampf(float(data.get("camera_elevation_degrees", DEFAULT_CAMERA_ELEVATION_DEGREES)), 20.0, 75.0)
	camera_azimuth_degrees = wrapf(float(data.get("camera_azimuth_degrees", DEFAULT_CAMERA_AZIMUTH_DEGREES)), -180.0, 180.0)
	camera_distance = clampf(float(data.get("camera_distance", DEFAULT_CAMERA_DISTANCE)), 8.0, 24.0)
	camera_shoulder_elevation_degrees = clampf(
		float(data.get("camera_shoulder_elevation_degrees", DEFAULT_CAMERA_SHOULDER_ELEVATION_DEGREES)),
		25.0,
		55.0
	)
	camera_shoulder_azimuth_degrees = wrapf(
		float(data.get("camera_shoulder_azimuth_degrees", DEFAULT_CAMERA_SHOULDER_AZIMUTH_DEGREES)),
		-180.0,
		180.0
	)
	camera_shoulder_distance = clampf(
		float(data.get("camera_shoulder_distance", DEFAULT_CAMERA_SHOULDER_DISTANCE)),
		4.0,
		12.0
	)
	if data.has("tutorial_flags") and data["tutorial_flags"] is Dictionary:
		for key in data["tutorial_flags"]:
			tutorial_flags[key] = data["tutorial_flags"][key]
	if data.has("monster_kill_counts") and data["monster_kill_counts"] is Dictionary:
		monster_kill_counts = data["monster_kill_counts"].duplicate(true)
	_migrate_character_attributes()
	_migrate_character_progress()
	_migrate_skill_loadout(skill_loadout)
	recalculate_party_stats()

func get_character_profile(character_id: String) -> Dictionary:
	if not character_profiles.has(character_id):
		return {}
	return character_profiles[character_id]

## Read-only view of a profile's combat loadout. Unlike skill_loadout, this does
## not depend on which character is currently active, so detail screens can show
## the correct four active slots for any saved profile. Legacy D/F values are
## ignored while resolving the runtime loadout.
func get_profile_skill_loadout(profile_id: String) -> Dictionary:
	var profile := get_character_profile(profile_id)
	var class_id := str(profile.get("class_id", FIGHTER_ID))
	var state: Dictionary = profile.get("state", {})
	var saved: Variant = state.get("skill_loadout", {})
	var saved_loadout: Dictionary = saved if saved is Dictionary else {}
	var state_characters: Dictionary = state.get("characters", {})
	var character_state: Dictionary = state_characters.get(class_id, {})
	var unlocked_slots: Dictionary = character_state.get("skill_slot_unlocks", {})
	return resolve_profile_loadout(class_id, saved_loadout, unlocked_slots)


## Kept as a compatibility shim for old UI/scripts. D/F slot purchases are no
## longer available now that the combat system has four active slots.
func buy_character_skill_slot(profile_id: String, slot: String) -> String:
	var key := str(slot).to_lower()
	if key in ["d", "f"]:
		return "D/F 스킬 슬롯은 더 이상 사용하지 않습니다."
	return "이 슬롯은 구매할 수 없습니다."
	var profile := get_character_profile(profile_id)
	if profile.is_empty():
		return "영웅 프로필을 찾을 수 없습니다."
	var class_id := str(profile.get("class_id", FIGHTER_ID))
	var defaults: Dictionary = CHARACTER_SKILL_DATABASE.get_default_loadout(class_id)
	var skill_id := str(defaults.get(key, ""))
	if skill_id.is_empty():
		return "이 영웅에게 등록된 스킬이 없습니다."
	var state: Dictionary = profile.get("state", {})
	var state_characters: Dictionary = state.get("characters", {})
	var character_state: Dictionary = state_characters.get(class_id, {})
	if character_state.is_empty():
		return "영웅 성장 데이터를 찾을 수 없습니다."
	var unlocks: Dictionary = character_state.get("skill_slot_unlocks", {})
	if (not not (unlocks.get(key, false))):
		return ""
	if player_gems < CHARACTER_SKILL_SLOT_PRICE:
		return "다이아가 부족합니다. (필요: %d 💎)" % CHARACTER_SKILL_SLOT_PRICE

	var previous_gems := player_gems
	player_gems -= CHARACTER_SKILL_SLOT_PRICE
	var previous_unlocks: Dictionary = unlocks.duplicate(true)

	# Keep the selected profile's serialized state independent from the active
	# runtime snapshot. If it is active, update both so the new skill is usable
	# immediately in the next screen.
	unlocks[key] = true
	character_state["skill_slot_unlocks"] = unlocks
	state_characters[class_id] = character_state
	state["characters"] = state_characters
	var profile_loadout_variant: Variant = state.get("skill_loadout", {})
	var profile_loadout: Dictionary = profile_loadout_variant if profile_loadout_variant is Dictionary else {}
	var previous_profile_loadout: Dictionary = profile_loadout.duplicate(true)
	profile_loadout[key] = skill_id
	state["skill_loadout"] = profile_loadout
	profile["state"] = state
	if profile_id == active_character_id:
		if characters.has(class_id):
			characters[class_id]["skill_slot_unlocks"] = unlocks.duplicate(true)
		skill_loadout[key] = skill_id

	if not save_to_disk():
		player_gems = previous_gems
		unlocks = previous_unlocks
		character_state["skill_slot_unlocks"] = unlocks
		state_characters[class_id] = character_state
		state["characters"] = state_characters
		state["skill_loadout"] = previous_profile_loadout
		profile["state"] = state
		if profile_id == active_character_id and characters.has(class_id):
			characters[class_id]["skill_slot_unlocks"] = unlocks.duplicate(true)
			_migrate_skill_loadout(skill_loadout)
		return "구매 내용을 저장하지 못했습니다."
	currency_changed.emit(player_gold, player_gems)
	data_updated.emit()
	return ""

func get_profile_at_slot(slot_index: int) -> Dictionary:
	var character_id: Variant = character_slot_manager.get_slot(slot_index)
	if character_id == null:
		return {}
	return get_character_profile(str(character_id))

func get_character_slot_count() -> int:
	return character_slot_manager.get_slot_count()

func find_empty_character_slot() -> int:
	return character_slot_manager.find_empty_slot()

func get_profile_class_data(profile: Dictionary) -> Dictionary:
	var class_id := str(profile.get("class_id", FIGHTER_ID))
	if str(profile.get("id", "")) == active_character_id and characters.has(class_id):
		return characters[class_id]
	var state: Dictionary = profile.get("state", {})
	var state_characters: Dictionary = state.get("characters", {})
	if state_characters.has(class_id) and state_characters[class_id] is Dictionary:
		var saved_character: Dictionary = state_characters[class_id].duplicate(true)
		if class_id == "char01":
			_refresh_swordsman_identity(saved_character)
		return saved_character
	return characters.get(class_id, {})

func _refresh_swordsman_identity(character: Dictionary) -> void:
	var definition := CharacterRegistry.get_by_id("char01")
	if definition == null:
		return
	var current := definition.to_legacy_dictionary()
	for key in ["title", "role", "icon", "model_scene", "model_scale", "animation_profile",
		"animation_aliases", "signature_skill", "weapon_name", "weapon_scene", "weapon_bone_name",
		"weapon_mount_position", "weapon_mount_rotation_degrees", "weapon_mount_scale", "combat_style", "desc"]:
		character[key] = current[key]

func get_profile_stat_manager(profile: Dictionary) -> StatManager:
	var stats := StatManager.new()
	var class_id := str(profile.get("class_id", FIGHTER_ID))
	stats.setup_from_class(class_id, get_profile_class_data(profile))
	return stats

func get_class_template_data(class_id: String) -> Dictionary:
	var template_characters: Dictionary = _default_runtime_template.get("characters", {})
	if template_characters.has(class_id):
		return template_characters[class_id]
	return characters.get(class_id, {})

func get_class_template_stat_manager(class_id: String) -> StatManager:
	var stats := StatManager.new()
	stats.setup_from_class(class_id, get_class_template_data(class_id))
	return stats

func get_character_name_error(candidate: String, _ignored_character_id: String = "") -> String:
	var clean_name := candidate.strip_edges()
	if clean_name.is_empty():
		return "이름을 입력해 주세요."
	if clean_name.length() > CHARACTER_NAME_MAX_LENGTH:
		return "이름은 %d자 이하로 입력해 주세요." % CHARACTER_NAME_MAX_LENGTH
	var allowed_name := RegEx.new()
	if allowed_name.compile("^[\\p{L}\\p{N}_ -]+$") != OK or allowed_name.search(clean_name) == null:
		return "한글, 영문, 숫자, 공백, -, _ 문자만 사용할 수 있습니다."
	return ""

func get_character_class_error(class_id: String) -> String:
	if not characters.has(class_id) or not is_character_unlocked(class_id):
		return "선택할 수 없는 직업입니다."
	if not PlayerManager.has_model_definition(class_id):
		return "캐릭터 모델을 불러올 수 없습니다."
	if not CHARACTER_SKILL_DATABASE.has_skill_assignment(class_id):
		return "캐릭터 스킬을 불러올 수 없습니다."
	return ""


func is_character_unlocked(character_id: String) -> bool:
	var character := CharacterRegistry.get_by_id(character_id)
	if character == null:
		return false
	if _unlocked_characters.has(character.id):
		return (not not _unlocked_characters.get(character.id, false))
	return character.unlocked


func is_character_purchasable(character_id: String) -> bool:
	var character := CharacterRegistry.get_by_id(character_id)
	return character != null and not is_character_unlocked(character.id) and character.unlock_cost_gems > 0


func get_character_unlock_cost(character_id: String) -> int:
	var character := CharacterRegistry.get_by_id(character_id)
	if character == null or is_character_unlocked(character.id):
		return 0
	return maxi(0, character.unlock_cost_gems)


func get_character_purchase_error(character_id: String) -> String:
	var character := CharacterRegistry.get_by_id(character_id)
	if character == null:
		return "캐릭터를 찾을 수 없습니다."
	if is_character_unlocked(character.id):
		return "이미 보유한 캐릭터입니다."
	if character.unlock_cost_gems <= 0:
		return "구매할 수 없는 캐릭터입니다."
	if player_gems < character.unlock_cost_gems:
		return "다이아가 부족합니다. (필요: %d 💎)" % character.unlock_cost_gems
	return ""


func buy_character(character_id: String) -> String:
	var character := CharacterRegistry.get_by_id(character_id)
	if character == null:
		return "캐릭터를 찾을 수 없습니다."
	var blocked := get_character_purchase_error(character.id)
	if not blocked.is_empty():
		return blocked
	var previous_gems := player_gems
	var previous_unlocked := bool(_unlocked_characters.get(character.id, false))
	var previous_character_unlocked := false
	if characters.has(character.id):
		previous_character_unlocked = (not not characters[character.id].get("unlocked", false))

	player_gems -= character.unlock_cost_gems
	_unlocked_characters[character.id] = true
	if characters.has(character.id):
		characters[character.id]["unlocked"] = true

	if not save_to_disk():
		player_gems = previous_gems
		if previous_unlocked:
			_unlocked_characters[character.id] = true
		else:
			_unlocked_characters.erase(character.id)
		if characters.has(character.id):
			characters[character.id]["unlocked"] = previous_character_unlocked
		return "구매 내용을 저장하지 못했습니다."
	currency_changed.emit(player_gold, player_gems)
	data_updated.emit()
	return ""


func get_character_creation_error(slot_index: int, class_id: String) -> String:
	if slot_index < 0 or slot_index >= character_slot_manager.get_slot_count():
		return "캐릭터 슬롯을 다시 선택해 주세요."
	if character_slot_manager.get_slot(slot_index) != null:
		return "이미 사용 중인 캐릭터 슬롯입니다."
	return get_character_class_error(class_id)


func create_character_profile(slot_index: int, class_id: String, character_name: String = "") -> String:
	if _save_in_progress:
		return ""
	var creation_error := get_character_creation_error(slot_index, class_id)
	if not creation_error.is_empty():
		push_warning("캐릭터 생성 실패 (%s): %s" % [class_id, creation_error])
		return ""
	var clean_name := character_name.strip_edges()
	if clean_name.is_empty():
		var template := get_class_template_data(class_id)
		clean_name = str(template.get("name", template.get("role", "무도가")))
	_commit_active_profile()
	var previous_profile := get_character_profile(active_character_id)
	var previous_state: Dictionary = _serialize_runtime_state() if previous_profile.is_empty() else previous_profile["state"]
	var previous_active_id := active_character_id
	var previous_selected_id := last_selected_character_id
	var previous_playtime := _profile_playtime_accumulator
	var previous_hp := player_current_hp
	_apply_runtime_state(_default_runtime_template.duplicate(true))
	party_slots.assign([class_id])
	_set_character_skill_set(class_id)
	characters[class_id]["name"] = clean_name
	player_current_hp = get_max_player_hp()
	var character_id := _generate_character_id()
	var now := Time.get_datetime_string_from_system(false, true)
	var profile := {
		"id": character_id,
		"name": clean_name,
		"class_id": class_id,
		"created_at": now,
		"last_played_at": "아직 접속하지 않음",
		"play_time_seconds": 0,
		"last_location": "캐릭터 선택",
		"best_survival_time": 0.0,
		"best_survival_level": 1,
		"state": _serialize_runtime_state()
	}
	character_profiles[character_id] = profile
	active_character_id = character_id
	last_selected_character_id = character_id
	_profile_playtime_accumulator = 0.0
	character_slot_manager.set_slot(slot_index, character_id)
	if not save_to_disk():
		character_profiles.erase(character_id)
		active_character_id = previous_active_id
		last_selected_character_id = previous_selected_id
		_profile_playtime_accumulator = previous_playtime
		_apply_runtime_state(previous_state.duplicate(true))
		player_current_hp = previous_hp
		character_slot_manager.clear_slot(slot_index)
		return ""
	data_updated.emit()
	return character_id

func select_character_profile(character_id: String) -> bool:
	if not character_profiles.has(character_id):
		return false
	var previous_selected_id := last_selected_character_id
	last_selected_character_id = character_id
	if save_to_disk():
		return true
	last_selected_character_id = previous_selected_id
	return false

func activate_character_profile(character_id: String) -> bool:
	if not character_profiles.has(character_id):
		return false
	var profile_class_id := str(character_profiles[character_id].get("class_id", FIGHTER_ID))
	if not is_character_unlocked(profile_class_id):
		return false
	var shared_gold := player_gold
	var shared_gems := player_gems
	# Camera mode is a global play preference, not character state. Keep the
	# current title/settings selection when loading a profile so entering a
	# character cannot silently switch the battle camera back to an old value.
	var camera_settings := {
		"camera_view_mode": camera_view_mode,
		"screen_orientation_mode": screen_orientation_mode,
		"camera_elevation_degrees": camera_elevation_degrees,
		"camera_azimuth_degrees": camera_azimuth_degrees,
		"camera_distance": camera_distance,
		"camera_shoulder_elevation_degrees": camera_shoulder_elevation_degrees,
		"camera_shoulder_azimuth_degrees": camera_shoulder_azimuth_degrees,
		"camera_shoulder_distance": camera_shoulder_distance,
	}
	if not active_character_id.is_empty() and active_character_id != character_id:
		_commit_active_profile()
	var profile: Dictionary = character_profiles[character_id]
	var state: Dictionary = profile.get("state", {})
	if state.is_empty():
		return false
	var saved_skill_loadout: Variant = state.get("skill_loadout", {})
	var saved_loadout: Dictionary = saved_skill_loadout if saved_skill_loadout is Dictionary else {}
	_apply_runtime_state(state.duplicate(true))
	camera_view_mode = str(camera_settings["camera_view_mode"])
	if camera_view_mode != "shoulder":
		camera_view_mode = "quarter"
	screen_orientation_mode = str(camera_settings.get("screen_orientation_mode", screen_orientation_mode))
	if screen_orientation_mode != "landscape":
		screen_orientation_mode = "portrait"
	camera_elevation_degrees = float(camera_settings["camera_elevation_degrees"])
	camera_azimuth_degrees = float(camera_settings["camera_azimuth_degrees"])
	camera_distance = float(camera_settings["camera_distance"])
	camera_shoulder_elevation_degrees = float(camera_settings["camera_shoulder_elevation_degrees"])
	camera_shoulder_azimuth_degrees = float(camera_settings["camera_shoulder_azimuth_degrees"])
	camera_shoulder_distance = float(camera_settings["camera_shoulder_distance"])
	player_gold = shared_gold
	player_gems = shared_gems
	var class_id := str(profile.get("class_id", FIGHTER_ID))
	party_slots.assign([class_id])
	_set_character_skill_set(class_id)
	var active_character: Dictionary = characters.get(class_id, {})
	var unlocked_slots: Dictionary = active_character.get("skill_slot_unlocks", {})
	skill_loadout = resolve_profile_loadout(class_id, saved_loadout, unlocked_slots)
	active_character_id = character_id
	last_selected_character_id = character_id
	profile["last_played_at"] = Time.get_datetime_string_from_system(false, true)
	profile["last_location"] = "캐릭터 선택"
	_profile_playtime_accumulator = 0.0
	player_current_hp = get_max_player_hp()
	recalculate_party_stats()
	data_updated.emit()
	party_updated.emit()
	save_to_disk()
	return true


func ensure_fixed_character_profiles() -> bool:
	var changed := false
	for character in CharacterRegistry.all():
		var fixed_id := character.id
		if character_profiles.has(fixed_id):
			var existing: Dictionary = character_profiles[fixed_id]
			if str(existing.get("class_id", "")) != fixed_id:
				existing["class_id"] = fixed_id
				changed = true
			continue
		var source_id := ""
		for profile_id in character_profiles:
			var candidate: Variant = character_profiles[profile_id]
			if candidate is Dictionary and str(candidate.get("class_id", "")) == fixed_id:
				source_id = str(profile_id)
				break
		if source_id.is_empty():
			var new_state: Dictionary = _default_runtime_template.duplicate(true)
			var state_characters: Dictionary = new_state.get("characters", {})
			var character_state: Dictionary = characters.get(fixed_id, {}).duplicate(true)
			if character_state.is_empty():
				character_state = character.to_legacy_dictionary()
			character_state["id"] = fixed_id
			character_state["name"] = str(character_state.get("name", character.display_name))
			state_characters[fixed_id] = character_state
			new_state["characters"] = state_characters
			new_state["party_slots"] = [fixed_id]
			var new_profile := {
				"id": fixed_id,
				"name": str(character_state.get("name", character.display_name)),
				"class_id": fixed_id,
				"created_at": Time.get_datetime_string_from_system(false, true),
				"last_played_at": "",
				"last_location": "영웅 선택",
				"play_time_seconds": 0,
				"state": new_state
			}
			character_profiles[fixed_id] = new_profile
			changed = true
			continue
		var fixed_profile: Dictionary = character_profiles[source_id].duplicate(true)
		fixed_profile["id"] = fixed_id
		fixed_profile["class_id"] = fixed_id
		var template: Dictionary = characters.get(fixed_id, {})
		fixed_profile["name"] = str(template.get("name", character.role))
		character_profiles[fixed_id] = fixed_profile
		changed = true
	for field_name in ["last_selected_character_id", "active_character_id"]:
		var current_id := str(get(field_name))
		if current_id.is_empty() or CharacterRegistry.has(current_id):
			continue
		var legacy_profile: Variant = character_profiles.get(current_id)
		if legacy_profile is Dictionary:
			var legacy_class_id := str(legacy_profile.get("class_id", ""))
			if CharacterRegistry.has(legacy_class_id) and character_profiles.has(legacy_class_id):
				set(field_name, legacy_class_id)
				changed = true
	if not last_selected_character_id.is_empty():
		var selected_profile: Variant = character_profiles.get(last_selected_character_id)
		if not (selected_profile is Dictionary) or not CharacterRegistry.has(str(selected_profile.get("class_id", ""))):
			last_selected_character_id = ""
	if last_selected_character_id.is_empty() and not CharacterRegistry.all().is_empty():
		last_selected_character_id = CharacterRegistry.all()[0].id
		changed = true
	if active_character_id.is_empty() and character_profiles.has(last_selected_character_id):
		active_character_id = last_selected_character_id
		changed = true
	return changed

func delete_character_profile(character_id: String) -> bool:
	if not character_profiles.has(character_id):
		return false
	character_slot_manager.remove_character(character_id)
	character_profiles.erase(character_id)
	if active_character_id == character_id:
		active_character_id = ""
		_profile_playtime_accumulator = 0.0
		_apply_runtime_state(_default_runtime_template.duplicate(true))
	if last_selected_character_id == character_id:
		last_selected_character_id = _get_first_slotted_character_id()
	data_updated.emit()
	return save_to_disk()

func _generate_character_id() -> String:
	var character_id := "character_%d_%06d" % [int(Time.get_unix_time_from_system()), randi_range(0, 999999)]
	while character_profiles.has(character_id):
		character_id = "character_%d_%06d" % [int(Time.get_unix_time_from_system()), randi_range(0, 999999)]
	return character_id

func _get_first_slotted_character_id() -> String:
	for slot_value in character_slot_manager.slots:
		if slot_value != null and character_profiles.has(str(slot_value)):
			return str(slot_value)
	return ""

func _commit_active_profile():
	if active_character_id.is_empty() or not character_profiles.has(active_character_id):
		return
	var profile: Dictionary = character_profiles[active_character_id]
	var class_id := str(profile.get("class_id", get_leader_id()))
	if characters.has(class_id):
		profile["name"] = str(characters[class_id].get("name", profile.get("name", "")))
	profile["state"] = _serialize_runtime_state()
	var manager := get_node_or_null("/root/GameManager")
	if manager != null:
		match int(manager.get("current_location")):
			GameManager.Location.BATTLE:
				profile["last_location"] = "전투"

func save_to_disk() -> bool:
	if _save_in_progress:
		return false
	_save_in_progress = true
	save_status_changed.emit("saving")
	if _refresh_account_economy(_now_unix()):
		play_coin_wallet_changed.emit()
	_commit_active_profile()
	var profile := get_character_profile(active_character_id)
	var save_dict: Dictionary = _serialize_runtime_state() if profile.is_empty() else profile["state"].duplicate()
	save_dict["schema_version"] = SAVE_SCHEMA_VERSION
	save_dict["character_profiles"] = character_profiles
	save_dict["last_selected_character_id"] = last_selected_character_id
	save_dict["character_unlocks"] = _unlocked_characters
	save_dict["skill_shop"] = {"coins": skill_coins, "owned_motions": _owned_skill_motions}
	save_dict["account_economy"] = {
		"player_gold": player_gold,
		"player_gems": player_gems,
		"play_coins": play_coins,
		"play_coin_last_regen_at": play_coin_last_regen_at,
		"rewarded_ad_day_key": rewarded_ad_day_key,
		"rewarded_ad_views_today": rewarded_ad_views_today,
		"character_ad_day_key": character_ad_day_key,
		"character_ad_views_today": character_ad_views_today,
		"currency_migration_version": currency_migration_version,
		"pending_battle_entry_id": pending_battle_entry_id,
		"daily_login_last_claim_day": daily_login_last_claim_day,
		"daily_login_last_claim_at": daily_login_last_claim_at
	}
	save_dict["saved_at"] = Time.get_datetime_string_from_system(false, true)
	var error := _write_save(JSON.stringify(save_dict))
	_save_in_progress = false
	if error != OK:
		push_error("Could not save game data: %s" % error_string(error))
		save_status_changed.emit("failed")
		return false
	_primary_save_valid = true
	_character_unlock_migration_pending = false
	save_status_changed.emit("saved")
	return true


func _write_save(json_str: String) -> Error:
	var directory := DirAccess.open("user://")
	if directory == null:
		return DirAccess.get_open_error()
	var file := FileAccess.open(SAVE_TEMP_PATH, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var written := file.store_string(json_str)
	file.flush()
	var error := file.get_error()
	file.close()
	if not written and error == OK:
		error = ERR_FILE_CANT_WRITE

	var primary_name := SAVE_FILE_PATH.get_file()
	# Keep a recovered backup intact until there is a valid primary again.
	if error == OK and _primary_save_valid and directory.file_exists(primary_name):
		error = directory.copy(SAVE_FILE_PATH, SAVE_BACKUP_TEMP_PATH)
		if error == OK:
			error = directory.rename(SAVE_BACKUP_TEMP_PATH.get_file(), SAVE_BACKUP_PATH.get_file())
	if error == OK:
		error = directory.rename(SAVE_TEMP_PATH.get_file(), primary_name)
	return error

func _load_account_economy(save_data: Dictionary, schema_version: int) -> bool:
	var now_unix := _now_unix()
	var changed := schema_version < SAVE_SCHEMA_VERSION
	var saved_economy: Variant = save_data.get("account_economy", {})
	if save_data.has("account_economy") and saved_economy is Dictionary:
		player_gold = maxi(0, int(saved_economy.get("player_gold", player_gold)))
		player_gems = maxi(0, int(saved_economy.get("player_gems", player_gems)))
		play_coins = int(saved_economy.get("play_coins", 0))
		play_coin_last_regen_at = int(saved_economy.get("play_coin_last_regen_at", now_unix))
		rewarded_ad_day_key = str(saved_economy.get("rewarded_ad_day_key", ""))
		rewarded_ad_views_today = int(saved_economy.get("rewarded_ad_views_today", 0))
		character_ad_day_key = str(saved_economy.get("character_ad_day_key", _get_kst_day_key(now_unix)))
		character_ad_views_today = int(saved_economy.get("character_ad_views_today", 0))
		currency_migration_version = int(saved_economy.get("currency_migration_version", 0))
		pending_battle_entry_id = str(saved_economy.get("pending_battle_entry_id", ""))
		daily_login_last_claim_day = str(saved_economy.get("daily_login_last_claim_day", ""))
		daily_login_last_claim_at = int(saved_economy.get("daily_login_last_claim_at", 0))
	elif schema_version < SAVE_SCHEMA_VERSION:
		play_coins = PLAY_COIN_CAP
		play_coin_last_regen_at = now_unix
		rewarded_ad_day_key = _get_kst_day_key(now_unix)
		rewarded_ad_views_today = 0
		character_ad_day_key = rewarded_ad_day_key
		character_ad_views_today = 0
		currency_migration_version = 0
		pending_battle_entry_id = ""
		daily_login_last_claim_day = ""
		daily_login_last_claim_at = 0
	else:
		push_error("Save is missing account economy data; initializing the wallet without a migration grant.")
		play_coins = 0
		play_coin_last_regen_at = now_unix
		rewarded_ad_day_key = _get_kst_day_key(now_unix)
		rewarded_ad_views_today = 0
		character_ad_day_key = rewarded_ad_day_key
		character_ad_views_today = 0
		currency_migration_version = 0
		pending_battle_entry_id = ""
		daily_login_last_claim_day = ""
		daily_login_last_claim_at = 0
		changed = true

	if currency_migration_version < CURRENCY_MIGRATION_VERSION:
		player_gems += skill_coins
		skill_coins = 0
		currency_migration_version = CURRENCY_MIGRATION_VERSION
		changed = true

	_pending_rewarded_ad_requests.clear()
	_pending_rewarded_ad_contexts.clear()
	_processed_rewarded_ad_requests.clear()
	if not pending_battle_entry_id.is_empty():
		play_coins = mini(PLAY_COIN_CAP, play_coins + 1)
		pending_battle_entry_id = ""
		changed = true
	if _refresh_account_economy(now_unix):
		changed = true
	play_coin_wallet_changed.emit()
	currency_changed.emit(player_gold, player_gems)
	return changed

func load_from_disk() -> bool:
	var save_data := _read_save_dictionary(SAVE_FILE_PATH) if FileAccess.file_exists(SAVE_FILE_PATH) else {}
	_primary_save_valid = not save_data.is_empty()
	if save_data.is_empty() and FileAccess.file_exists(SAVE_BACKUP_PATH):
		push_warning("Primary save is invalid. Checking the backup for the current schema.")
		save_data = _read_save_dictionary(SAVE_BACKUP_PATH)
	if save_data.is_empty():
		return false
	# Version 4 intentionally starts the new one-account/multi-character model.
	# Older slot-based saves are not migrated or restored by design.
	var loaded_schema_version := int(save_data.get("schema_version", 0))
	if loaded_schema_version < MIN_SUPPORTED_SAVE_SCHEMA_VERSION:
		push_warning("이전 슬롯 저장 데이터는 새 계정 캐릭터 구조에서 사용하지 않습니다. 새 저장을 시작합니다.")
		_primary_save_valid = false
		return false

	var shop_state: Variant = save_data.get("skill_shop", {})
	skill_coins = maxi(0, int(shop_state.get("coins", 0))) if shop_state is Dictionary else 0
	var owned: Variant = shop_state.get("owned_motions", {}) if shop_state is Dictionary else {}
	_owned_skill_motions = owned.duplicate() if owned is Dictionary else {}
	var saved_unlocks: Variant = save_data.get("character_unlocks", null)
	if saved_unlocks is Dictionary:
		_unlocked_characters = saved_unlocks.duplicate()
		_character_unlock_migration_pending = false
	else:
		# Saves created before the character shop existed let every registered
		# character be used. Preserve that access for current saves; new games
		# and resets start from CharacterData.unlocked instead.
		_unlocked_characters.clear()
		_character_unlock_migration_pending = true

	character_profiles.clear()
	if loaded_schema_version >= 2 and save_data.get("character_profiles", {}) is Dictionary:
		character_profiles = save_data.get("character_profiles", {}).duplicate(true)
		for profile_id in character_profiles:
			var profile: Dictionary = character_profiles[profile_id]
			var profile_state_value: Variant = profile.get("state", {})
			if profile_state_value is Dictionary:
				var profile_state: Dictionary = profile_state_value
				profile_state.erase("inventory")
				profile_state.erase("equipped_gear")
				var saved_result_value: Variant = profile_state.get("last_battle_result", {})
				if saved_result_value is Dictionary:
					saved_result_value.erase("items_earned")
					saved_result_value.erase("earned_items")
				profile["state"] = profile_state
			var class_id := str(profile.get("class_id", FIGHTER_ID))
			if not characters.has(class_id):
				var state: Dictionary = profile.get("state", {}).duplicate(true)
				_migrate_to_fighter(state, class_id, str(profile.get("name", "무도가")))
				profile["state"] = state
				profile["class_id"] = FIGHTER_ID
			last_selected_character_id = str(save_data.get("last_selected_character_id", ""))
		if not character_profiles.has(last_selected_character_id):
			last_selected_character_id = _get_first_slotted_character_id()
		if not last_selected_character_id.is_empty():
			active_character_id = last_selected_character_id
			var profile: Dictionary = character_profiles[active_character_id]
			_apply_runtime_state(profile.get("state", save_data).duplicate(true))
		else:
			active_character_id = ""
			_apply_runtime_state(_default_runtime_template.duplicate(true))
	else:
		# Version 1 stored one global hero. Preserve it as the first v2 profile.
		var old_party: Array = save_data.get("party_slots", [])
		var old_index := clampi(int(save_data.get("leader_index", 0)), 0, maxi(0, old_party.size() - 1))
		var old_class := "warrior" if old_party.is_empty() else str(old_party[old_index])
		var old_hero: Dictionary = save_data.get("characters", {}).get(old_class, {})
		_migrate_to_fighter(save_data, old_class, str(old_hero.get("name", "무도가")))
		_apply_runtime_state(save_data)
		var legacy_class_id := get_leader_id()
		if not characters.has(legacy_class_id):
			legacy_class_id = FIGHTER_ID
		var legacy_name := str(characters[legacy_class_id].get("name", DEFAULT_CHARACTER_NAMES[legacy_class_id]))
		var legacy_id := _generate_character_id()
		var legacy_time := Time.get_datetime_string_from_system(false, true)
		character_profiles[legacy_id] = {
			"id": legacy_id,
			"name": legacy_name,
			"class_id": legacy_class_id,
			"created_at": legacy_time,
			"last_played_at": legacy_time,
			"play_time_seconds": 0,
			"last_location": "캐릭터 선택",
			"best_survival_time": 0.0,
			"best_survival_level": 1,
			"state": save_data.duplicate(true)
		}
		character_slot_manager.initialize()
		character_slot_manager.set_slot(0, legacy_id)
		active_character_id = legacy_id
		last_selected_character_id = legacy_id
	_economy_migration_pending = _load_account_economy(save_data, loaded_schema_version)
	_migrate_character_unlocks()
	return true


func _migrate_character_unlocks() -> void:
	if not _character_unlock_migration_pending:
		return
	# During load the active runtime state has already been applied and every
	# profile is available. Treat any character that the old save marked as
	# unlocked as permanently owned by this account.
	for character_id in characters:
		if characters[character_id] is Dictionary and characters[character_id].get("unlocked", false):
			_unlocked_characters[str(character_id)] = true
	for profile_value in character_profiles.values():
		if not profile_value is Dictionary:
			continue
		var state_value: Variant = profile_value.get("state", {})
		if not state_value is Dictionary:
			continue
		var state_characters_value: Variant = state_value.get("characters", {})
		if not state_characters_value is Dictionary:
			continue
		for character_id in state_characters_value:
			var saved_character: Variant = state_characters_value[character_id]
			if saved_character is Dictionary and saved_character.get("unlocked", false):
				_unlocked_characters[str(character_id)] = true

func _migrate_to_fighter(state: Dictionary, old_class: String, saved_name: String):
	var old_hero: Dictionary = state.get("characters", {}).get(old_class, {})
	var hero: Dictionary = _default_runtime_template.characters[FIGHTER_ID].duplicate(true)
	hero.name = saved_name
	hero.stat_points = int(old_hero.get("stat_points", 0))
	hero.stat_points_spent = int(old_hero.get("stat_points_spent", 0))
	if not (not not (old_hero.get("growth_migration_v2", false))):
		hero.stat_points += maxi(0, int(old_hero.get("level", 1)) - 1)
	var old_base: Dictionary = StatManager.LEGACY_STATS.get(old_class, StatManager.FIGHTER_STATS)
	var invested: Dictionary = old_hero.get("attributes", {})
	for stat in StatManager.STAT_KEYS:
		hero.attributes[stat] = int(StatManager.FIGHTER_STATS[stat]) + maxi(0, int(invested.get(stat, old_base[stat])) - int(old_base[stat]))
	state["characters"] = {FIGHTER_ID: hero}
	state["class_id"] = FIGHTER_ID
	state.erase("party_slots")
	state.erase("leader_index")
	state.erase("inventory")
	state.erase("equipped_gear")
	var saved_result_value: Variant = state.get("last_battle_result", {})
	if saved_result_value is Dictionary:
		saved_result_value.erase("items_earned")
		saved_result_value.erase("earned_items")

func _read_save_dictionary(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		push_error("Could not open save file '%s' (error %d)." % [path, FileAccess.get_open_error()])
		return {}
	var json_str := file.get_as_text()
	file.close()
	var json := JSON.new()
	var error := json.parse(json_str)
	if error != OK:
		push_error("Could not parse '%s' at line %d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return {}
	return json.data if json.data is Dictionary else {}

func _sanitize_character_slots():
	var assigned: Dictionary = {}
	for i in range(character_slot_manager.get_slot_count()):
		var value: Variant = character_slot_manager.get_slot(i)
		if value == null:
			continue
		var character_id := str(value)
		if not character_profiles.has(character_id) or assigned.has(character_id):
			character_slot_manager.clear_slot(i)
		else:
			assigned[character_id] = true
	for character_id in character_profiles:
		if assigned.has(character_id):
			continue
		var empty_slot := character_slot_manager.find_empty_slot()
		if empty_slot >= 0:
			character_slot_manager.set_slot(empty_slot, str(character_id))
			assigned[character_id] = true

func has_save_data() -> bool:
	return not character_profiles.is_empty()

func reset_save() -> bool:
	player_level = 1
	player_current_xp = 0
	player_xp_to_next = get_survival_xp_to_next_level(player_level)
	player_gold = 1500
	player_gems = 100
	play_coins = PLAY_COIN_CAP
	play_coin_last_regen_at = _now_unix()
	rewarded_ad_day_key = _get_kst_day_key(play_coin_last_regen_at)
	rewarded_ad_views_today = 0
	character_ad_day_key = rewarded_ad_day_key
	character_ad_views_today = 0
	currency_migration_version = CURRENCY_MIGRATION_VERSION
	pending_battle_entry_id = ""
	daily_login_last_claim_day = ""
	daily_login_last_claim_at = 0
	_pending_rewarded_ad_requests.clear()
	_pending_rewarded_ad_contexts.clear()
	_processed_rewarded_ad_requests.clear()
	last_character_ad_result.clear()
	player_current_hp = 100.0
	attack_damage_mult = 1.0
	attack_speed_mult = 1.0
	move_speed_mult = 1.0
	max_hp_bonus = 0.0
	survival_bonuses.clear()
	_intro_xp_magnet_range = 0.0
	survival_card_counts.clear()
	survival_kills = 0
	xp_magnet_range_changed.emit(0.0)
	battle_damage_by_source.clear()
	run_hero_stats_before.clear()
	run_hero_skills_before.clear()
	skill_coins = 0
	_owned_skill_motions.clear()
	party_slots.assign([FIGHTER_ID])
	leader_index = 0
	_set_character_skill_set(get_leader_id())
	skill_loadout = CHARACTER_SKILL_DATABASE.get_starting_loadout(get_leader_id())
	_unlocked_characters.clear()
	_character_unlock_migration_pending = false
	for char_id in characters:
		var registered_character := CharacterRegistry.get_by_id(str(char_id))
		characters[char_id]["unlocked"] = registered_character.unlocked if registered_character != null else true
		characters[char_id]["level"] = 1
		characters[char_id].merge(DEFAULT_CHARACTER_STATS.get(char_id, {}), true)
		characters[char_id]["name"] = DEFAULT_CHARACTER_NAMES.get(char_id, characters[char_id].get("name", str(char_id)))
		characters[char_id]["attributes"] = StatManager.get_default_stats(str(char_id), characters[char_id])
		characters[char_id]["growth_level"] = 0
		characters[char_id]["character_xp"] = 0
		characters[char_id]["character_xp_to_next"] = maxi(1, int(EXPERIENCE_PURCHASE_CONFIG.base_xp_to_next))
		characters[char_id]["character_progress_v1"] = true
		characters[char_id]["stat_points"] = 0
		characters[char_id]["stat_points_spent"] = 0
		characters[char_id]["skill_slot_unlocks"] = {}
		characters[char_id]["growth_migration_v2"] = true
	for quest in quests:
		quest["current"] = 0
		quest["claimed"] = false
	for stage_id in stages:
		stages[stage_id]["cleared"] = false
		stages[stage_id]["first_clear_rewarded"] = false
	current_selected_stage_id = SINGLE_STAGE_ID
	input_mode = "auto"
	camera_view_mode = "quarter"
	screen_orientation_mode = "portrait"
	camera_elevation_degrees = DEFAULT_CAMERA_ELEVATION_DEGREES
	camera_azimuth_degrees = DEFAULT_CAMERA_AZIMUTH_DEGREES
	camera_distance = DEFAULT_CAMERA_DISTANCE
	camera_shoulder_elevation_degrees = DEFAULT_CAMERA_SHOULDER_ELEVATION_DEGREES
	camera_shoulder_azimuth_degrees = DEFAULT_CAMERA_SHOULDER_AZIMUTH_DEGREES
	camera_shoulder_distance = DEFAULT_CAMERA_SHOULDER_DISTANCE
	tutorial_flags = {
		"seen_character": false,
		"seen_party": false,
			"seen_skill": false,
		"battle_prep": false,
		"first_xp": false,
		"first_shrine": false,
		"first_card": false,
		"first_elite": false,
		"first_boss": false,
		"first_battle_done": false,
		"post_battle_pending": false
	}
	monster_kill_counts = {}
	last_battle_result = {
		"won": false,
		"time": 0.0,
		"kills": 0,
		"survival_level": 1,
		"survival_level_before": 1,
		"hero_stats_before": {},
		"hero_stats_after": {},
		"hero_skills_before": {},
		"hero_skills_after": {},
		"gold_earned": 0,
		"hero_id": FIGHTER_ID,
		"hero_xp_earned": 0,
		"hero_level_before": 1,
		"hero_xp_before": 0,
		"hero_xp_to_next_before": EXPERIENCE_PURCHASE_CONFIG.base_xp_to_next,
		"hero_level_after": 1,
		"hero_xp_after": 0,
		"hero_xp_to_next_after": EXPERIENCE_PURCHASE_CONFIG.base_xp_to_next,
		"hero_level_ups": 0,
		"cards_earned": []
	}
	character_profiles.clear()
	active_character_id = ""
	last_selected_character_id = ""
	_profile_playtime_accumulator = 0.0
	character_slot_manager.initialize()
	recalculate_party_stats()
	player_current_hp = get_max_player_hp()
	var profile_id := FIGHTER_ID
	var profile_now := Time.get_datetime_string_from_system(false, true)
	character_profiles[profile_id] = {
		"id": profile_id,
		"name": DEFAULT_CHARACTER_NAMES.get(profile_id, characters[profile_id].get("name", profile_id)),
		"class_id": profile_id,
		"created_at": profile_now,
		"last_played_at": "아직 접속하지 않음",
		"play_time_seconds": 0,
		"last_location": "영웅 선택",
		"best_survival_time": 0.0,
		"best_survival_level": 1,
		"state": _serialize_runtime_state(),
	}
	active_character_id = profile_id
	last_selected_character_id = profile_id
	character_slot_manager.set_slot(0, profile_id)
	# Recreate the same fixed-profile roster used on a fresh install so every
	# registered character remains selectable after a reset.
	ensure_fixed_character_profiles()
	data_updated.emit()
	currency_changed.emit(player_gold, player_gems)
	party_updated.emit()
	return save_to_disk()
