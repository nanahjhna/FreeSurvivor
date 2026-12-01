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

const SAVE_FILE_PATH = "user://freesurvivor_save.json"
const SAVE_TEMP_PATH = "user://freesurvivor_save.tmp"
const SAVE_BACKUP_PATH = "user://freesurvivor_save.backup.json"
const SAVE_BACKUP_TEMP_PATH = "user://freesurvivor_save.backup.tmp"
const SAVE_SCHEMA_VERSION = 5
const MIN_SUPPORTED_SAVE_SCHEMA_VERSION = 4
const SKILL_LOADOUT_VERSION = 2
const DEFAULT_CAMERA_SHOULDER_ELEVATION_DEGREES := 28.0
const DEFAULT_CAMERA_SHOULDER_AZIMUTH_DEGREES := 0.0
const DEFAULT_CAMERA_SHOULDER_DISTANCE := 4.6
const FIGHTER_ID := "char01"
const PLAY_COIN_CAP := 12
const PLAY_COIN_REGEN_SECONDS := 1800
const REWARDED_AD_DAILY_LIMIT := 5
const REWARDED_AD_COIN_REWARD := 1
const REWARDED_AD_GEM_REWARD := 5
const CURRENCY_MIGRATION_VERSION := 1
const KST_UTC_OFFSET_SECONDS := 9 * 60 * 60
const CHARACTER_SKILL_DATABASE = preload("res://scripts/character_skill_database.gd")
const CHARACTER_NAME_MAX_LENGTH = 20
const DEFAULT_INVENTORY: Array[Dictionary] = [
	{
		"id": "wpn_handwraps", "type": "weapon", "name": "수련용 권갑", "grade": "N",
		"atk": 8, "def": 0, "hp": 0, "spd": 0.0, "icon": "🥊",
		"desc": "손목과 주먹을 보호하는 수련용 권갑."
	},
	{
		"id": "wpn_iron_sword", "type": "weapon", "name": "철제 장검", "grade": "N",
		"atk": 8, "def": 0, "hp": 0, "spd": 0.0, "icon": "🗡️",
		"desc": "기본적인 단단한 쇠 검."
	},
	{
		"id": "arm_leather", "type": "armor", "name": "가죽 갑옷", "grade": "N",
		"atk": 0, "def": 6, "hp": 25, "spd": 0.1, "icon": "🥋",
		"desc": "가볍고 질긴 기본 가죽 갑옷."
	},
	{
		"id": "boots_leather", "type": "boots", "name": "가죽 장화", "grade": "N",
		"atk": 0, "def": 1, "hp": 8, "spd": 0.35, "icon": "🥾",
		"desc": "발걸음을 가볍게 해 주는 기본 가죽 장화."
	},
	{
		"id": "mat_stone", "type": "material", "name": "장비 강화석", "count": 15,
		"icon": "💎", "desc": "캐릭터 및 장비를 성장시킬 때 쓰이는 마법 원석."
	}
]
const DEFAULT_EQUIPPED_GEAR := {
	"char01": {"weapon": null, "armor": null, "accessory": null, "boots": "boots_leather"},
	"char02": {"weapon": "wpn_iron_sword", "armor": "arm_leather", "accessory": null, "boots": "boots_leather"}
}
const EQUIPMENT_SLOTS := ["weapon", "armor", "accessory", "boots"]
const DEFAULT_CHARACTER_STATS := {
	"char01": {"base_hp": 105.0, "base_atk": 18.0, "base_def": 7.0},
	"char02": {"base_hp": 120.0, "base_atk": 20.0, "base_def": 10.0}
}
const DEFAULT_CHARACTER_NAMES := {"fighter": "무도가", "fighter_2d": "화염권객", "char01": "검사", "char02": "마법사"}
const EXPERIENCE_PURCHASE_CONFIG := {
	"base_cost": 800,
	"growth_rate": 1.25,
	"xp_per_purchase": 25,
	"base_xp_to_next": 100,
	"xp_growth_rate": 1.2
}

# -------------------------------------------------------------
# SHOP CATALOG & BESTIARY
# -------------------------------------------------------------

const SKILL_SHOP_SOURCE := "res://assets/rig/exported-model.glb"
const SKILL_MOTION_PRICE := 100
const SKILL_SHOP_MOTIONS := preload("res://data/skill_shop_motions.gd").MOTIONS
const CHARACTER_ANIMATION_SOURCE := preload("res://scripts/character_animation_source.gd")

const BOSS_EQUIPMENT_CATALOG: Dictionary = {
	"wpn_iron_sword": {
		"id": "wpn_iron_sword", "type": "weapon", "name": "철제 장검", "grade": "N",
		"atk": 8, "def": 0, "hp": 0, "spd": 0.0, "icon": "🗡️", "desc": "기본적인 단단한 쇠 검."
	},
	"wpn_flame_blade": {
		"id": "wpn_flame_blade", "type": "weapon", "name": "작열의 검", "grade": "SR",
		"atk": 25, "def": 0, "hp": 30, "spd": 0.2, "icon": "🔥", "desc": "화염의 기운이 깃든 명검."
	},
	"arm_plate": {
		"id": "arm_plate", "type": "armor", "name": "기사단 판금 갑옷", "grade": "SSR",
		"atk": 5, "def": 22, "hp": 100, "spd": -0.2, "icon": "🛡️", "desc": "왕실 수호 기사단의 견고한 갑옷."
	},
	"acc_ring_speed": {
		"id": "acc_ring_speed", "type": "accessory", "name": "바람의 반지", "grade": "R",
		"atk": 4, "def": 2, "hp": 10, "spd": 0.6, "icon": "💍", "desc": "착용자의 발걸음을 가볍게 합니다."
	},
	"boots_windstep": {
		"id": "boots_windstep", "type": "boots", "name": "질풍의 장화", "grade": "R",
		"atk": 0, "def": 3, "hp": 20, "spd": 0.9, "icon": "🥾", "desc": "바람의 힘이 깃들어 이동 속도를 높이는 장화."
	}
}

# 장비는 보스 처치에서만 획득한다. 스테이지별 보상 장비를 명시해
# 일반 몬스터·상점·스테이지 클리어 보상에서는 장비가 나오지 않게 한다.
const BOSS_EQUIPMENT_BY_STAGE: Dictionary = {
	"stage_1": ["wpn_iron_sword"],
	"stage_2": ["wpn_flame_blade"],
	"stage_3": ["arm_plate", "acc_ring_speed"]
}

const MONSTER_BESTIARY: Dictionary = {
	"infected": {
		"name": "감염자", "icon": "🧟", "grade": "일반",
		"desc": "스테이지에 무리를 지어 나타나는 감염자."
	},
	"infected_boss": {
		"name": "거대 감염자", "icon": "🧟", "grade": "보스",
		"desc": "전투 중 일정 시간이 지나면 나타나는 거대한 감염자."
	}
}

