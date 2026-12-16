# 데이터 구조 규칙

## 캐릭터

- 중심 리소스: `data/characters/charNN.tres`
- 타입: `CharacterData`
- 포함 정보: 고유 ID, 이름, 직업, 모델, 기본 능력치, 애니메이션, 스킬, 캐릭터 외형·무기 설정
- 검색: `CharacterRegistry`

캐릭터 추가 시 여러 스크립트에 ID를 복사해 하드코딩하지 않고 리소스 검색 결과로 UI 목록을 생성합니다.

### 영구 성장 상태

캐릭터별 저장 상태(`GameData.characters[char_id]`)에는 다음 진행 값을 사용합니다.

- `level`: 전투와 분리된 영구 캐릭터 총 레벨(기본 1)
- `character_xp`: 현재 영구 경험치
- `character_xp_to_next`: 다음 캐릭터 레벨에 필요한 경험치
- `growth_level`: 이전 저장과의 호환을 위한 내부 값이며 `level - 1`로 정규화
- `attributes`: 레벨업으로 적용된 실제 능력치

여관에서 구매한 경험치는 `character_xp`에만 더해지고, 필요 EXP를 넘을 때만 레벨과 능력치가 함께 증가합니다. 전투의 `player_level`, `player_current_xp`, `player_xp_to_next`는 별도 런타임 상태입니다.

### 잠금·구매

- `CharacterData.unlocked`는 새 계정·리셋에서의 기본 보유 상태입니다. `false`이면 목록에 잠금 카드로 표시되고 출격·성장을 사용할 수 없습니다.
- `CharacterData.unlock_cost_gems`는 다이아 구매 가격입니다. 현재 `char01`은 0, `char02`(레이나)는 200입니다. 가격은 코드에 하드코딩하지 않고 리소스에서 읽습니다.
- 구매 상태는 캐릭터 프로필이 아니라 계정 공용 `character_unlocks`에 저장합니다. 잠긴 캐릭터도 프로필은 생성해 두고, 잠금 여부와 프로필 존재를 분리합니다.
- 구매는 확인 → 다이아 차감 → 저장 → 실패 시 롤백 순서이며, 성공하면 목록·상세·지갑을 즉시 갱신합니다. 다이아가 부족하면 구매 CTA를 비활성화하고 필요·보유 다이아를 안내하며 보상형 광고를 제안하지 않습니다.
- `character_unlocks`가 없는 기존 저장은 현재 `characters`·프로필 상태에서 `unlocked == true`인 캐릭터를 계정 보유로 이관해 기존 레이나 사용자를 유지합니다. 새 게임·리셋은 `CharacterData.unlocked` 기본값을 다시 사용합니다.

## 스킬

- 캐릭터별 스킬은 가능한 한 `CharacterData.skills`에 연결합니다.
- 공통 스킬과 효과는 기존 스킬 데이터베이스 및 매니저를 재사용합니다.
- 레벨업 선택지는 실제 등록된 스킬만 표시합니다.
- `SkillData.auto_min_targets`는 광역 스킬의 자동 사용 최소 주변 적 수이며 기본값은 2입니다.
- `SkillData.auto_priority`는 자동 전투 점수의 선택 가중치이며 0이면 슬롯별 기본 우선도가 사용됩니다.
- `SkillData.wave_width_multiplier`는 전방 검기의 판정과 시각 효과 폭을 함께 조정합니다. 기본값은 1입니다.
- `SkillData.effect_visual`은 검기의 외형을 고르는 설정입니다. 검사 스킬은 `sword_cut`, `sword_sweep`, `sword_impact`, `sword_combo`를 사용하며, 기본값 `legacy`는 기존 효과 씬의 외형을 사용합니다. 연속기가 효과를 생성할 때 넘기는 `effect_sequence_index`는 시각 연출용 런타임 값입니다.
- 검사 Q·W·E의 이전 스킬 ID는 `legacy_id`로 조회하며 기존 장착 슬롯을 복원할 때 사용합니다.
- 전투 장착 상태 `skill_loadout`는 Q/W/E/R/D/F 6개 키를 모두 저장합니다. Q/W/E/R은 신규 영웅의 기본 슬롯이고 D/F는 기본값이 빈 문자열입니다. `characters[직업 ID].skill_slot_unlocks`의 D/F 값이 true가 되면 해당 영웅의 기본 D/F 스킬을 150 다이아로 해금해 장착합니다. 잠금 상태에서도 캐릭터 상세 화면은 기본 D/F 스킬 데이터를 미리 보여줍니다. 예전 A/S 값은 마이그레이션에서 사용하지 않습니다.
- 슬롯별 자동 사용 토글과 대기 중인 스킬은 런타임 상태이며 저장 데이터에는 기록하지 않습니다.
- `CharacterData.skill_sounds`는 Q/W/E/R/D/F 전투 슬롯별 사운드 파일 경로를 저장합니다. 캐릭터 전용 사운드만 리소스에 두고, 공통 스킬 리소스에는 사운드를 넣지 않습니다. `SkillManager`가 현재 리더의 값을 읽어 재생하며 저장 데이터에는 기록하지 않습니다.

