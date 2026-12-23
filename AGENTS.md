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
2. **난이도 표기 체계**: `OVER ∞`, `BEAT 1~5`, `PEAK 1~5`, `ENCORE` 체계를 유지합니다(`SC`, `Overjoy` 표기 금지).
3. **2레이어 필드 구조**: `$Ground`에는 연속 바닥 타일만 깔고, 오브젝트(`T`, `^`, `*`, `K`, `P`, `n`, `|`, `L`)는 `$Objects` 투명 스프라이트 레이어에 배치합니다. `rows` 충돌 데이터는 변경하지 않습니다.
4. **CanvasLayer 우선순위**: Title(0) < Atmosphere(5) < Battle UI(10) < Menu/Shop/SongSelect(20) < Settings(24) < Calibration/Audience(26) < ChannelLogin(28) < Audience HUD(29) < Dialogue(35) < Transition(100).
5. **변경 후 검증**: 수정 후 반드시 `python3 tools/verify_assets.py`를 실행해 에셋·채보·맵 무결성을 확인합니다.
