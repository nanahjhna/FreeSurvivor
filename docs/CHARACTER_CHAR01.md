# 캐릭터 마리아 (`char01`) — FreeSurvivor 참조 문서

이 문서는 FreeSurvivor의 플레이어 캐릭터 마리아(`char01`)에 대한 참조 문서입니다. 캐릭터 정의 파일, 기본 능력치, 스킬, 애니메이션, 무기, 관련 리소스와 문서를 정리합니다.

- 작성일: 2026-11-28
- 캐릭터 ID: `char01`
- 레거시 ID: `archer`

## 1. 개요

| 항목 | 값 |
| --- | --- |
| 캐릭터 ID | `char01` |
| 레거시 ID | `archer` |
| 표시 이름 | 마리아 |
| 칭호 | 근접 전투가 |
| 직업 / 역할 | 근접 전투가 |
| 등급 | R |
| 아이콘 | ⚔️ |
| 테마 색상 | `Color(0.35, 0.66, 0.39, 1)` |
| 해금 여부 | 해금 |

## 2. 캐릭터 정의 파일

- 정의 파일: `data/characters/char01.tres`
- 리소스 스크립트: `scripts/resources/character_data.gd` (`CharacterData`)
- 등록: `scripts/registries/character_registry.gd` (`CharacterRegistry`)
- 런타임 기본값/카탈로그: `scripts/game_data.gd` (`FIGHTER_ID = "char01"`, `DEFAULT_CHARACTER_STATS`, `DEFAULT_EQUIPPED_GEAR`, `characters` 카탈로그)

### 2.1 캐릭터 주요 필드

- `id = "char01"`, `legacy_id = "archer"`
- `display_name = "마리아"`, `title = "황야의 마리아"`, `role = "근접 전투가"`
- `icon = "⚔️"`, `color = Color(0.35, 0.66, 0.39, 1)`
- `model_scene = "res://assets/char/char01/char01.glb"`
- `animation_profile = "swordsman"`
- `animation_source_path = "res://assets/rig/exported-model.glb"`
- `combat_style = "대검 베기와 연속 검격"`
- `description = "검술로 주변의 적을 상대하는 근접 전투가."`
- `signature_skill = "삼연 검격"`
- `weapon_name = "강철 검"`

## 3. 기본 능력치

| 능력치 | 값 |
| --- | --- |
| STR | 9 |
| AGI | 6 |
| VIT | 9 |
| INT | 2 |
| DEX | 4 |
| LUK | 4 |
| 기본 HP | 210 |
| 기본 ATK | 37 |
| 기본 DEF | 20 |
| 기본 SPD | 7.1 |

- 능력치는 `CharacterData.base_str` ~ `base_luk`에, 전투 수치는 `base_hp`, `base_atk`, `base_def`, `base_spd`에 저장됩니다.
- `scripts/game_data.gd`의 `DEFAULT_CHARACTER_STATS["char01"]` 및 `CHAR01_WARRIOR_COMBAT`와 전투 수치가 일치합니다.
- 2026-12-04에 궁수형 분포(STR 4 / AGI 8 / VIT 4 / DEX 9)에서 전사형 분포로 변경했습니다. 기존 저장의 char01은 `_migrate_char01_warrior_stats()`가 1회 실행되어 새 기본값으로 이전되고, 레벨업·투자로 올린 추가 포인트는 그대로 보존됩니다.

## 4. 스킬 구성 (Q/W/E/R/D/F)

`char01`은 세로모드에서 기본공격 없이 장착한 액티브 스킬로만 공격합니다. 가로모드 수동 전투에서는 별도 평타 버튼을 사용할 수 있으며, 전투 슬롯은 6개이고 기본 장착도 Q/W/E/R/D/F 6칸을 모두 채웁니다.