## 몬스터와 던전

- 몬스터 리소스는 `data/monsters/monsterNN.tres`를 기준으로 관리합니다.
- 런타임 씬·전투 수치는 `scripts/monster_database.gd`에도 등록하므로 `MonsterData`와 `MonsterDatabase`의 ID, 씬, 이름, 전투 수치, 보상을 함께 맞춥니다. 신규 몬스터는 기존 `id`나 `legacy_id`를 재사용하지 않습니다.
- 창 투척자는 리소스 ID `monster13`, 런타임/legacy ID `spear_thrower`를 사용하며 기존 `monster02`/`fast_zombie` 데이터와 독립적으로 등록합니다.
- 바이킹 정복자는 리소스 ID `monster14`, 런타임/legacy ID `boss01`을 사용하며 기존 `monster04`/`infected_boss` 데이터와 독립적으로 등록합니다. 모델은 `boss01.glb`, 동작은 공용 `exported-model.glb`에서 리타게팅합니다.
- 던전 UI에 표시하는 몬스터·보스·보상·난이도는 실제 데이터와 연결합니다.
- 별도 던전 데이터가 없는 항목은 미구현으로 표시하고 가상 데이터를 만들지 않습니다.

현재 `scripts/game_data.gd`의 `stages`는 고정 10개 스테이지 대신 단일 무한 모드의 라운드 엔트리를 lazily 등록합니다. `ENDLESS_STAGE_TEMPLATE` 하나를 복사해 `stage_N` 설정을 생성하며, 모든 라운드가 같은 전투 씬을 공유합니다. 표시용 이름·챕터는 모든 라운드에서 `초원`, `제1장 · 초원`으로 통일하고 라운드 번호는 내부 ID에만 사용합니다. 각 항목은 다음 진행 필드를 사용합니다.

- `stage_number`, `requires_clear`, `level_req`, `difficulty`: 표시·순차 해금·권장 난이도 정보
- `monster_pool`, `boss_id`: `MonsterManager`가 실제로 생성할 등록 몬스터 ID
- `first_boss_time`, `boss_interval`: 첫 보스와 연속 보스의 등장 간격
- `spawn_interval_start`, `spawn_interval_min`, `spawn_ramp_seconds`, `burst_size`: 웨이브 생성 압력
- `enemy_hp_multiplier`, `enemy_attack_multiplier`, `enemy_speed_multiplier`: 일반 적 배율
- `boss_hp_multiplier`, `boss_attack_multiplier`, `rewards`: 보스와 첫 클리어 보상 배율·보상

저장 데이터는 `endless_round`, `endless_highest_cleared`와 라운드별 `cleared`/`first_clear_rewarded`를 복원합니다. 과거 `stage_1`~`stage_10` 저장 플래그는 최고 클리어 라운드로 변환하고 원본은 `legacy_stages`에 보존합니다. 첫 클리어 보상은 경험치만 정의하고 아이템 보상 배열은 두지 않습니다.

## 아이템·장비 데이터 제거

