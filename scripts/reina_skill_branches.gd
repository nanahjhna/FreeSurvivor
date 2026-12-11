extends RefCounted

const BRANCHES := {
	"char02_flying_kick": {
		"chase": ["추격", "첫 대상만 차고 같은 대상을 한 번 더 찹니다.", "삼연 추격", "같은 대상에게 세 번째 발차기를 넣습니다."],
		"clearway": ["길 열기", "첫 적을 뒤로 밀고, 그 뒤에 줄 선 적도 밀어냅니다.", "넓은 통로", "더 넓은 통로를 쓸고 적을 더 멀리 밀어냅니다."],
		"ambush": ["기습 돌파", "첫 대상 뒤로 파고들며 주변 적까지 함께 걷어찹니다.", "기습 연쇄", "첫 대상이 쓰러지면 다음 적으로 추가 돌진합니다."],
	},
	"char02_hurricane_kick": {
		"moving": ["이동 회전", "네 번의 회전 타격이 이동 중 레이나를 따라갑니다.", "연장 회전", "서로 다른 적 3명을 맞히면 회전 타격이 한 번 추가됩니다."],
		"center": ["중심 회전", "시전 위치에 네 번 타격합니다. 2번 맞은 적에게 마지막 타격이 강해집니다.", "중심 강타", "앞선 세 타격을 모두 맞은 적에게 더 강한 마무리를 넣습니다."],
		"spread": ["확산 회전", "회전 타격이 주변으로 퍼져 더 많은 적을 건드립니다.", "회오리 잔상", "마지막 회전 뒤 잔상이 한 번 더 남습니다."],
	},
	"char02_inside_crescent": {
		"edge": ["끝거리 발차기", "초승달 바깥쪽에서 맞은 적에게 더 큰 피해를 줍니다.", "초승달 끝", "강화되는 끝거리 구간이 넓어지고 끝 타격이 강해집니다."],
		"backsweep": ["되차기", "가까운 적을 맞히면 뒤쪽도 한 번 휩씁니다.", "양면 제압", "뒤쪽 타격의 범위와 피해가 증가합니다."],
		"crescent": ["연속 초승달", "앞쪽에 두 개의 초승달 궤적을 연속으로 만듭니다.", "겹초승달", "두 초승달이 겹치는 지점의 피해가 증가합니다."],
	},
	"char02_flying_knee_punch": {
		"entry": ["돌입", "짧게 돌진한 뒤 마지막 주먹이 착지점 주변을 강타합니다.", "착지 충격파", "착지 강타가 더 넓게 퍼지고 바깥쪽 적도 밀어냅니다."],
		"focus": ["집중 연타", "무릎으로 맞힌 첫 대상에게 후속 주먹을 집중합니다.", "마무리 주먹", "같은 대상을 한 번 더 강하게 때립니다."],
		"landing": ["광역 착지", "돌입 후 착지 지점에 넓은 충격을 남깁니다.", "착지 연쇄", "착지 충격 뒤 작은 파동이 한 번 더 퍼집니다."],
	},
}

static func configure_hit_beats(definition: Dictionary, branch: String, stage: int) -> void:
	var times := PackedFloat32Array()
	var weights := PackedFloat32Array()
	match branch:
		"chase", "ambush":
			times = PackedFloat32Array([0.46, 0.66, 0.84] if stage == 2 else [0.46, 0.66])
			weights = PackedFloat32Array([0.7, 0.6, 0.42])
		"clearway", "edge":
			return
		"moving", "center", "spread":
			times = PackedFloat32Array([0.12, 0.58, 1.04, 1.50])
			if branch in ["moving", "spread"] and stage == 2:
				times.append(1.68)
			weights = PackedFloat32Array([0.25, 0.25, 0.25, 0.25, 0.35])
		"backsweep":
			times = PackedFloat32Array([1.37, 1.58])
			weights = PackedFloat32Array([0.85, 0.8 if stage == 2 else 0.55])
		"crescent":
			times = PackedFloat32Array([1.20, 1.46] if stage == 2 else [1.20])
			weights = PackedFloat32Array([0.9, 0.58] if stage == 2 else [0.9])
		"entry", "landing":
			definition["dash_distance"] = 3.0
			definition["dash_duration"] = 0.42
			times = PackedFloat32Array([0.60, 1.43, 1.70] if branch == "landing" and stage == 2 else [0.60, 1.43])
			weights = PackedFloat32Array([0.32, 0.85, 0.42] if branch == "landing" and stage == 2 else [0.32, 0.85])
		"focus":
			times = PackedFloat32Array([0.60, 0.80, 1.43, 1.59] if stage == 2 else [0.60, 0.80, 1.43])
			weights = PackedFloat32Array([0.32, 0.48, 0.73, 0.60])
	for index in times.size():
		weights[index] *= float(definition.get("base_dmg_ratio", 1.0))
	weights.resize(times.size())
	definition["effect_sequence_delays"] = times
	definition["effect_sequence_damage_ratios"] = weights
