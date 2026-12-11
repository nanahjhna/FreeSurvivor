extends RefCounted

const BRANCHES := {
	"Great_Sword_Kick_Attack": {
		"repel": ["밀어차기", "가까운 적을 넓게 걷어차 뒤로 밀어냅니다.", "포위 돌파", "걷어차는 폭과 밀치는 거리가 늘어납니다."],
		"longkick": ["직선 충격", "좁고 긴 충격파로 일렬의 적을 타격합니다.", "끝거리 충격", "충격파가 더 멀리 닿고 끝부분 피해가 증가합니다."],
		"shockstep": ["충격 돌파", "짧은 전방 돌진으로 여러 적을 밀어냅니다.", "파상 충격", "돌진 끝에서 두 번째 충격파가 이어집니다."],
	},
	"Two_Hand_Sword_Combo": {
		"focuscut": ["집중 검격", "첫 검격에 걸린 적 하나를 남은 두 번의 검격으로 노립니다.", "삼단 마무리", "같은 적에게 세 검격을 모두 맞히면 마지막 검격이 강해집니다."],
		"crosscut": ["교차 횡베기", "왼쪽과 오른쪽을 번갈아 베고 마지막에 정면을 벱니다.", "교차점 절단", "양쪽 검격을 모두 맞은 적에게 마지막 검격이 강해집니다."],
		"spiralcut": ["회전 검무", "세 검격이 좌우로 넓게 퍼지며 주변을 압박합니다.", "검무 폭발", "마지막 검격이 교차 지점에서 추가 피해를 냅니다."],
	},
	"Sword_Dash_RM": {
		"trailcut": ["돌진 궤적", "돌진을 마치면 실제로 지나온 경로를 한 번 벱니다.", "검흔 재격", "넓어진 검흔이 잠시 뒤 같은 경로를 다시 벱니다."],
		"arrivalcut": ["도착 참격", "도착점에 넓은 충격을 일으킵니다.", "착지 중심격", "도착점 가까이 있는 적에게 더 큰 피해를 줍니다."],
		"piercedash": ["관통 돌진", "돌진 경로를 좁고 길게 관통합니다.", "관통 잔상", "돌진 경로를 잠시 뒤 다시 베어냅니다."],
	},
	"Great_Sword_Jump_Attack": {
		"crush": ["중심 분쇄", "착지점 가까이에 강한 피해를 집중합니다.", "지면 균열", "같은 지점에 작은 범위의 두 번째 타격이 발생합니다."],
		"shockring": ["외곽 충격파", "착지점 바깥쪽 고리의 적을 타격하고 밀어냅니다.", "이중 충격파", "첫 고리 바깥에 두 번째 충격파가 퍼집니다."],
		"quake": ["지면 도약", "착지점에서 넓은 원형 충격을 일으킵니다.", "지진 파동", "충격파가 바깥으로 한 번 더 퍼집니다."],
	},
}

static func configure_hit_beats(definition: Dictionary, branch: String, stage: int) -> void:
	var contact := float(definition.get("impact_delay", 0.0))
	var times := PackedFloat32Array([contact])
	var weights := PackedFloat32Array([1.0])
	if branch in ["focuscut", "crosscut"]:
		times = PackedFloat32Array(definition["effect_sequence_delays"])
		weights = PackedFloat32Array([0.31, 0.31, 0.38])
	elif stage == 2 and branch in ["trailcut", "crush", "shockring", "shockstep", "piercedash", "quake"]:
		times.append(contact + 0.23)
		weights.append(0.45 if branch == "crush" else 0.55)
	elif branch == "spiralcut":
		times = PackedFloat32Array([contact, contact + 0.18, contact + 0.36])
		weights = PackedFloat32Array([0.31, 0.31, 0.38])
	for index in weights.size():
		weights[index] *= float(definition.get("base_dmg_ratio", 1.0))
	definition["effect_sequence_delays"] = times
	definition["effect_sequence_damage_ratios"] = weights