- `skill_ids = ["Great_Sword_Kick_Attack", "Two_Hand_Sword_Combo", "Great_Sword_Jump_Attack", "Sword_Dash_RM", "Sword_And_Shield_Attack", "Sword_And_Shield_Casting"]`
- `skill_loadout`: Q `Great_Sword_Kick_Attack`, W `Two_Hand_Sword_Combo`, E `Sword_Dash_RM`, R `Great_Sword_Jump_Attack`, D `Sword_And_Shield_Attack`, F `Sword_And_Shield_Casting`
- `Great_Sword_Attack`, `Great_Sword_Slash`, `Sword_Regular_A_Rec`, `Sword_Regular_B_Rec`, `Sword_Regular_C_RM`은 기존 세이브 호환을 위해 리소스와 애니메이션 매핑을 유지하지만 char01 기본 장착에서는 제외했습니다.
- `Great_Sword_Kick`는 기존 `Great_Sword_Slash` 리소스의 legacy ID와 겹쳐 새 Q 스킬 ID는 `Great_Sword_Kick_Attack`를 사용하고, 실제 재생 클립 키만 `Great_Sword_Kick`로 연결합니다.
- W 슬롯은 원본에 `Two_Hand_Sword_Combo` 클립이 없어 게임 키와 `animation_key`를 `Two_Hand_Sword_Combo`로 두고, 원본 클립 이름 `Sword_Regular_Combo`는 매핑 값으로만 사용합니다. 표시 이름은 `양손 검 콤보`입니다.
- F 슬롯 표시 이름은 `검과 방패 시전`입니다. 원본 애니메이션에 `Sword_And_Shield_Casting` 클립이 없어 W와 같은 규칙으로 `animation_key`는 스킬 ID `Sword_And_Shield_Casting`을 사용하고, 실제 재생 클립은 매핑 값 `Sword_And_Shield_Power_Up`로 연결합니다.
- 예전 세이브의 장착 ID는 슬롯별로 현재 스킬로 정규화합니다. Q `One_Hand_Club_Combo` → `Great_Sword_Kick_Attack`, W `Great_Sword_Kick` → `Two_Hand_Sword_Combo`, R `Sword_Regular_A_Rec`/`B_Rec`/`C_RM` → `Sword_Dash_RM`이며, E는 기존 규칙대로 `Sword_Attack_Air_Vertical`을 사용합니다. 예전 기본 조합(E `Sword_Attack_Air_Vertical`, R `Sword_Dash_RM`)으로 저장된 세이브는 로드할 때 E `Sword_Dash_RM`, R `Sword_Attack_Air_Vertical`로 바꿉니다.
- 정규화 결과는 영웅 상세와 전투 HUD·시전에 동일하게 사용되고, 프로필 전환 후에도 저장 장착이 유지됩니다. 저장값이 없는 D/F는 빈 칸으로 둡니다.
- E `검 대시`는 시전 방향으로 4m 전진한 뒤 도착 지점에서 검기를 생성합니다. 이동 시간은 기준 0.3초이며 스킬 재생 속도에 비례해 단축됩니다. 대시 중에는 조이스틱·키보드·자동이동 입력을 무시하고 `move_and_slide()`로 충돌을 처리합니다. 애니메이션의 수평 루트 모션은 기존대로 제거된 상태입니다.
- R `대검 도약 참격`은 게이지 충전 필살입니다. 전투 시간 1초당 2, 적 처치 1회당 10을 충전하고, 게이지가 100이며 전투 `PLAYING` 상태이면 주변 적 수와 무관하게 즉시 자동 시전합니다. 수동 입력으로는 시전하지 않습니다. 시전 직전에 게이지·쿨다운·생존 상태를 다시 확인하며, 대기 중 조건이 깨지면 게이지와 쿨다운을 소모하지 않고 취소합니다. 시전 시 게이지를 소모하고, 전투 시작과 전투 재개 시 0으로 초기화합니다. Q/W/E/D/F는 기존 자동 시전 규칙을 유지합니다.

### 4.1 스킬 표

| 슬롯 | 스킬 ID | 표시 이름 | legacy ID | 직업 | 쿨다운 | 피해 계수 | 사거리 | 효과 | 구현 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Q | `Great_Sword_Kick_Attack` | 대검 킥 | - | wave | 3.0 | 1.5 | 5.5 | 전방 검기, 광역, `sword_impact` | true |
| W | `Two_Hand_Sword_Combo` | 양손 검 콤보 | - | wave | 2.8 | 1.45 | 5.8 | 연속 검격, 광역, `sword_sweep`, 폭 1.7 | true |
| E | `Sword_Dash_RM` | 검 대시 | - | wave | 3.5 | 1.1 | 7.0 | 4m/0.3초 전진 후 도착 지점 검기, `sword_cut` | true |
| R | `Great_Sword_Jump_Attack` | 대검 도약 참격 | `Sword_Attack_Air_Vertical` | spin | 6.0 | 1.9 | 4.8 | 착지 지점 주변 공격, 광역, 게이지 충전 필살, `sword_impact`, ground_impact | true |
| D | `Sword_And_Shield_Attack` | 검과 방패 공격 | - | wave | 3.4 | 1.3 | 5.5 | 방패 전방 광역 검기, `sword_sweep`, 폭 1.5 | true |
| F | `Sword_And_Shield_Casting` | 검과 방패 시전 | - | flame | 6.5 | 1.6 | 7.5 | 마법 충격, `flame_attack`, `uses_magic_power` | true |

