# 서바이벌 스킬 증강 카드 일람

이 문서는 이전 런 덱 기록입니다. 현재 전투에서 쓰는 카드는 [캐릭터 전용 증강 카드 일람](AUGMENT_CARD_LIST.md)에서 확인합니다.

최종 갱신: 2026-12-11

## 적용 규칙

- 전투 레벨업마다 카드 3장을 제시하고 1장을 선택합니다.
- 새 전투 추첨에는 현재 해금된 Q/W/E/R 스킬 카드만 등장합니다. 스킬과 무관한 공통 피해·방어·이동·EXP 카드는 제외합니다.
- 스킬 하나당 분기 카드 3장과 전용 수치 카드 3장, 총 6장입니다.
- 분기 카드는 스킬당 한 번만 선택할 수 있습니다. 선택 즉시 실제 타격 방식·판정·이펙트 분기가 적용되고 다른 분기는 더 이상 나오지 않습니다.
- 전용 수치 카드는 같은 카드별 최대 3회입니다.
- 해금 기준은 Q Lv.1, W Lv.3, E Lv.5, R Lv.7입니다. 따라서 카드 풀은 Q만 해금된 초반 6종에서 시작해 R 해금 시 24종이 됩니다.
- 공통 카드의 과거 정의는 저장 데이터·기록 조회 호환용으로만 남아 있으며 새 런에는 제시되지 않습니다.

## 카드 ID 규칙

| 종류 | ID 형식 | 등급 | 효과 |
|---|---|---|---|
| 스킬 분기 | `skill_aug_<skill_id>_branch_<branch>` | 희귀 | 공격 방식·타격 판정·이펙트 변경, 1회 |
| 스킬 피해 | `skill_aug_<skill_id>_damage` | 일반 | 해당 스킬 피해 +12%, 최대 3회 |
| 스킬 범위 | `skill_aug_<skill_id>_range` | 일반 | 해당 스킬 범위 +14%, 최대 3회 |
| 스킬 쿨타임 | `skill_aug_<skill_id>_cooldown` | 일반 | 해당 스킬 재사용 대기시간 -8%, 최대 3회 |

## 레이나 (`char02`)

> 2026-12-14 Q/R 스킬 교환 기록. 슬롯 이름은 현재 Q 인사이드 크레센트, R 날아차기입니다. 아래 카드 ID·효과 문구는 교환 전 모션 기준으로 작성되어 새 모션과 일부 어긋납니다(카드 ID·쿨타임·피해·판정 규칙은 유지).

2026-12-14 후속 교환 후 실제 Q 카드팩은 폭렬권·백열난무·무아지경 계열이고, R 카드팩은 연쇄 도약·이단 발차기·탄력적인 도약 계열입니다. 자세한 현재 효과는 [캐릭터 전용 증강 카드 일람](AUGMENT_CARD_LIST.md) 상단의 기준 링크와 [char02_augments.tres](../data/characters/char02_augments.tres)를 확인하세요. 아래 표는 과거 카드 기록입니다.

### Q · 인사이드 크레센트 (`char02_flying_kick`, 교환 전 이름: 날아차기)

| 카드 | ID | 실제 효과(교환 전 모션 기준) |
|---|---|---|
| 추격 | `skill_aug_char02_flying_kick_branch_chase` | 첫 대상만 차고 같은 대상을 한 번 더 찹니다. |
| 길 열기 | `skill_aug_char02_flying_kick_branch_clearway` | 첫 적과 뒤에 줄 선 적을 밀어냅니다. |
| 기습 돌파 | `skill_aug_char02_flying_kick_branch_ambush` | 첫 대상 뒤로 파고들며 주변 적까지 걷어찹니다. |
| 연쇄 발차기 | `skill_aug_char02_flying_kick_damage` | 날아차기 피해 +12% |
| 돌입 거리 | `skill_aug_char02_flying_kick_range` | 날아차기 돌입 범위 +14% |
| 재돌입 | `skill_aug_char02_flying_kick_cooldown` | 날아차기 재사용 대기시간 -8% |

