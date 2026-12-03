# 레엄령: SCARLET LADDER (가제)

리듬게임 스트리머 **레밀리아(REMILIA)** 의 비공식 팬게임입니다. Godot 4로 만드는 알만툴 스타일 탑다운 RPG이고, 전투는 리듬게임입니다. 리듬 부분(채보 파서, 판정)은 C++ GDExtension, 곡 오디오와 키음 재생은 FMOD Core이고, 필드와 대화는 GDScript입니다.

> 비영리 팬 창작물입니다. REMILIA 본인, NEOWIZ(DJMAX), V-ARCHIVE와 관계가 없습니다.

## 문서

| 문서 | 내용 |
|---|---|
| [docs/GAME_DESIGN.md](docs/GAME_DESIGN.md) | 장르 추천, 핵심 게임플레이, 모드, 개발 로드맵 |
| [docs/SUNO_PROMPTS.md](docs/SUNO_PROMPTS.md) | 수록곡 목록과 Suno AI 프롬프트 |
| [docs/V_ARCHIVE_API.md](docs/V_ARCHIVE_API.md) | V-ARCHIVE Open API 정리와 게임 연동 설계 |

## 실행 방법

1. [Godot 4.7.2](https://godotengine.org/download) (표준 버전, .NET 아님)를 설치합니다.
2. Godot 프로젝트 매니저에서 `가져오기` → 이 폴더의 `project.godot`를 선택합니다.
3. F5로 실행합니다. 시작 씬은 `scenes/field/town.tscn`(사돌 마을)입니다.

Windows(x86_64)와 Linux(x86_64)용 디버그 빌드와 FMOD 런타임(`fmod.dll`, `libfmod.so.15`)은 `bin/`에 들어 있어서 C++ 빌드 없이 바로 실행됩니다. C++ 코드(`src/`)를 고쳤을 때만 아래처럼 다시 빌드합니다.

## C++ 빌드

필요한 것: Python 3, `pip install scons`, C++ 컴파일러 (Windows는 Visual Studio 2022 또는 MinGW-w64, Linux는 GCC).

```sh
git submodule update --init          # extern/godot-cpp
scons target=template_debug          # 에디터와 디버그 실행용
scons target=template_release        # 배포용 (아직 bin/에 없음)
```

- Linux에서 Windows용 DLL 만들기: `scons platform=windows use_mingw=yes target=template_debug`
- 결과물은 `bin/librhythm_core.<플랫폼>.<타깃>.x86_64.(dll|so)`이고, `rhythm_core.gdextension`이 이 파일을 불러옵니다.
- FMOD Engine 2.04.00의 헤더와 x64 라이브러리는 `extern/fmod/`에 있고, 빌드할 때 런타임이 `bin/`으로 복사됩니다. FMOD 버전을 올릴 때는 [fmod.com/download](https://www.fmod.com/download)에서 FMOD Engine(Windows, Linux)을 받아 `api/core/inc`는 `extern/fmod/inc`로, `api/core/lib/x64/fmod.dll, fmod_vc.lib`는 `extern/fmod/lib/windows`로, `api/core/lib/x86_64/libfmod.so.<버전>`은 `extern/fmod/lib/linux`로 바꿔 넣고 `SConstruct`와 `rhythm_core.gdextension`의 파일 이름을 맞춥니다.
- 빌드 뒤 Godot 에디터를 다시 열면 바뀐 코드가 반영됩니다.

## 조작

| 키 | 필드 | 전투 |
|---|---|---|
| 방향키 | 한 칸씩 이동 | - |
| Z / 스페이스 / 엔터 | 조사, 대화 넘기기 | 결과 화면 넘기기 |
| X / Esc | 취소 | - |

전투 키는 채보의 레인 수에 따라 바뀝니다. 키 위치는 물리 키 기준이라 한/영 상태와 상관없습니다.

| 레인 | 키 |
|---|---|
| 4 | D F J K |
| 5 | D F Space J K |
| 6 | S D F J K L |
| 7 | S D F Space J K L |
| 8 (7키 + 스크래치) | Shift S D F Space J K L |
| 9 (PMS) | A S D F Space J K L ; |
| 10 | A S D F V N J K L ; |

- 마을 동쪽 길의 `광산 수습생`(머리 위 `!`)에게 부딪히면 전투가 시작됩니다.
- 마을의 `자유곡 단말기`를 조사하면 곡 선택 화면이 열리고, 고른 채보로 연습 전투를 합니다 (MISS로 지지 않음).

## 채보

지원 형식:

| 형식 | 확장자 | 지원 범위 |
|---|---|---|
| osu!mania | `.osz`, `.osu` | Mode 3만. 키 수 = `CircleSize`. 일반 노트, 롱노트. 곡은 `AudioFilename` |
| BMS | `.bms`, `.bme`, `.bml`, `.pms` | 1P 5/7키 + 스크래치, PMS 9키. BPM 변경(03, 08), STOP(09), 마디 길이(02), 롱노트(`#LNTYPE 1`의 5x 채널, `#LNOBJ`), `#RANDOM`/`#IF`, BGM 채널(01) |

**키음**: FMOD Core로 재생합니다. 곡을 시작할 때 모든 키음을 PCM 샘플로 메모리에 올려 두고, 키를 누르면 그 레인의 다음 노트 소리를 바로 재생합니다. BGM 채널과 osu! 곡 오디오는 FMOD DSP 클럭에 샘플 단위로 예약합니다. 키음 파일은 `.wav`, `.ogg`, `.mp3`, `.flac`를 지원하고(FLAC은 FMOD 기능이지만 아직 실제 파일로 확인하지 않음), 파일 이름의 대소문자와 확장자(.wav ↔ .ogg)가 달라도 찾습니다.

곡을 넣는 곳:

- **내장 곡**: `songs/` 아래에 `.osz` 파일이나 BMS 폴더를 넣습니다. 3단계 하위 폴더까지 찾습니다.
- **플레이어 곡**: `user://songs` (Windows에서는 `%APPDATA%\Godot\app_userdata\<프로젝트 이름>\songs`). 정확한 경로는 곡 선택 화면 아래에 나옵니다.
- 적 심볼(`enemy_symbol.gd`)은 인스펙터에서 `chart_path`와 osz 안의 `.osu` 이름(`chart_entry`)을 지정합니다.

테스트용 채보: `songs/test_metronome.osz` (4키, 120BPM), `songs/test_bms/test_8k.bme` (7키 + 스크래치, BPM 변경, STOP, 롱노트, 키음).

## 레이턴시

- 판정과 입력 처리는 C++의 `_input`에서 바로 합니다. 노트 시간은 키를 누른 순간의 오디오 시계로 잽니다.
- 곡 시간은 FMOD DSP 클럭(키음 예약과 같은 시계)에서 계산하고, 블록 사이는 실제 시간으로 메웁니다.
- FMOD DSP 버퍼는 256 샘플 × 4개(48kHz에서 약 21ms)이고, 이 버퍼 길이만큼을 출력 지연으로 보고 뺍니다. 실제 기기 지연은 이 값과 다를 수 있어서 싱크 보정(`offset_ms`)으로 맞춥니다. 소리가 끊기면 `src/fmod_keysounds.cpp`의 `DSP_BUFFER_LENGTH`를 512로 올립니다.
- 오디오 장치가 없으면 FMOD는 소리 없이 시계만 돌립니다 (경고 출력).
- 전투 중에는 VSync를 끄고, 필드로 돌아갈 때 원래대로 돌립니다.
- 판정 범위: PERFECT ±40ms, GREAT ±80ms, GOOD ±120ms. 롱노트는 끝나기 120ms 전보다 일찍 떼면 MISS입니다.

## 알려진 한계

- BMS 제목과 키음 파일 이름이 Shift-JIS나 EUC-KR이면 ASCII가 아닌 글자는 `?`로 나옵니다. 파일 이름이 ASCII가 아니면 키음을 못 찾을 수 있습니다.
- BMS DP(14키), BGA(영상, 이미지), osu! 표준/태고/캐치 모드는 지원하지 않습니다.
- 내보내기(Export)할 때 `songs/`의 `.osz`, `.bms`, `.bme`, `.bml`, `.pms`는 Godot 리소스가 아니라서 자동으로 들어가지 않습니다. 내보내기 설정의 `리소스 → 리소스가 아닌 파일 포함`에 `*.osz, *.bms, *.bme, *.bml, *.pms, *.osu`를 넣습니다.
- 배포용(release) 빌드와 Web 빌드는 아직 만들지 않았습니다. FMOD 라이브러리는 Windows x64, Linux x86_64용만 넣었습니다.

## FMOD 라이선스

FMOD Engine은 [FMOD EULA](extern/fmod/LICENSE.TXT)에 따라 비상업용으로 무료로 씁니다.

- 게임 안에 "FMOD"와 "Firelight Technologies Pty Ltd."가 들어간 크레딧이 있어야 합니다. 지금은 전투 화면 오른쪽 아래에 표시합니다.
- 비상업 조건에는 어떤 형태의 수익화, 후원, 홍보도 없어야 한다는 내용이 있습니다. 후원이나 판매가 생기면 상업용 조건(프로젝트 등록 등)을 확인해야 합니다.
- SDK 파일(헤더, `.lib`)은 런타임(`.dll`, `.so`)과 달리 재배포할 수 없습니다. 저장소를 공개로 바꾸기 전에 `extern/fmod/inc`와 `fmod_vc.lib`를 빼야 합니다.

## 폴더 구조

```
autoload/              게임 전체에서 쓰는 싱글톤
  game_state.gd        플래그(알만툴의 스위치), 싱크 보정값
  game.gd              필드 <-> 전투 화면 전환
  dialogue.tscn        대화창
  transition.gd        페이드
scenes/field/          필드 (맵, 플레이어, NPC, 적 심볼, 자유곡 단말기)
scenes/battle/         리듬 전투 (HP, 콤보, 결과 화면)
scenes/song_select/    곡 선택 화면
src/                   C++ 리듬 코어
  rhythm_chart.*       osu!/BMS 채보 파서
  fmod_keysounds.*     FMOD로 곡 오디오와 키음 재생, 곡 시계
  rhythm_playfield.*   판정, 입력, 노트 그리기 (Node2D)
bin/                   빌드된 GDExtension
extern/godot-cpp/      godot-cpp (서브모듈)
extern/fmod/           FMOD Engine 2.04.00 헤더와 라이브러리
songs/                 내장 곡과 채보
assets/                폰트, 임시 타일
```

## 맵 만들기

- 맵은 `TileMapLayer`(Ground)에 타일을 칠해서 만듭니다. 지금 타일은 임시 색 블록입니다 (`assets/placeholder/`).
- 타일셋의 커스텀 데이터 `solid`가 켜진 타일은 지나갈 수 없습니다.
- NPC는 `Actors` 아래에 Node2D를 만들고 `npc.gd`를 붙인 뒤, 인스펙터에서 이름, 색, 대사를 입력합니다. 위치는 칸 가운데(48의 배수 + 24)에 둡니다.
- 적은 `enemy_symbol.gd`를 붙이고 채보 경로, HP, 공격력, 플래그 ID를 입력합니다. HP를 0으로 두면 채보에 맞춰 자동으로 정합니다.

## 기술 스택

- 엔진: Godot 4.7.2 (Compatibility 렌더러)
- 리듬 코어: C++17, [godot-cpp](https://github.com/godotengine/godot-cpp) (GDExtension)
- 오디오: [FMOD Core API](https://www.fmod.com) 2.04.00 (C API)
- 필드, 대화: GDScript
- 폰트: [갈무리](https://github.com/quiple/galmuri) (SIL OFL 1.1, `assets/fonts/Galmuri-OFL.txt`)
- 음악: Suno AI (대부분 Instrumental)
- 외부 데이터: [V-ARCHIVE Open API](https://v-archive.net/info/manual/api) (읽기 전용)
- 빌드 대상: Windows (Web은 보류)
