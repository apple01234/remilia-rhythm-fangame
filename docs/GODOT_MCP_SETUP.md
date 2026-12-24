# Godot 4.8 MCP Toolkit & 설치 플러그인 설정 가이드

## 1. Godot MCP Toolkit 연결 방법 (`@npgamedev/godot-mcp-server`)

Godot MCP Toolkit은 로컬 PC의 `127.0.0.1` WebSocket(기본 포트 `6550–6560`)에 바인딩되므로, 로컬 MCP 클라이언트(Antigravity, Gemini CLI, Claude Code, Cursor 등)로 연결합니다.

1. Godot 4.8 에디터에서 **Asset Store → Godot MCP Toolkit (v1.1.2)** 설치 후 **프로젝트 설정 → 플러그인**에서 활성화합니다.
   - 활성화되면 출력 창에 `[MCPServer] listening on 127.0.0.1:6550`이 표시됩니다.
2. 프로젝트 루트의 `.mcp.json`은 Windows 기준으로 `cmd /c npx -y @npgamedev/godot-mcp-server@1.1.2` (`GODOT_MCP_CONFIG_VERSION=1`, `npm_config_prefer_offline=true`)를 사용합니다.
   - Antigravity 전역 설정(`~/.gemini/antigravity/mcp_config.json`)에도 `godot-mcp-toolkit` 항목(`GODOT_MCP_PROJECT_PATH` 포함)을 추가한 뒤 **추가 옵션(...) → MCP Servers**에서 새로고침하면 에디터 도구가 바로 연결됩니다.
3. 헤드리스 자동 테스트 실행 시에는 런타임 MCP 포트 충돌을 피하기 위해 환경 변수 `GODOT_MCP_RUNTIME=0`을 설정합니다.
4. `export_presets.cfg`의 `exclude_filter`에 `addons/godot_mcp_toolkit/*` 및 3D 전용 애드온(`addons/vertex_studio/*`, `addons/lens_effects/*`, `addons/rmsmartshape/*`)을 제외해 배포 빌드를 깨끗하게 유지합니다.

## 2. 프로젝트에 자동 연동된 Godot 4.8 플러그인 (`PluginBridge`)

`autoload/plugin_bridge.gd`가 설치된 플러그인을 런타임에 자동 감지해 연동하며, 비활성화된 플러그인이 있어도 오류 없이 기본 엔진 기능으로 폴백합니다.

- **Lit 2D Lighting & Post-Processing (`LitCanvasModulate` / `LitPointLight2D` / `LitPostProcess`)**
  - 40개 필드 맵 전체에 지역별 2D 동적 조명(어두운 광산·동굴·성·옥좌의 플레이어 가시광, 가로등 `L`, 수정 `*`, 래더 게이트, 단말기, 차량 전조등, 보스 스포트라이트)을 자동 배치합니다.
  - `LitPostProcess`는 `CanvasLayer` 우선순위(`layer = 6`, 분위기 5 위 / 전투 UI 10 아래)를 지켜 HUD 글자가 번지지 않도록 구성되며, Bloom·Halation·ColorGrade·Vignette(`strength`)·Aberration·Glitch·FilmGrain·LightLeaks를 연동합니다.
  - **리듬게임 설정 → 화면 효과**에서 `끄기`로 바꾸면 2D 조명·포스트 이펙트·파동 효과가 즉시 해제됩니다.
- **Controller Icons (`ControllerIcons` / `ControllerIconTexture`)**
  - 타이틀, 메뉴, 설정, 룰렛 상점, 곡 선택, V-ARCHIVE, 싱크 보정(현재 4K 키 배치 연동), 전투 HUD/일시정지, 대화창 다음 화살표, 필드 상호작용 대상 위 플로팅 배지에 키보드/패드 자동 전환 아이콘을 표시합니다.
- **Dialogue Manager (`DialogueManager`)**
  - 기존 40개 맵의 `Dialogue.show_lines()` / `Dialogue.choose()`를 유지하면서, `.dialogue` 리소스를 픽셀아트 대화창(`Dialogue.play_resource()`)으로 재생합니다. 전 캐릭터 초상화 매핑, `{player}`/`{keys}` 치환, 조건부 선택지(`is_allowed`), 대화 중 필드 카메라 포커스를 지원합니다.
  - 사돌 마을의 **루나** NPC에서 `data/dialogues/luna_backstage.dialogue` 분기 대화를 바로 체험할 수 있습니다.
- **Physical Liquids 2D (`Liquid2D`)**
  - 마을 연못과 은빛 호수(`~` 타일) 위에 충돌 없는 2D 물리 수면 파동을 얹고, 플레이어가 물가나 다리를 걸을 때 잔물결을 일으킵니다.
  - 리듬 전투의 RUSH 게이지 탱크에 반응형 에너지 수면을 적용해 PERFECT 타격과 RUSH 상승 시 파동이 튑니다.
- **Scalable Vector Shapes 2D (`ScalableVectorShape2D`)**
  - 타이틀 화면의 진홍/금색 곡선 엠블럼과 필드 래더 게이트(`portal`)의 맥동 벡터 링을 렌더링합니다.
- **Phantom Camera (`PhantomCamera2D` / `PhantomCameraHost`)**
  - 별도 설치 시 필드 카메라 추적·대화 줌 포커스·진동에 자동 연동되며, 미설치 시 `Camera2D` 트윈 폴백으로 동일하게 동작합니다.

## 3. 3D/미사용 애드온 참고 및 캐시 복구

- `Vertex Studio (vertex_studio)`는 3D 메시 버텍스 페인팅 전용, `LensEffects (lens_effects)`는 3D Forward+/Mobile CompositorEffect 전용이라 2D GL Compatibility 프로젝트 런타임에는 적용되지 않으며 내보내기에서 제외됩니다.
- 에셋 스토어에서 플러그인을 대량 설치한 뒤 `Cannot get class '...'` 오류가 뜰 경우:
  1. Godot 에디터를 종료하고 숨김 폴더 **`.godot/`** 를 삭제합니다.
  2. 에디터를 다시 열어 리소스 재임포트가 끝날 때까지 기다립니다.