# --- Survival run state (never persisted as permanent growth) ---
var player_level: int = 1
var player_current_xp: int = 0
var player_xp_to_next: int = 10
var player_gold: int = 1500
var player_gems: int = 100
var play_coins: int = PLAY_COIN_CAP
var play_coin_last_regen_at: int = 0
var rewarded_ad_day_key: String = ""
var rewarded_ad_views_today: int = 0
var currency_migration_version: int = CURRENCY_MIGRATION_VERSION
var pending_battle_entry_id: String = ""
var skill_coins: int = 0
var _owned_skill_motions: Dictionary = {}
var _skill_shop_clips := PackedStringArray()
var _built_in_motions: Dictionary = {}
var _starting_combat_skills: Dictionary = {}
var _shop_combat_skills: Dictionary = {}
var player_growth_currency: int = 0
var player_current_hp: float = 100.0
var survival_bonuses: Dictionary = {}
var survival_card_counts: Dictionary = {}
var survival_kills: int = 0
var battle_damage_by_source: Dictionary = {}

# --- UI / Tutorial / Meta state ---
var input_mode: String = "auto" # auto, pc, mobile
var camera_view_mode: String = "quarter"
var camera_elevation_degrees: float = 35.0
var camera_azimuth_degrees: float = 0.0
var camera_distance: float = 18.0
var camera_shoulder_elevation_degrees: float = DEFAULT_CAMERA_SHOULDER_ELEVATION_DEGREES
var camera_shoulder_azimuth_degrees: float = DEFAULT_CAMERA_SHOULDER_AZIMUTH_DEGREES
var camera_shoulder_distance: float = DEFAULT_CAMERA_SHOULDER_DISTANCE
var tutorial_flags: Dictionary = {
	"seen_character": false,
	"seen_party": false,
	"seen_inventory": false,
	"seen_skill": false,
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
	"r": 8.0,
	"d": 1.0,
	"f": 1.0
}

# --- Skill Progression ---
var skill_levels: Dictionary = {
	"q": 1,
	"w": 1,
	"e": 1,
	"r": 1,
	"d": 1,
	"f": 1
}
var skill_loadout: Dictionary = CHARACTER_SKILL_DATABASE.get_default_loadout(FIGHTER_ID)
var skill_meta: Dictionary = CHARACTER_SKILL_DATABASE.get_skill_set(FIGHTER_ID)

# Runtime definitions may include reserved character templates. Playable lists
# must enumerate CharacterRegistry so planned characters are not exposed early.
# char02 is reserved for a future addition.
var characters: Dictionary = {
	"char02": {
		"id": "char02", "name": "마법사", "title": "원소 술사", "role": "마법사",
		"grade": "R", "icon": "⚔️", "color": Color(0.3, 0.52, 0.72), "unlocked": true,
		"model_scene": "res://assets/char/char02/char02.glb", "model_scale": Vector3.ONE, "animation_profile": "char02",
		"base_attributes": {"STR": 7, "AGI": 8, "VIT": 5, "INT": 3, "DEX": 6, "LUK": 4},
		"base_hp": 112.0, "base_atk": 21.0, "base_def": 8.0, "base_spd": 7.2,
		"signature_skill": "원소 폭발", "weapon_name": "지팡이", "combat_style": "원소 마법과 광역 공격",
		"appearance": "char02", "desc": "원소 마법을 사용하는 마법사."
	},
	"char01": {
		"id": "char01", "name": "검사", "title": "황야의 검사", "role": "검사",
		"grade": "R", "icon": "⚔️", "color": Color(0.35, 0.66, 0.39), "unlocked": true,
		"model_scene": "res://assets/char/char01/char01.glb", "model_scale": Vector3.ONE, "animation_profile": "swordsman",
		"base_attributes": {"STR": 4, "AGI": 8, "VIT": 4, "INT": 3, "DEX": 9, "LUK": 5},
		"base_hp": 105.0, "base_atk": 18.0, "base_def": 7.0, "base_spd": 7.4,
		"signature_skill": "검기 난무", "weapon_name": "검", "combat_style": "근접 검술",
		"desc": "char01 모델을 사용하는 검사."
	},
}

var party_slots: Array[String] = [FIGHTER_ID]
var leader_index: int = 0

# --- Inventory & Equipment ---
var inventory: Array[Dictionary] = DEFAULT_INVENTORY.duplicate(true)

	# Character equipped slots: { char_id: { "weapon": null, "armor": null, "accessory": null, "boots": null } }
var equipped_gear: Dictionary = DEFAULT_EQUIPPED_GEAR.duplicate(true)

# --- Stage Database ---
var stages: Dictionary = {
	"stage_1": {
		"id": "stage_1",
		"name": "평화로운 초원 외곽",
		"art_key": "grassland",
		"chapter": "제 1장 : 모험의 서막",
		"level_req": 1,
		"difficulty": "★☆☆☆☆",
		"desc": "마을 북쪽 성문 밖 초원에 몬스터들이 출몰하기 시작했습니다. 성문 밖으로 나가 침략을 저지하세요.",
		"monster_types": ["감염자", "거대 감염자 (보스)"],
		"rewards": {"gold": 400, "xp": 60, "items": ["강화석 x2"]},
		"scene": "res://scenes/stages/stage_grassland.tscn",
		"preview_scene": "res://scenes/stages/stage_grassland.tscn",
		"cleared": false
	},
	"stage_2": {
		"id": "stage_2",
		"name": "어둠의 안개 숲",
		"art_key": "forest",
		"requires_clear": "stage_1",
		"chapter": "제 2장 : 음산한 숲길",
		"level_req": 5,
		"difficulty": "★★★☆☆",
		"desc": "짙은 안개 속에서 고대의 언데드들이 끝없이 몰려옵니다. 강력한 화력과 방어 전략이 요구됩니다.",
		"monster_types": ["감염자", "거대 감염자 (보스)"],
		"rewards": {"gold": 900, "xp": 140, "items": ["강화석 x5"]},
		"scene": "res://scenes/stages/stage_grassland.tscn",
		"cleared": false
	},
	"stage_3": {
		"id": "stage_3",
		"name": "망자의 지하 묘지",
		"art_key": "crypt",
		"requires_clear": "stage_2",
		"chapter": "제 3장 : 심연의 군주",
		"level_req": 10,
		"difficulty": "★★★★★",
		"desc": "봉인된 심연의 문에서 쏟아져 나오는 몬스터 군단. 수련한 무공으로 군단을 돌파하세요.",
		"monster_types": ["감염자", "거대 감염자 (보스)"],
		"rewards": {"gold": 3000, "xp": 350, "items": []},
		"scene": "res://scenes/stages/stage_grassland.tscn",
		"cleared": false
	}
}

var current_selected_stage_id: String = "stage_1"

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
	{"id": "q_first_battle", "title": "첫 출격 준비", "desc": "전투 스테이지에 1회 출격하여 몬스터 10마리 처치", "target": 10, "current": 0, "reward_gold": 500, "reward_gems": 0, "claimed": false},
	{"id": "q_slay_50", "title": "몬스터 사냥꾼", "desc": "누적 몬스터 50마리 처치", "target": 50, "current": 0, "reward_gold": 1200, "reward_gems": 0, "claimed": false},
	{"id": "q_upgrade_char", "title": "성장의 첫걸음", "desc": "캐릭터 1회 레벨업 진행하기", "target": 1, "current": 0, "reward_gold": 800, "reward_gems": 0, "claimed": false},
	{"id": "q_reach_time", "title": "생존의 달인", "desc": "전투에서 2분 이상 생존하기", "target": 120, "current": 0, "reward_gold": 1500, "reward_gems": 0, "claimed": false}
]

