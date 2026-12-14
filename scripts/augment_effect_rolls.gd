extends RefCounted

const COUNTS := ["domino", "move_cap", "leaps", "repeat", "blades", "rapid", "spin_hits", "stack_cap", "counter_cap", "evade_cap"]
const LOWER_IS_STRONGER := ["dash_time_scale", "leap_time"]
const MULTIPLIERS := ["size", "angle", "speed", "last_size", "last_angle", "quake_distance",
	"quake_final_size", "quake_final_power", "domino_power", "domino_transfer", "dash_scale",
	"central_power", "return_width", "spin_speed", "blade_power"]
const CAPS := {"armor": 0.5, "shield": 0.25, "post_guard": 0.75, "evade_refund": 0.60,
	"evade_cap": 24, "spin_hits": 8, "rapid": 7, "blades": 9, "domino": 4, "leaps": 4,
	"repeat": 4, "stack_cap": 5, "counter_cap": 4, "angle": PI * 0.5 / 1.04}
const GRADE_NAMES := ["일반", "고급", "희귀", "영웅", "전설"]
const GRADE_COLORS := [Color("#aab7c9"), Color("#83d6a9"), Color("#83c7ff"), Color("#cd9cff"), Color("#ffcf73")]
const LABELS := {
	"domino": "최대 연쇄 충돌", "domino_power": "충돌 피해", "domino_blast": "폭발 반경",
	"domino_transfer": "전달 넉백", "angle": "공격 각도 계수", "primary": "주 대상 추가 피해",
	"boss_bonus": "보스·정예 추가 피해", "armor": "방어력 감소", "armor_time": "방어 감소 시간",
	"move_per_hit": "적당 이동속도 증가", "move_cap": "이동속도 중첩 한도", "move_time": "이동속도 버프 시간",
	"move_extend": "처치 시 버프 연장", "size": "공격 범위", "last_size": "마지막 타격 범위",
	"last_angle": "마지막 검격 각도", "speed": "콤보 속도", "finisher": "마지막 타격 추가 피해",
	"lifesteal": "실제 피해 흡혈률", "heal_cap": "시전당 회복 한도 (최대 HP)", "low_hp_leech": "저체력 추가 흡혈률",
	"trail": "경로 피해 계수", "trail_width": "경로 판정 기준 반폭", "dash": "최대 돌진 거리", "move": "이동속도 증가",
	"post_immune_time": "도착 후 면역 시간", "evade_refund": "남은 쿨타임 환급률",
	"quake_damage": "지진 추가 피해", "aftershock": "충격파 피해 계수", "quake_distance": "지진 중심 거리",
	"quake_final_size": "세 번째 지진 범위", "quake_final_power": "세 번째 지진 피해",
	"post_guard": "받는 피해 감소", "post_guard_time": "피해 감소 시간",
	"shield": "보호막 (최대 HP)", "shield_time": "보호막 시간",
	"leaps": "추가 도약 한도", "leap_time": "추가 도약 시간 보정", "hunt_range": "도약 대상 탐색 거리",
	"repeat": "총 발차기 횟수", "repeat_ratio": "후속 발차기 피해 계수", "last_lift": "띄우기 높이",
	"last_boss": "마지막 보스·정예 추가 피해", "dash_scale": "최대 도약 거리", "dash_time_scale": "도약 이동 시간",
	"rebound": "최대 반동 거리", "last_all": "마지막 광역 추가 피해", "radial_push": "바깥쪽 넉백 거리",
	"spin_speed": "회전 속도 계수", "spin_hits": "총 회전 타격", "stacks": "중첩당 추가 피해",
	"stack_cap": "연타 중첩 한도", "stack_final": "4중첩 이상 마무리 추가 피해",
	"heal": "타격당 회복 (최대 HP)", "low_hp_heal": "저체력 추가 회복 (최대 HP)",
	"blades": "바람 칼날 수", "blade_reach": "칼날 기준 사거리", "blade_speed": "칼날 속도",
	"blade_power": "칼날 피해 계수", "return_power": "복귀 피해 계수", "return_width": "복귀 폭",
	"fan_angle": "발사 부채꼴 반각", "central_power": "중앙 칼날 피해", "slow": "이동속도 감소",
	"slow_time": "둔화 시간", "stun": "기절 시간", "mark_combo": "두 번째 표식 타격 추가 피해",
	"mark_qw": "표식 Q·W 추가 피해", "combo_blast": "폭발 반경", "blast_power": "폭발 피해 계수",
	"inner_power": "폭발 중심부 추가 피해", "rapid": "추가 연타", "rapid_finish": "연타 적중당 마무리 추가 피해",
	"first_bonus": "첫 타격 추가 피해", "counter_power": "방어한 공격당 마무리 추가 피해",
	"counter_cap": "반격 중첩 한도", "evade_charge": "방어한 공격당 게이지 반환", "evade_cap": "시전당 게이지 반환 한도",
}
const SECONDS := ["armor_time", "move_time", "move_extend", "post_immune_time", "post_guard_time",
	"shield_time", "leap_time", "slow_time", "stun"]