### W · 허리케인 발차기 (`char02_hurricane_kick`)

| 카드 | ID | 실제 효과 |
|---|---|---|
| 이동 회전 | `skill_aug_char02_hurricane_kick_branch_moving` | 네 번의 회전 타격이 이동 중 레이나를 따라갑니다. |
| 중심 회전 | `skill_aug_char02_hurricane_kick_branch_center` | 시전 위치에 네 번 타격하고 중복 적에게 마지막 타격을 강화합니다. |
| 확산 회전 | `skill_aug_char02_hurricane_kick_branch_spread` | 회전 타격이 주변으로 퍼집니다. |
| 회전의 무게 | `skill_aug_char02_hurricane_kick_damage` | 회전 타격 피해 +12% |
| 회오리 반경 | `skill_aug_char02_hurricane_kick_range` | 허리케인 발차기 범위 +14% |
| 회전 가속 | `skill_aug_char02_hurricane_kick_cooldown` | 허리케인 발차기 재사용 대기시간 -8% |

### E · 뒤돌려차기 (`char02_inside_crescent`, 교환 전 문서 표기: 인사이드 크레센트)

| 카드 | ID | 실제 효과 |
|---|---|---|
| 끝거리 발차기 | `skill_aug_char02_inside_crescent_branch_edge` | 초승달 바깥쪽에서 맞은 적에게 더 큰 피해를 줍니다. |
| 되차기 | `skill_aug_char02_inside_crescent_branch_backsweep` | 가까운 적 명중 시 뒤쪽도 한 번 휩씁니다. |
| 연속 초승달 | `skill_aug_char02_inside_crescent_branch_crescent` | 앞쪽에 두 개의 초승달 궤적을 연속으로 만듭니다. |
| 초승달 날 | `skill_aug_char02_inside_crescent_damage` | 초승달 피해 +12% |
| 곡선 확장 | `skill_aug_char02_inside_crescent_range` | 초승달 범위 +14% |
| 연속 베기 | `skill_aug_char02_inside_crescent_cooldown` | 인사이드 크레센트 재사용 대기시간 -8% |

### R · 날아차기 (`char02_flying_knee_punch`, 교환 전 이름: 플라잉 니 펀치)

| 카드 | ID | 실제 효과(교환 전 모션 기준) |
|---|---|---|
| 돌입 | `skill_aug_char02_flying_knee_punch_branch_entry` | 짧게 돌진한 뒤 착지점 주변을 강타합니다. |
| 집중 연타 | `skill_aug_char02_flying_knee_punch_branch_focus` | 첫 대상에게 무릎·후속 주먹을 집중합니다. |
| 광역 착지 | `skill_aug_char02_flying_knee_punch_branch_landing` | 착지 지점에 넓은 충격을 남기고 후속 파동을 만듭니다. |
| 필살 연타 | `skill_aug_char02_flying_knee_punch_damage` | 무릎·주먹 피해 +12% |
| 착지 범위 | `skill_aug_char02_flying_knee_punch_range` | 착지 폭발 범위 +14% |
| 재점화 | `skill_aug_char02_flying_knee_punch_cooldown` | 플라잉 니 펀치 재사용 대기시간 -8% |

## 마리아 (`char01`)

### Q · 대검 킥 (`Great_Sword_Kick_Attack`)

| 카드 | ID | 실제 효과 |
|---|---|---|
| 밀어차기 | `skill_aug_Great_Sword_Kick_Attack_branch_repel` | 가까운 적을 넓게 걷어차 뒤로 밀어냅니다. |
| 직선 충격 | `skill_aug_Great_Sword_Kick_Attack_branch_longkick` | 좁고 긴 충격파로 일렬의 적을 타격합니다. |
| 충격 돌파 | `skill_aug_Great_Sword_Kick_Attack_branch_shockstep` | 짧은 전방 돌진으로 여러 적을 밀어냅니다. |
| 묵직한 발끝 | `skill_aug_Great_Sword_Kick_Attack_damage` | 대검 킥 피해 +12% |
| 발차기 선 | `skill_aug_Great_Sword_Kick_Attack_range` | 대검 킥 범위 +14% |
| 발놀림 | `skill_aug_Great_Sword_Kick_Attack_cooldown` | 대검 킥 재사용 대기시간 -8% |