# --- Last Battle Summary Cache ---
var last_battle_result: Dictionary = {
	"won": false,
	"time": 0.0,
	"kills": 0,
	"survival_level": 1,
	"gold_earned": 0,
	"growth_currency_earned": 0,
	"items_earned": []
}

# --- One-account, multi-character profiles ---
# Character profiles are keyed by the registered CharacterData ID. The account
# owns shared currencies, while each profile owns a complete snapshot of the
# legacy runtime state so combat, growth, equipment and skills remain isolated
# per character. The old slot manager remains only so stale internal callers do
# not crash; it is not serialized or restored in the new save schema.
var character_slot_manager: CharacterSlotManager = CharacterSlotManager.new()
var character_profiles: Dictionary = {}
var last_selected_character_id: String = ""
var active_character_id: String = ""
var _default_runtime_template: Dictionary = {}
var _profile_playtime_accumulator: float = 0.0
var _save_in_progress := false
var _primary_save_valid := false
var _direct_growth_migration_pending := false
var _economy_migration_pending := false
var _processed_rewarded_ad_requests: Dictionary = {}
var _pending_rewarded_ad_requests: Dictionary = {}

func _ready():
	for character in CharacterRegistry.all():
		if not characters.has(character.id):
			var definition := character.to_legacy_dictionary()
			definition["id"] = character.id
			characters[character.id] = definition
	_migrate_character_attributes()
	_migrate_direct_gold_growth()
	_migrate_character_progress()
	_ensure_character_equipment_entries()
	_ensure_default_boots_item()
	_set_character_skill_set(get_leader_id())
	play_coin_last_regen_at = _now_unix()
	rewarded_ad_day_key = _get_kst_day_key(play_coin_last_regen_at)
	_default_runtime_template = _serialize_runtime_state()
	add_child(character_slot_manager)
	_direct_growth_migration_pending = false
	var loaded_existing_save := load_from_disk()
	_migrate_character_attributes()
	_migrate_direct_gold_growth()
	_migrate_character_progress()
	_migrate_skill_loadout(skill_loadout)
	_ensure_character_equipment_entries()
	_ensure_default_boots_item()
	recalculate_party_stats()
	if loaded_existing_save and (_direct_growth_migration_pending or _economy_migration_pending):
		call_deferred("save_to_disk")

func _process(delta: float):
	if active_character_id.is_empty() or not character_profiles.has(active_character_id):
		return
	if not is_instance_valid(GameManager):
		return
	if GameManager.current_location not in [GameManager.Location.LOBBY, GameManager.Location.BATTLE]:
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
	if what == NOTIFICATION_WM_CLOSE_REQUEST or (what == NOTIFICATION_APPLICATION_PAUSED and OS.has_feature("android")):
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
		# Legacy character levels granted raw base stats. Convert each old level
		# into one unspent permanent attribute point exactly once.
		if not bool(character.get("growth_migration_v2", false)):
			character["stat_points"] += max(0, int(character.get("level", 1)) - 1)
			character["growth_migration_v2"] = true
		character["level"] = maxi(1, int(character.get("level", 1)))

func _migrate_direct_gold_growth():
	for char_id in characters:
		var character: Dictionary = characters[char_id]
		if bool(character.get("direct_gold_growth_migration_v3", false)):
			continue
		var unused_points := maxi(0, int(character.get("stat_points", 0)))
		var historical_spent := maxi(0, int(character.get("stat_points_spent", 0)))
		var legacy_point_value := 100 + floori(float(historical_spent) / 12.0) * 100
		if unused_points > 0:
			player_gold += unused_points * legacy_point_value
		character["stat_points"] = 0
		var defaults := StatManager.get_default_stats(str(char_id), character)
		var attributes: Dictionary = character.get("attributes", defaults)
		var total_upgrades := 0
		for stat_name in StatManager.STAT_KEYS:
			total_upgrades += maxi(0, int(attributes.get(stat_name, defaults[stat_name])) - int(defaults[stat_name]))
		character["stat_points_spent"] = total_upgrades
		character["direct_gold_growth_migration_v3"] = true
		_direct_growth_migration_pending = true

func _migrate_character_progress() -> void:
	var base_xp := maxi(1, int(EXPERIENCE_PURCHASE_CONFIG.base_xp_to_next))
	for char_id in characters:
		var character: Dictionary = characters[char_id]
		if bool(character.get("character_progress_v1", false)):
			character["level"] = maxi(1, int(character.get("level", 1)))
			character["character_xp"] = clampi(int(character.get("character_xp", 0)), 0, maxi(0, int(character.get("character_xp_to_next", base_xp)) - 1))
			character["character_xp_to_next"] = maxi(1, int(character.get("character_xp_to_next", base_xp)))
			character["growth_level"] = maxi(0, int(character.get("level", 1)) - 1)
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
		character["character_xp_to_next"] = base_xp
		character["character_progress_v1"] = true

# -------------------------------------------------------------
# ACTIVE CHARACTER STATS
# -------------------------------------------------------------

func get_party_combat_power() -> int:
	var class_id := get_leader_id()
	var character: Dictionary = characters[class_id]
	var stats := get_character_stat_manager(class_id)
	var power := int(character.base_hp * 0.5 + character.base_atk * 3.0 + character.base_def * 2.0)
	power += int(character_stat_delta(stats, class_id) * 10.0)
	for item_id in equipped_gear.get(class_id, {}).values():
		var item := _get_inventory_item(str(item_id))
		power += int(item.get("hp", 0) * 0.5 + item.get("atk", 0) * 3 + item.get("def", 0) * 2)
	return power

func recalculate_party_stats():
	max_hp_bonus = 0.0
	attack_damage_mult = 1.0
	for item_id in equipped_gear.get(get_leader_id(), {}).values():
		var item := _get_inventory_item(str(item_id))
		max_hp_bonus += float(item.get("hp", 0))
		attack_damage_mult += float(item.get("atk", 0)) / 100.0
	var player = get_tree().get_first_node_in_group("player")
	if player and player.has_method("refresh_persistent_stats"):
		player.refresh_persistent_stats()

func character_stat_delta(stats: StatManager, class_id: String) -> float:
	var defaults := StatManager.get_default_stats(class_id, characters.get(class_id, {}))
	var total := 0.0
	for stat_name in StatManager.STAT_KEYS:
		total += max(0, stats.get_stat(stat_name) - int(defaults[stat_name]))
	return total

func _get_inventory_item(item_id: String) -> Dictionary:
	for item in inventory:
		if item.get("id", "") == item_id:
			return item
	return {}


