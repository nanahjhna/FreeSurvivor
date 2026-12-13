window.battleCards['char02_w']=[
	{
		"branch": "",
		"cooldown": 8.0,
		"description": "",
		"file": "char02_w_0.jpg",
		"fx": {},
		"hits": [
			5,
			19,
			33,
			46
		],
		"id": "char02_w_base",
		"name": "기본",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 0
	},
	{
		"branch": "area",
		"cooldown": 10.0,
		"description": "시전 중 이동 고정, 회전 반경 +30%",
		"file": "char02_w_1.jpg",
		"fx": {
			"rooted": true,
			"size": 1.3
		},
		"hits": [
			5,
			19,
			33,
			46
		],
		"id": "char02_w_area_1_0",
		"name": "원심력",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 1
	},
	{
		"branch": "area",
		"cooldown": 11.0,
		"description": "회전 반경 +45%",
		"file": "char02_w_2.jpg",
		"fx": {
			"rooted": true,
			"size": 1.45
		},
		"hits": [
			5,
			19,
			33,
			46
		],
		"id": "char02_w_area_2_0",
		"name": "거대 회오리",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 2
	},
	{
		"branch": "area",
		"cooldown": 13.0,
		"description": "모든 회전 타격 반경 +60%",
		"file": "char02_w_3.jpg",
		"fx": {
			"rooted": true,
			"size": 1.6
		},
		"hits": [
			5,
			19,
			33,
			46
		],
		"id": "char02_w_area_3_0",
		"name": "태풍의 중심",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 3
	},
	{
		"branch": "area",
		"cooldown": 11.0,
		"description": "마지막 회전 피해 +50%, 마지막 반경 추가 +20%",
		"file": "char02_w_4.jpg",
		"fx": {
			"last_all": 0.5,
			"last_size": 1.2,
			"rooted": true,
			"size": 1.3
		},
		"hits": [
			5,
			19,
			33,
			46
		],
		"id": "char02_w_area_2_1",
		"name": "원심 폭발",
		"path": 1,
		"status": {},
		"stride": 2,
		"tier": 2
	},
	{
		"branch": "area",
		"cooldown": 12.0,
		"description": "마지막 회전에서 일반 적을 바깥으로 밀어냄",
		"file": "char02_w_5.jpg",
		"fx": {
			"last_all": 0.5,
			"last_size": 1.2,
			"radial_push": 2.5,
			"rooted": true,
			"size": 1.3
		},
		"hits": [
			5,
			19,
			33,
			46
		],
		"id": "char02_w_area_3_1",
		"name": "태풍 방출",
		"path": 1,
		"status": {},
		"stride": 2,
		"tier": 3
	},
	{
		"branch": "focus",
		"cooldown": 8.0,
		"description": "같은 시간 동안 빠르게 총 6회 회전 타격",
		"file": "char02_w_6.jpg",
		"fx": {
			"spin_hits": 6,
			"spin_speed": 1.4
		},
		"hits": [
			4,
			14,
			24,
			34,
			45,
			55
		],
		"id": "char02_w_focus_1_0",
		"name": "회전 가속",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 1
	},
	{
		"branch": "focus",
		"cooldown": 9.0,
		"description": "같은 시간 동안 총 7회 회전 타격",
		"file": "char02_w_7.jpg",
		"fx": {
			"spin_hits": 7,
			"spin_speed": 1.65
		},
		"hits": [
			4,
			12,
			20,
			29,
			39,
			47,
			55
		],
		"id": "char02_w_focus_2_0",
		"name": "초고속 회전",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 2
	},
	{
		"branch": "focus",
		"cooldown": 10.0,
		"description": "같은 시간 동안 최대 8회 회전 타격",
		"file": "char02_w_8.jpg",
		"fx": {
			"spin_hits": 8,
			"spin_speed": 1.9
		},
		"hits": [
			3,
			11,
			18,
			25,
			33,
			41,
			48,
			55
		],
		"id": "char02_w_focus_3_0",
		"name": "무한 회전",
		"path": 0,
		"status": {},
		"stride": 2,
		"tier": 3
	},
	{
		"branch": "focus",
		"cooldown": 9.0,
		"description": "대상별 연속 적중마다 피해 +10%, 최대 4중첩",
		"file": "char02_w_9.jpg",
		"fx": {
			"spin_hits": 6,
			"spin_speed": 1.4,
			"stack_cap": 4,
			"stacks": 0.1
		},
		"hits": [
			4,
			14,
			24,
			34,
			45,
			55
		],
		"id": "char02_w_focus_2_1",
		"name": "가속 연타",
		"path": 1,
		"status": {},
		"stride": 2,
		"tier": 2
	},
	{
		"branch": "focus",
		"cooldown": 10.0,
		"description": "4중첩 대상에게 마지막 타격 피해 추가 +45%",
		"file": "char02_w_10.jpg",
		"fx": {
			"spin_hits": 6,
			"spin_speed": 1.4,
			"stack_cap": 4,
			"stack_final": 0.45,
			"stacks": 0.1
		},
		"hits": [
			4,
			14,
			24,
			34,
			45,
			55
		],
		"id": "char02_w_focus_3_1",
		"name": "허리케인 러시",
		"path": 1,
		"status": {},
		"stride": 2,
		"tier": 3
	},
	{
		"branch": "utility",
		"cooldown": 8.0,
		"description": "유효 타격당 최대 HP 0.5% 회복, 시전당 최대 4%",
		"file": "char02_w_11.jpg",
		"fx": {
			"heal": 0.005,
			"heal_cap": 0.04
		},
		"hits": [
			5,
			19,
			33,
			46
		],
		"id": "char02_w_utility_1_0",
		"name": "피의 회오리",
		"path": 0,
		"status": {
			"heal": 4.96
		},
		"stride": 2,
		"tier": 1
	},
	{
		"branch": "utility",
		"cooldown": 8.0,
		"description": "타격당 회복량 0.75%",
		"file": "char02_w_12.jpg",
		"fx": {
			"heal": 0.0075,
			"heal_cap": 0.04
		},
		"hits": [
			5,
			19,
			33,
			46
		],
		"id": "char02_w_utility_2_0",
		"name": "생명 순환",
		"path": 0,
		"status": {
			"heal": 4.96
		},
		"stride": 2,
		"tier": 2
	},
	{
		"branch": "utility",
		"cooldown": 8.0,
		"description": "타격당 회복량 1%, 시전당 최대 8%",
		"file": "char02_w_13.jpg",
		"fx": {
			"heal": 0.01,
			"heal_cap": 0.08
		},
		"hits": [
			5,
			19,
			33,
			46
		],
		"id": "char02_w_utility_3_0",
		"name": "생명 폭풍",
		"path": 0,
		"status": {
			"heal": 9.92
		},
		"stride": 2,
		"tier": 3
	},
	{
		"branch": "utility",
		"cooldown": 8.0,
		"description": "시전당 최대 회복량 6%",
		"file": "char02_w_14.jpg",
		"fx": {
			"heal": 0.005,
			"heal_cap": 0.06
		},
		"hits": [
			5,
			19,
			33,
			46
		],
		"id": "char02_w_utility_2_1",
		"name": "투혼의 회전",
		"path": 1,
		"status": {
			"heal": 7.44
		},
		"stride": 2,
		"tier": 2
	},
	{
		"branch": "utility",
		"cooldown": 8.0,
		"description": "HP 30% 미만이면 타격당 회복량 1%로 증가",
		"file": "char02_w_15.jpg",
		"fx": {
			"heal": 0.005,
			"heal_cap": 0.06,
			"low_hp_heal": 0.005
		},
		"hits": [
			5,
			19,
			33,
			46
		],
		"id": "char02_w_utility_3_1",
		"name": "불굴의 투혼",
		"path": 1,
		"status": {
			"heal": 7.44
		},
		"stride": 2,
		"tier": 3
	}
];
