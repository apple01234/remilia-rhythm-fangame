# Kill-Game-Slop 정합성 점검 및 수정 기록

- **적용 스킬**: [`Ddrubok/kill-game-slop`](https://github.com/Ddrubok/kill-game-slop) (`skills/kill-game-slop/SKILL.md`, MIT)
- **대상 빌드**: `remilia-rhythm-fangame` (Godot 4 + GDExtension 4K 리듬 RPG)
- **점검 범위**: 소스 코드 정적 추적, 아틀라스/에셋 매니페스트 교차 검증, 기존 사용자 캡처(`image_d03c5b.png`, `image_db25bb.png`~`image_db25c1.jpg`) 대조

## 도메인 커버리지

| 도메인 | 커버리지 | 근거 / 샘플 | 발견 ID 또는 한계 |
| --- | --- | --- | --- |
| Art consistency | reviewed | `assets/atlases/manifest.json`, `data/cast.gd`, `scenes/field/actor.gd`, `scenes/field/field.gd` | F05 수정, 전 캐릭터 38종 초상화·스프라이트 매칭 확인 |
| Form and continuity | partial | `scenes/field/actor.gd` (`chest`, `sign`, `person`), `autoload/dialogue.gd` | F05, F08 수정; 맵 40개 렌더링 확인 |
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

### F06 / `autoload/plugin_bridge.gd`, `scenes/settings/settings.gd` / Confirmed defect (Feature Purpose)
- **근거**: Lit 플러그인이 저장소에 없어 설정의 `포스트 이펙트`를 어떻게 바꿔도 화면이 같았음.
- **수정**: 플러그인이 없으면 자체 셰이더(`scenes/fx/`)로 표준 효과를 그리고, 아케이드 CRT는 `ScreenFx`가 타이틀·메뉴까지 덮음. 설정을 바꾸면 바로 적용됨. 눈밭처럼 넓게 밝은 바닥은 번짐을 줄이고, MISS 색 어긋남은 좌우로만 줘서 판정선이 흐려지지 않음.
- **보존**: Lit가 설치되면 기존처럼 Lit를 사용. CanvasLayer 순서 유지.

### F07 / 튜토리얼, 메트로놈, 싱크 보정, 갈대 늪 / Confirmed defect (Rule/Expression Agreement)
- **근거**: 4K 키 배치를 바꿔도 안내와 퍼즐이 D F J K로 고정됨. `Z X . /` 배치에서는 박자로 누른 X가 창을 닫음.
- **수정**: 안내, 입력, 돌에 적힌 키가 고른 배치를 따름. X가 레인 키면 취소는 ESC로만 함. 마지막 박자 직후 0.8초는 입력을 받지 않아 결과를 못 보고 닫히지 않음.
- **보존**: 갈대 늪의 정답은 레인 순서(1·3·2·4·2·3) 그대로.

### F08 / `scenes/field/field.gd` / Confirmed defect (Form and Continuity)
- **근거**: 맵 40개 렌더링에서 인물·표지판 밑 바닥이 주변과 다른 네모로 보임. 흙길과 카펫이 문 앞에서 끊기고, 나무·탁자 밑에 길 조각이 보임.
- **수정**: 표시 칸은 주변 바닥을 따르고, 길과 카펫은 문·출구까지 이어짐. 넓은 흙길의 풀 모서리 구멍을 메움.
- **보존**: `rows` 충돌 데이터, 이동·미끄럼 판정, `$Ground`/`$Objects` 구조.

### F09 / `scenes/field/player.gd` / Confirmed defect (Combined Actions)
- **근거**: 방향키를 항상 위, 아래, 왼쪽, 오른쪽 순서로 검사해, 위를 누른 채 오른쪽을 눌러도 계속 위로만 감. 걷는 0.16초 동안 누른 키는 사라지고, 이어 걸을 때 발이 번갈아 나오지 않음.
- **수정**: 나중에 누른 방향을 따르고, 막히면 함께 누른 옆 방향으로 감. 걷는 중에 누른 방향키와 조사 키를 0.18초 기억함. 한 칸 안에서 발을 내딛고 모음.
- **보존**: 한 칸 0.16초, 얼음 0.09초, 바위·발판·차 규칙.

### F10 / `scenes/battle/battle.gd`, `assets/vfx/`, `src/` / Confirmed defect (Hit Feedback / Interruption)
- **근거**: `hit_perfect`, `hit_great`, `hit_miss`, `portal_warp` 그림이 모두 투명해 판정, 교통사고, 워프 때 아무것도 보이지 않음. `damage`, `push` 효과음 파일이 없음. 적은 맞아도 반응이 없음. 일시정지해도 곡은 계속 흘러 이어 하면 노트가 한꺼번에 MISS가 됨. 메뉴에 적힌 F5도 듣지 않음.
- **수정**: 빈 그림 4장과 효과음 3개를 만듦. 적 반동, 불꽃, HP 잔상, 마지막 일격을 추가. 타격음을 곡과 같은 출력으로 냄. 일시정지는 곡의 시계까지 멈추고 3초를 센 뒤 이어짐.
- **보존**: 판정 범위, 피해량, RUSH 규칙, 원본 이펙트 4장. 레인은 흔들지 않음.

### F11 / `bin/librhythm_core.*`, `scenes/ui/ui.gd`, `scenes/minigame/dodge_dash.gd`, `project.godot`, `tools/verify_assets.py`, `README.md` / Confirmed defect (Build Sync, UI Layering & Hygiene)
- **근거**: `c7b9d24` 커밋 이후 Windows 릴리스 `.dll`만 재빌드되어 Linux 디버그/릴리스 `.so` 및 Windows 디버그 `.dll`이 구버전이었음(`battle_options`에서 `note_skin` 실패). `Ui.push_layer()`가 같은 `CanvasLayer`를 중복 등록할 때 스택 제거 시점이 늦어 순서가 어긋날 수 있었고, `dodge_dash.gd` `_refresh_hud()`가 매 프레임 하트 아이콘을 재생성했으며, `project.godot`에 미설치 애드온 3개(`lens_effects`, `rmsmartshape`, `vertex_studio`)가 활성화되어 있었음. `tools/verify_assets.py`도 전투 배경 9종 중 일부와 `credits_bg.png`, `assets/objects/*.png` 10종을 검사하지 않았고, `README.md` 레이턴시/판정 문서가 구현(`src/`)과 어긋나 있었음.
- **수정**: `extern/godot-cpp` 서브모듈 초기화 후 4개 타깃(`linux`/`windows` × `debug`/`release`) 전부 재빌드(`set_note_skin`, `get_note_skin`, `set_custom_keys`, `set_dsp_buffer_size` 심볼 및 `libfmod.so.15` 링크 확인). `Ui.push_layer()`를 멱등하게 수정, `dodge_dash.gd` 하트 HUD를 HP 변경 시에만 갱신, `project.godot` 미설치 애드온 3개 제거, `tools/verify_assets.py` 검사 대상 확장, `README.md` 레이턴시·DJMAX Respect V Normal 판정 수치 동기화. 필드 오브젝트/오버레이 10종 투명 레이어 분리(`5d72584`) 반영.
- **보존**: 기존 게임 규칙, `SCARLET ∞`/`STEP`/`GROOVE`/`Rlpha~Repsilon` 표기, `remilia`/`lion`/`cub` 원본 아트워크, 설치된 애드온 5종 유지.

## 검증 및 미확인 한계
- **통과한 자동 검증**: `python3 tools/verify_assets.py` (오류/경고 0), `python3 tools/check_maps.py` (40개 맵, 문제 0), Godot 4.8-stable 테스트 8종 전원 통과(`audience`, `arcade`, `smoke_maps`, `battle_options`, `battle_feel`, `field_input`, `settings_apply`, `walkthrough` — `fails=0`, `playtime=0:07:08`).
- **실제 엔진 화면 및 트레일러 확인**: Godot 4.8-stable OpenGL3 + Movie Maker로 12개 장면을 캡처해 1920×1080 60fps 최종 트레일러(`docs/media/show-to-the-remilia-final-trailer.mp4`, 약 58초, 15.74 MB)와 커버(`docs/media/show-to-the-remilia-final-cover.png`) 제작 및 컨택트 시트 전 장면 시각 QA 완료.
- **미확인**: 그래픽카드가 있는 PC에서의 프레임 속도 및 실제 스피커/헤드셋 환경에서의 오디오 믹스·수동 플레이 체감.