### 4.2 스킬 상세

- Q `대검 킥` (`Great_Sword_Kick_Attack`): 대검으로 강하게 차 전방의 적을 밀어냅니다. 쿨다운 3.0초, 피해 계수 1.5, impact_delay 0.45.
- W `양손 검 콤보` (`Two_Hand_Sword_Combo`): 양손 검으로 베기를 연속 연결해 전방 여러 적을 공격합니다. `Sword_Regular_Combo` 클립을 재생하고, 쿨다운 2.8초, 피해 계수 1.45, 광역 판정, `wave_width_multiplier` 1.7.
- E `검 대시` (`Sword_Dash_RM`): 검을 앞으로 내질러 빠르게 돌진하며 전방을 베어냅니다. 쿨다운 3.5초, 피해 계수 1.1, impact_delay 0.3.
- R `대검 도약 참격` (`Great_Sword_Jump_Attack`): 도약하며 대검을 휘둘 착지 지점 주변의 적을 공격합니다. 쿨다운 6.0초, 피해 계수 1.9, `cast_pattern` `ground_impact`, 게이지 충전 필살. 게이지가 가득 차면 주변 적 수와 무관하게 자동 시전하며, `area_damage`는 피해만 높이고 범위는 `attack_range`만 늘립니다.
- D `검과 방패 공격` (`Sword_And_Shield_Attack`): 방패를 앞에 두고 검을 휘둘러 전방 여러 적을 공격합니다. 쿨다운 3.4초, 피해 계수 1.3, `wave_width_multiplier` 1.5.
- F `검과 방패 시전` (`Sword_And_Shield_Casting`): 검과 방패를 들어 힘을 모아 전방에 마법 충격을 발생시킵니다. `animation_key`는 스킬 ID `Sword_And_Shield_Casting`이고 실제 재생 클립은 매핑 값 `Sword_And_Shield_Power_Up`입니다. 쿨다운 6.5초, 피해 계수 1.6, 마법 공격력을 사용합니다.

### 4.3 스킬 사운드

- `char01.tres`의 `skill_sounds`에 슬롯별 사운드 경로를 저장합니다. 다른 캐릭터나 공통 스킬 리소스에는 영향을 주지 않습니다.
- 시전에 성공하면 `scenes/skills/skill_manager.gd`가 현재 리더의 `CharacterData.skill_sounds`를 읽어 재생합니다. 파일은 경로별로 한 번만 로드해 캐시하고, `SFX` 버스가 없으면 `Master`로 재생하며 볼륨은 `-3 dB`입니다.
- Q/E/D/R은 `impact_delay`(또는 `effect_sequence_delays` 첫 값)에 맞춰 재생하고 스킬 재생 속도로 나눕니다. W/F는 시전 시작과 동시에 재생합니다.
- 영웅 상세의 장착 스킬 카드를 누를 때도 선택 프로필의 슬롯 사운드를 같은 시점에 재생합니다. 상세 미리보기 애니메이션은 기본 속도 1.0으로 재생하며, `?` 상세 팝업과 다른 화면은 변경하지 않습니다.

| 슬롯 | 사운드 파일 | 재생 시점 |
| --- | --- | --- |
| Q | `assets/audio/char01/q_universfield-punch-impact-hit-567196.mp3` | impact 0.45초 |
| W | `assets/audio/char01/w_u_xg7ssi08yr-cartoon-punch-404407.mp3` | 시전 시작 |
| E | `assets/audio/char01/e_freesounds-4u-explosion-1-422786.mp3` | impact 0.3초 |
| R | `assets/audio/char01/r_freesound_community-medium-explosion-40472.mp3` | impact 0.96초 |
| D | `assets/audio/char01/d_universfield-cartoon-explosion-impact-352744.mp3` | impact 0.5초 |
| F | `assets/audio/char01/f_phatphrogstudio-rpg-female-attack-grunt-no-ai-481720.mp3` | 시전 시작 |

