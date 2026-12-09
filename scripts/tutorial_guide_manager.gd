extends Node
class_name TutorialGuideManager

var hints: Dictionary = {
	"stat_growth": "능력치 포인트를 사용하여 캐릭터를 강화하세요.",
	"skill_manage": "보유한 스킬을 전투 슬롯에 장착하세요.",
	"battle_prep": "스테이지를 선택하고 전투를 시작하세요.",
	"xp_pickup": "경험치 구슬에 접근하면 전투 레벨이 오릅니다.",
	"shrine": "성소에 접근하면 공격·회복 효과를 얻습니다.",
	"card_shop": "카드를 선택해 이번 전투의 능력을 강화하세요.",
	"elite": "정예가 나타났습니다. 일반 적보다 강하지만 보상이 큽니다.",
	"boss": "거대한 기척… 보스가 곧 나타납니다."
}

func get_hint(key: String) -> String:
	return hints.get(key, "")
