# 스킬·스킬 증강 캡처 및 설명

## [증강 120장과 직전 단계 비교](skill_screenshots/battle/index.html)

[카드별 검토표](AUGMENT_VISUAL_REVIEW.md) · [마리아 60장](skill_screenshots/battle/char01_overview.jpg) · [레이나 60장](skill_screenshots/battle/char02_overview.jpg)

마리아 E 기본기와 증강 15장은 전방 검기로 조정한 뒤 갱신했습니다. 돌진 중 앞을 따라가는 하늘색 검기와 도착 참격은 [회피의 달인·위험 통과 비교](skill_screenshots/battle/index.html#char01_e_utility_3_1)에서 확인할 수 있습니다.

2026-12-13 Windows Godot 4.7.2 Compatibility 초원에서 기본기 8개와 증강 120장을 각각 시전했습니다. 캐릭터와 슬롯, 카드를 고르면 직전 단계가 왼쪽에 나옵니다. 기본기 비교, 배속, 한 장씩 이동, 다음 적중으로 이동을 지원합니다. 금색 눈금은 30Hz로 측정한 적 HP 감소 시점입니다. 여러 적에게 동시에 들어간 피해는 한 눈금으로 표시합니다.

432×768 화면 중앙 부근 416×352를 장면마다 36장씩 기록했습니다. 2.4초·3.6초·4.8초를 각각 초당 15장·10장·7.5장으로 재생합니다. 짧은 쪽은 마지막 장면을 유지합니다. HUD와 소리는 제외했습니다. 장거리 효과는 화면 밖까지 이어질 수 있습니다. 정예·처치·낮은 HP·면역 중 피격을 각 카드에 맞춰 재현했으며 레이나 E 표식은 기본 W로 후속 타격했습니다.

재촬영은 프로젝트 루트에서 `godot --rendering-method gl_compatibility --resolution 432x768 --fixed-fps 30 --scene res://tests/augment_visual_audit.tscn -- cards`로 합니다. 한 슬롯만 갱신할 때는 끝에 `char02 slot e`처럼 필터를 붙입니다. 자동 검증만 할 때는 `godot --headless --fixed-fps 30 --scene res://tests/augment_visual_audit.tscn`을 실행합니다. 카드 설명과 타격 기록은 `battle/cards`에 저장되며 카드별 관찰 설명은 `battle/visual_notes.js`에서 관리합니다.

## 이전 대표 장면 8쌍

먼저 촬영한 540×960 전체 화면입니다. 최신 결과는 위 120장 비교 화면에서 확인할 수 있습니다.

| 캐릭터 | 기본 타격 | 3단계 증강 | 확인할 변화 |
|---|---|---|---|
| 마리아 | [Q 대검 킥](skill_screenshots/battle/char01_q_base.png) | [연쇄 폭발](skill_screenshots/battle/char01_q_area.png) | 밀려난 적의 충돌 지점에서 폭발 |
| 마리아 | [W 양손 검 콤보](skill_screenshots/battle/char01_w_base.png) | [회전 베기](skill_screenshots/battle/char01_w_area.png) | 마지막 횡베기의 각도 |
| 마리아 | [E 검 대시](skill_screenshots/battle/char01_e_base.png) | [확장 관통](skill_screenshots/battle/char01_e_area.png) | 도착 전 이동 경로 적중 |
| 마리아 | [R 대검 도약 참격](skill_screenshots/battle/char01_r_base.png) | [천지 분쇄](skill_screenshots/battle/char01_r_focus.png) | 착지 균열에서 전방 3회 지진으로 변경 |
| 레이나 | [Q 인사이드 크레센트](skill_screenshots/battle/char02_q_base.png) | [진공 대폭발](skill_screenshots/battle/char02_q_area.png) | (스크린샷은 교환 전 기록) 현재 Q는 폭렬권 계열과 안쪽 연속 발차기 모션 |
| 레이나 | [W 허리케인 발차기](skill_screenshots/battle/char02_w_base.png) | [생명 폭풍](skill_screenshots/battle/char02_w_utility.png) | 붉은 회전과 회복 반응 |
| 레이나 | [E 뒤돌려차기](skill_screenshots/battle/char02_e_base.png) | [폭풍의 부채](skill_screenshots/battle/char02_e_focus.png) | 전방 쓸기에서 7발로 분산 |
| 레이나 | [R 날아차기](skill_screenshots/battle/char02_r_base.png) | [질풍 연쇄](skill_screenshots/battle/char02_r_area.png) | (스크린샷은 교환 전 기록) 현재 R은 연쇄 도약 계열과 전방 돌진 발차기 |

재현은 프로젝트 루트에서 `godot --rendering-method gl_compatibility --resolution 540x960 --fixed-fps 60 --scene res://tests/skill_impact_capture.tscn -- capture`로 합니다. 테스트용 적의 이동 속도는 0이며 마리아의 전방 지진은 적을 멀리까지 배치했습니다. HUD를 숨긴 타격 비교용 장면입니다.

## 변경 전 캐릭터 상세 미리보기와 기본 스킬 정보

아래 8장은 연출 개편 전 캐릭터 상세 화면에서 촬영한 기록입니다. 레이나 Q/R은 2026-12-14에 이름·모션·증강 효과를 교환했으므로 `char02_q.png`·`char02_r.png` 이미지와 증강 시트는 교환 전 기록입니다. 현재 카드는 [레이나 카드팩](../data/characters/char02_augments.tres)을 기준으로 합니다.

### 마리아 (`char01`)

| 슬롯 | 스킬 | 설명 | 기준 쿨타임 | 효과 캡처 |
|---|---|---|---:|---|
| Q | 대검 킥 | 대검으로 강하게 차 전방의 적을 밀어냅니다. | 3.0초 | [PNG](skill_screenshots/char01_q.png) |
| W | 양손 검 콤보 | 양손 검으로 연속 베기를 연결해 전방의 여러 적을 공격합니다. | 2.8초 | [PNG](skill_screenshots/char01_w.png) |
| E | 검 대시 | 시전 방향으로 약 4m 전진한 뒤 도착 지점에서 검기를 생성합니다. | 3.5초 | [PNG](skill_screenshots/char01_e.png) |
| R | 대검 도약 참격 | 도약해 착지 지점 주변을 내려찍는 게이지 충전 필살기입니다. | 6.0초 | [PNG](skill_screenshots/char01_r.png) |

### 레이나 (`char02`)

| 슬롯 | 스킬 | 설명 | 기준 쿨타임 | 효과 캡처 |
|---|---|---|---:|---|
| Q | 인사이드 크레센트 | 안쪽으로 크게 휘어지는 발차기로 적을 공격하고 마지막 타격으로 공기를 터뜨립니다. | 4.0초 | [PNG](skill_screenshots/char02_q.png) |
| W | 허리케인 발차기 | 몸을 회전시켜 주변의 적을 연속으로 걷어찹니다. | 8.0초 | [PNG](skill_screenshots/char02_w.png) |
| E | 뒤돌려차기 | 뒤로 몸을 돌려 강한 발차기로 전방의 적을 공격합니다. | 6.0초 | [PNG](skill_screenshots/char02_e.png) |
| R | 날아차기 | 앞으로 뛰어들며 강하게 차 전방의 적을 밀어냅니다. | 6.0초 | [PNG](skill_screenshots/char02_r.png) |

## 스킬 증강 전체

각 시트는 해당 스킬의 광역형·집중형·유틸형 3계열, 계열별 5장씩 총 15장의 카드명·효과·쿨타임을 모두 표시합니다. 두 캐릭터 합계는 8스킬 × 15장 = 120장입니다. 카드 원문은 각 캐릭터의 [마리아 카드팩](../data/characters/char01_augments.tres), [레이나 카드팩](../data/characters/char02_augments.tres)에서 읽었습니다.

### 마리아

| 스킬 | 증강 설명 시트 |
|---|---|
| Q 대검 킥 | [전체 카드 PNG](skill_screenshots/char01_q_augments.png) |
| W 양손 검 콤보 | [전체 카드 PNG](skill_screenshots/char01_w_augments.png) |
| E 검 대시 | [전체 카드 PNG](skill_screenshots/char01_e_augments.png) |
| R 대검 도약 참격 | [전체 카드 PNG](skill_screenshots/char01_r_augments.png) |

### 레이나

| 스킬 | 증강 설명 시트 |
|---|---|
| Q 인사이드 크레센트 (시트는 교환 전 기록) | [전체 카드 PNG](skill_screenshots/char02_q_augments.png) |
| W 허리케인 발차기 | [전체 카드 PNG](skill_screenshots/char02_w_augments.png) |
| E 뒤돌려차기 | [전체 카드 PNG](skill_screenshots/char02_e_augments.png) |
| R 날아차기 (시트는 교환 전 기록) | [전체 카드 PNG](skill_screenshots/char02_r_augments.png) |

## 검증 범위

- 실제 Windows 렌더러에서 캐릭터 모델·애니메이션·스킬 이펙트가 함께 보이는 프레임을 저장했습니다.
- 증강 시트는 런타임 카드팩 데이터를 직접 읽어 생성했으므로 문서와 데이터가 분리되지 않습니다.
- Android 실기기 해상도·밝기·프레임 체감은 이 캡처에서 검증하지 않았습니다.