- 2026-12-05 결정으로 장비 인벤토리, 장착 상태, 장비 보상·드롭 데이터와 저장 필드를 제거했습니다.
- 기존 저장에 남아 있는 inventory·equipped_gear 키는 런타임에서 읽지 않으며 다음 저장에서는 직렬화하지 않습니다.
- 캐릭터 무기 모델·손 뼈·장착 위치 설정은 캐릭터 외형 데이터이므로 유지합니다.

## 계정 재화

### 카메라 설정

- `camera_view_mode`는 `quarter` 또는 `shoulder`를 저장합니다. 필드가 없거나 알 수 없는 값이면 `quarter`로 복원합니다.
- 쿼터뷰 조절값(`camera_elevation_degrees`, `camera_azimuth_degrees`, `camera_distance`)과 추적 숄더뷰 조절값(`camera_shoulder_elevation_degrees`, `camera_shoulder_azimuth_degrees`, `camera_shoulder_distance`)은 별도 최상위 저장 필드입니다.
- 이전 저장에 숄더뷰 조절값이 없으면 기울기 28°, 좌우 방향 0°, 거리 4.6m의 기본값을 적용합니다. 세이브 스키마 버전 변경 없이 선택 필드를 추가합니다.

### 현재 저장 구조

- `player_gold`, `player_gems`는 계정 공용 런타임 재화입니다. 현재 신규 기본값은 각각 골드 1,500, 젬 100입니다. 사용처가 없던 `player_growth_currency`는 2026-12-02에 화면과 저장 데이터에서 제거했습니다.
- `skill_coins`는 이전 저장의 `skill_shop.coins` 호환 필드입니다. 스키마 5 마이그레이션 후에는 0이며, `_owned_skill_motions`는 `skill_shop.owned_motions`에 그대로 보존됩니다. 스킬 동작 상점은 계정 다이아를 사용합니다.
- `player_gems` 저장 키는 유지하고 화면·경제 규칙에서는 다이아로 표시합니다. 현재 저장 스키마는 7이며 기존 스키마 4~6을 마이그레이션합니다.
- 최상위 `character_unlocks`는 캐릭터 ID별 계정 공용 구매 상태(`{ "char02": true }`)를 저장합니다. 키가 없는 기존 저장은 위 잠금·구매 마이그레이션 규칙으로 보유 상태를 복원합니다.
- 보상형 광고 `skill_slot_diamonds`는 D/F 슬롯 구매 부족분을 위한 전용 보상 유형이며, 완료 시 계정 공용 다이아 100개를 지급합니다. 기존 `diamonds` 광고의 5개 보상과 구분합니다.

### 계정 경제 필드 (스키마 5 도입, 스키마 7에서 일일 접속 보상 필드 추가)

| 필드 | 자료형 | 기본값/규칙 |
| --- | --- | --- |
| `play_coins` | 정수 | 신규 계정 5, 최대 5, 던전 입장/전투 재시작마다 1 소모 |
| `play_coin_last_regen_at` | 정수(Unix 초) | 30분당 1개 회복 시각. 최대치에서 초과 시간은 적립하지 않음 |
| `rewarded_ad_day_key` | 문자열 | KST 날짜(`YYYY-MM-DD`)를 기준으로 일일 한도 식별 |
| `rewarded_ad_views_today` | 정수 | 다이아/플레이 코인 광고 완료 횟수 기록. 현재 보상 지급은 일일 제한 없음 |
| `character_ad_day_key` | 문자열 | 영구 영웅 강화 광고의 KST 날짜(`YYYY-MM-DD`) 식별자 |
| `character_ad_views_today` | 정수 | 영구 영웅 강화 광고 완료 횟수, 하루 최대 10회 |
| `currency_migration_version` | 정수 | 구 스킬 코인의 다이아 전환을 한 번만 수행 |
| `pending_battle_entry_id` | 문자열 | 전투 씬 전환 중인 입장 코인 트랜잭션. 다음 로드에서 미완료 건은 환불 |
| `daily_login_last_claim_day` | 문자열 | 일일 접속 보상 마지막 수령 KST 날짜(`YYYY-MM-DD`). 빈 문자열이면 미수령 |
| `daily_login_last_claim_at` | 정수(Unix 초) | 일일 접속 보상 마지막 수령 시각. 표시/디버그용 기록 |

