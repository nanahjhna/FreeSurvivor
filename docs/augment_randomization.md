# 증강카드 랜덤 수치

## 플레이 규칙

마리아·레이나의 증강은 카드 후보가 만들어질 때 런 전용 생성기로 품질을 한 번 뽑습니다. 여러 효과는 하나의 품질을 공유합니다. 페이지 전환, 선택 화면 재조회, 일시정지와 백그라운드 복귀에는 기존 인스턴스를 사용합니다. 다시 뽑기 횟수가 있으면 이를 사용할 때만 후보를 새로 만듭니다. 전용 카드팩의 기본 다시 뽑기 횟수는 0입니다.

| 품질 | 구간 | 확률 |
|---|---|---|
| 일반 | 0% 이상 25% 미만 | 25% |
| 고급 | 25% 이상 55% 미만 | 30% |
| 희귀 | 55% 이상 80% 미만 | 25% |
| 영웅 | 80% 이상 95% 미만 | 15% |
| 전설 | 95% 이상 | 5% |

연속값은 균등 품질을 0.0001 단위로 반올림하고 규정 범위로 제한합니다. 양 끝은 카드팩에 입력된 값을 그대로 사용합니다. 정수는 가능한 단계 수만큼 품질 구간을 나눕니다. 예를 들어 6~7타는 품질 50%부터 7타입니다. 부채꼴 칼날은 중앙 발사선을 유지하기 위해 3/5/7/9발 중 해당 카드에 허용된 홀수만 사용합니다. 등급 자체의 추가 배율은 없습니다.

카드의 기존 효과값이 최저 강도이고, 카드 화면에는 선행 카드 수치까지 고려한 적용값과 가능한 범위가 표시됩니다. 동일 키를 다시 얻으면 강한 값을 보존하며 다른 키는 함께 적용합니다. 레이나 E 집중 크레센트의 발사각은 분기 설계대로 좁은 각도로 교체합니다. 도약 시간, 돌진 시간 배율과 집중 크레센트의 발사각은 숫자가 낮을수록 강합니다. 모든 효과가 고정이거나 선행 카드 수치가 후보의 최대 강도까지 도달한 경우 고정 효과로 표시합니다.

아래 최대값은 **Lv.25 각성 전**입니다. 각성 시 확정된 연속 효과에 기존 20% 규칙이 한 번 적용됩니다. 일반 배율은 1.0 초과분, 돌진 거리는 4m 초과분, 경로 반폭은 1.1m 초과분이 강화됩니다. 피해 계수 blade_power와 quake_final_power에는 기존처럼 계수 자체가 강화됩니다. 낮을수록 강한 시간과 집중 각도는 1.2로 나눕니다. 횟수·면역·발동 조건은 각성에서 고정하며, 보호막 25%, 방어 감소 50% 등 전투 상한을 적용합니다. 카드 쿨타임과 스킬 기본값은 품질 범위에 포함하지 않습니다.

## 데이터와 미리보기

- 카드팩의 effects가 기준값이고 roll_max가 카드별 최대 강도입니다. [증강 효과 규칙](../scripts/augment_effect_rolls.gd)은 단위·수치형·비교 방향·상한을, [전투 런](../scripts/augment_run.gd)은 인스턴스 ID·품질·등급·확정 효과·선택 여부를 관리합니다.
- 기록 가능한 런 스냅샷에는 후보, 선택 이력, 시드, 난수 상태가 포함됩니다. 정산에는 기존 cards_earned와 확정 효과 목록 augment_cards 및 시드 augment_seed를 저장합니다. 기존 카드 ID만 있는 정산은 카드팩의 기준값으로 복원합니다. 앱 완전 종료 후 전투 월드 재개는 미구현입니다.
- 캐릭터 상세 화면은 기본 스킬을 재생합니다. 런에서 표시된 확정 효과는 그 런의 실제 전투 시전으로 전달됩니다.
- 레이나 E 뒤돌려차기는 KickSpin → Kick_Spin의 0.75초를 사용합니다. 2026-12-14 Q/R 증강 교환 후 Q 인사이드 크레센트의 기본 타격은 InsideCrescent → Inside_Crescent_Kick의 2.05/2.35/2.9초이며 추가 연타는 두 번째와 세 번째 타격 사이에 들어갑니다. R 날아차기는 FlyingKick의 0.46초 단일 기본 타격이며, 도약·반복 후속타는 `KICK_SECTION(0.54초)`의 별도 발차기 애니메이션으로 처리합니다. Q용 런타임 복사본의 키를 3.13초로 조정하여 2.9초 타격이 종료 프레임에 밀리지 않게 했습니다.

