# Agent Instructions — Show to the Remilia

## Game Coherence & Anti-Slop Skill (`kill-game-slop`)
이 저장소에는 GitHub [`Ddrubok/kill-game-slop`](https://github.com/Ddrubok/kill-game-slop) (MIT) 스킬이 `skills/kill-game-slop/`에 포함되어 있습니다.

UI/HUD, 필드 상호작용, 전투 규칙, 아트·스프라이트, 대사·콘텐츠를 수정하거나 리뷰할 때는 반드시 `skills/kill-game-slop/SKILL.md`를 먼저 읽고 작업 범위에 맞는 참조 문서만 선택적으로 열어 적용하세요:
- UI/HUD·문구·오버레이 점검: `skills/kill-game-slop/references/presentation-checks.md`
- 이동·전투·인터럽트·전환 정합성: `skills/kill-game-slop/references/gameplay-coherence.md`
- 아트·캐릭터·대사 일관성: `skills/kill-game-slop/references/art-content-coherence.md`
- 전체 게임 범위 리뷰: `skills/kill-game-slop/references/whole-game-review.md`

## 반드시 보존할 프로젝트 정체성
1. **원본 팬게임 에셋 보존**: `remilia`, `lion`, `cub`의 원본 초상화/전투 스프라이트는 교체하거나 AI 재생성하지 않습니다.
2. **난이도 표기 체계**: `SCARLET ∞`, `STEP 1~3`, `GROOVE 1~3`, 레밀리아 단(`Rlpha`, `Reta`, `Ramma`, `Relta`, `Repsilon`) 체계를 유지합니다(`SC`, `Overjoy` 표기 금지).
3. **2레이어 필드 구조**: `$Ground`에는 연속 바닥 타일만 깔고, 오브젝트(`T`, `D`, `-`, `^`, `*`, `K`, `P`, `n`, `|`, `L`)는 `$Objects` 투명 스프라이트 레이어에 배치합니다. `rows` 충돌 데이터는 변경하지 않습니다.
4. **CanvasLayer 우선순위**: Title(0) < Atmosphere(5) < Battle UI(10) < Menu/Shop/SongSelect(20) < Settings(24) < Calibration/Audience(26) < ChannelLogin(28) < Audience HUD(29) < Dialogue(35) < Transition(100).
5. **변경 후 검증**: 수정 후 반드시 `python3 tools/verify_assets.py`를 실행해 에셋·채보·맵 무결성을 확인합니다.

## 이 앱
- 사용자 결정: 항상 `main`에서 작업하고 `main`에 바로 커밋·푸시합니다. 브랜치나 PR은 사용자가 요청할 때만 만듭니다.
- Godot 4.8 데스크톱 게임이라 BAZE 미리보기에는 화면이 나오지 않습니다. 사용자는 자기 컴퓨터의 Godot으로 실행합니다.
- 2026-12-23: 사용자가 Drive 압축 파일로 준 새 버전을 반영했고, 새 설정(오디오 출력, 버퍼, 시각 오프셋, 4K 키 배치)이 전투에 적용되도록 `bin/`의 엔진 4종을 다시 빌드했습니다.
- `src/`를 고치면 `bin/`의 Windows·Linux 디버그/릴리스 4개를 모두 다시 빌드해야 합니다. `tests/battle_options.tscn`이 예전 빌드를 잡아냅니다.
- 에셋 검사(`verify_assets.py`)는 스크립트 문법 오류를 잡지 못합니다. 코드를 고친 뒤에는 README의 Godot 테스트도 실행합니다.
- 시각 오프셋은 +면 노트가 늦게 보입니다. 롱노트 끝 판정은 FAST/SLOW에 넣지 않습니다.
- `방어 1회`는 원라이프 옵션의 MISS도 한 번 막습니다.
- 설치된 2D 플러그인(`Lit`, `Dialogue Manager`, `Controller Icons`, `Liquid2D`, `ScalableVectorShape2D`)은 `PluginBridge`를 통해 자동 연동되며, 플러그인이 없으면 기본 기능(`scenes/fx/` 자체 셰이더, `ScreenFx` CRT 레이어 110, 텍스트 안내)으로 폴백합니다. 3D 전용 플러그인(`Vertex Studio`, `LensEffects`)은 배포 내보내기에서 제외합니다.
- 화면 효과는 화면을 읽는 횟수가 곧 부담입니다. 전투에도 켜지므로 셰이더를 무겁게 만들지 않습니다.
- 안내 문구에 D F J K를 직접 쓰지 않습니다. `GameState.active_4k_key_names()`를 쓰고, 대사 속에서는 `GameState.key_text()`로 괄호를 붙입니다.
- 사용자 결정: 필드 캐릭터 39명과 주인공 동작은 세밀한 고급 픽셀아트(커밋 `ffbe40b`의 그림)를 씁니다. 눈·코가 몇 칸뿐인 단순한 도트로 바꾸지 않습니다. `tools/pixelize_sprites.py`는 이 그림의 색을 줄이므로 `assets/sprites`에 다시 돌리지 않습니다.
- 인물·표지판·문 밑 바닥 그림은 `field.gd`가 주변에 맞춰 고릅니다. 이동 판정용 `rows`는 그대로입니다.
- 방향키는 나중에 누른 쪽이 우선이고, 막히면 함께 누른 옆 방향으로 갑니다. `tests/field_input.tscn`이 확인합니다.
- 타격감은 판정선 이펙트, 적 반동, HP 잔상, 마지막 일격으로 냅니다. 노트를 읽기 어려워지므로 레인은 흔들지 않습니다. 화면 효과 `끄기`면 번쩍임과 흔들림도 뺍니다.
- 전투 타격음(`hit_*.wav`)은 FMOD로 냅니다. 가져오기 설정의 압축을 끈 상태(`compress/mode=0`)로 둬야 합니다.
- 사용자 결정: 토너먼트 장소 이름은 `트기장`입니다. 오타가 아니므로 `투기장`으로 고치지 않습니다.
- 사용자 결정: 보스를 이기면 지역 입구로 자동 귀환하지 않고, 그 방에 남아 보스 바로 옆에 열린 래더 게이트로 이동합니다(보스 방 9곳과 왕좌). 보상까지 받은 뒤 게이트가 열릴 때 자동 저장합니다.
- 마을의 수습생·사돌이 전투만 이긴 뒤 광장 게이트 앞으로 돌아가 저장합니다(`return_after_win`). `tests/boss_gate.tscn`이 게이트를 확인합니다.
- 프롤로그는 SSOMbo의 `Over Me` 원곡(160 BPM)과 새 `SCARLET ∞` 채보를 사용하며 강제 패배 규칙은 그대로입니다. 최종전은 원곡 보컬·리프를 재편곡한 200 BPM `RE; OVER ME`와 새 `Repsilon` 채보(롱노트 없음)를 사용합니다. 두 채보는 해당 음원의 타격 시점에 맞춘 전용 악보로 생성합니다.
- 2026-12-29: 보스 6명의 기본·흥분 그림과 대화 얼굴 26장은 모두 사용자가 PixAI로 만든 그림입니다. `tools/import_pixai_npc.py`가 도트 한 칸을 1픽셀로 옮기고, 세로 그림은 `CROP`으로 자르고, 필드 캐릭터와 다른 색은 `recolor`에서 맞춥니다(얼굴 최대 174, 전투 최대 256). 이 그림을 64·128로 줄이거나 다시 도트화하지 않습니다. 그림 변경 후 `tools/build_atlases.py`로 해당 아틀라스를 다시 만듭니다.
- 바형 노트 스킨(단색 막대, 끝이 뾰족한 롱노트, 검은 레인, 빛나는 판정선)은 osu!mania `R Skin` 규격을 따릅니다. 같은 값이 `src/rhythm_playfield.cpp`(전투)와 `data/skins.gd`(설정·상점·튜토리얼 미리보기)에 있으니 함께 고칩니다.
