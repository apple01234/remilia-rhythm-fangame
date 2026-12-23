# Godot MCP Toolkit & 설치 플러그인 설정 가이드

## 1. Godot MCP Toolkit 연결 방법 (`@npgamedev/godot-mcp-server`)

Godot MCP Toolkit은 보안상 로컬 PC의 `127.0.0.1`에만 바인딩되므로, **로컬 PC에서 실행되는 MCP 클라이언트**(Gemini CLI, Cursor, VS Code, Claude Code 등)로 연결해야 합니다.

1. Godot 4 에디터에서 **Asset Store → Godot MCP Toolkit (v1.1.2)** 설치 후 **프로젝트 설정 → 플러그인**에서 활성화합니다.
2. 에디터 하단/우측 **MCP Toolkit 독(Dock)**의 Setup Wizard를 실행하거나, 프로젝트 루트의 `.mcp.json`을 그대로 사용합니다.
   - Node.js 22+가 설치되어 있으면 `npx -y @npgamedev/godot-mcp-server@1.1.2`가 자동으로 브리지를 실행합니다.
3. 프로젝트 폴더에서 로컬 MCP 클라이언트(예: `gemini` CLI, Cursor, Claude Code)를 열면 에디터 씬 편집, 타일맵 페인팅, 브레이크포인트 디버깅, 자동 플레이테스트를 바로 수행할 수 있습니다.
4. Godot 4.7에서 빌드 익스포트 시 `export_presets.cfg`의 `exclude_filter`에 `res://addons/godot_mcp_toolkit/*`를 추가하면 배포 빌드에 MCP 클래스 이름이 남지 않습니다.

## 2. 프로젝트에 자동 연동된 Godot 플러그인 (`PluginBridge`)

`autoload/plugin_bridge.gd`가 설치된 플러그인을 런타임에 자동 감지해 연동하며, 비활성화된 플러그인이 있어도 오류 없이 기본 엔진 기능으로 폴백합니다.

- **Phantom Camera (`PhantomCamera2D` / `PhantomCameraHost`)**
  - 필드 카메라에 `PhantomCameraHost` + 메인 추적용 `PhantomCamera2D` + 대화/보스 포커스용 `PhantomCamera2D`를 자동 구성합니다.
  - NPC와 대화하거나 보스방에 진입할 때 카메라가 부드럽게 포커스·줌인되고, 대화가 끝나면 자연스럽게 플레이어 추적으로 복귀합니다.
  - `field.shake()` 호출 시 `PhantomCamera2D.emit_noise()`로 진동을 전달합니다.
- **Lit 2D Lighting & Post-Processing (`LitPostProcess`)**
  - 필드 맵별 분위기(보스방/성: Bloom + Halation + Vignette, 광산/동굴: Bloom + FilmGrain, 고속도로: Bloom + Aberration 등)에 맞춰 포스트 프로세스 스택을 자동 적용합니다.
  - 리듬 배틀에서는 콤보·RUSH 레벨에 따라 Bloom이 은은하게 올라가고, 미스 피격 시 짧은 Chromatic Aberration(저체력 시 미세 Glitch) 임팩트를 줍니다.
  - **리듬게임 설정 → 포스트 이펙트 (Lit)**에서 `표준` / `아케이드 CRT` / `끄기`를 전환할 수 있습니다.
- **Dialogue Manager (`DialogueManager`)**
  - 기존 40개 맵의 `Dialogue.show_lines()` / `Dialogue.choose()`는 그대로 유지하면서, `.dialogue` 리소스 파일을 게임 전용 픽셀아트 대화창(HD 초상화·사돌이 2종 표정·UI 레이어 우선순위·카메라 포커스 포함)으로 재생하는 `Dialogue.play_resource("res://data/dialogues/luna_backstage.dialogue", "start")`를 지원합니다.

## 3. `Cannot get class '...'` 에러가 대량으로 뜰 때 해결법

에셋 스토어에서 여러 플러그인을 한꺼번에 설치하면 `.godot/` 임포트 캐시가 꼬여 프로젝트 전체의 `class_name`을 못 찾는 현상이 생깁니다.

1. Godot 에디터를 완전히 종료합니다.
2. 프로젝트 폴더 안의 숨김 폴더 **`.godot/`** 를 삭제합니다. (소스 코드는 안전하며 캐시만 삭제됩니다.)
3. Godot 에디터를 다시 열고 전체 리소스 임포트가 끝날 때까지 10~20초 기다립니다.
4. **프로젝트 설정 → 플러그인**에서 이 2D 게임에 필요한 플러그인만 켜고, 3D 전용 플러그인은 끄는 것을 권장합니다:
   - **권장 활성화**: `Godot MCP Toolkit`, `Phantom Camera`, `Lit`, `Dialogue Manager`
   - **비활성화 권장 (3D/충돌 원인)**: `VoxelStudio (VSPro)`, `LensFlareEffect` (`Panel/SubViewport` 에러 유발), `SmartShape2D (rmsmartshape)` (미사용 시 꺼두면 임포트 경고 제거)