## 카드별 수치

120장 중 112장은 랜덤 수치가 있고 8장은 고정 효과입니다. 값이 하나인 숫자와 true는 고정입니다. ↑/↓는 강도 증가 방향을 뜻합니다. A/B는 1단계 뒤의 두 갈래입니다. 아래 효과 키의 단위·타입·전투 적용부는 [효과별 판정과 상한](#효과별-판정과-상한)에 정리했습니다.


### 마리아 Q

| 계열·단계 | 카드 | 효과 최소 → 최대 | 상한·범위 근거 |
|---|---|---|---|
| 광역 1 | 인간 대포 | domino 1 → 2 ↑ | 첫 연쇄에 두 번째 충돌을 추가 |
| 광역 2A | 강철 충돌 | domino_power 1.5 → 1.8 ↑ | 충돌 피해만 높여 넉백 거리와 분리 |
| 광역 3A | 연쇄 폭발 | domino_blast 2 → 2.6 ↑ | 최종 충돌 폭발 판정과 경계를 함께 확대 |
| 광역 2B | 도미노 붕괴 | domino 3 → 4 ↑ | 시전당 최대 네 충돌로 제한 |
| 광역 3B | 전달 충격 | domino_transfer 1.5 → 1.85 ↑ | 두 번째 적부터 전달 거리 강화 |
| 집중 1 | 파쇄의 발차기 | angle 0.38 (고정) · primary 0.25 → 0.4 ↑ | 좁은 파쇄각 고정, 주 대상 피해만 강화 |
| 집중 2A | 극한 강타 | primary 0.5 → 0.72 ↑ | 주 대상 피해 계수 갱신 |
| 집중 3A | 거인 파쇄 | boss_bonus 0.6 → 0.9 ↑ | 보너스를 보스·정예에 한정 |
| 집중 2B | 방어 붕괴 | armor 0.25 → 0.34 ↑ · armor_time 5 → 6.4 ↑ | 방어 감소량과 지속 시간을 공유 품질로 결정 |
| 집중 3B | 갑옷 분쇄 | armor 0.4 → 0.4166 ↑ | 각성 후 방어 감소 50% 제한 이내 |
| 유틸 1 | 질풍의 발차기 | move_per_hit 0.08 → 0.105 ↑ · move_cap 5 → 6 ↑ · move_time 3 → 3.8 ↑ | 초반 중첩과 유지 시간을 함께 강화 |
| 유틸 2A | 폭풍의 발걸음 | move_per_hit 0.1 → 0.132 ↑ | 한 적당 가속을 높여 소수 교전에서도 적용 |
| 유틸 3A | 질풍의 연쇄 | move_cap 6 → 7 ↑ | 최대 7중첩으로 이동 제어와 밸런스 유지 |
| 유틸 2B | 지속 가속 | move_time 4 → 5 ↑ | 중첩 대신 가속 지속 시간을 연장 |
| 유틸 3B | 추격의 바람 | move_extend 2 → 2.7 ↑ | 처치 연장 시전당 한 번 유지 |

### 마리아 W

| 계열·단계 | 카드 | 효과 최소 → 최대 | 상한·범위 근거 |
|---|---|---|---|
| 광역 1 | 광폭 검격 | size 1.2 → 1.31 ↑ | 실제 사거리와 검격 경계를 함께 확대 |
| 광역 2A | 장검 | size 1.35 → 1.49 ↑ | 전 타격 사거리 증가, 3타 유지 |
| 광역 3A | 장검 마무리 | last_size 1.1 → 1.22 ↑ | 추가 사거리를 마무리 한 타에 한정 |
| 광역 2B | 횡소천군 | angle 1.35 → 1.42 ↑ | 각성 후에도 180도 판정 한도 이내 |
| 광역 3B | 회전 베기 | last_angle 1.511 (고정) | 고유한 180도 마무리 각도 유지 |
| 집중 1 | 속검 | speed 1.2 → 1.3 ↑ | 모션과 타격 큐를 함께 가속, 3타 유지 |
| 집중 2A | 쾌속 검술 | speed 1.35 → 1.47 ↑ | 같은 3타에 타격 간격 단축 |
| 집중 3A | 극속 검술 | speed 1.5 → 1.66 ↑ | 각성 후에도 약 1.79배 재생 |
| 집중 2B | 연속 검술 | speed 1.2 → 1.35 ↑ | 짧은 쿨타임 분기에서 이전 속도 보존 |
| 집중 3B | 강화 마무리 | finisher 0.65 → 0.91 ↑ | 마지막 검격의 주 대상에만 적용 |
| 유틸 1 | 흡혈 검술 | lifesteal 0.05 → 0.065 ↑ · heal_cap 0.05 → 0.062 ↑ | 유효 피해 비례 회복량과 시전 한도 설정 |
| 유틸 2A | 생명 흡수 | lifesteal 0.07 → 0.093 ↑ | 회복률만 상승, 시전 한도 유지 |
| 유틸 3A | 깊은 흡수 | lifesteal 0.1 → 0.134 ↑ | 높은 흡혈률을 기존 시전 한도로 제한 |
| 유틸 2B | 생명 저장 | heal_cap 0.08 → 0.102 ↑ | 회복 한도를 최대 HP에 비례해 확대 |
| 유틸 3B | 결사의 검술 | low_hp_leech 0.05 → 0.072 ↑ | 기존 HP 30% 발동 조건 유지 |

### 마리아 E

| 계열·단계 | 카드 | 효과 최소 → 최대 | 상한·범위 근거 |
|---|---|---|---|
| 광역 1 | 관통 참격 | trail 0.35 → 0.47 ↑ | 돌진 중 같은 적에 한 번만 피해 |
| 광역 2A | 광폭 돌진 | trail_width 1.4 → 1.58 ↑ | 경로 스윕과 표시 반폭 확대 |
| 광역 3A | 확장 관통 | trail_width 1.7 → 1.96 ↑ | 경로 폭 증가, 접촉 횟수 유지 |
| 광역 2B | 파괴 돌진 | trail 0.55 → 0.72 ↑ | 시전 한 번으로 경로 피해 강화 |
| 광역 3B | 파괴의 끝 | finisher 0.45 → 0.66 ↑ | 도착 참격만 강화 |
| 집중 1 | 질풍 돌파 | dash 5.5 → 6.25 ↑ | 이동 거리를 늘리되 목표·충돌에서 종료 |
| 집중 2A | 초장거리 돌진 | dash 6.5 → 7.2 ↑ | 이동만 강화, 타격 횟수 유지 |
| 집중 3A | 질풍 질주 | dash 7.5 → 8.4 ↑ | 긴 돌진 경로와 목표 보정 공유 |
| 집중 2B | 신속 돌진 | dash 5.5 → 6.4 ↑ | 쿨타임 분기에서 기존 높은 돌진 거리 보존 |
| 집중 3B | 신속한 발걸음 | move 0.25 → 0.36 ↑ · move_time 2 → 2.8 ↑ | 도착 시 짧은 이동 가속 |
| 유틸 1 | 무적 돌진 | dash_immune true (고정) | 돌진 중 면역 조건 고정 |
| 유틸 2A | 완벽한 회피 | post_immune_time 0.25 → 0.34 ↑ | 도착 직후의 짧은 면역 구간만 확장 |
| 유틸 3A | 무결점 돌진 | immune_to_finish true (고정) | 도착 참격 종료까지의 조건 고정 |
| 유틸 2B | 회피의 달인 | evade_refund 0.25 → 0.33 ↑ | 공격 차단 시 재사용 대기시간을 시전당 1회 환급 |
| 유틸 3B | 위험 통과 | evade_refund 0.4 → 0.47 ↑ | 각성 이후 환급 상한 60% 이내 |

### 마리아 R

| 계열·단계 | 카드 | 효과 최소 → 최대 | 상한·범위 근거 |
|---|---|---|---|
| 광역 1 | 대지 붕괴 | size 1.25 → 1.36 ↑ | 착지 반경과 지면 경계를 함께 확대 |
| 광역 2A | 대지 분쇄 | size 1.4 → 1.54 ↑ | 모든 착지 판정 반경 증가 |
| 광역 3A | 광대한 붕괴 | size 1.55 → 1.72 ↑ | 광역 분기의 최대 착지 반경 |
| 광역 2B | 대지의 심판 | quake_damage 0.3 → 0.46 ↑ | 반경과 분리된 지진 피해 강화 |
| 광역 3B | 이중 붕괴 | aftershock 0.35 → 0.52 ↑ | 0.4초 뒤 한 번만 발생하는 충격파 |
| 집중 1 | 삼연 지진파 | quake_distance 1 → 1.09 ↑ | 세 지진 중심 간격 강화 |
| 집중 2A | 진격의 지진파 | quake_distance 1.15 → 1.27 ↑ | 세 지진의 전방 거리를 확대 |
| 집중 3A | 강화된 삼연파 | quake_final_size 1.25 → 1.43 ↑ | 세 번째 지진 반경을 확대 |
| 집중 2B | 천지파열 | quake_final_power 1.3 → 1.48 ↑ | 세 번째 지진 피해만 강화 |
| 집중 3B | 천지 분쇄 | quake_final_power 1.6 → 1.82 ↑ | 세 번째 지진 피해의 최종 단계 |
| 유틸 1 | 불멸의 도약 | immune true (고정) · immune_to_finish true (고정) | 도약과 착지 동작 중 면역 고정 |
| 유틸 2A | 수호의 도약 | post_guard 0.35 → 0.44 ↑ · post_guard_time 2 → 2.8 ↑ | 지속과 피해 감소량 동시 강화 |
| 유틸 3A | 전장의 수호자 | post_guard_time 4 → 5 ↑ | 기존 감소량 유지, 지속만 성장 |
| 유틸 2B | 불멸의 기사 | shield 0.12 → 0.155 ↑ · shield_time 4 → 5 ↑ | 일정 시간 유지되는 최대 HP 비례 보호막 |
| 유틸 3B | 불멸의 의지 | shield 0.18 → 0.2083 ↑ | 각성 후 최대 HP 보호막 25% 이내 |

### 레이나 R

| 계열·단계 | 카드 | 효과 최소 → 최대 | 상한·범위 근거 |
|---|---|---|---|
| 광역 1 | 연쇄 도약 | leaps 1 → 2 ↑ | 최대 두 추가 도약, 대상마다 한 번 타격 |
| 광역 2A | 메뚜기 도약 | leaps 2 → 3 ↑ | 최대 세 추가 도약, 별도 도약마다 모션 재생 |
| 광역 3A | 질풍 연쇄 | leaps 3 → 4 ↑ · leap_time 0.13 → 0.105 ↓ | 최대 네 추가 도약과 짧은 이동 시간 |
| 광역 2B | 사냥 본능 | hunt_range 7 → 8.5 ↑ | 탐색 거리 확대, 낮은 체력 비율 우선 고정 |
| 광역 3B | 끝없는 추격 | hunt_extend true (고정) | 처치에 따른 도약 연장은 시전당 한 번 |
| 집중 1 | 이단 발차기 | repeat 2 → 3 ↑ · repeat_ratio 0.6 → 0.78 ↑ | 총 2~3회 타격과 후속 피해 공유 |
| 집중 2A | 삼단 발차기 | repeat 3 → 4 ↑ | 최대 네 번째 발차기와 별도 접촉 큐 |
| 집중 3A | 천공 연격 | finisher 0.5 → 0.76 ↑ · last_lift 0.55 → 0.72 ↑ | 마지막 피해와 일반 적 띄우기 강화 |
| 집중 2B | 반동 강타 | repeat_ratio 0.9 → 1.04 ↑ | 후속 발차기 피해 계수 강화 |
| 집중 3B | 파쇄각 | last_boss 0.5 → 0.76 ↑ | 마지막 타격의 보스·정예 피해에 한정 |
| 유틸 1 | 탄력적인 도약 | dash_scale 1.4 → 1.55 ↑ | 기본 도약 거리의 강화분 확대 |
| 유틸 2A | 초장거리 도약 | dash_scale 1.7 → 1.88 ↑ | 거리만 성장, 타격 방식 유지 |
| 유틸 3A | 천공 추격 | dash_scale 2 → 2.2 ↑ · dash_time_scale 0.8 → 0.7 ↓ | 더 먼 도약과 짧은 이동 시간 |
| 유틸 2B | 반동 회피 | rebound 2.4 → 3.2 ↑ | 후방으로 이동하는 거리만 성장 |
| 유틸 3B | 무중력 보법 | rebound_immune true (고정) | 반동 도약 중 면역 고정 |

### 레이나 W

| 계열·단계 | 카드 | 효과 최소 → 최대 | 상한·범위 근거 |
|---|---|---|---|
| 광역 1 | 원심력 | size 1.3 → 1.42 ↑ · rooted true (고정) | 정지 시전, 회전 판정 반경과 바람 띠 공유 |
| 광역 2A | 거대 회오리 | size 1.45 → 1.57 ↑ | 반경만 증가, 타격 수 유지 |
| 광역 3A | 태풍의 중심 | size 1.6 → 1.73 ↑ | 지속 반경 분기의 최종 단계 |
| 광역 2B | 원심 폭발 | last_all 0.5 → 0.67 ↑ · last_size 1.2 → 1.33 ↑ | 마무리 한 타의 반경·피해 강화 |
| 광역 3B | 태풍 방출 | radial_push 2.5 → 3.5 ↑ | 일반 적만 밀어냄 |
| 집중 1 | 회전 가속 | spin_speed 1.4 → 1.57 ↑ · spin_hits 6 → 7 ↑ | 기본 4타 뒤 두 번째 회전 구간에서 총 6~7타 |
| 집중 2A | 초고속 회전 | spin_speed 1.65 → 1.82 ↑ · spin_hits 7 → 8 ↑ | 회전 구간을 이어 총 7~8타 |
| 집중 3A | 무한 회전 | spin_speed 1.9 → 2.05 ↑ · spin_hits 8 (고정) | 8타 유지, 속도로 추가 강화 |
| 집중 2B | 가속 연타 | stacks 0.1 → 0.142 ↑ · stack_cap 4 → 5 ↑ | 중첩 최대 5와 중첩당 피해 강화 |
| 집중 3B | 허리케인 러시 | stack_final 0.45 → 0.68 ↑ | 상한이 5여도 마무리 조건은 4중첩 유지 |
| 유틸 1 | 피의 회오리 | heal 0.005 → 0.0065 ↑ · heal_cap 0.04 → 0.052 ↑ | 실제 피해가 들어간 타격마다 회복 |
| 유틸 2A | 생명 순환 | heal 0.0075 → 0.0095 ↑ | 타격당 회복량 증가 |
| 유틸 3A | 생명 폭풍 | heal 0.01 → 0.013 ↑ · heal_cap 0.08 → 0.1 ↑ | 시전당 최대 HP 10%의 각성 전 한도 |
| 유틸 2B | 투혼의 회전 | heal_cap 0.06 → 0.076 ↑ | 상한 분화 시 시전당 회복량 강화 |
| 유틸 3B | 불굴의 투혼 | low_hp_heal 0.005 → 0.0075 ↑ | HP 30% 미만 조건 유지 |

### 레이나 E

| 계열·단계 | 카드 | 효과 최소 → 최대 | 상한·범위 근거 |
|---|---|---|---|
| 광역 1 | 진공 참격 | blades 1 (고정) · blade_reach 8 → 9.5 ↑ · blade_speed 17 → 20 ↑ · blade_power 1 → 1.12 ↑ | 관통 칼날 1발, 사거리·속도·피해 강화 |
| 광역 2A | 장거리 진공 | blade_reach 11 → 12.4 ↑ · blade_speed 22 → 25 ↑ | 거리와 속도를 같이 높여 체류 시간 관리 |
| 광역 3A | 진공 관통파 | blade_reach 13 → 14.6 ↑ · blade_power 1.25 → 1.45 ↑ | 멀고 강한 관통 칼날 |
| 광역 2B | 역류하는 칼날 | blade_return true (고정) · return_power 0.55 → 0.72 ↑ | 복귀 경로에서 대상당 추가 적중 한 번 |
| 광역 3B | 왕복 크레센트 | return_power 0.85 → 1.04 ↑ · return_width 1.3 → 1.46 ↑ | 복귀의 폭과 피해 계수 강화 |
| 집중 1 | 삼중 크레센트 | blades 3 → 5 ↑ · blade_reach 7 → 8.1 ↑ · blade_speed 18 → 21 ↑ · blade_power 0.7 → 0.78 ↑ · fan_angle 0.55 → 0.64 ↑ | 3/5발로 중앙 발사선 유지 |
| 집중 2A | 확산 크레센트 | blades 5 → 7 ↑ · fan_angle 0.76 → 0.88 ↑ | 5/7발로 확산 분기 강화 |
| 집중 3A | 폭풍의 부채 | blades 7 → 9 ↑ · fan_angle 0.95 → 1.06 ↑ | 7/9발이 활성 24개 제한보다 낮음 |
| 집중 2B | 집중 크레센트 | fan_angle 0.28 → 0.21 ↓ · central_power 1.35 → 1.53 ↑ | 좁게 발사하며 중앙 피해 강화 |
| 집중 3B | 삼중 압축파 | converge true (고정) | 수렴 동작과 후속 피해 35% 유지 |
| 유틸 1 | 뼈 분쇄 | armor 0.3 → 0.4 ↑ · armor_time 4 → 5.2 ↑ | 각성 후 방어력 감소 50% 이내 |
| 유틸 2A | 하체 파괴 | slow 0.35 → 0.46 ↑ · slow_time 3 → 3.9 ↑ | 보스·정예에는 둔화 효율 35% 유지 |
| 유틸 3A | 관절 봉쇄 | slow 0.55 → 0.64 ↑ · stun 0.45 → 0.6 ↑ | 일반 적만 각성 후 최대 0.72초 기절 |
| 유틸 2B | 균형 붕괴 | mark_combo 0.22 → 0.33 ↑ | 표식 후 두 번째 타격 조건 유지 |
| 유틸 3B | 격투의 표적 | mark_qw 0.15 → 0.23 ↑ | 표식 중 Q·W에만 피해 추가 |

### 레이나 Q

| 계열·단계 | 카드 | 효과 최소 → 최대 | 상한·범위 근거 |
|---|---|---|---|
| 광역 1 | 폭렬권 | combo_blast 4.8 → 5.45 ↑ · blast_power 0.48 → 0.61 ↑ | 마지막 타격 위치에서 폭발과 판정 발생 |
| 광역 2A | 초압축 폭렬권 | blast_power 0.65 → 0.83 ↑ | 폭발 크기와 분리된 피해 증가 |
| 광역 3A | 천공폭쇄 | inner_power 0.3 → 0.46 ↑ | 중심부 반경 42%의 피해에 집중 |
| 광역 2B | 폭풍 방출 | combo_blast 6 → 6.8 ↑ | 폭발 반경만 확대 |
| 광역 3B | 진공 대폭발 | combo_blast 6.8 → 7.6 ↑ · radial_push 3.2 → 4 ↑ | 가장 큰 폭발과 일반 적 밀치기 |
| 집중 1 | 백열난무 | rapid 3 → 4 ↑ | 기본 3타 사이에 추가 3~4타 |
| 집중 2A | 초고속 난타 | rapid 5 → 6 ↑ | 기본 3타와 추가 5~6타를 별도 판정 |
| 집중 3A | 백열백격 | rapid 7 (고정) · rapid_finish 0.065 → 0.085 ↑ | 7회 상한 유지, 적중당 마무리 피해 강화 |
| 집중 2B | 격투의 심판 | first_bonus 0.45 → 0.64 ↑ · finisher 0.45 → 0.67 ↑ | 첫 타와 마무리에만 피해 보너스 |
| 집중 3B | 거인 격파 | last_boss 0.65 → 0.9 ↑ | 마무리 보스·정예에만 적용 |
| 유틸 1 | 무아지경 | immune true (고정) | 필살기 동작 중 면역 고정 |
| 유틸 2A | 반격 본능 | counter_power 0.15 → 0.18 ↑ · counter_cap 3 (고정) | 막은 공격의 보너스만 성장, 최대 3중첩 |
| 유틸 3A | 절대 반격 | counter_power 0.2 → 0.24 ↑ · counter_cap 4 (고정) | 반격 최대 4중첩, 피해만 성장 |
| 유틸 2B | 전투 본능 | evade_charge 5 → 6.25 ↑ · evade_cap 15 (고정) | 막은 공격당 유효 반환을 강화하되 15% 상한 |
| 유틸 3B | 한계 돌파 | evade_charge 8 → 9.5 ↑ · evade_cap 24 (고정) | 종료에 1회 반환, 24% 상한 |

## 효과별 판정과 상한

배율 1.0은 100%, 일반 비율 0.25는 25%입니다. 시간은 초, 물리 거리는 m, fan_angle은 rad, 투사체 속도는 m/s입니다. 게이지 수치는 0~100 게이지의 퍼센트포인트입니다. 타격·투사체·중첩의 개수는 정수입니다. 그 밖의 숫자는 실수입니다.

| 효과 키 | 단위·실행부 |
|---|---|
| 마리아 domino, domino_power, domino_blast, domino_transfer | 횟수·배율·반경 m·배율. [AugmentCombat](../scenes/skills/augment_combat.gd)의 _domino, _domino_contact, _burst. 같은 적은 한 연쇄에 재참여하지 않으며 충돌 최대 4회, 폭발 반경 환산 1.18배. |
| 마리아 angle, last_angle, size, last_size, speed, primary, boss_bonus, finisher | 각도·범위·속도 배율 및 피해 비율. [AugmentRun](../scripts/augment_run.gd)의 definition, [SkillManager](../scenes/skills/skill_manager.gd)의 _play_attack_skill, AugmentCombat의 impact, _damage. 마리아 반각은 기본 반각에 곱한 후 180도 경계 내에서 E/Q 폭 환산을 적용. |
| 마리아 move_per_hit, move_cap, move_time, move_extend, move | 이동속도 비율·중첩·초·초·비율. AugmentCombat의 착지·적중 후 버프 및 [Player](../scenes/player/player.gd)의 이동속도 계산. 실제 적중 수로 최대 7중첩, 처치 연장 시전당 1회. |
| 마리아 lifesteal, low_hp_leech, heal_cap | 실제 피해 흡혈 비율, 저체력 추가 흡혈 비율, 최대 HP 대비 시전 한도. AugmentCombat._damage 및 Player.heal. 회복을 적용한 프레임에만 입자 생성. |
| 마리아 trail, trail_width, dash | 경로 피해 비율·반폭 m·최대 거리 m. AugmentRun.definition, SkillManager._play_attack_skill, AugmentCombat._projectile_segment. 경로 반폭에 E 폭 0.8과 공통 폭 1.18 적용. 목표·지형 충돌은 실제 이동을 제한. 명시적인 집중 돌진 대상 앞에서 멈춰 최대 거리에서 적을 지나치지 않음. |
| 마리아 dash_immune, immune_to_finish, immune, post_immune_time, evade_refund | 불리언·시간 초·환급 비율. Player.take_damage, AugmentCombat.finish_cast, SkillManager.refund_augment_cooldown. 면역 시전에만 활성. 남은 쿨타임 환급은 시전당 한 번, 60% 상한. |
| 마리아 quake_distance, quake_final_size, quake_final_power, quake_damage, aftershock | 거리·반경·피해 배율과 추가 피해 비율. AugmentCombat의 지진 예약과 _burst. 지정된 세 지진의 중심·마지막 반경을 판정과 VFX에 같이 전달하며 후속 충격파 1회, 0.4초 지연. |
| 마리아 post_guard, post_guard_time, shield, shield_time | 피해 감소·보호막 비율과 지속 초. AugmentCombat의 착지 효과, Player.grant_skill_shield, Player.take_damage, [MariaSkillVisual](../scenes/skills/maria_skill_visual.gd)의 protection. 감소 75%, 보호막 최대 HP 25% 기존 상한. |
| 공통 armor, armor_time | 방어력 감소 비율·초. AugmentCombat._damage, ReinaAugmentCombat.apply_weakness, [BaseMonster](../scenes/monsters/base_monster.gd)의 get_augment_debuff. 방어 감소 및 받는 피해 증가 효과 각각 50% 상한. |
| 레이나 leaps, leap_time, hunt_range, hunt_extend, repeat, repeat_ratio, last_lift, last_boss | 횟수·초·m·불리언·횟수·피해 비율·m·피해 비율. [ReinaAugmentCombat](../scenes/skills/reina_augment_combat.gd)의 chain, chain_contact, repeat_kick, repeat_contact, impact. 추가 도약 최대 4회 및 처치 연장 한 번, 동일 대상 총 4타. 타격 큐를 도약 동작마다 재생. 보스·정예 띄우기 제외. leap_time은 이동·연출별 고정 시간을 추가하는 보정값. |
| 레이나 dash_scale, dash_time_scale, rebound, rebound_immune | 거리·시간 배율, 반동 최대 m, 불리언. AugmentRun.definition, SkillManager._play_attack_skill, ReinaAugmentCombat.rebound. 목표·지형에서 멈추며 후방 이동은 별도 공격 판정을 만들지 않음. |
| 레이나 size, rooted, last_all, last_size, radial_push, spin_speed, spin_hits, stacks, stack_cap, stack_final | 범위·속도 배율, 불리언, 피해 비율, 밀기 m, 횟수·중첩 정수. ReinaAugmentCombat.configure_animation, impact, strike, draw_impact. 회전 최대 8회, 타격과 회오리 횟수 일치. 회전 속도 계수의 상승분을 재생률에 0.24 반영. 중첩 최대 5, 마무리 조건은 4중첩. 일반 적에만 넉백. |
| 레이나 heal, heal_cap, low_hp_heal | 유효 타격당 및 시전당 최대 HP 대비 비율. ReinaAugmentCombat.strike. 피해를 기록한 타격만 회복, 같은 프레임에는 시각 효과 하나. |
| 레이나 blades, blade_reach, blade_speed, blade_power, blade_return, return_power, return_width, fan_angle, central_power, converge | 발·기준 m·m/s·계수·불리언·피해 비율·폭 배율·rad·피해 배율·불리언. ReinaAugmentCombat.launch_blades, advance. 발사당 최대 9발, 활성 24개. 사거리 E 환산 1.50. 판정과 궤적이 왕복 거리·폭을 공유하고 적당 방향별 1회, 수렴 후속 피해는 35%. |
| 레이나 slow, slow_time, stun, mark_combo, mark_qw | 감소·피해 비율, 초. ReinaAugmentCombat.apply_weakness, strike. 보스·정예 둔화 효율 35%, 기절 제외. 두 번째 후속 스킬 타격 조건, Q·W 표식 조건 고정. |
| 레이나 combo_blast, blast_power, inner_power, rapid, rapid_finish, first_bonus, finisher | 폭발 반경 m, 피해 비율, 타격 정수. ReinaAugmentCombat.configure_animation, impact, draw_impact. 중심부 반경 비율 42%, 추가 연타 최대 7회. 타격을 확정 큐로 나누고 판정과 이펙트에 같은 폭발 중심·반경 적용. |
| 레이나 immune, counter_power, counter_cap, evade_charge, evade_cap | 불리언, 피해 비율, 정수 중첩, 게이지 퍼센트포인트. ReinaAugmentCombat.begin, blocked, finish. 반격 최대 4중첩, 시전 종료에 1회 반환. 반환량은 경로별 15% 또는 24% 제한. |

공통 예약 판정 144개, 지속 지역 4개, 레이나 활성 바람 칼날 24개 상한을 유지합니다. 활성 칼날 상한에 가까우면 기존 칼날부터 정리하여 새 부채꼴의 확정 발사 수를 보장합니다.

## 검증

- Godot 4.7.2 헤드리스에서 120장 ID와 최저·중간·최고 수치, 품질 경계, 정수 단계, 후보 재조회, 서로 다른 런 시드, 다시 뽑기, JSON 복원 후 난수 재현, 예전 정산 기본값, 단계 전환과 각성, 레이나 최대 9발·R 추가 7타 및 보스·자동 시전을 검사했습니다.
- 재현 가능한 런 시드와 최고 품질로 각각 전투 전수 검사 120장을 통과했습니다. 최대 집중 돌진에서도 조준한 적 앞에 멈춰 도착 참격이 맞는 것을 확인했습니다.
- 마리아 24개 최종 분기 전투, 기본 스킬 및 상세 미리보기, 자동 시전 회귀 테스트를 통과했습니다.
- 헤드리스 검사가 끝날 때 일부 MP3 재생 리소스 정리 경고가 발생했습니다. 전투·카드의 검증 단언은 통과했습니다.
- 연결된 Android 기기와 에뮬레이터가 없었습니다. 세로 화면의 실제 터치·가독성과 실기기 프레임, 최대 조합의 시각적 체감과 장기 밸런스는 미검증입니다.
