# 자동 연출 구현 검토 체크리스트

검토일: 2026-12-03  
범위: 첨부된 「로그라이크·뱀서류 게임 자동 연출 개선 및 구현 지시서」와 현재 FreeSurvivor 소스 대조  
판정: `COMPLETE` 정상 구현, `PARTIAL` 일부 구현/개선 필요, `MISSING` 미구현, `NOT_APPLICABLE` 현재 게임 구조에 해당하지 않음, `BUG` 오작동 확인

## 1. 30개 항목 검토

| ID | 연출 항목 | 현재 상태 | 근거 및 검토 의견 | 관련 파일 | 검증 결과 |
|---:|---|---|---|---|---|
| 01 | 기본 공격 궤적 | PARTIAL | 근접 공격은 스윙 시점에 slash 효과, 원거리 공격은 투사체가 나오지만 무기별 잔상/트레일 시스템은 없음 | `scenes/player/player.gd`, `scenes/skills/` | `gdparse` 통과, 실제 타격 동기화 미검증 |
| 02 | 몬스터 피격 플래시 | PARTIAL | 피격 시 0.10초 쿨다운의 스케일 변형이 있으나 머티리얼 색상 플래시는 아님 | `scenes/monsters/base_monster.gd` | 실제 화면 미검증 |
| 03 | 데미지 플로팅 텍스트 | PARTIAL | Label3D가 위로 이동·페이드하며 몬스터별 0.10초 억제가 있으나 오브젝트 풀링/다중 합산은 없음 | `scenes/effects/damage_number.gd`, `scenes/monsters/base_monster.gd`, `scenes/player/player.gd` | 실제 대량 전투 미검증 |
| 04 | 치명타 강조 | COMPLETE | 치명타 숫자를 큰 크기·붉은색·`!`로 표시 | `scenes/effects/damage_number.gd` | 코드 확인 |
| 05 | 히트 스톱 | MISSING | 전투 시간 정지나 프레임 정지 처리가 없음 | `scenes/player/player.gd`, `scenes/monsters/base_monster.gd` | 미구현 |
| 06 | 카메라 셰이크 | MISSING | 카메라 진동 API와 공격 이벤트 연결이 없음 | `scenes/player/player_camera.gd`, `scenes/ui/hud.gd` | 미구현 |
| 07 | 몬스터 사망 연출 | PARTIAL | 사망 애니메이션/회전·스케일 축소/사망음은 있으나 소멸 파티클·페이드 단계는 없음 | `scenes/monsters/base_monster.gd` | 실제 사망 전환 미검증 |
| 08 | 연속 처치 연출 | MISSING | 처치 수와 기록은 있으나 콤보 시간창/문구 연출은 없음 | `scripts/game_manager.gd`, `scenes/ui/hud.gd` | 미구현 |
| 09 | 스킬 발동 예고 | PARTIAL | 캐릭터 스킬 애니메이션·사운드·대시가 있으나 발동 직전 집중광/예고 VFX는 없음 | `scenes/skills/skill_manager.gd`, `scenes/player/player.gd` | 실제 타이밍 미검증 |
| 10 | 스킬별 고유 이펙트 | PARTIAL | 폭발·회전·화염·파동·검격 등 효과 씬은 있으나 모든 슬롯의 일관된 속성별 연출 체계는 아님 | `scenes/skills/*.gd`, `scripts/skill_database.gd` | 등록 효과 리소스 확인 |
| 11 | 공격 범위 시각화 | PARTIAL | 효과 콜라이더와 메쉬 스케일이 데이터 범위를 따라가지만 모든 형태의 범위 윤곽을 별도로 보여주지는 않음 | `scenes/skills/*.gd`, `scenes/skills/skill_manager.gd` | 실제 범위 일치 미검증 |
| 12 | 스킬 쿨다운 완료 | COMPLETE | `skill_cooldown_updated`가 0.05초 이하 전환 때 해당 슬롯을 한 번 펄스 | `scenes/skills/skill_manager.gd`, `scenes/ui/hud.gd` | 코드 확인 |
| 13 | 필살기 게이지 완료 | COMPLETE | R 게이지 100%·READY 상태를 cyan과 펄스로 강조 | `scenes/skills/skill_manager.gd`, `scenes/ui/hud.gd` | 코드 확인 |
| 14 | 필살기 발동 강조 | PARTIAL | R 발동 시 HUD 발동 표시·펄스와 일반 효과음은 있으나 전용 충격파/카메라/강화 VFX는 제한적 | `scenes/skills/skill_manager.gd`, `scenes/ui/hud.gd` | 실제 전투 미검증 |
| 15 | 상태 이상 연출 | PARTIAL | burn/bleed 등 카드 상태의 판정·틱은 있으나 화상/빙결/독/기절의 지속 시각 효과가 없음 | `scenes/monsters/base_monster.gd`, `scenes/player/player.gd` | 구현된 상태 종류별 시각 검증 필요 |
| 16 | 경험치 흡수 | PARTIAL | `xp_magnet_range` 보너스가 있을 때만 플레이어 방향 이동, 기본 흡수 연출과 픽업음은 제한됨 | `scenes/effects/xp_gem.gd` | 실제 픽업 경로 미검증 |
| 17 | 경험치 게이지 상승 | COMPLETE | Player의 다중 레벨 처리와 HUD EXP Tween이 분리되어 있음 | `scenes/player/player.gd`, `scenes/ui/hud.gd` | 코드 확인 |
| 18 | 레벨업 축하 | PARTIAL | 레벨업 상태에서 카드 선택 화면은 열리지만 빛기둥/충격파/전용 레벨업 연출은 없음 | `scenes/player/player.gd`, `scripts/game_manager.gd`, `scenes/ui/level_up_panel.gd` | 실제 전환 미검증 |
| 19 | 강화 카드 등장 | MISSING | 카드가 생성되지만 시간차 페이드인·이동·스케일 순차 연출은 없음 | `scenes/ui/level_up_panel.gd` | 미구현 |
| 20 | 강화 카드 선택 완료 | PARTIAL | 버튼 눌림 피드백과 적용음은 있으나 선택 카드 고정 강조/확대 연출은 없음 | `scenes/ui/level_up_panel.gd`, `scripts/ui_style.gd` | 코드 확인 |
| 21 | 재화·아이템 획득 | PARTIAL | HUD 숫자 펄스와 결과/보상 표시가 있으나 월드 아이콘이 HUD로 이동하는 연출은 없음 | `scenes/ui/hud.gd`, `scenes/effects/xp_gem.gd`, `scenes/ui/game_over_screen.gd` | 실제 전투 미검증 |
| 22 | 희귀 보상 강조 | PARTIAL | 등급 색상·보스 장비 토스트는 있으나 등급별 빛기둥/파티클/전용음 구분은 제한적 | `scenes/monsters/base_monster.gd`, `scenes/ui/game_over_screen.gd`, `scripts/ui_style.gd` | 실제 보상 화면 미검증 |
| 23 | 전투 시작 | MISSING | 출격 후 바로 PLAYING으로 전환하며 카운트다운/BATTLE START 표시가 없음 | `scripts/game_manager.gd`, `scenes/stages/` | 미구현 |
| 24 | 웨이브 전환 | NOT_APPLICABLE | 현재는 웨이브 번호를 가진 모드가 아니라 시간 기반 연속 스폰 구조 | `scenes/monsters/monster_spawner.gd` | 현재 구조상 제외 |
| 25 | 보스 등장 경고 | PARTIAL | 보스 등장 토스트와 3D 사운드는 있으나 WARNING 오버레이/짧은 화면 강조는 없음 | `scenes/monsters/monster_spawner.gd`, `scenes/ui/hud.gd` | 실제 보스 등장 미검증 |
| 26 | 보스 체력바 | COMPLETE | 보스 탐색·이름·HP 갱신·사망 시 비표시가 구현됨 | `scenes/ui/hud.gd`, `scenes/monsters/monster_spawner.gd` | 코드 확인 |
| 27 | 위험 체력 경고 | PARTIAL | 피격 시 플레이어 스케일 반응은 있으나 HP 25% 이하 지속 비네트와 회복 시 해제가 없음 | `scenes/player/player.gd`, `scenes/ui/hud.gd` | 미구현 범위 확인 |
| 28 | 생존 종료 임박 | NOT_APPLICABLE | `max_battle_time = INF`인 무한 생존 구조이며 종료 타이머가 없음 | `scripts/game_manager.gd` | 현재 구조상 제외 |
| 29 | 승리·패배 | PARTIAL | 결과 화면·사망 애니메이션·전투 종료 상태는 있으나 승패 전용 연출과 전환음은 제한적 | `scripts/game_manager.gd`, `scenes/ui/game_over_screen.gd`, `scenes/player/player.gd` | 실제 전환 미검증 |
| 30 | 결과·보상 집계 | PARTIAL | 전투 기록과 보상은 분리되어 표시되지만 숫자 순차 카운트업/Tween 집계는 없음 | `scenes/ui/game_over_screen.gd`, `scripts/game_data.gd` | 실제 결과 화면 미검증 |

