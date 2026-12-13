window.battleCards['char01_e']=[
	{
		"branch": "",
		"cooldown": 5.0,
		"description": "",
		"file": "char01_e_0.jpg",
		"fx": {},
		"hits": [
			15
		],
		"id": "char01_e_base",
		"name": "기본",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 0
	},
	{
		"branch": "area",
		"cooldown": 7.0,
		"description": "돌진 경로의 적에게 기본 피해의 35%",
		"file": "char01_e_1.jpg",
		"fx": {
			"trail": 0.35
		},
		"hits": [
			3,
			15
		],
		"id": "char01_e_area_1_0",
		"name": "관통 참격",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 1
	},
	{
		"branch": "area",
		"cooldown": 8.0,
		"description": "경로 판정 반폭 1.4m",
		"file": "char01_e_2.jpg",
		"fx": {
			"trail": 0.35,
			"trail_width": 1.4
		},
		"hits": [
			2,
			15
		],
		"id": "char01_e_area_2_0",
		"name": "광폭 돌진",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 2
	},
	{
		"branch": "area",
		"cooldown": 9.0,
		"description": "경로 판정 반폭 1.7m",
		"file": "char01_e_3.jpg",
		"fx": {
			"trail": 0.35,
			"trail_width": 1.7
		},
		"hits": [
			1,
			8,
			13,
			15
		],
		"id": "char01_e_area_3_0",
		"name": "확장 관통",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 3
	},
	{
		"branch": "area",
		"cooldown": 8.0,
		"description": "경로 피해 55%",
		"file": "char01_e_4.jpg",
		"fx": {
			"trail": 0.55
		},
		"hits": [
			3,
			15
		],
		"id": "char01_e_area_2_1",
		"name": "파괴 돌진",
		"path": 1,
		"status": {},
		"stride": 2,
		"tier": 2
	},
	{
		"branch": "area",
		"cooldown": 9.0,
		"description": "도착 참격 피해 +45%",
		"file": "char01_e_5.jpg",
		"fx": {
			"finisher": 0.45,
			"trail": 0.55
		},
		"hits": [
			3,
			15
		],
		"id": "char01_e_area_3_1",
		"name": "파괴의 끝",
		"path": 1,
		"status": {},
		"stride": 2,
		"tier": 3
	},
	{
		"branch": "focus",
		"cooldown": 5.0,
		"description": "최대 돌진 거리 5.5m",
		"file": "char01_e_6.jpg",
		"fx": {
			"dash": 5.5
		},
		"hits": [
			15
		],
		"id": "char01_e_focus_1_0",
		"name": "질풍 돌파",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 1
	},
	{
		"branch": "focus",
		"cooldown": 5.0,
		"description": "최대 돌진 거리 6.5m",
		"file": "char01_e_7.jpg",
		"fx": {
			"dash": 6.5
		},
		"hits": [
			15
		],
		"id": "char01_e_focus_2_0",
		"name": "초장거리 돌진",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 2
	},
	{
		"branch": "focus",
		"cooldown": 5.0,
		"description": "최대 돌진 거리 7.5m",
		"file": "char01_e_8.jpg",
		"fx": {
			"dash": 7.5
		},
		"hits": [
			15
		],
		"id": "char01_e_focus_3_0",
		"name": "질풍 질주",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 3
	},
	{
		"branch": "focus",
		"cooldown": 4.0,
		"description": "쿨타임 4초",
		"file": "char01_e_9.jpg",
		"fx": {
			"dash": 5.5
		},
		"hits": [
			15
		],
		"id": "char01_e_focus_2_1",
		"name": "신속 돌진",
		"path": 1,
		"status": {
			"ready": true
		},
		"stride": 4,
		"tier": 2
	},
	{
		"branch": "focus",
		"cooldown": 4.0,
		"description": "도착 후 2초간 이동속도 +25%",
		"file": "char01_e_10.jpg",
		"fx": {
			"dash": 5.5,
			"move": 0.25,
			"move_time": 2
		},
		"hits": [
			15
		],
		"id": "char01_e_focus_3_1",
		"name": "신속한 발걸음",
		"path": 1,
		"status": {
			"move": 0.25,
			"ready": true
		},
		"stride": 4,
		"tier": 3
	},
	{
		"branch": "utility",
		"cooldown": 5.0,
		"description": "돌진 이동 중 피해 면역",
		"file": "char01_e_11.jpg",
		"fx": {
			"dash_immune": true
		},
		"hits": [
			15
		],
		"id": "char01_e_utility_1_0",
		"name": "무적 돌진",
		"path": 0,
		"status": {
			"blocked": 1
		},
		"stride": 2,
		"tier": 1
	},
	{
		"branch": "utility",
		"cooldown": 5.0,
		"description": "도착 후에도 0.25초간 피해 면역",
		"file": "char01_e_12.jpg",
		"fx": {
			"dash_immune": true,
			"post_immune_time": 0.25
		},
		"hits": [
			15
		],
		"id": "char01_e_utility_2_0",
		"name": "완벽한 회피",
		"path": 0,
		"status": {
			"blocked": 1
		},
		"stride": 2,
		"tier": 2
	},
	{
		"branch": "utility",
		"cooldown": 5.0,
		"description": "도착 참격 동작 종료까지 피해 면역",
		"file": "char01_e_13.jpg",
		"fx": {
			"dash_immune": true,
			"immune_to_finish": true,
			"post_immune_time": 0.25
		},
		"hits": [
			15
		],
		"id": "char01_e_utility_3_0",
		"name": "무결점 돌진",
		"path": 0,
		"status": {
			"blocked": 1
		},
		"stride": 2,
		"tier": 3
	},
	{
		"branch": "utility",
		"cooldown": 5.0,
		"description": "돌진 중 공격 차단 시 남은 쿨타임 25% 환급 · 시전당 1회",
		"file": "char01_e_14.jpg",
		"fx": {
			"dash_immune": true,
			"evade_refund": 0.25
		},
		"hits": [
			15
		],
		"id": "char01_e_utility_2_1",
		"name": "회피의 달인",
		"path": 1,
		"status": {
			"blocked": 1,
			"refund": 0.25
		},
		"stride": 2,
		"tier": 2
	},
	{
		"branch": "utility",
		"cooldown": 5.0,
		"description": "회피 시 쿨타임 환급률 40%로 증가",
		"file": "char01_e_15.jpg",
		"fx": {
			"dash_immune": true,
			"evade_refund": 0.4
		},
		"hits": [
			15
		],
		"id": "char01_e_utility_3_1",
		"name": "위험 통과",
		"path": 1,
		"status": {
			"blocked": 1,
			"refund": 0.4
		},
		"stride": 2,
		"tier": 3
	}
];