### W · 양손 검 콤보 (`Two_Hand_Sword_Combo`)

| 카드 | ID | 실제 효과 |
|---|---|---|
| 집중 검격 | `skill_aug_Two_Hand_Sword_Combo_branch_focuscut` | 첫 검격에 걸린 적 하나를 남은 검격으로 노립니다. |
| 교차 횡베기 | `skill_aug_Two_Hand_Sword_Combo_branch_crosscut` | 좌우를 번갈아 베고 마지막에 정면을 벱니다. |
| 회전 검무 | `skill_aug_Two_Hand_Sword_Combo_branch_spiralcut` | 세 검격이 좌우로 넓게 퍼집니다. |
| 검격 압력 | `skill_aug_Two_Hand_Sword_Combo_damage` | 연속 검격 피해 +12% |
| 검무 폭 | `skill_aug_Two_Hand_Sword_Combo_range` | 연속 검격 범위 +14% |
| 연격 준비 | `skill_aug_Two_Hand_Sword_Combo_cooldown` | 양손 검 콤보 재사용 대기시간 -8% |

### E · 검 대시 (`Sword_Dash_RM`)

| 카드 | ID | 실제 효과 |
|---|---|---|
| 돌진 궤적 | `skill_aug_Sword_Dash_RM_branch_trailcut` | 돌진 경로를 한 번 더 베어냅니다. |
| 도착 참격 | `skill_aug_Sword_Dash_RM_branch_arrivalcut` | 도착점에 넓은 충격을 일으킵니다. |
| 관통 돌진 | `skill_aug_Sword_Dash_RM_branch_piercedash` | 돌진 경로를 좁고 길게 관통합니다. |
| 돌진 절개 | `skill_aug_Sword_Dash_RM_damage` | 돌진 참격 피해 +12% |
| 돌진 궤적 | `skill_aug_Sword_Dash_RM_range` | 돌진 참격 범위 +14% |
| 재돌진 | `skill_aug_Sword_Dash_RM_cooldown` | 검 대시 재사용 대기시간 -8% |

### R · 대검 도약 참격 (`Great_Sword_Jump_Attack`)

| 카드 | ID | 실제 효과 |
|---|---|---|
| 중심 분쇄 | `skill_aug_Great_Sword_Jump_Attack_branch_crush` | 착지점 가까이에 강한 피해를 집중합니다. |
| 외곽 충격파 | `skill_aug_Great_Sword_Jump_Attack_branch_shockring` | 착지점 바깥쪽 고리를 타격하고 밀어냅니다. |
| 지면 도약 | `skill_aug_Great_Sword_Jump_Attack_branch_quake` | 착지점에서 넓은 원형 충격을 일으킵니다. |
| 낙하 중량 | `skill_aug_Great_Sword_Jump_Attack_damage` | 도약 참격 피해 +12% |
| 지면 균열 | `skill_aug_Great_Sword_Jump_Attack_range` | 착지 충격 범위 +14% |
| 도약 준비 | `skill_aug_Great_Sword_Jump_Attack_cooldown` | 대검 도약 참격 재사용 대기시간 -8% |

## 구현 근거

- 카드 생성: `scripts/survival_card_database.gd`
- 카드 적용: `scripts/game_data.gd`
- 카드 UI·추천: `scenes/ui/level_up_panel.gd`, `scripts/augment_preview.gd`
- 실제 분기 판정: `scripts/reina_skill_branches.gd`, `scripts/maria_skill_branches.gd`, `scenes/skills/skill_manager.gd`
- 풀 검증: `tests/augment_card_pool_test.tscn`

실제 Android 기기에서 카드 가독성·터치 체감은 아직 검증하지 않았습니다.
