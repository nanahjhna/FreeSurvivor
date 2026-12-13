window.battleCards['char01_q']=[
	{
		"branch": "",
		"cooldown": 3.0,
		"description": "",
		"file": "char01_q_0.jpg",
		"fx": {},
		"hits": [
			15
		],
		"id": "char01_q_base",
		"name": "기본",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 0
	},
	{
		"branch": "area",
		"cooldown": 5.0,
		"description": "밀어낸 적이 다른 적과 충돌하면 피해를 줍니다.",
		"file": "char01_q_1.jpg",
		"fx": {
			"domino": 1
		},
		"hits": [
			15,
			22
		],
		"id": "char01_q_area_1_0",
		"name": "인간 대포",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 1
	},
	{
		"branch": "area",
		"cooldown": 6.0,
		"description": "충돌 피해 +50%",
		"file": "char01_q_2.jpg",
		"fx": {
			"domino": 1,
			"domino_power": 1.5
		},
		"hits": [
			15,
			22
		],
		"id": "char01_q_area_2_0",
		"name": "강철 충돌",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 2
	},
	{
		"branch": "area",
		"cooldown": 8.0,
		"description": "마지막 충돌 지점에 반경 2m 폭발",
		"file": "char01_q_3.jpg",
		"fx": {
			"domino": 1,
			"domino_blast": 2,
			"domino_power": 1.5
		},
		"hits": [
			15,
			22
		],
		"id": "char01_q_area_3_0",
		"name": "연쇄 폭발",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 3
	},
	{
		"branch": "area",
		"cooldown": 6.0,
		"description": "충돌을 최대 3번 연쇄",
		"file": "char01_q_4.jpg",
		"fx": {
			"domino": 3
		},
		"hits": [
			15,
			22,
			29,
			36
		],
		"id": "char01_q_area_2_1",
		"name": "도미노 붕괴",
		"path": 1,
		"status": {},
		"stride": 2,
		"tier": 2
	},
	{
		"branch": "area",
		"cooldown": 7.0,
		"description": "두 번째 적부터 전달 넉백 거리 +50%",
		"file": "char01_q_5.jpg",
		"fx": {
			"domino": 3,
			"domino_transfer": 1.5
		},
		"hits": [
			15,
			22,
			29,
			36
		],
		"id": "char01_q_area_3_1",
		"name": "전달 충격",
		"path": 1,
		"status": {},
		"stride": 2,
		"tier": 3
	},
	{
		"branch": "focus",
		"cooldown": 3.0,
		"description": "좁은 전방의 주 대상에게 피해 +25%",
		"file": "char01_q_6.jpg",
		"fx": {
			"angle": 0.38,
			"primary": 0.25
		},
		"hits": [
			15
		],
		"id": "char01_q_focus_1_0",
		"name": "파쇄의 발차기",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 1
	},
	{
		"branch": "focus",
		"cooldown": 3.0,
		"description": "주 대상 피해 보너스 +50%로 증가",
		"file": "char01_q_7.jpg",
		"fx": {
			"angle": 0.38,
			"primary": 0.5
		},
		"hits": [
			15
		],
		"id": "char01_q_focus_2_0",
		"name": "극한 강타",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 2
	},
	{
		"branch": "focus",
		"cooldown": 3.0,
		"description": "보스·정예에게 피해 +60% 추가",
		"file": "char01_q_8.jpg",
		"fx": {
			"angle": 0.38,
			"boss_bonus": 0.6,
			"primary": 0.5
		},
		"hits": [
			15
		],
		"id": "char01_q_focus_3_0",
		"name": "거인 파쇄",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 3
	},
	{
		"branch": "focus",
		"cooldown": 3.0,
		"description": "주 대상 방어력 25% 감소 · 5초",
		"file": "char01_q_9.jpg",
		"fx": {
			"angle": 0.38,
			"armor": 0.25,
			"armor_time": 5,
			"primary": 0.25
		},
		"hits": [
			15
		],
		"id": "char01_q_focus_2_1",
		"name": "방어 붕괴",
		"path": 1,
		"status": {
			"armor": 0.25
		},
		"stride": 4,
		"tier": 2
	},
	{
		"branch": "focus",
		"cooldown": 3.0,
		"description": "방어력 감소 40%로 증가",
		"file": "char01_q_10.jpg",
		"fx": {
			"angle": 0.38,
			"armor": 0.4,
			"armor_time": 5,
			"primary": 0.25
		},
		"hits": [
			15
		],
		"id": "char01_q_focus_3_1",
		"name": "갑옷 분쇄",
		"path": 1,
		"status": {
			"armor": 0.4
		},
		"stride": 4,
		"tier": 3
	},
	{
		"branch": "utility",
		"cooldown": 3.0,
		"description": "적중한 적마다 이동속도 +8% · 최대 5중첩 · 3초",
		"file": "char01_q_11.jpg",
		"fx": {
			"move_cap": 5,
			"move_per_hit": 0.08,
			"move_time": 3
		},
		"hits": [
			15
		],
		"id": "char01_q_utility_1_0",
		"name": "질풍의 발차기",
		"path": 0,
		"status": {
			"move": 0.4
		},
		"stride": 4,
		"tier": 1
	},
	{
		"branch": "utility",
		"cooldown": 3.0,
		"description": "적당 이동속도 +10%로 증가",
		"file": "char01_q_12.jpg",
		"fx": {
			"move_cap": 5,
			"move_per_hit": 0.1,
			"move_time": 3
		},
		"hits": [
			15
		],
		"id": "char01_q_utility_2_0",
		"name": "폭풍의 발걸음",
		"path": 0,
		"status": {
			"move": 0.5
		},
		"stride": 4,
		"tier": 2
	},
	{
		"branch": "utility",
		"cooldown": 3.0,
		"description": "최대 6중첩",
		"file": "char01_q_13.jpg",
		"fx": {
			"move_cap": 6,
			"move_per_hit": 0.1,
			"move_time": 3
		},
		"hits": [
			15
		],
		"id": "char01_q_utility_3_0",
		"name": "질풍의 연쇄",
		"path": 0,
		"status": {
			"move": 0.6
		},
		"stride": 4,
		"tier": 3
	},
	{
		"branch": "utility",
		"cooldown": 3.0,
		"description": "이동속도 버프 4초",
		"file": "char01_q_14.jpg",
		"fx": {
			"move_cap": 5,
			"move_per_hit": 0.08,
			"move_time": 4
		},
		"hits": [
			15
		],
		"id": "char01_q_utility_2_1",
		"name": "지속 가속",
		"path": 1,
		"status": {
			"move": 0.4
		},
		"stride": 4,
		"tier": 2
	},
	{
		"branch": "utility",
		"cooldown": 3.0,
		"description": "Q로 처치한 시전은 버프 2초 연장",
		"file": "char01_q_15.jpg",
		"fx": {
			"move_cap": 5,
			"move_extend": 2,
			"move_per_hit": 0.08,
			"move_time": 4
		},
		"hits": [
			15
		],
		"id": "char01_q_utility_3_1",
		"name": "추격의 바람",
		"path": 1,
		"status": {
			"move": 0.4
		},
		"stride": 4,
		"tier": 3
	}
];
