# Kill-Game-Slop 정합성 점검 및 수정 기록

- **적용 스킬**: [`Ddrubok/kill-game-slop`](https://github.com/Ddrubok/kill-game-slop) (`skills/kill-game-slop/SKILL.md`, MIT)
- **대상 빌드**: `remilia-rhythm-fangame` (Godot 4 + GDExtension 4K 리듬 RPG)
- **점검 범위**: 소스 코드 정적 추적, 아틀라스/에셋 매니페스트 교차 검증, 기존 사용자 캡처(`image_d03c5b.png`, `image_db25bb.png`~`image_db25c1.jpg`) 대조

## 도메인 커버리지

| 도메인 | 커버리지 | 근거 / 샘플 | 발견 ID 또는 한계 |
| --- | --- | --- | --- |
| Art consistency | reviewed | `assets/atlases/manifest.json`, `data/cast.gd`, `scenes/field/actor.gd`, `scenes/field/field.gd` | F05 수정, 전 캐릭터 38종 초상화·스프라이트 매칭 확인 |
| Form and continuity | partial | `scenes/field/actor.gd` (`chest`, `sign`, `person`), `autoload/dialogue.gd` | F05 수정; 실제 Godot 런타임 렌더링 시각 확인 미실행 |
| Information hierarchy | reviewed | `scenes/menu/menu.gd`, `scenes/settings/settings.gd`, `autoload/dialogue.tscn`, `image_d03c5b.png` | F01, F03 수정 |
| Action feedback | reviewed | `scenes/battle/battle.gd`, `scenes/settings/settings.gd`, `scenes/field/field.gd` | F02, F03 수정; 실제 오디오 믹스 청취 미실행 |
| Rule/expression agreement | reviewed | `scenes/battle/battle.gd` (`_shield` vs `onelife`), `scenes/field/actor.gd` (`_move_car`), `scenes/field/field.gd` | F02, F03, F04 수정 |
| Meaningful choice | partial | `data/options.gd` vs `scenes/battle/battle.gd` (`_apply_options`, `_on_judged`) | 9종 옵션 효과 일치 확인, `onelife`+`!방어` 충돌(F02) 수정 |
| Repetition and progression | partial | `data/battles.gd`, `data/story_tracks.json`, `tools/build_all_charts.py` | 12곡 음원 동기화 채보 검증 통과; 실제 플레이 체감 미측정 |
| Narrative/content specificity | partial | `data/items.gd`, `data/cast.gd`, `data/maps/*.gd` speaker ID 전수 스캔 | 미등록 화자 0건, 금지어 0건 |
| Feature purpose | reviewed | `scenes/menu/menu.gd`, `scenes/settings/settings.gd`, `scenes/field/field.gd` | 빈 서브리스트·잘못된 승리 모수 수정(F01) |
| Completion and recovery | reviewed | `scenes/menu/menu.gd` (`타이틀로` 취소 포커스), `scenes/battle/battle.gd` (`_finish`) | F01 포커스 복구 수정 |

## 확인된 결함 및 적용된 최소 수정

### F01 / `scenes/menu/menu.gd` / Confirmed defect (Presentation & State)
- **근거**: `scenes/menu/menu.gd` 22~67행 및 사용자 스크린샷(`image_d03c5b.png`). `상태`·`저장`·`타이틀로` 등 하위 목록이 없는 탭에서도 `_sub`(`custom_minimum_size.y = 300`)이 빈 검은 박스로 노출되어 텍스트를 아래로 밀어냄. 또한 `_status_text()`가 강제 패배 전투(`b01`, `forced_loss: true`)를 포함해 `/ 12판 승리`로 표시해 엔딩 후에도 `11 / 12`로 고정됨. `타이틀로` 확인 창 취소 시 `_menu` 포커스가 복구되지 않음.
- **수정**: 하위 목록이 필요한 탭(`옵션 장착`, `아이템`)에서 항목이 있을 때만 `_sub.visible = true`로 표시, 승리 모수를 승리 가능한 전투(`11판`) 기준으로 계산, `타이틀로` 취소 시 `_menu.grab_focus()` 복구, `설정`/`닫기` 안내 문구 추가.
- **보존**: 2단 패널 구조, `X` 닫기/`Z` 선택 키 바인딩, `V-ARCHIVE` 카드 표시 유지.

### F02 / `scenes/battle/battle.gd` / Confirmed defect (Rule/Expression Agreement)
- **근거**: `scenes/battle/battle.gd` 350~355행. 시청자 참여 `!방어`(`_shield = true`, HUD에 `방어 1회` 표시)가 켜진 상태에서 `onelife` 옵션 장착 중 MISS가 발생하면, `_shield`를 소모한 뒤에도 `if "onelife" in options: player_hp = 0.0`가 실행되어 즉시 패배함.
- **수정**: `onelife` 즉사 판정을 `if _shield:`의 `else:` 분기 안으로 옮겨 `방어 1회`가 실제로 1회 MISS를 막도록 일치시키고, 방어 발동 시 효과음(`puzzle_ok`)을 재생.
- **보존**: `onelife` 보상 배율(`x1.5`) 및 방어막 없을 때의 즉사 규칙 유지.

### F03 / `scenes/field/field.gd`, `scenes/settings/settings.gd` / Confirmed defect (Action Feedback & Interruption)
- **근거**: `scenes/field/field.gd` 78~83행에서 광산 맵의 주기적 카메라 진동(`_rumble_timer`)이 대화창(`Dialogue.is_open`)이나 이벤트 진행 중(`Game.busy`)에도 그대로 실행됨. `scenes/settings/settings.gd`는 타이틀·메뉴·대화창과 달리 커서/슬라이더/확인/취소 효과음이 누락됨.
- **수정**: 대화·이벤트 중 광산 자동 진동 타이머를 일시 정지하고, `settings.gd`에 동일한 `cursor`/`confirm`/`cancel` 효과음 연결.
- **보존**: 고속도로 사고 시 즉시 진동(`field.shake`) 및 각 지역별 카메라 줌·파티클 연출 유지.

### F04 / `scenes/field/actor.gd` / Confirmed defect (Combined Actions / Interruption)
- **근거**: `scenes/field/actor.gd` 52~65행 `_move_car()`가 `Game.busy`만 검사하고 `Dialogue.is_open`을 검사하지 않아, 고속도로에서 표지판이나 NPC 대화 중에도 차량이 이동해 플레이어와 충돌할 수 있음.
- **수정**: `_move_car()` 가드 조건을 `if Game.busy or Dialogue.is_open: return`으로 보강.
- **보존**: 일반 이동 중 차량 주기 및 충돌 판정 규칙 유지.

### F05 / `scenes/field/actor.gd` / Confirmed defect (Art Continuity)
- **근거**: `scenes/field/actor.gd` 90~102행에서 닫힌 상자는 픽셀아트 스프라이트(`prop_chest`)를 그리지만, 열린 직후 사각형 도형(`draw_rect`)으로 대체되어 동일 오브젝트의 화풍이 갑자기 깨짐.
- **수정**: 열린 상태에서도 `prop_chest` 스프라이트를 유지하되 어두운 톤(`Color(0.55, 0.52, 0.60, 0.85)`)과 열린 틈 그림자로 상태를 구분.
- **보존**: 상자 플래그 판정 및 보상 지급 흐름 유지.

## 검증 및 미확인 한계
- **통과한 자동 검증**: `python3 tools/verify_assets.py` (에셋·음원·채보 12곡·맵 40개 오류 0건, 경고 0건).
- **미실행 한계 (`kill-game-slop` 원칙에 따라 명시)**: 샌드박스 환경에 Godot 실행 런타임/오디오 출력이 없어, 수정된 화면의 실제 렌더링 캡처 비교·애니메이션 프레임 타이밍·오디오 믹스 청취 검증은 로컬 Godot 실행 시 추가 확인이 필요합니다.