## 2. 우선순위 결론

현재 체감 개선 대비 위험이 가장 낮은 순서는 다음과 같습니다.

1. `MISSING` 중 히트 스톱·카메라 셰이크는 전투 판정과 분리된 단일 효과 API로만 추가합니다. 일반 공격에는 적용하지 않고 강한 스킬/필살기만 허용합니다.
2. 전투 시작·보스 등장·레벨업·결과 집계처럼 플레이어가 상태를 이해하는 연출을 먼저 보강합니다. 이 네 가지가 타격 이펙트보다 정보 전달 효과가 큽니다.
3. 데미지 숫자·피격 플래시·XP 픽업은 현재 구현을 유지하면서 풀링/합산을 추가합니다. 대량 몬스터 상황에서 노드 생성량이 먼저 문제가 될 가능성이 있습니다.
4. 상태 이상과 스킬 범위 시각화는 현재 실제 등록된 상태·효과 씬만 대상으로 제한해야 합니다. 존재하지 않는 상태를 화면에 먼저 표시하면 설계 문서와 전투가 어긋납니다.

## 3. 아키텍처 검토

- 별도 `PresentationManager`는 현재 없습니다. 대신 `PlayerCharacter`, `BaseMonster`, `SkillManager`, `HUD`, `LevelUpPanel`, `GameOverScreen`이 각 이벤트를 직접 처리합니다.
- 이미 사용할 수 있는 신호는 `hp_changed`, `exp_changed`, `leveled_up`, `skill_cooldown_updated`, `ultimate_charge_updated`, `skill_auto_cast`, `kill_count_changed`, `boss_defeated`, `state_changed`, `time_updated`입니다.
- `damage_dealt`, `critical_hit`, `skill_cast_started`, `enemy_killed`, `experience_gained`, `reward_acquired` 같은 연출 전용 신호는 공통으로 존재하지 않습니다. 추가하더라도 기존 판정 함수에서 신호만 발행하고 연출 코드가 값을 변경하지 않도록 해야 합니다.
- 일시정지·레벨업·보스 결정·게임 종료는 `GameManager` 상태로 대부분 차단됩니다. 다만 카메라/오버레이/히트스톱을 공유하는 우선순위 관리자는 아직 없습니다.

