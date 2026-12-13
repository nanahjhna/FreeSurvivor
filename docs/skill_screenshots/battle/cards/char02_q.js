window.battleCards['char02_q']=[
	{
		"branch": "",
		"cooldown": 4.0,
		"description": "",
		"file": "char02_q_0.jpg",
		"fx": {},
		"hits": [
			15
		],
		"id": "char02_q_base",
		"name": "기본",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 0
	},
	{
		"branch": "area",
		"cooldown": 5.0,
		"description": "첫 적을 찬 뒤 가까운 다른 적에게 도약해 70% 피해",
		"file": "char02_q_1.jpg",
		"fx": {
			"leaps": 1
		},
		"hits": [
			15,
			27
		],
		"id": "char02_q_area_1_0",
		"name": "연쇄 도약",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 1
	},
	{
		"branch": "area",
		"cooldown": 6.0,
		"description": "서로 다른 적에게 최대 2회 추가 도약",
		"file": "char02_q_2.jpg",
		"fx": {
			"leaps": 2
		},
		"hits": [
			15,
			27,
			38
		],
		"id": "char02_q_area_2_0",
		"name": "메뚜기 도약",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 2
	},
	{
		"branch": "area",
		"cooldown": 8.0,
		"description": "서로 다른 적에게 최대 3회 추가 도약, 도약 시간 단축",
		"file": "char02_q_3.jpg",
		"fx": {
			"leap_time": 0.13,
			"leaps": 3
		},
		"hits": [
			15,
			26,
			35,
			44
		],
		"id": "char02_q_area_3_0",
		"name": "질풍 연쇄",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 3
	},
	{
		"branch": "area",
		"cooldown": 6.0,
		"description": "탐색 거리 7m, 체력 비율이 낮은 적 우선",
		"file": "char02_q_4.jpg",
		"fx": {
			"hunt_range": 7,
			"leaps": 1
		},
		"hits": [
			15,
			27
		],
		"id": "char02_q_area_2_1",
		"name": "사냥 본능",
		"path": 1,
		"status": {},
		"stride": 2,
		"tier": 2
	},
	{
		"branch": "area",
		"cooldown": 7.0,
		"description": "추가 도약으로 처치하면 한 번 더 도약",
		"file": "char02_q_5.jpg",
		"fx": {
			"hunt_extend": true,
			"hunt_range": 7,
			"leaps": 1
		},
		"hits": [
			15,
			27,
			38
		],
		"id": "char02_q_area_3_1",
		"name": "끝없는 추격",
		"path": 1,
		"status": {},
		"stride": 2,
		"tier": 3
	},
	{
		"branch": "focus",
		"cooldown": 4.0,
		"description": "같은 적에게 60% 피해의 두 번째 발차기",
		"file": "char02_q_6.jpg",
		"fx": {
			"repeat": 2,
			"repeat_ratio": 0.6
		},
		"hits": [
			15,
			26
		],
		"id": "char02_q_focus_1_0",
		"name": "이단 발차기",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 1
	},
	{
		"branch": "focus",
		"cooldown": 4.5,
		"description": "같은 적에게 세 번째 발차기",
		"file": "char02_q_7.jpg",
		"fx": {
			"repeat": 3,
			"repeat_ratio": 0.6
		},
		"hits": [
			15,
			26,
			35
		],
		"id": "char02_q_focus_2_0",
		"name": "삼단 발차기",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 2
	},
	{
		"branch": "focus",
		"cooldown": 5.0,
		"description": "마지막 발차기 피해 +50%, 일반 적 띄우기",
		"file": "char02_q_8.jpg",
		"fx": {
			"finisher": 0.5,
			"last_lift": 0.55,
			"repeat": 3,
			"repeat_ratio": 0.6
		},
		"hits": [
			15,
			26,
			35
		],
		"id": "char02_q_focus_3_0",
		"name": "천공 연격",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 3
	},
	{
		"branch": "focus",
		"cooldown": 4.5,
		"description": "두 번째 발차기 피해가 기본의 90%로 증가",
		"file": "char02_q_9.jpg",
		"fx": {
			"repeat": 2,
			"repeat_ratio": 0.9
		},
		"hits": [
			15,
			26
		],
		"id": "char02_q_focus_2_1",
		"name": "반동 강타",
		"path": 1,
		"status": {},
		"stride": 2,
		"tier": 2
	},
	{
		"branch": "focus",
		"cooldown": 5.0,
		"description": "마지막 발차기 보스·정예 피해 +50%",
		"file": "char02_q_10.jpg",
		"fx": {
			"last_boss": 0.5,
			"repeat": 2,
			"repeat_ratio": 0.9
		},
		"hits": [
			15,
			26
		],
		"id": "char02_q_focus_3_1",
		"name": "파쇄각",
		"path": 1,
		"status": {},
		"stride": 2,
		"tier": 3
	},
	{
		"branch": "utility",
		"cooldown": 4.0,
		"description": "최대 도약 거리 +40%",
		"file": "char02_q_11.jpg",
		"fx": {
			"dash_scale": 1.4
		},
		"hits": [
			15
		],
		"id": "char02_q_utility_1_0",
		"name": "탄력적인 도약",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 1
	},
	{
		"branch": "utility",
		"cooldown": 4.0,
		"description": "최대 도약 거리 +70%",
		"file": "char02_q_12.jpg",
		"fx": {
			"dash_scale": 1.7
		},
		"hits": [
			15
		],
		"id": "char02_q_utility_2_0",
		"name": "초장거리 도약",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 2
	},
	{
		"branch": "utility",
		"cooldown": 4.0,
		"description": "최대 도약 거리 +100%, 이동 속도 증가",
		"file": "char02_q_13.jpg",
		"fx": {
			"dash_scale": 2,
			"dash_time_scale": 0.8
		},
		"hits": [
			15
		],
		"id": "char02_q_utility_3_0",
		"name": "천공 추격",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 3
	},
	{
		"branch": "utility",
		"cooldown": 4.0,
		"description": "적중 후 후방으로 최대 2.4m 반동 도약",
		"file": "char02_q_14.jpg",
		"fx": {
			"dash_scale": 1.4,
			"rebound": 2.4
		},
		"hits": [
			15
		],
		"id": "char02_q_utility_2_1",
		"name": "반동 회피",
		"path": 1,
		"status": {},
		"stride": 2,
		"tier": 2
	},
	{
		"branch": "utility",
		"cooldown": 4.0,
		"description": "반동 도약 중 피해 면역",
		"file": "char02_q_15.jpg",
		"fx": {
			"dash_scale": 1.4,
			"rebound": 2.4,
			"rebound_immune": true
		},
		"hits": [
			15
		],
		"id": "char02_q_utility_3_1",
		"name": "무중력 보법",
		"path": 1,
		"status": {},
		"stride": 2,
		"tier": 3
	}
];