- mp3 6개는 Godot에서 임포트되어 `.import` 사이드카가 생성되었습니다. 파일이 없거나 로드에 실패하면 경고를 경로당 1회만 출력하고 재생하지 않습니다.
- 실제 편집기/Android 기기에서의 재생 타이밍과 볼륨은 아직 확인하지 않았습니다.

## 5. 애니메이션

- `animation_profile = "swordsman"`
- `animation_source_path = "res://assets/rig/exported-model.glb"`
- `basic_attack_animation_keys = PackedStringArray(["Standing_Melee_Combo_Attack_Ver__1", "Standing_Melee_Combo_Attack_Ver__2", "Standing_Melee_Combo_Attack_Ver__3"])`
- 가로모드 평타 입력 1·2·3회가 위 애니메이션을 순서대로 재생하며, 3회 뒤에는 1번으로 순환합니다. 세로모드 자동 전투에서는 이 배열을 사용하지 않습니다.

### 5.1 게임 동작 키 → 원본 클립 매핑

| 게임 동작 키 | 원본 클립 (`animation_source_clips`) |
| --- | --- |
| Idle | `Idle_Sword` |
| Walk | `Great_Sword_Walk` |
| Run | `Great_Sword_Run` |
| Attack | `Sword_Regular_A_Rec` |
| AttackAlt | `Sword_Regular_B_Rec` |
| AttackBase | `Sword_Regular_C_RM` |
| AirSlash | `Great_Sword_Jump_Attack` |
| Kick | `Great_Sword_Kick` |
| Hit | `Great_Sword_Impact` |
| Death | `Two_Handed_Sword_Death` |
| Block | `Great_Sword_Blocking` |
| Dodge | `Dodge_back` |
| Jump | `Great_Sword_Jump` |
| Victory | `Victory` |
| UnarmedIdle | `Standing_Idle` |
| UnarmedWalk | `Unarmed_Walk_Forward` |
| UnarmedRun | `Unarmed_Run_Forward` |
| Great_Sword_Attack | `Great_Sword_Attack` |
| Great_Sword_Slash | `Great_Sword_Slash` |
| Two_Hand_Sword_Combo | `Sword_Regular_Combo` |
| Great_Sword_Jump_Attack | `Great_Sword_Jump_Attack` |
| Great_Sword_Kick | `Great_Sword_Kick` |
| Great_Sword_Kick_Attack | `Great_Sword_Kick` |
| Sword_Dash_RM | `Sword_Dash_RM` |
| Sword_And_Shield_Attack | `Sword_And_Shield_Attack` |
| Sword_And_Shield_Casting | `Sword_And_Shield_Power_Up` |
| Sword_And_Shield_Power_Up | `Sword_And_Shield_Power_Up` |
| Sword_Regular_A_Rec | `Sword_Regular_A_Rec` |
| Sword_Regular_B_Rec | `Sword_Regular_B_Rec` |
| Sword_Regular_C_RM | `Sword_Regular_C_RM` |
| Standing_Melee_Combo_Attack_Ver__1 | `Standing_Melee_Combo_Attack_Ver__1` |
| Standing_Melee_Combo_Attack_Ver__2 | `Standing_Melee_Combo_Attack_Ver__2` |
| Standing_Melee_Combo_Attack_Ver__3 | `Standing_Melee_Combo_Attack_Ver__3` |

### 5.2 `animation_aliases`

- 게임 동작 키 → 원본 클립 후보 배열 매핑. 주요 키는 `Idle`, `Walk`, `Run`, `Attack`, `AttackAlt`, `AttackBase`, `Kick`, `AirSlash`, `Hit`, `Death`, `Block`, `Dodge`, `Jump`, `Victory`, `Unarmed*`와 스킬 키(`Great_Sword_*`, `Sword_Regular_*`, `Sword_Dash_RM`, `Sword_And_Shield_*`, `Two_Hand_Sword_Combo`)입니다. 새 스킬 ID 키는 실제 재생할 클립 키를 가리킵니다.

