# 캐릭터 검사 (`char01`) — FreeSurvivor 참조 문서

이 문서는 FreeSurvivor의 플레이어 캐릭터 검사(`char01`)에 대한 참조 문서입니다. 캐릭터 정의 파일, 기본 능력치, 스킬, 애니메이션, 무기, 관련 리소스와 문서를 정리합니다.

- 작성일: 2026-11-28
- 캐릭터 ID: `char01`
- 레거시 ID: `archer`

## 1. 개요

| 항목 | 값 |
| --- | --- |
| 캐릭터 ID | `char01` |
| 레거시 ID | `archer` |
| 표시 이름 | 검사 |
| 칭호 | 근접 전투가 |
| 직업 / 역할 | 검사 |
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
- `display_name = "검사"`, `title = "근접 전투가"`, `role = "검사"`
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
| STR | 4 |
| AGI | 8 |
| VIT | 4 |
| INT | 3 |
| DEX | 9 |
| LUK | 5 |
| 기본 HP | 105 |
| 기본 ATK | 18 |
| 기본 DEF | 7 |
| 기본 SPD | 7.4 |

- 능력치는 `CharacterData.base_str` ~ `base_luk`에, 전투 수치는 `base_hp`, `base_atk`, `base_def`, `base_spd`에 저장됩니다.
- `scripts/game_data.gd`의 `DEFAULT_CHARACTER_STATS["char01"]`와 값이 일치합니다.

## 4. 스킬 구성 (Q/W/E/R)

`char01`은 기본공격 없이 Q/W/E/R 스킬로만 공격합니다.

- `skill_ids = ["Great_Sword_Attack", "Great_Sword_Slash", "Great_Sword_Jump_Attack", "Sword_Regular_A_Rec"]`
- `skill_loadout`: Q `Great_Sword_Attack`, W `Great_Sword_Slash`, E `Great_Sword_Jump_Attack`, R `Sword_Regular_A_Rec`

### 4.1 스킬 표

| 슬롯 | 스킬 ID | 표시 이름 | legacy ID | 직업 | 쿨다운 | 피해 계수 | 사거리 | 효과 | 구현 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Q | `Great_Sword_Attack` | 대검 베기 | `One_Hand_Club_Combo` | wave | 3.2 | 1.4 | 6.5 | 전방 직선 검기, 물리, `sword_cut`, 관통 2 | true |
| W | `Great_Sword_Slash` | 대검 횡베기 | `Great_Sword_Kick` | wave | 2.8 | 1.45 | 5.8 | 전방 횡베기, 광역, `sword_sweep`, 폭 1.7 | true |
| E | `Great_Sword_Jump_Attack` | 대검 도약 참격 | `Sword_Attack_Air_Vertical` | spin | 6.0 | 1.9 | 4.8 | 착지 지점 주변 공격, 광역, `sword_impact`, ground_impact | true |
| R | `Sword_Regular_A_Rec` | 검기 베기 | - | wave | 3.2 | 0.85 | 6.5 | A→B→C 연속 검격, `sword_combo` | true |

### 4.2 스킬 상세

- Q `대검 베기` (`Great_Sword_Attack`): 전방으로 빠르게 휘둌 검기를 날립니다. 쿨다운 3.2초, 피해 계수 1.4, impact_delay 0.43, 투사체 관통 2.
- W `대검 횡베기` (`Great_Sword_Slash`): 대검으로 크게 횡베기해 전방 여러 적을 베냅니다. 쿨다운 2.8초, 피해 계수 1.45, 광역 판정, `wave_width_multiplier` 1.7.
- E `대검 도약 참격` (`Great_Sword_Jump_Attack`): 도약하며 대검을 휘둌 착지 지점 주변의 적을 공격합니다. 쿄다운 6.0초, 피해 계수 1.9, `cast_pattern` `ground_impact`, 자동 대상 최소 1.
- R `검기 베기` (`Sword_Regular_A_Rec`): 세 번의 검격 애니메이션을 연속 재생해 검기를 차례로 날립니다. `animation_sequence`로 A→B→C 클립을 순서 재생하고 `effect_sequence_delays` / `effect_sequence_damage_ratios`로 각 타격 시점을 제어.

## 5. 애니메이션

- `animation_profile = "swordsman"`
- `animation_source_path = "res://assets/rig/exported-model.glb"`
- `basic_attack_animation_keys = PackedStringArray()` → 기본공격 없음.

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
| Great_Sword_Jump_Attack | `Great_Sword_Jump_Attack` |
| Sword_Regular_A_Rec | `Sword_Regular_A_Rec` |
| Sword_Regular_B_Rec | `Sword_Regular_B_Rec` |
| Sword_Regular_C_RM | `Sword_Regular_C_RM` |

### 5.2 `animation_aliases`

- 게임 동작 키 → 원본 클립 후보 배열 매핑. 주요 키는 `Idle`, `Walk`, `Run`, `Attack`, `AttackAlt`, `AttackBase`, `Kick`, `AirSlash`, `Hit`, `Death`, `Block`, `Dodge`, `Jump`, `Victory`, `Unarmed*`와 스킬 키(`Great_Sword_*`, `Sword_Regular_*`)입니다.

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
  - title: `근접 전투가` vs `황야의 검사`
  - signature_skill: `삼연 검격` vs `검기 난무`
  - weapon_name: `강철 검` vs `검`
  - combat_style: `대검 베기와 연속 검격` vs `근접 검술`
- 충돌은 임의로 코드를 고치지 않고 `docs/CHAT_HISTORY.md`, `docs/IMPLEMENTATION_STATUS.md`에 기록한 뒤 사용자 결정을 받습니다.

## 9. 구현 상태 요약 (2026-11-26 기준)

- 구현: 검사 Q/W/E/R 스킬과 실제 GLB 클립 연결, R A→B→C 연속 검격, 기본공격 제거 후 액티브 스킬 전투로 전환, 자동 스킬 시전 연동.
- 미확인: 실기기/에디터 화면에서의 타격 타이밍·검기 방향·시각 검증, Android 실기기 검증.