- 계정 경제는 캐릭터 프로필별 `state` 바깥의 최상위 `account_economy`에 저장되어 캐릭터 전환에도 공유됩니다. 신규 계정은 기존 시작 재화인 1,500 골드·100 다이아를 유지하고 플레이 코인 5개를 받습니다.
- 스키마 4 저장은 계정 경제를 도입할 때 한 번 이관했으며, 스키마 5~6 저장의 `account_economy` 필드는 스키마 7에서도 존재 여부를 기준으로 읽어 지갑 값을 보존합니다. 골드·다이아와 보유 동작을 보존합니다. `skill_shop.coins`는 다이아에 1:1 합산하고 0으로 정리합니다. 제거된 성장 재화 값은 이관하지 않습니다.
- 일일 접속 보상은 계정 공용으로 KST 날짜 기준 1일 1회 수령합니다. 기본 보상은 다이아 20개 + 플레이 코인 1개이며, 플레이 코인은 `PLAY_COIN_CAP`(5)을 넘지 않게 지급합니다. 누락된 일일 접속 보상 필드는 빈 값/0으로 읽어 기존 세이브를 미수령 상태로 호환합니다.
- 광고 보상은 예약 ID를 기준으로 완료 콜백에서만 지급하며, 중복 콜백은 거부합니다. 광고 일일 제한은 기기 시각을 기준으로 KST 자정에 초기화하며 서버 검증은 없습니다.
- 플레이 코인 입장은 트랜잭션으로 처리합니다. 씬 전환 성공은 비용을 확정하고 실패나 재시작 후 남은 보류 트랜잭션은 환불합니다.
- 퀘스트·캐릭터 레벨업 다이아 보상은 다이아당 10골드로, 스테이지 3의 다이아 50개는 골드 500개로 대체합니다. 이후 반복 다이아 획득은 완료된 AdMob 보상형 광고만 허용합니다.
- `player_growth_currency`는 2026-12-02 사용자 결정으로 제거했습니다. 기존 세이브에 남은 값은 로드 시 무시되고 다음 저장부터 기록되지 않습니다. 캐릭터의 `growth_level`·`character_xp`는 별개 진행 데이터이므로 유지합니다.
- Google 테스트 광고 ID만 설정되어 있습니다. 운영 ID 및 실기기 광고 검증은 별도 작업입니다.

## 저장 호환성

- 기존 `legacy_id`, 저장 슬롯과 스킬 데이터를 우선 보존합니다. 장비 인벤토리·장착 필드는 스키마 6에서 읽지 않고 다음 저장부터 기록하지 않습니다.
- 스키마 5~6 저장의 계정 경제 필드는 스키마 버전과 별도로 존재 여부를 확인해 복원합니다. 스키마 7의 일일 접속 보상 필드가 없는 기존 세이브는 빈 값/0 기본값으로 읽어 수령 가능 상태로 처리합니다. 스키마 4 미만의 과거 슬롯 저장은 기존 정책대로 복원하지 않습니다.
- 필드 변경이 필요하면 기본값과 이전 버전 변환 방식을 먼저 정의합니다.
- 기존 저장 데이터를 삭제하거나 특정 캐릭터로 일괄 변경하지 않습니다.
- 카드 덱·던전 제거 후 기존 세이브의 `cards`, `deck`, `card_dungeon_best_floor`, `card_dungeon_unlocked`는 게임 로직에서 읽지 않고 새 상태에도 생성하지 않습니다. 기존 프로필에 남은 해당 키는 삭제하지 않고 보존해 예전 세이브 로드를 깨뜨리지 않습니다.

## 전투 정산의 증강 인스턴스

종료한 런의 last_battle_result는 cards_earned에 기존 카드 ID를 보존합니다. augment_cards에는 선택된 인스턴스의 ID, 카드 ID, 품질·등급, 적용 효과와 선택 여부가 들어갑니다. augment_seed는 JSON 정밀도에 영향받지 않는 문자열입니다. ID만 저장한 과거 정산은 카드팩의 기준 효과로 읽으며 새 랜덤 수치를 생성하지 않습니다. [증강카드 규칙](augment_randomization.md)