const METERS := ["domino_blast", "trail_width", "dash", "hunt_range", "last_lift", "rebound",
	"radial_push", "blade_reach", "combo_blast"]
const STACKS := ["move_cap", "stack_cap", "counter_cap"]


static func grade(quality: float) -> int:
	if quality < 0.25:
		return 0
	if quality < 0.55:
		return 1
	if quality < 0.80:
		return 2
	if quality < 0.95:
		return 3
	return 4


static func is_lower(key: String, replace: Array) -> bool:
	return key in LOWER_IS_STRONGER or (key == "fan_angle" and replace.has(key))


static func roll(key: String, minimum: Variant, maximum: Variant, quality: float) -> Variant:
	if minimum == maximum or quality <= 0.0:
		return minimum
	if quality >= 1.0:
		return maximum
	if key in COUNTS:
		var step := 2 if key == "blades" else 1
		var steps := int((int(maximum) - int(minimum)) / float(step))
		return int(minimum) + mini(steps, floori(quality * (steps + 1))) * step
	var low := minf(float(minimum), float(maximum))
	var high := maxf(float(minimum), float(maximum))
	return clampf(snappedf(lerpf(float(minimum), float(maximum), quality), 0.0001), low, high)


static func stronger(key: String, before: Variant, after: Variant, replace: Array) -> Variant:
	if before == null or after is bool or replace.has(key):
		return after
	if is_lower(key, []):
		return after if float(after) < float(before) else before
	return after if float(after) > float(before) else before


static func awaken(effects: Dictionary) -> void:
	for key in effects:
		var value: Variant = effects[key]
		if value is bool or key in COUNTS:
			continue
		var amount := float(value)
		if key in MULTIPLIERS and key not in ["blade_power", "quake_final_power"]:
			amount += maxf(0.0, amount - 1.0) * 0.2
		elif key in LOWER_IS_STRONGER or (key == "fan_angle" and amount < 0.5):
			amount /= 1.2
		elif key == "dash":
			amount += maxf(0.0, amount - 4.0) * 0.2
		elif key == "trail_width":
			amount += maxf(0.0, amount - 1.1) * 0.2
		else:
			amount *= 1.2
		effects[key] = minf(amount, float(CAPS.get(key, INF)))


static func restore_counts(effects: Dictionary) -> void:
	for key in COUNTS:
		if effects.has(key):
			effects[key] = int(effects[key])


static func unit(key: String) -> String:
	if key in SECONDS:
		return "초"
	if key in METERS:
		return "m"
	if key in STACKS:
		return "중첩"
	if key == "blades":
		return "발"
	if key in ["evade_cap", "evade_charge"]:
		return "% 게이지"
	if key in COUNTS:
		return "회"
	if key == "blade_speed":
		return "m/s"
	if key == "fan_angle":
		return "rad"
	if key in MULTIPLIERS or key == "dash_time_scale":
		return "배"
	return "%"


static func format_value(key: String, value: Variant) -> String:
	if key == "last_angle":
		return String.num(rad_to_deg(minf(PI * 0.5, 1.04 * float(value)) * 2.0), 2) + "°"
	var suffix := unit(key)
	var amount := float(value)
	if suffix == "%":
		amount *= 100.0
	return String.num(amount, 4) + suffix


