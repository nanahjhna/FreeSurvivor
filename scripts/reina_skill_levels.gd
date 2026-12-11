extends RefCounted

const EFFECTS := {
	"char02_flying_kick": ["더 먼 적까지 발차기가 닿습니다.", "첫 대상에게 후속 발차기를 한 번 더 넣습니다."],
	"char02_hurricane_kick": ["회전 발차기의 반경이 넓어집니다.", "마지막 회전 타격을 한 번 더 합니다."],
	"char02_inside_crescent": ["초승달 끝부분에 맞은 적에게 피해가 증가합니다.", "두 번째 초승달이 뒤쪽 적을 휩씁니다."],
	"char02_flying_knee_punch": ["콤보의 마지막 주먹이 더 강해집니다.", "마지막 주먹이 착지점에 충격파를 냅니다."],
}
const REQUIREMENTS := {
	"char02_hurricane_kick": {"skill": "char02_flying_kick", "name": "날아차기", "rank": 2, "battle_level": 5},
	"char02_flying_knee_punch": {"skill": "char02_inside_crescent", "name": "인사이드 크레센트", "rank": 2, "battle_level": 7},
}

static func configure(definition: Dictionary, skill_id: String, level: int) -> void:
	var branch := ""
	var times: Array = []
	var weights: Array = []
	match skill_id:
		"char02_flying_kick":
			if level >= 2:
				definition["range"] = float(definition["range"]) * 1.2
			if level == 3:
				branch = "levelkick"
				times = [0.46, 0.68]
				weights = [1.0, 0.6]
		"char02_hurricane_kick":
			if level >= 2:
				definition["range"] = float(definition["range"]) * 1.2
			branch = "levelspin"
			times = [0.12, 0.58, 1.04, 1.50]
			weights = [0.25, 0.25, 0.25, 0.25]
			if level == 3:
				times.append(1.68)
				weights.append(0.35)
		"char02_inside_crescent":
			if level >= 2:
				branch = "levelsweep"
				times = [1.37, 1.58] if level == 3 else [1.37]
				weights = [1.0, 0.55] if level == 3 else [1.0]
		"char02_flying_knee_punch":
			branch = "levelpunch"
			times = [0.60, 0.80, 1.43]
			weights = [0.25, 0.30, 0.65 if level >= 2 else 0.45]
	if branch.is_empty():
		return
	definition["reina_branch"] = branch
	definition["skill_evolution_stage"] = 2 if level == 3 else 1
	definition["reina_skill_level"] = level
	for index in weights.size():
		weights[index] = float(weights[index]) * float(definition.get("base_dmg_ratio", 1.0))
	definition["effect_sequence_delays"] = PackedFloat32Array(times)
	definition["effect_sequence_damage_ratios"] = PackedFloat32Array(weights)