## 6. 무기

- 무기 이름: `강철 검`
- 무기 씬: `res://assets/weapon/SteelSword.fbx`
- 손 bone: `mixamorigRightHand`
- grip/mount 위치·회전·스케일:
  - grip position: `Vector3(0, 8.65, 0)`
  - mount position: `Vector3(-0.051, 0.003, 0.009)`
  - mount rotation: `Vector3(-90, 0, 0)`
  - mount scale: `Vector3(0.123, 0.123, 0.123)`

## 7. 관련 파일

### 7.1 캐릭터 / 스킬 / 애니메이션 데이터

- `data/characters/char01.tres`
- `data/skills/animation_great_sword_attack.tres`
- `data/skills/animation_great_sword_slash.tres`
- `data/skills/animation_great_sword_jump_attack.tres`
- `data/skills/animation_sword_regular_a.tres`
- `data/skills/animation_sword_regular_b.tres`
- `data/skills/animation_sword_regular_c.tres`
- `scenes/skills/sword_wave.tscn` / `scenes/skills/sword_wave.gd`
- `scenes/skills/spin_attack.tscn` / `scenes/skills/spin_attack.gd`

### 7.2 리소스

- `assets/char/char01/char01.glb` (+ `char01.glb.import`, `sword_grip_import.gd`, `char01_*.png`)
- `assets/rig/exported-model.glb`
- `assets/weapon/SteelSword.fbx`
- `assets/audio/char01/` (Q/W/E/R/D/F 스킬 mp3 6개)
- `assets/ui/char01_reference.png`

### 7.3 코드

- `scripts/resources/character_data.gd`
- `scripts/registries/character_registry.gd`
- `scripts/character_skill_database.gd`
- `scripts/registries/skill_registry.gd`
- `scripts/resources/skill_data.gd`
- `scripts/character_animation_source.gd`
- `scripts/game_data.gd`
- `scenes/player/player.gd`, `scenes/player/player_camera.gd`, `scenes/player/weapon_support_hand.gd`, `scenes/player/moving_attack_legs.gd`
- `scenes/skills/skill_manager.gd`, `scenes/skills/skill_effect_base.gd`, `scenes/skills/sword_skill_visual.gd`, `scenes/skills/sword_wave.gd`, `scenes/skills/spin_attack.gd`

### 7.4 문서 / 테스트 / 빌드

- `docs/GAME_DESIGN.md`
- `docs/CHARACTER_TRES_MANUAL.md`
- `docs/ADD_CHARACTER.md`
- `docs/DATA_SCHEMA.md`
- `docs/SKILL_CATALOG_MANUAL.md`
- `docs/RIG_MODEL_ANIMATION_MANUAL.md`
- `docs/EXPORTED_MODEL_ANIMATIONS.md`
- `docs/IMPLEMENTATION_STATUS.md`
- `docs/CHAT_HISTORY.md`
- `tests/android_export_smoke.gd`
- `export_presets.cfg`

## 8. 문서와 코드의 충돌 / 주의사항

- `scripts/game_data.gd`의 `characters["char01"]` 카탈로그와 `data/characters/char01.tres` 값이 일부 다릅니다.
  - title: `근접 전투가` vs `황야의 마리아`
  - signature_skill: `삼연 검격` vs `검기 난무`
  - weapon_name: `강철 검` vs `검`
  - combat_style: `대검 베기와 연속 검격` vs `근접 검술`
- 충돌은 임의로 코드를 고치지 않고 `docs/CHAT_HISTORY.md`, `docs/IMPLEMENTATION_STATUS.md`에 기록한 뒤 사용자 결정을 받습니다.

## 9. 구현 상태 요약 (2026-12-02 기준)

- 구현: 마리아 Q/W/E/R 스킬과 실제 GLB 클립 연결, R A→B→C 연속 검격, 기본공격 제거 후 액티브 스킬 전투로 전환, 자동 스킬 시전 연동, Q/W/E/R/D/F 슬롯별 스킬 사운드 재생.
- 미확인: 실기기/에디터 화면에서의 타격 타이밍·검기 방향·시각 검증, 스킬 사운드 타이밍·볼륨, Android 실기기 검증.
