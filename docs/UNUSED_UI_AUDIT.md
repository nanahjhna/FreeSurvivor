# 현재 미사용 UI·기능 화면 감사

작성일: 2026-12-04

이 문서는 현재 런타임 진입 경로와 정적 호출 관계를 기준으로 미사용 또는 조건부 UI를 모은 기록입니다.

## 실제 런타임에서 사용 중인 화면

- 타이틀: `scenes/ui/title_screen.tscn`
- 영웅 선택: `scenes/ui/character_select.tscn`
- 스테이지 선택: `scenes/ui/battle_prep_ui.tscn`
- 마을 HUD와 메뉴: `village_hud.tscn`에서 영웅·장비·스킬·설정·퀘스트·상점·맵 화면을 동적으로 생성합니다.
- 전투 HUD와 오버레이: `hud.tscn`, `level_up_panel.tscn`, `pause_menu.tscn`, `game_over_screen.tscn`, `victory_screen.tscn`
- 전투·마을 공용 입력: `virtual_dpad.tscn`

## 삭제 완료한 참조/시안 화면 코드

아래 함수들은 `REFERENCE_SCREEN` 기반의 예전 시안 화면이었으며, 현재 활성 화면의 `_ready()`·`open()` 경로에서 호출되지 않아 삭제했습니다.

- `scenes/ui/character_management_ui.gd`에서 삭제
  - `_build_approved_profile()`
  - `_build_approved_growth()`
- 장비 인벤토리 제거 결정(2026-12-05)에 따라 `scenes/ui/inventory_ui.gd`와 씬을 삭제
  - `_build_approved_forge()`
  - `_ensure_approved_catalog()`
  - `_approved_catalog`, `_approved_card`, `_approved_forge` 관련 화면 상태
- `scenes/ui/skill_ui.gd`에서 삭제
  - `_build_approved_skills()`
- `scenes/ui/quest_ui.gd`에서 삭제
  - `_build_approved_quest_screen()`
- `scenes/ui/settings_ui.gd`에서 삭제
  - `_build_approved_settings()`

참고로 `game_over_screen.gd`의 `_build_approved_result()`는 결과 화면에서 호출되므로 미사용 목록에 포함하지 않습니다.

## 조건부·개발용 경로

- `character_management_ui.gd`의 `_build_standalone_layout()`은 해당 씬을 프로젝트 메인 씬으로 직접 실행할 때만 선택됩니다. 일반 게임 흐름에서는 `GameManager.go_to_growth()`가 현재 화면 위에 성장 오버레이를 생성하므로 `_build_legacy_layout()` 경로가 사용됩니다.
- `battle_prep_ui.gd`의 레거시/독립 레이아웃은 각각 마을 위 오버레이와 독립 스테이지 선택 화면에서 사용됩니다. 둘 다 삭제 대상은 아닙니다.

## 화면에는 남아 있지만 항상 숨겨진 영역

- 전투 HUD의 기존 `$TopLeft`, `$TopRight`, `$TopCenter`, `$BottomCenter`, `$BottomRight` 컨테이너는 동적 모바일 HUD로 재배치된 뒤 숨겨집니다.
- 전투 HUD의 `MinimapContainer`는 `_layout_minimap()`에서 항상 `visible = false`입니다.
- 전투 HUD의 `DungeonGoldLabel`은 현재 전투 중 표시하지 않도록 숨겨져 있습니다. 재화 계산과 결과 보상 데이터는 유지됩니다.
- `stage_grassland.tscn`의 `StageBorderLines`는 현재 시각적으로 숨겨진 경계 장식입니다.

## 삭제한 백업 파일(런타임 화면 아님)

- `scenes/ui/character_select.gd.before-encoding-repair`
- `scenes/stages/stage_grassland.gd.before-clean-20261204.bak`

## 정리 판단

활성 화면과 저장·게임플레이 기능은 유지했습니다. 결과 화면에서 실제 사용하는 `game_over_screen.gd`의 `REFERENCE_SCREEN`과 `reference_screen.gd`는 남아 있습니다.
