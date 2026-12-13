window.battleCards['char01_r']=[
	{
		"branch": "",
		"cooldown": 12.0,
		"description": "",
		"file": "char01_r_0.jpg",
		"fx": {},
		"hits": [
			30
		],
		"id": "char01_r_base",
		"name": "기본",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 0
	},
	{
		"branch": "area",
		"cooldown": 18.0,
		"description": "착지 원형 반경 +25%",
		"file": "char01_r_1.jpg",
		"fx": {
			"size": 1.25
		},
		"hits": [
			30
		],
		"id": "char01_r_area_1_0",
		"name": "대지 붕괴",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 1
	},
	{
		"branch": "area",
		"cooldown": 19.0,
		"description": "착지 반경 +40%",
		"file": "char01_r_2.jpg",
		"fx": {
			"size": 1.4
		},
		"hits": [
			30
		],
		"id": "char01_r_area_2_0",
		"name": "대지 분쇄",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 2
	},
	{
		"branch": "area",
		"cooldown": 22.0,
		"description": "착지 반경 +55%",
		"file": "char01_r_3.jpg",
		"fx": {
			"size": 1.55
		},
		"hits": [
			30
		],
		"id": "char01_r_area_3_0",
		"name": "광대한 붕괴",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 3
	},
	{
		"branch": "area",
		"cooldown": 19.0,
		"description": "원형 지진 피해 +30%",
		"file": "char01_r_4.jpg",
		"fx": {
			"quake_damage": 0.3,
			"size": 1.25
		},
		"hits": [
			30
		],
		"id": "char01_r_area_2_1",
		"name": "대지의 심판",
		"path": 1,
		"status": {},
		"stride": 2,
		"tier": 2
	},
	{
		"branch": "area",
		"cooldown": 22.0,
		"description": "착지 0.4초 뒤 기본 피해 35%의 충격파",
		"file": "char01_r_5.jpg",
		"fx": {
			"aftershock": 0.35,
			"quake_damage": 0.3,
			"size": 1.25
		},
		"hits": [
			30,
			42
		],
		"id": "char01_r_area_3_1",
		"name": "이중 붕괴",
		"path": 1,
		"status": {},
		"stride": 2,
		"tier": 3
	},
	{
		"branch": "focus",
		"cooldown": 12.0,
		"description": "착지 타격을 전방의 세 원형 지진으로 교체",
		"file": "char01_r_6.jpg",
		"fx": {
			"quake_distance": 1
		},
		"hits": [
			30,
			36,
			42
		],
		"id": "char01_r_focus_1_0",
		"name": "삼연 지진파",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 1
	},
	{
		"branch": "focus",
		"cooldown": 13.0,
		"description": "세 지진 중심의 전방 거리 +15%",
		"file": "char01_r_7.jpg",
		"fx": {
			"quake_distance": 1.15
		},
		"hits": [
			30,
			36,
			42
		],
		"id": "char01_r_focus_2_0",
		"name": "진격의 지진파",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 2
	},
	{
		"branch": "focus",
		"cooldown": 15.0,
		"description": "세 번째 지진 반경 +25%",
		"file": "char01_r_8.jpg",
		"fx": {
			"quake_distance": 1.15,
			"quake_final_size": 1.25
		},
		"hits": [
			30,
			36,
			42
		],
		"id": "char01_r_focus_3_0",
		"name": "강화된 삼연파",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 3
	},
	{
		"branch": "focus",
		"cooldown": 13.0,
		"description": "세 번째 지진 피해 +30%",
		"file": "char01_r_9.jpg",
		"fx": {
			"quake_distance": 1,
			"quake_final_power": 1.3
		},
		"hits": [
			30,
			36,
			42
		],
		"id": "char01_r_focus_2_1",
		"name": "천지파열",
		"path": 1,
		"status": {},
		"stride": 4,
		"tier": 2
	},
	{
		"branch": "focus",
		"cooldown": 15.0,
		"description": "세 번째 지진 피해 +60%",
		"file": "char01_r_10.jpg",
		"fx": {
			"quake_distance": 1,
			"quake_final_power": 1.6
		},
		"hits": [
			30,
			36,
			42
		],
		"id": "char01_r_focus_3_1",
		"name": "천지 분쇄",
		"path": 1,
		"status": {},
		"stride": 4,
		"tier": 3
	},
	{
		"branch": "utility",
		"cooldown": 12.0,
		"description": "도약 시작부터 착지 공격 동작 종료까지 피해 면역",
		"file": "char01_r_11.jpg",
		"fx": {
			"immune": true,
			"immune_to_finish": true
		},
		"hits": [
			30
		],
		"id": "char01_r_utility_1_0",
		"name": "불멸의 도약",
		"path": 0,
		"status": {
			"blocked": 4
		},
		"stride": 2,
		"tier": 1
	},
	{
		"branch": "utility",
		"cooldown": 12.0,
		"description": "착지 후 2초간 받는 피해 35% 감소",
		"file": "char01_r_12.jpg",
		"fx": {
			"immune": true,
			"immune_to_finish": true,
			"post_guard": 0.35,
			"post_guard_time": 2
		},
		"hits": [
			30
		],
		"id": "char01_r_utility_2_0",
		"name": "수호의 도약",
		"path": 0,
		"status": {
			"blocked": 4,
			"guard": 0.35
		},
		"stride": 4,
		"tier": 2
	},
	{
		"branch": "utility",
		"cooldown": 12.0,
		"description": "피해 감소 지속시간 4초",
		"file": "char01_r_13.jpg",
		"fx": {
			"immune": true,
			"immune_to_finish": true,
			"post_guard": 0.35,
			"post_guard_time": 4
		},
		"hits": [
			30
		],
		"id": "char01_r_utility_3_0",
		"name": "전장의 수호자",
		"path": 0,
		"status": {
			"blocked": 4,
			"guard": 0.35
		},
		"stride": 4,
		"tier": 3
	},
	{
		"branch": "utility",
		"cooldown": 12.0,
		"description": "착지 후 4초간 최대 HP 12% 보호막",
		"file": "char01_r_14.jpg",
		"fx": {
			"immune": true,
			"immune_to_finish": true,
			"shield": 0.12,
			"shield_time": 4
		},
		"hits": [
			30
		],
		"id": "char01_r_utility_2_1",
		"name": "불멸의 기사",
		"path": 1,
		"status": {
			"blocked": 4,
			"shield": 0.12
		},
		"stride": 4,
		"tier": 2
	},
	{
		"branch": "utility",
		"cooldown": 12.0,
		"description": "보호막 흡수량 최대 HP 18%로 증가",
		"file": "char01_r_15.jpg",
		"fx": {
			"immune": true,
			"immune_to_finish": true,
			"shield": 0.18,
			"shield_time": 4
		},
		"hits": [
			30
		],
		"id": "char01_r_utility_3_1",
		"name": "불멸의 의지",
		"path": 1,
		"status": {
			"blocked": 4,
			"shield": 0.18
		},
		"stride": 4,
		"tier": 3
	}
];
