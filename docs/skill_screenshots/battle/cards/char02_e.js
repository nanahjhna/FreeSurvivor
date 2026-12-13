window.battleCards['char02_e']=[
	{
		"branch": "",
		"cooldown": 6.0,
		"description": "",
		"file": "char02_e_0.jpg",
		"fx": {},
		"hits": [
			43
		],
		"id": "char02_e_base",
		"name": "기본",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 0
	},
	{
		"branch": "area",
		"cooldown": 8.0,
		"description": "근접 공격이 전방 8m 관통 바람 칼날로 변화",
		"file": "char02_e_1.jpg",
		"fx": {
			"blade_power": 1,
			"blade_reach": 8,
			"blade_speed": 17,
			"blades": 1
		},
		"hits": [
			46,
			49
		],
		"id": "char02_e_area_1_0",
		"name": "진공 참격",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 1
	},
	{
		"branch": "area",
		"cooldown": 9.0,
		"description": "바람 칼날 11m, 이동 속도 증가",
		"file": "char02_e_2.jpg",
		"fx": {
			"blade_power": 1,
			"blade_reach": 11,
			"blade_speed": 22,
			"blades": 1
		},
		"hits": [
			46,
			48
		],
		"id": "char02_e_area_2_0",
		"name": "장거리 진공",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 2
	},
	{
		"branch": "area",
		"cooldown": 10.0,
		"description": "바람 칼날 13m, 피해 +25%",
		"file": "char02_e_3.jpg",
		"fx": {
			"blade_power": 1.25,
			"blade_reach": 13,
			"blade_speed": 22,
			"blades": 1
		},
		"hits": [
			46,
			48
		],
		"id": "char02_e_area_3_0",
		"name": "진공 관통파",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 3
	},
	{
		"branch": "area",
		"cooldown": 10.0,
		"description": "칼날 복귀 시 대상마다 1회 추가 적중",
		"file": "char02_e_4.jpg",
		"fx": {
			"blade_power": 1,
			"blade_reach": 8,
			"blade_return": true,
			"blade_speed": 17,
			"blades": 1,
			"return_power": 0.55
		},
		"hits": [
			46,
			49,
			79,
			82
		],
		"id": "char02_e_area_2_1",
		"name": "역류하는 칼날",
		"path": 1,
		"status": {},
		"stride": 4,
		"tier": 2
	},
	{
		"branch": "area",
		"cooldown": 11.0,
		"description": "복귀 피해 85%, 복귀 폭 +30%",
		"file": "char02_e_5.jpg",
		"fx": {
			"blade_power": 1,
			"blade_reach": 8,
			"blade_return": true,
			"blade_speed": 17,
			"blades": 1,
			"return_power": 0.85,
			"return_width": 1.3
		},
		"hits": [
			46,
			49,
			79,
			82
		],
		"id": "char02_e_area_3_1",
		"name": "왕복 크레센트",
		"path": 1,
		"status": {},
		"stride": 4,
		"tier": 3
	},
	{
		"branch": "focus",
		"cooldown": 9.0,
		"description": "첫 적에 멈추는 바람 칼날 3발을 부채꼴 발사",
		"file": "char02_e_6.jpg",
		"fx": {
			"blade_power": 0.7,
			"blade_reach": 7,
			"blade_speed": 18,
			"blades": 3,
			"fan_angle": 0.55
		},
		"hits": [
			46,
			48
		],
		"id": "char02_e_focus_1_0",
		"name": "삼중 크레센트",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 1
	},
	{
		"branch": "focus",
		"cooldown": 11.0,
		"description": "칼날 5발, 발사 각도 확대",
		"file": "char02_e_7.jpg",
		"fx": {
			"blade_power": 0.7,
			"blade_reach": 7,
			"blade_speed": 18,
			"blades": 5,
			"fan_angle": 0.76
		},
		"hits": [
			46,
			48,
			50
		],
		"id": "char02_e_focus_2_0",
		"name": "확산 크레센트",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 2
	},
	{
		"branch": "focus",
		"cooldown": 13.0,
		"description": "칼날 7발, 더 넓은 각도",
		"file": "char02_e_8.jpg",
		"fx": {
			"blade_power": 0.7,
			"blade_reach": 7,
			"blade_speed": 18,
			"blades": 7,
			"fan_angle": 0.95
		},
		"hits": [
			46,
			48
		],
		"id": "char02_e_focus_3_0",
		"name": "폭풍의 부채",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 3
	},
	{
		"branch": "focus",
		"cooldown": 10.0,
		"description": "발사 각도 축소, 중앙 칼날 피해 강화",
		"file": "char02_e_9.jpg",
		"fx": {
			"blade_power": 0.7,
			"blade_reach": 7,
			"blade_speed": 18,
			"blades": 3,
			"central_power": 1.35,
			"fan_angle": 0.28
		},
		"hits": [
			46
		],
		"id": "char02_e_focus_2_1",
		"name": "집중 크레센트",
		"path": 1,
		"status": {},
		"stride": 2,
		"tier": 2
	},
	{
		"branch": "focus",
		"cooldown": 11.0,
		"description": "비껴난 칼날이 중앙으로 수렴, 같은 적의 후속 피해 35%",
		"file": "char02_e_10.jpg",
		"fx": {
			"blade_power": 0.7,
			"blade_reach": 7,
			"blade_speed": 18,
			"blades": 3,
			"central_power": 1.35,
			"converge": true,
			"fan_angle": 0.28
		},
		"hits": [
			46
		],
		"id": "char02_e_focus_3_1",
		"name": "삼중 압축파",
		"path": 1,
		"status": {},
		"stride": 2,
		"tier": 3
	},
	{
		"branch": "utility",
		"cooldown": 6.0,
		"description": "주 대상 방어력 30% 감소, 4초",
		"file": "char02_e_11.jpg",
		"fx": {
			"armor": 0.3,
			"armor_time": 4
		},
		"hits": [
			43
		],
		"id": "char02_e_utility_1_0",
		"name": "뼈 분쇄",
		"path": 0,
		"status": {
			"armor": 0.3
		},
		"stride": 2,
		"tier": 1
	},
	{
		"branch": "utility",
		"cooldown": 6.0,
		"description": "주 대상 이동속도 35% 감소, 3초",
		"file": "char02_e_12.jpg",
		"fx": {
			"armor": 0.3,
			"armor_time": 4,
			"slow": 0.35,
			"slow_time": 3
		},
		"hits": [
			43
		],
		"id": "char02_e_utility_2_0",
		"name": "하체 파괴",
		"path": 0,
		"status": {
			"armor": 0.3,
			"slow": 0.35
		},
		"stride": 2,
		"tier": 2
	},
	{
		"branch": "utility",
		"cooldown": 6.0,
		"description": "이동속도 55% 감소, 일반 적 0.45초 기절",
		"file": "char02_e_13.jpg",
		"fx": {
			"armor": 0.3,
			"armor_time": 4,
			"slow": 0.55,
			"slow_time": 3,
			"stun": 0.45
		},
		"hits": [
			43
		],
		"id": "char02_e_utility_3_0",
		"name": "관절 봉쇄",
		"path": 0,
		"status": {
			"armor": 0.3,
			"slow": 0.55,
			"stun": 1.0
		},
		"stride": 2,
		"tier": 3
	},
	{
		"branch": "utility",
		"cooldown": 6.0,
		"description": "표식 중 레이나의 두 번째 스킬 타격에 추가 피해",
		"file": "char02_e_14.jpg",
		"fx": {
			"armor": 0.3,
			"armor_time": 4,
			"mark_combo": 0.22
		},
		"hits": [
			43,
			86,
			100,
			114,
			127
		],
		"id": "char02_e_utility_2_1",
		"name": "균형 붕괴",
		"path": 1,
		"status": {
			"armor": 0.3,
			"reina_mark_hits": 2.0
		},
		"stride": 4,
		"tier": 2
	},
	{
		"branch": "utility",
		"cooldown": 6.0,
		"description": "표식 중 Q·W 타격마다 추가 피해 +15%",
		"file": "char02_e_15.jpg",
		"fx": {
			"armor": 0.3,
			"armor_time": 4,
			"mark_combo": 0.22,
			"mark_qw": 0.15
		},
		"hits": [
			43,
			86,
			100,
			114,
			127
		],
		"id": "char02_e_utility_3_1",
		"name": "격투의 표적",
		"path": 1,
		"status": {
			"armor": 0.3,
			"reina_mark_hits": 2.0
		},
		"stride": 4,
		"tier": 3
	}
];