func get_character_inventory(character_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var profile := get_character_profile(character_id)
	if profile.is_empty():
		return result
	var state_value: Variant = profile.get("state", {})
	var state: Dictionary = state_value if state_value is Dictionary else {}
	var source: Variant = inventory if character_id == active_character_id or active_character_id.is_empty() else state.get("inventory", [])
	if not source is Array:
		return result
	for item in source:
		if item is Dictionary:
			result.append(item)
	return result


func get_character_inventory_item(character_id: String, item_id: String) -> Dictionary:
	if item_id.is_empty():
		return {}
	for item in get_character_inventory(character_id):
		if str(item.get("id", "")) == item_id:
			return item
	return {}


func get_character_equipped_gear(character_id: String) -> Dictionary:
	var profile := get_character_profile(character_id)
	if profile.is_empty():
		return {}
	var class_id := str(profile.get("class_id", FIGHTER_ID))
	var defaults_value: Variant = DEFAULT_EQUIPPED_GEAR.get(class_id, {})
	var result: Dictionary = defaults_value.duplicate(true) if defaults_value is Dictionary else {}
	var gear_value: Variant = {}
	if character_id == active_character_id or active_character_id.is_empty():
		gear_value = equipped_gear.get(class_id, {})
	else:
		var state_value: Variant = profile.get("state", {})
		var state: Dictionary = state_value if state_value is Dictionary else {}
		var gear_by_class_value: Variant = state.get("equipped_gear", {})
		var gear_by_class: Dictionary = gear_by_class_value if gear_by_class_value is Dictionary else {}
		gear_value = gear_by_class.get(class_id, {})
	if gear_value is Dictionary:
		result.merge(gear_value, true)
	return result


func equipment_score(item: Dictionary) -> float:
	if item.is_empty():
		return 0.0
	return float(item.get("atk", 0)) * 3.0 + float(item.get("def", 0)) * 2.0 + float(item.get("hp", 0)) * 0.35 + float(item.get("spd", 0)) * 12.0


func equipment_grade_rank(grade: String) -> int:
	match grade:
		"SSR": return 4
		"SR": return 3
		"R": return 2
		"N": return 1
	return 0


func equipment_compare(candidate: Dictionary, equipped: Dictionary) -> Dictionary:
	var fields: Array[Dictionary] = []
	for entry in [["atk", "공격력"], ["def", "방어력"], ["hp", "체력"], ["spd", "이동속도"]]:
		var key := str(entry[0])
		var before := float(equipped.get(key, 0.0))
		var after := float(candidate.get(key, 0.0))
		fields.append({"key": key, "label": str(entry[1]), "before": before, "after": after, "delta": after - before})
	var score_delta := equipment_score(candidate) - equipment_score(equipped)
	var direction := 0
	if score_delta > 0.001:
		direction = 1
	elif score_delta < -0.001:
		direction = -1
	return {"score_delta": score_delta, "direction": direction, "fields": fields}


func best_equipment_for_slot(items: Array[Dictionary], slot: String) -> Dictionary:
	var best: Dictionary = {}
	var best_score := -INF
	for item in items:
		if str(item.get("type", "")) != slot:
			continue
		var score := equipment_score(item)
		if score > best_score:
			best = item
			best_score = score
	return best


func equip_character_item(character_id: String, item_id: String) -> bool:
	var item := get_character_inventory_item(character_id, item_id)
	if item.is_empty():
		return false
	var slot := str(item.get("type", ""))
	if not EQUIPMENT_SLOTS.has(slot):
		return false
	return _set_character_equipment(character_id, slot, item_id)


func unequip_character_slot(character_id: String, slot: String) -> bool:
	if not EQUIPMENT_SLOTS.has(slot):
		return false
	return _set_character_equipment(character_id, slot, null)


func auto_equip_character(character_id: String) -> bool:
	var items := get_character_inventory(character_id)
	var gear := get_character_equipped_gear(character_id)
	var changed := false
	for slot in EQUIPMENT_SLOTS:
		var best := best_equipment_for_slot(items, slot)
		if best.is_empty():
			continue
		var best_id := str(best.get("id", ""))
		if str(gear.get(slot, "")) != best_id:
			gear[slot] = best_id
			changed = true
	if not changed:
		return false
	return _write_character_gear(character_id, gear)


func unequip_all_character_slots(character_id: String) -> bool:
	var gear := get_character_equipped_gear(character_id)
	var changed := false
	for slot in EQUIPMENT_SLOTS:
		var equipped_id: Variant = gear.get(slot, null)
		if equipped_id != null and not str(equipped_id).is_empty():
			gear[slot] = null
			changed = true
	if not changed:
		return false
	return _write_character_gear(character_id, gear)


func _set_character_equipment(character_id: String, slot: String, item_id: Variant) -> bool:
	var gear := get_character_equipped_gear(character_id)
	gear[slot] = null if item_id == null or str(item_id).is_empty() else str(item_id)
	return _write_character_gear(character_id, gear)


func _write_character_gear(character_id: String, gear: Dictionary) -> bool:
	var profile: Dictionary = get_character_profile(character_id)
	if profile.is_empty():
		return false
	var state_value: Variant = profile.get("state", {})
	if not state_value is Dictionary:
		return false
	var state: Dictionary = state_value
	var class_id := str(profile.get("class_id", FIGHTER_ID))
	var defaults_value: Variant = DEFAULT_EQUIPPED_GEAR.get(class_id, {})
	var defaults: Dictionary = defaults_value if defaults_value is Dictionary else {}
	for key in defaults:
		if not gear.has(key):
			gear[key] = defaults[key]
	var gear_by_class_value: Variant = state.get("equipped_gear", {})
	var gear_by_class: Dictionary = gear_by_class_value if gear_by_class_value is Dictionary else {}
	gear_by_class[class_id] = gear
	state["equipped_gear"] = gear_by_class
	profile["state"] = state
	character_profiles[character_id] = profile
	if character_id == active_character_id or active_character_id.is_empty():
		var runtime_value: Variant = equipped_gear.get(get_leader_id(), {})
		var runtime_gear: Dictionary = runtime_value if runtime_value is Dictionary else {}
		for slot in EQUIPMENT_SLOTS:
			runtime_gear[slot] = gear.get(slot, null)
		equipped_gear[get_leader_id()] = runtime_gear
		recalculate_party_stats()
	data_updated.emit()
	return save_to_disk()


func set_party_member(_slot_idx: int, _char_id: String) -> bool:
	return false

func get_character_growth_stats(char_id: String) -> Array[String]:
	var character: Dictionary = characters.get(char_id, {})
	var role := str(character.get("role", ""))
	var attack_style := str(character.get("attack_style", ""))
	if char_id == "char02" or role in ["마법사", "mage"]:
		return ["INT", "DEX", "VIT", "AGI"]
	if attack_style == "ranged" or char_id in ["archer", "ranger"]:
		return ["DEX", "AGI", "LUK", "VIT"]
	# Melee classes scale primarily with strength, agility and vitality.
	return ["STR", "AGI", "VIT", "DEX"]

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

func get_character_xp_per_purchase() -> int:
	return maxi(1, int(EXPERIENCE_PURCHASE_CONFIG.xp_per_purchase))

func get_character_experience_purchase_cost(char_id: String) -> int:
	if not characters.has(char_id):
		return 0
	var base_cost := float(EXPERIENCE_PURCHASE_CONFIG.base_cost)
	var growth_rate := float(EXPERIENCE_PURCHASE_CONFIG.growth_rate)
	return maxi(1, ceili(base_cost * pow(growth_rate, float(get_character_growth_level(char_id)))))

func has_permanent_upgrade_available(char_id: String = "") -> bool:
	var target_id := char_id if not char_id.is_empty() else get_leader_id()
	var cost := get_character_experience_purchase_cost(target_id)
	return cost > 0 and player_gold >= cost

func purchase_character_experience(char_id: String) -> bool:
	if not characters.has(char_id):
		return false
	var cost := get_character_experience_purchase_cost(char_id)
	if cost <= 0 or player_gold < cost:
		return false
	var character: Dictionary = characters[char_id]
	player_gold -= cost
	var current_xp := get_character_current_xp(char_id) + get_character_xp_per_purchase()
	var xp_to_next := get_character_xp_to_next(char_id)
	var total_level := get_character_total_level(char_id)
	var level_ups := 0
	while current_xp >= xp_to_next:
		current_xp -= xp_to_next
		total_level += 1
		level_ups += 1
		xp_to_next = maxi(1, ceili(float(xp_to_next) * float(EXPERIENCE_PURCHASE_CONFIG.xp_growth_rate)))
		_apply_character_level_growth(char_id, character)
	character["level"] = total_level
	character["growth_level"] = total_level - 1
	character["character_xp"] = current_xp
	character["character_xp_to_next"] = xp_to_next
	character["character_progress_v1"] = true
	if level_ups > 0:
		_update_quest_progress("q_upgrade_char", level_ups)
	recalculate_party_stats()
	currency_changed.emit(player_gold, player_gems)
	data_updated.emit()
	save_to_disk()
	return true

func _apply_character_level_growth(char_id: String, character: Dictionary) -> void:
	var attributes: Dictionary = character.get("attributes", StatManager.get_default_stats(char_id, character)).duplicate(true)
	for stat_name in get_character_growth_stats(char_id):
		attributes[stat_name] = int(attributes.get(stat_name, 1)) + 1
	character["attributes"] = attributes
	character["stat_points"] = 0
	character["stat_points_spent"] = int(character.get("stat_points_spent", 0)) + get_character_growth_stats(char_id).size()

func has_claimable_quest() -> bool:
	for quest in quests:
		if not bool(quest.get("claimed", false)) and int(quest.get("current", 0)) >= int(quest.get("target", 1)):
			return true
	return false

func create_selected_character(char_id: String, character_name: String) -> bool:
	var clean_name := character_name.strip_edges()
	if not characters.has(char_id) or not characters[char_id].get("unlocked", false):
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


func _ensure_character_equipment_entries() -> void:
	for character_id in characters:
		var default_gear: Dictionary = {"weapon": null, "armor": null, "accessory": null, "boots": null}
		var has_saved_gear := equipped_gear.has(character_id) and equipped_gear[character_id] is Dictionary
		if has_saved_gear:
			default_gear.merge(equipped_gear[character_id], true)
		var starting_gear: Variant = characters[character_id].get("starting_gear", {})
		if not has_saved_gear and starting_gear is Dictionary:
			default_gear.merge(starting_gear, true)
		equipped_gear[character_id] = default_gear

func _ensure_default_boots_item() -> void:
	for item in inventory:
		if str(item.get("id", "")) == "boots_leather":
			return
	for item in DEFAULT_INVENTORY:
		if str(item.get("id", "")) == "boots_leather":
			inventory.append(item.duplicate(true))
			return

func _set_character_skill_set(character_class_id: String):
	skill_meta = CHARACTER_SKILL_DATABASE.get_skill_set(character_class_id)
	skill_levels = CHARACTER_SKILL_DATABASE.get_default_levels(character_class_id)
	skill_loadout = CHARACTER_SKILL_DATABASE.get_default_loadout(character_class_id)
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

func level_up_skill(skill_key: String) -> bool:
	if not is_combat_skill_owned(skill_key) or not skill_levels.has(skill_key) or not skill_meta.get(skill_key, {}).has("cost_base"):
		return false
	var cur_lvl = skill_levels[skill_key]
	if cur_lvl >= 10:
		return false

	var meta = skill_meta[skill_key]
	var cost = meta.cost_base * cur_lvl
	if player_gold < cost:
		return false

	player_gold -= cost
	skill_levels[skill_key] = cur_lvl + 1

	# update cooldown in dictionary
	var new_cd = max(0.5, meta.base_cd - (meta.cd_step * (skill_levels[skill_key] - 1)))
	skill_cooldowns[skill_key] = new_cd

	currency_changed.emit(player_gold, player_gems)
	data_updated.emit()
	save_to_disk()
	return true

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
	return is_combat_skill_owned(skill_id) and player_level >= int(skill_meta[skill_id].unlock_level)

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

func resolve_profile_loadout(character_class_id: String, saved_loadout: Dictionary) -> Dictionary:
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
		# D/F were introduced after the old saves. Keep them empty unless the
		# profile explicitly saved a skill for them.
		if key in ["d", "f"]:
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
	var defaults := CHARACTER_SKILL_DATABASE.get_default_loadout(character_class_id)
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
	skill_loadout = resolve_profile_loadout(get_leader_id(), saved_loadout)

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

func record_battle_result(won: bool, time_sec: float, kills: int) -> Dictionary:
	var new_stage_record := time_sec > get_stage_best_survival(current_selected_stage_id)
	var stage = stages.get(current_selected_stage_id, stages["stage_1"])
	var first_clear = won and not stage.get("cleared", false)

	var base_gold = int(round((kills * 12 + int(time_sec * 3.0)) * (1.0 + get_survival_bonus("gold"))))
	var growth_earned: int = int(kills / 10.0) + int(time_sec / 60.0)
	var earned_items: Array[String] = []

	if won:
		growth_earned += 1
		if first_clear:
			base_gold += stage.rewards.gold
			growth_earned += 2
			for itm in stage.rewards.items:
				earned_items.append(str(itm))
				_grant_reward_item(str(itm))
		stage["cleared"] = true
	else:
		# Partial rewards
		base_gold += int(stage.rewards.gold * 0.3)

	# Apply currencies
	player_gold += base_gold
	player_growth_currency += growth_earned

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
	last_battle_result = {
		"won": won,
		"time": time_sec,
		"kills": kills,
		"survival_level": player_level,
		"gold_earned": base_gold,
		"growth_currency_earned": growth_earned,
		"cards_earned": [],
		"items_earned": earned_items,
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
	var stage: Dictionary = stages.get(current_selected_stage_id, {})
	player_gold += paid_gold
	last_battle_result = {
		"won": returned_to_town, "returned": returned_to_town, "time": time_sec,
		"kills": kills, "survival_level": player_level, "gold_earned": paid_gold,
		"gold_found": GameManager.dungeon_gold, "growth_currency_earned": 0,
		"cards_earned": [], "items_earned": [], "stage_name": stage.get("name", "무한 던전"),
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

func _grant_reward_item(reward: String):
	var split_at = reward.rfind(" x")
	var item_name = reward if split_at == -1 else reward.substr(0, split_at)
	var count = 1 if split_at == -1 else max(1, int(reward.substr(split_at + 2)))
	match item_name:
		"강화석":
			for item in inventory:
				if item.get("id", "") == "mat_stone":
					item["count"] = item.get("count", 0) + count
					return
		"다이아몬드":
			player_gold += count * 10
			return
	for item in inventory:
		if item.get("name", "") == item_name:
			if item.has("count"):
				item["count"] += count
				return
			var duplicate_item = item.duplicate(true)
			duplicate_item["id"] = "%s_%d" % [item.get("id", "reward"), Time.get_ticks_msec()]
			for _copy in range(count):
				inventory.append(duplicate_item.duplicate(true))
			return
	inventory.append({
		"id": "reward_%s" % item_name,
		"type": "material",
		"name": item_name,
		"grade": "N",
		"count": count,
		"icon": "🎁",
		"desc": "전투 보상으로 획득한 아이템."
	})

func is_stage_unlocked(stage_id: String) -> bool:
	if not stages.has(stage_id):
		return false
	var prerequisite := str(stages[stage_id].get("requires_clear", ""))
	return prerequisite.is_empty() or bool(stages.get(prerequisite, {}).get("cleared", false))

func get_stage_lock_reason(stage_id: String) -> String:
	var prerequisite := str(stages.get(stage_id, {}).get("requires_clear", ""))
	return "%s 클리어 후 해금" % stages.get(prerequisite, {}).get("name", "이전 던전")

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

func get_active_character_equipment_hp() -> float:
	var class_id := get_leader_id()
	var total := 0.0
	for item_id in equipped_gear.get(class_id, {}).values():
		var item := _get_inventory_item(str(item_id))
		total += float(item.get("hp", 0.0))
	return total


func grant_boss_equipment() -> Dictionary:
	var pool: Array = BOSS_EQUIPMENT_BY_STAGE.get(current_selected_stage_id, [])
	if pool.is_empty():
		return {}
	var item_id := str(pool.pick_random())
	var source: Dictionary = BOSS_EQUIPMENT_CATALOG.get(item_id, {})
	if source.is_empty():
		return {}
	var drop := source.duplicate(true)
	drop["id"] = "%s_boss_%d" % [item_id, Time.get_ticks_msec()]
	drop.erase("count")
	inventory.append(drop)
	data_updated.emit()
	save_to_disk()
	return drop

func mark_tutorial(flag: String):
	tutorial_flags[flag] = true
	if flag == "seen_character":
		tutorial_flags["post_battle_pending"] = false
	save_to_disk()

func is_tutorial_done(flag: String) -> bool:
	return bool(tutorial_flags.get(flag, false))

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
	battle_damage_by_source.clear()
	player_level = 1
	player_current_xp = 0
	player_xp_to_next = 10
	attack_damage_mult = 1.0
	attack_speed_mult = 1.0
	move_speed_mult = 1.0
	max_hp_bonus = 0.0
	survival_bonuses.clear()
	survival_card_counts.clear()
	survival_kills = 0
	for skill_key in skill_meta:
		var meta = skill_meta[skill_key]
		skill_levels[skill_key] = 1
		skill_cooldowns[skill_key] = float(meta.base_cd)
	recalculate_party_stats()

func end_survival_run():
	begin_survival_run()
	player_current_hp = get_max_player_hp()

func reset_data():
	# Compatibility entry point used by older scenes.
	begin_survival_run()

func get_random_upgrades(count: int = 3, run_deck: Array = []) -> Array[Dictionary]:
	var offer_count := count + int(get_survival_bonus("extra_offer"))
	return SurvivalCardDatabase.draw_offers(offer_count, survival_card_counts, get_survival_bonus("rare_weight"))

func get_survival_bonus(stat: String) -> float:
	return float(survival_bonuses.get(stat, 0.0))

func apply_upgrade(upgrade: Dictionary):
	var player = get_tree().get_first_node_in_group("player")
	match upgrade.get("type", ""):
		"survival_bonus":
			var id := str(upgrade.get("id", ""))
			var stat := str(upgrade.get("stat", "damage"))
			var value := float(upgrade.get("value", 0.0))
			survival_card_counts[id] = int(survival_card_counts.get(id, 0)) + 1
			survival_bonuses[stat] = get_survival_bonus(stat) + value
			if stat == "damage_reckless":
				survival_bonuses["damage_reduction"] = get_survival_bonus("damage_reduction") - 0.15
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

# -------------------------------------------------------------
# SAVE & LOAD
# -------------------------------------------------------------

func _serialize_runtime_state() -> Dictionary:
	var state := {
		"player_gold": player_gold,
		"player_gems": player_gems,
		"player_growth_currency": player_growth_currency,
		"growth_system_version": 2,
		"skill_loadout_version": SKILL_LOADOUT_VERSION,
		"class_id": get_leader_id(),
		"skill_loadout": skill_loadout,
		"characters": characters,
		"inventory": inventory,
		"equipped_gear": equipped_gear,
		"quests": quests,
		"stages": stages,
		"current_selected_stage_id": current_selected_stage_id,
		"last_battle_result": last_battle_result,
		"input_mode": input_mode,
		"camera_view_mode": camera_view_mode,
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
			reserved_coin_rewards += 1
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
	var clamped_views := clampi(rewarded_ad_views_today, 0, REWARDED_AD_DAILY_LIMIT)
	if clamped_views != rewarded_ad_views_today:
		rewarded_ad_views_today = clamped_views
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
		"ads_limit": REWARDED_AD_DAILY_LIMIT,
		"ads_remaining": maxi(0, REWARDED_AD_DAILY_LIMIT - rewarded_ad_views_today)
	}

func can_enter_dungeon() -> bool:
	get_play_coin_wallet_info()
	return play_coins > 0

func reserve_rewarded_ad_reward(reward_type: String, request_id: int) -> bool:
	var now_unix := _now_unix()
	_save_refreshed_account_economy(now_unix)
	if request_id <= 0 or _processed_rewarded_ad_requests.has(request_id):
		return false
	if _pending_rewarded_ad_requests.has(request_id):
		return false
	if reward_type not in ["play_coin", "diamonds"]:
		return false
	if rewarded_ad_views_today + _pending_rewarded_ad_requests.size() >= REWARDED_AD_DAILY_LIMIT:
		return false
	if reward_type == "play_coin" and play_coins >= PLAY_COIN_CAP:
		return false
	_pending_rewarded_ad_requests[request_id] = reward_type
	play_coin_wallet_changed.emit()
	return true

func cancel_rewarded_ad_reward(request_id: int) -> void:
	if not _pending_rewarded_ad_requests.erase(request_id):
		return
	_save_refreshed_account_economy(_now_unix())
	play_coin_wallet_changed.emit()

func grant_rewarded_ad_reward(reward_type: String, request_id: int) -> bool:
	if _processed_rewarded_ad_requests.has(request_id):
		return false
	if str(_pending_rewarded_ad_requests.get(request_id, "")) != reward_type:
		return false
	var now_unix := _now_unix()
	_save_refreshed_account_economy(now_unix)
	if rewarded_ad_views_today >= REWARDED_AD_DAILY_LIMIT:
		cancel_rewarded_ad_reward(request_id)
		return false
	if reward_type == "play_coin" and play_coins >= PLAY_COIN_CAP:
		cancel_rewarded_ad_reward(request_id)
		return false

	var previous_coins := play_coins
	var previous_last_regen := play_coin_last_regen_at
	var previous_gems := player_gems
	var previous_views := rewarded_ad_views_today
	_pending_rewarded_ad_requests.erase(request_id)
	if reward_type == "play_coin":
		play_coins += REWARDED_AD_COIN_REWARD
	elif reward_type == "diamonds":
		player_gems += REWARDED_AD_GEM_REWARD
	else:
		push_error("Unsupported rewarded-ad reward type: %s" % reward_type)
		return false
	rewarded_ad_views_today += 1
	_processed_rewarded_ad_requests[request_id] = true
	play_coin_wallet_changed.emit()
	if reward_type == "diamonds":
		currency_changed.emit(player_gold, player_gems)
	if not save_to_disk():
		play_coins = previous_coins
		play_coin_last_regen_at = previous_last_regen
		player_gems = previous_gems
		rewarded_ad_views_today = previous_views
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
	player_growth_currency = int(data.get("player_growth_currency", 0))
	if int(data.get("growth_system_version", 1)) < 2:
		# Legacy account level no longer grants combat power. Preserve its earned
		# value as growth currency that can be exchanged for attribute points.
		player_growth_currency += max(0, int(data.get("player_level", 1)) - 1)
	player_current_hp = get_max_player_hp()

	party_slots.assign([str(data.get("class_id", FIGHTER_ID))])
	leader_index = 0
	_set_character_skill_set(get_leader_id())

	if int(data.get("skill_loadout_version", 1)) >= SKILL_LOADOUT_VERSION and data.has("skill_loadout") and data["skill_loadout"] is Dictionary:
		skill_loadout = data["skill_loadout"].duplicate(true)

	if data.has("characters") and data["characters"] is Dictionary:
		for character_id in data["characters"]:
			if characters.has(character_id) and data["characters"][character_id] is Dictionary:
				if not data["characters"][character_id].has("growth_migration_v2"):
					characters[character_id].erase("growth_migration_v2")
				if not data["characters"][character_id].has("direct_gold_growth_migration_v3"):
					characters[character_id].erase("direct_gold_growth_migration_v3")
				if not data["characters"][character_id].has("character_progress_v1"):
					characters[character_id].erase("character_progress_v1")
				characters[character_id].merge(data["characters"][character_id], true)
				if str(character_id) == "char01":
					_refresh_swordsman_identity(characters[character_id])
	if data.has("inventory") and data["inventory"] is Array:
		inventory = Array(data["inventory"], TYPE_DICTIONARY, &"", null)
	equipped_gear = DEFAULT_EQUIPPED_GEAR.duplicate(true)
	if data.has("equipped_gear") and data["equipped_gear"] is Dictionary:
		for character_id in data["equipped_gear"]:
			if data["equipped_gear"][character_id] is Dictionary:
				equipped_gear[character_id] = data["equipped_gear"][character_id].duplicate(true)
	_ensure_character_equipment_entries()
	_ensure_default_boots_item()

	if data.has("quests") and data["quests"] is Array:
		var loaded_quests: Array = data["quests"]
		for i in range(min(quests.size(), loaded_quests.size())):
			quests[i]["current"] = int(loaded_quests[i].get("current", 0))
			quests[i]["claimed"] = bool(loaded_quests[i].get("claimed", false))
	if data.has("stages") and data["stages"] is Dictionary:
		for stage_id in data["stages"]:
			if stages.has(stage_id):
				stages[stage_id]["cleared"] = bool(data["stages"][stage_id].get("cleared", false))
	current_selected_stage_id = str(data.get("current_selected_stage_id", current_selected_stage_id))
	if data.has("last_battle_result") and data["last_battle_result"] is Dictionary:
		last_battle_result = data["last_battle_result"].duplicate(true)

	input_mode = str(data.get("input_mode", input_mode))
	camera_view_mode = str(data.get("camera_view_mode", "quarter"))
	if camera_view_mode != "shoulder":
		camera_view_mode = "quarter"
	camera_elevation_degrees = clampf(float(data.get("camera_elevation_degrees", camera_elevation_degrees)), 20.0, 75.0)
	camera_azimuth_degrees = wrapf(float(data.get("camera_azimuth_degrees", camera_azimuth_degrees)), -180.0, 180.0)
	camera_distance = clampf(float(data.get("camera_distance", camera_distance)), 8.0, 24.0)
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
	_migrate_direct_gold_growth()
	_migrate_character_progress()
	_migrate_skill_loadout(skill_loadout)
	recalculate_party_stats()

func get_character_profile(character_id: String) -> Dictionary:
	if not character_profiles.has(character_id):
		return {}
	return character_profiles[character_id]

## Read-only view of a profile's combat loadout. Unlike skill_loadout, this does
## not depend on which character is currently active, so detail screens can show
## the correct six slots for any saved profile.
func get_profile_skill_loadout(profile_id: String) -> Dictionary:
	var profile := get_character_profile(profile_id)
	var class_id := str(profile.get("class_id", FIGHTER_ID))
	var state: Dictionary = profile.get("state", {})
	var saved: Variant = state.get("skill_loadout", {})
	var saved_loadout: Dictionary = saved if saved is Dictionary else {}
	return resolve_profile_loadout(class_id, saved_loadout)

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
	if not characters.has(class_id) or not bool(characters[class_id].get("unlocked", false)):
		return "선택할 수 없는 직업입니다."
	if not PlayerManager.has_model_definition(class_id):
		return "캐릭터 모델을 불러올 수 없습니다."
	if not CHARACTER_SKILL_DATABASE.has_skill_assignment(class_id):
		return "캐릭터 스킬을 불러올 수 없습니다."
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
	_ensure_character_equipment_entries()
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
		"last_location": "마을",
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
	var shared_gold := player_gold
	var shared_gems := player_gems
	var shared_growth_currency := player_growth_currency
	if not active_character_id.is_empty() and active_character_id != character_id:
		_commit_active_profile()
	var profile: Dictionary = character_profiles[character_id]
	var state: Dictionary = profile.get("state", {})
	if state.is_empty():
		return false
	var saved_skill_loadout: Variant = state.get("skill_loadout", {})
	var saved_loadout: Dictionary = saved_skill_loadout if saved_skill_loadout is Dictionary else {}
	_apply_runtime_state(state.duplicate(true))
	player_gold = shared_gold
	player_gems = shared_gems
	player_growth_currency = shared_growth_currency
	var class_id := str(profile.get("class_id", FIGHTER_ID))
	party_slots.assign([class_id])
	_set_character_skill_set(class_id)
	skill_loadout = resolve_profile_loadout(class_id, saved_loadout)
	active_character_id = character_id
	last_selected_character_id = character_id
	profile["last_played_at"] = Time.get_datetime_string_from_system(false, true)
	profile["last_location"] = "마을"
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
			GameManager.Location.LOBBY:
				profile["last_location"] = "마을"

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
	save_dict["skill_shop"] = {"coins": skill_coins, "owned_motions": _owned_skill_motions}
	save_dict["account_economy"] = {
		"player_gold": player_gold,
		"player_gems": player_gems,
		"player_growth_currency": player_growth_currency,
		"play_coins": play_coins,
		"play_coin_last_regen_at": play_coin_last_regen_at,
		"rewarded_ad_day_key": rewarded_ad_day_key,
		"rewarded_ad_views_today": rewarded_ad_views_today,
		"currency_migration_version": currency_migration_version,
		"pending_battle_entry_id": pending_battle_entry_id
	}
	save_dict["saved_at"] = Time.get_datetime_string_from_system(false, true)
	var error := _write_save(JSON.stringify(save_dict))
	_save_in_progress = false
	if error != OK:
		push_error("Could not save game data: %s" % error_string(error))
		save_status_changed.emit("failed")
		return false
	_primary_save_valid = true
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
	if schema_version >= SAVE_SCHEMA_VERSION and saved_economy is Dictionary and not saved_economy.is_empty():
		player_gold = maxi(0, int(saved_economy.get("player_gold", player_gold)))
		player_gems = maxi(0, int(saved_economy.get("player_gems", player_gems)))
		player_growth_currency = maxi(0, int(saved_economy.get("player_growth_currency", player_growth_currency)))
		play_coins = int(saved_economy.get("play_coins", 0))
		play_coin_last_regen_at = int(saved_economy.get("play_coin_last_regen_at", now_unix))
		rewarded_ad_day_key = str(saved_economy.get("rewarded_ad_day_key", ""))
		rewarded_ad_views_today = int(saved_economy.get("rewarded_ad_views_today", 0))
		currency_migration_version = int(saved_economy.get("currency_migration_version", 0))
		pending_battle_entry_id = str(saved_economy.get("pending_battle_entry_id", ""))
	elif schema_version < SAVE_SCHEMA_VERSION:
		play_coins = PLAY_COIN_CAP
		play_coin_last_regen_at = now_unix
		rewarded_ad_day_key = _get_kst_day_key(now_unix)
		rewarded_ad_views_today = 0
		currency_migration_version = 0
		pending_battle_entry_id = ""
	else:
		push_error("Save schema 5 is missing account economy data; initializing the wallet without a migration grant.")
		play_coins = 0
		play_coin_last_regen_at = now_unix
		rewarded_ad_day_key = _get_kst_day_key(now_unix)
		rewarded_ad_views_today = 0
		currency_migration_version = 0
		pending_battle_entry_id = ""
		changed = true

	if currency_migration_version < CURRENCY_MIGRATION_VERSION:
		player_gems += skill_coins
		skill_coins = 0
		currency_migration_version = CURRENCY_MIGRATION_VERSION
		changed = true

	_pending_rewarded_ad_requests.clear()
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

	character_profiles.clear()
	if loaded_schema_version >= 2 and save_data.get("character_profiles", {}) is Dictionary:
		character_profiles = save_data.get("character_profiles", {}).duplicate(true)
		for profile_id in character_profiles:
			var profile: Dictionary = character_profiles[profile_id]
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
			"last_location": "마을",
			"best_survival_time": 0.0,
			"best_survival_level": 1,
			"state": save_data.duplicate(true)
		}
		character_slot_manager.initialize()
		character_slot_manager.set_slot(0, legacy_id)
		active_character_id = legacy_id
		last_selected_character_id = legacy_id
	_economy_migration_pending = _load_account_economy(save_data, loaded_schema_version)
	return true

func _migrate_to_fighter(state: Dictionary, old_class: String, saved_name: String):
	var old_hero: Dictionary = state.get("characters", {}).get(old_class, {})
	var hero: Dictionary = _default_runtime_template.characters[FIGHTER_ID].duplicate(true)
	hero.name = saved_name
	hero.stat_points = int(old_hero.get("stat_points", 0))
	hero.stat_points_spent = int(old_hero.get("stat_points_spent", 0))
	hero.erase("direct_gold_growth_migration_v3")
	if not bool(old_hero.get("growth_migration_v2", false)):
		hero.stat_points += maxi(0, int(old_hero.get("level", 1)) - 1)
	var old_base: Dictionary = StatManager.LEGACY_STATS.get(old_class, StatManager.FIGHTER_STATS)
	var invested: Dictionary = old_hero.get("attributes", {})
	for stat in StatManager.STAT_KEYS:
		hero.attributes[stat] = int(StatManager.FIGHTER_STATS[stat]) + maxi(0, int(invested.get(stat, old_base[stat])) - int(old_base[stat]))
	state["characters"] = {FIGHTER_ID: hero}
	state["class_id"] = FIGHTER_ID
	state.erase("party_slots")
	state.erase("leader_index")
	var gear: Dictionary = state.get("equipped_gear", {}).get(old_class, DEFAULT_EQUIPPED_GEAR[FIGHTER_ID]).duplicate()
	state["equipped_gear"] = {FIGHTER_ID: gear}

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

func reset_save():
	player_level = 1
	player_current_xp = 0
	player_xp_to_next = 10
	player_gold = 1500
	player_gems = 100
	play_coins = PLAY_COIN_CAP
	play_coin_last_regen_at = _now_unix()
	rewarded_ad_day_key = _get_kst_day_key(play_coin_last_regen_at)
	rewarded_ad_views_today = 0
	currency_migration_version = CURRENCY_MIGRATION_VERSION
	pending_battle_entry_id = ""
	_pending_rewarded_ad_requests.clear()
	_processed_rewarded_ad_requests.clear()
	player_growth_currency = 0
	player_current_hp = 100.0
	attack_damage_mult = 1.0
	attack_speed_mult = 1.0
	move_speed_mult = 1.0
	max_hp_bonus = 0.0
	party_slots.assign([get_leader_id()])
	leader_index = 0
	_set_character_skill_set(get_leader_id())
	skill_loadout = CHARACTER_SKILL_DATABASE.get_default_loadout(get_leader_id())
	inventory = DEFAULT_INVENTORY.duplicate(true)
	equipped_gear = DEFAULT_EQUIPPED_GEAR.duplicate(true)
	_ensure_character_equipment_entries()
	for char_id in characters:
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
		characters[char_id]["growth_migration_v2"] = true
	for quest in quests:
		quest["current"] = 0
		quest["claimed"] = false
	for stage_id in stages:
		stages[stage_id]["cleared"] = false
	current_selected_stage_id = "stage_1"
	input_mode = "auto"
	tutorial_flags = {
		"seen_character": false,
		"seen_party": false,
		"seen_inventory": false,
		"seen_skill": false,
		"first_battle_done": false,
		"post_battle_pending": false
	}
	monster_kill_counts = {}
	last_battle_result = {
		"won": false,
		"time": 0.0,
		"kills": 0,
		"survival_level": 1,
		"gold_earned": 0,
		"growth_currency_earned": 0,
		"cards_earned": [],
		"items_earned": []
	}
	recalculate_party_stats()
	data_updated.emit()
	currency_changed.emit(player_gold, player_gems)
	party_updated.emit()
	save_to_disk()