## 4. 성능·설정 검토

- XP 픽업은 최대 120개에서 같은 종류를 합산하고, 데미지 숫자는 몬스터별 0.10초 억제가 있습니다. 이는 안전장치지만 풀링은 아닙니다.
- 스킬 파티클은 `sword_skill_visual.gd`에서 필요 시 새 `GPUParticles3D`를 생성합니다. 고밀도 전투에서는 동시 VFX 상한과 재사용이 필요합니다.
- 설정 화면에는 BGM/SFX/전체 음량과 카메라 옵션이 있지만, 진동·데미지 숫자·히트스톱·피격 플래시·저사양 모드 토글은 현재 `미지원` 또는 부재입니다.
- 현재 환경에는 Godot 실행 파일이 없어 실제 360×800·390×844·450×800 화면, Android FPS, 터치, 사운드 믹싱은 확인하지 못했습니다.

## 5. 다음 검토 때 확인할 것

- 실제 전투에서 기본 공격, 다단히트 스킬, R 필살기, 보스 등장, 레벨업, 게임 종료를 각각 한 번씩 재현합니다.
- 화면 진동/히트스톱을 넣기 전에 `Engine.time_scale`과 게임 일시정지 상태가 서로 영향을 주지 않는지 확인합니다.
- 결과 화면의 보상 지급 시점이 연출 완료를 기다리지 않는지 확인합니다.
- 모바일 실기기에서 데미지 숫자·보스 HP·하단 스킬 도크가 서로 겹치지 않는지 확인합니다.
