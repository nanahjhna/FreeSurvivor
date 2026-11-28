# FreeSurvivor 화면 캡처 현황

## 현재 확보된 캡처

프로젝트에 저장되어 있던 기준 화면 캡처 15개와 전체 합성 이미지 1개를 `FreeSurvivor-ui-captures-2026-11-28.zip`에 포함했습니다. 캡처에는 타이틀, 캐릭터 선택·생성, 캐릭터 정보·성장, 내 스킬, 퀘스트, 장비 관리, 증강 카드 도감·상세, 설정·일시정지, 던전 선택, 전투 HUD, 전투 결과가 포함되어 있습니다.

## 팝업 포함 전체 캡처 경로

프로젝트의 `.godot/ui_review_qa.gd`는 다음과 같은 37개 화면을 순서대로 캡처하도록 준비되어 있습니다. 여기에는 설정·조작, 능력치 설명, 삭제 확인, 자동 이동, 장비 비교, 카드 상세 3종, NPC, 아이템 상세, 시작·레벨업 증강 카드, HUD 툴팁, 재시작 확인, 보스 처치, 결과 상세, 컬렉션·파티·덱·카드 던전 팝업이 포함됩니다.

실행 파일이 없는 현재 환경에서는 이 37개를 새로 렌더링할 수 없었습니다. 따라서 압축 파일의 캡처는 기존에 저장된 15개 기준 화면이며, 37개 전체 팝업 캡처는 Godot 실행 환경에서 `.godot/ui_review_qa.gd`를 실행하면 `.godot/ui-review/standard`와 `.godot/ui-review/narrow`에 생성됩니다.

## 실행 명령

```text
godot --path C:/Users/nanah/Documents/FreeSurvivor --headless --script .godot/ui_review_qa.gd

godot --path C:/Users/nanah/Documents/FreeSurvivor --headless --script .godot/ui_review_qa.gd -- narrow
```

Godot의 실제 렌더링 창 또는 호환되는 렌더링 환경이 필요하며, 현재 확인하지 못한 화면을 캡처 완료로 표시하지 않았습니다.
