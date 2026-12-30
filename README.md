# Show to the Remilia

리듬게임 스트리머 **레밀리아(REMILIA)** 의 비공식 팬게임입니다. Godot 4로 만든 알만툴 스타일 탑다운 RPG이고, 전투는 4키 리듬게임입니다. 타이틀부터 엔딩까지 40개 맵과 스토리 전투 12판이 있습니다. 리듬 부분(채보 파서, 판정)은 C++ GDExtension, 곡 오디오와 키음 재생은 FMOD Core이고, 필드와 대화는 GDScript입니다.

> 비영리 팬 창작물입니다. REMILIA 본인, NEOWIZ(DJMAX), V-ARCHIVE와 관계가 없습니다.

**개인용 빌드**입니다. 사용자 제공 음원과 공유 대화의 Gemini 생성 자료를 포함합니다. 공개 배포 전 음원과 이미지 사용 권한을 따로 확인하세요.

## 최종 게임플레이 트레일러

[![Show to the Remilia — 최종 게임플레이 트레일러 보기](docs/media/show-to-the-remilia-final-cover.png)](docs/media/show-to-the-remilia-final-trailer.mp4?raw=1)

[최종 트레일러 보기](docs/media/show-to-the-remilia-final-trailer.mp4?raw=1) · 약 58초 · 1920×1080 · 60fps

Godot 4.8-stable 엔진에서 실제 플레이 화면(타이틀, 프롤로그, 투명 오브젝트를 적용한 사돌 마을, 치지직 리허설 배틀 `Showtime`, 고속도로·호수·설원·동굴, 스킨 상점, 낚시·코인 대시 미니게임, 최종전 `RE; OVER ME`)을 직접 캡처하고 원본 음원 및 효과음과 동기화해 제작했습니다.

[Encore 트레일러 보기 (60초)](docs/media/show-to-the-remilia-encore.mp4?raw=1) · [기존 게임플레이 트레일러 보기 (약 42초)](docs/media/show-to-the-remilia-trailer.mp4?raw=1)

## 치지직 시청자 참여

최적화를 위해 채팅 연동은 제거하고 **후원 이벤트만 구독**하여 후원 금액별 전투 패널티를 적용합니다. 타이틀에서 **시청자 참여 → 리허설 시작**을 선택하면 로그인 없이 시험할 수 있습니다(`F1` 1천원 / `F2` 5천원 / `F3` 1만원 / `F4` 3만원 / `F6` 5만원, `F9` 종료). 실시간 후원을 연동하려면 방송자 본인의 앱에 **후원 조회** 권한을 등록하고 **치지직 후원 연결**에서 앱 정보를 입력해 승인하세요. 입력한 시크릿은 파일에 저장하지 않습니다. 수익화 전 음원과 FMOD 이용 조건을 확인하세요. 상세 표는 [docs/CHZZK.md](docs/CHZZK.md)를 참고하세요.

## 문서

| 문서 | 내용 |
|---|---|
| [docs/CHZZK.md](docs/CHZZK.md) | 치지직 연결, 채팅 투표, 후원 알림, 리허설 |
| [docs/GAME_DESIGN.md](docs/GAME_DESIGN.md) | 스토리, 지역과 맵, 전투 12판, 옵션, 진행 흐름 |
| [docs/PIXAI_PROMPTS.md](docs/PIXAI_PROMPTS.md) | 고화질 일러스트용 PixAI 프롬프트 및 무료 오픈소스 도트 도구 가이드 |
| [docs/SUNO_PROMPTS.md](docs/SUNO_PROMPTS.md) | 초기 작곡 기획안 |
| [docs/V_ARCHIVE_API.md](docs/V_ARCHIVE_API.md) | V-ARCHIVE Open API 정리와 게임 연동 설계 |

## 실행 방법

1. [Godot 4.8](https://godotengine.org/download) (표준 버전, .NET 아님)를 설치합니다.
2. Godot 프로젝트 매니저에서 `가져오기` → 이 폴더의 `project.godot`를 선택합니다.
3. F5로 실행합니다. 시작 씬은 `scenes/title/title.tscn`(타이틀)입니다.

Windows(x86_64)와 Linux(x86_64)용 디버그/릴리스 빌드와 FMOD 런타임(`fmod.dll`, `libfmod.so.15`)은 `bin/`에 들어 있어서 C++ 빌드 없이 바로 실행됩니다. C++ 코드(`src/`)를 고쳤을 때만 아래처럼 다시 빌드합니다.

소스 ZIP에는 실행용 라이브러리를 넣었습니다. C++를 다시 컴파일할 때만 Godot C++ 바인딩(커밋 `27d9dd23c83871e0619fca5dc2cddfbfd69e926a`)과 FMOD 2.04.00 개발용 헤더 및 링크 라이브러리를 별도로 준비해야 합니다. 아래 서브모듈 명령은 Git 체크아웃 기준입니다.

## C++ 빌드

필요한 것: Python 3, `pip install scons`, C++ 컴파일러 (Windows는 Visual Studio 2022 또는 MinGW-w64, Linux는 GCC).

```sh
git submodule update --init          # extern/godot-cpp
scons target=template_debug          # 에디터와 디버그 실행용
scons target=template_release        # 배포용
```

- Linux에서 Windows용 DLL 만들기: `scons platform=windows use_mingw=yes target=template_debug`
- 결과물은 `bin/librhythm_core.<플랫폼>.<타깃>.x86_64.(dll|so)`이고, `rhythm_core.gdextension`이 이 파일을 불러옵니다.
- FMOD Engine 2.04.00의 헤더와 x64 라이브러리는 `extern/fmod/`에 있고, 빌드할 때 런타임이 `bin/`으로 복사됩니다. FMOD 버전을 올릴 때는 [fmod.com/download](https://www.fmod.com/download)에서 FMOD Engine(Windows, Linux)을 받아 `api/core/inc`는 `extern/fmod/inc`로, `api/core/lib/x64/fmod.dll, fmod_vc.lib`는 `extern/fmod/lib/windows`로, `api/core/lib/x86_64/libfmod.so.<버전>`은 `extern/fmod/lib/linux`로 바꿔 넣고 `SConstruct`와 `rhythm_core.gdextension`의 파일 이름을 맞춥니다.
- 빌드 뒤 Godot 에디터를 다시 열면 바뀐 코드가 반영됩니다.

## 조작

| 키 | 필드 | 전투 |
|---|---|---|
| 방향키 | 한 칸씩 이동 (여러 개 누르면 나중에 누른 쪽, `Shift` 누른 채 대시) | - |
| Z / 스페이스 / 엔터 | 조사, 대화 넘기기 | 결과 화면 넘기기 |
| X / Esc | 메뉴 열기, 취소 | Esc: 일시정지, 계속하기 |
| F5 | - | 처음부터 다시 |
| 1 / 2 | - | 배속 낮추기 / 올리기 (0.1 단위 1칸씩) |

- 필드에서 나중에 누른 방향이 벽이면 함께 누르고 있는 방향으로 계속 갑니다. 걷는 중에 짧게 누른 방향키와 Z는 0.18초 동안 기억했다가 도착하자마자 실행합니다.
- 패배 결과에서 `F5`로 바로 재도전할 수 있습니다. `Z`를 누르면 직접 재도전, 이번 곡만 AUTO, 전투 끝내기 중에서 고릅니다. 이번 곡만 AUTO를 선택해도 다음 전투는 원래 설정대로 시작합니다.
- 사돌 마을 연못 오른쪽 방송 게시판에서 Z를 누르면 레밀리아가 사돌단의 글을 읽어 줍니다. 처음에는 두 편이 열리고 사돌이전, 빙결 DJ전, 편지 배달, 왕좌 클리어 후 한 편씩 추가됩니다.
- 방송 게시판의 **사돌단 신청곡**에서는 본편에서 이긴 12곡을 방송 전용 옵션으로 연주합니다. 직접 클리어하면 별 하나, 같은 판에 추가 목표까지 달성하면 별 하나를 더 받습니다. 새 별 하나당 40 P를 받고 결과창에서 계속하면 자동 저장됩니다. AUTO는 관람 전용이며 신청곡은 본편 기록과 별도로 관리합니다.
- 왕좌와 신청곡 6곡을 클리어하면 게시판 맨 아래에 **Over Me** 앵콜이 열립니다. MISS로 HP가 줄지 않고 목표 정확도는 50%입니다. 첫 직접 클리어 보상은 앵콜 녹음 테이프입니다. 프롤로그의 승패 규칙은 그대로입니다.
- 같은 게시판에서 방종 전 원라이프 챌린지에 도전할 수 있습니다. 클리어한 곡을 무작위로 한 번씩 연주하며 방어막 없이 MISS가 나거나 목표 정확도에 미달하면 종료됩니다. AUTO와 재시작은 사용할 수 없습니다.
- 사돌 마을 주크박스에서는 클리어한 곡을 다시 연주할 수 있습니다. 좌우 키로 자유 연주, 무실패 연습, 초반·중반·후반 연습을 고릅니다. 구간 경계를 넘는 롱노트는 시작한 구간에서 끝까지 연주합니다. 연습은 기록과 보상에서 제외됩니다.
- 왕좌 클리어 후 주크박스에서 보스 러시가 열립니다. 광산부터 왕좌까지 10연전이며 승리 시 남은 HP로 다음 전투를 시작합니다.
- 직접 연주한 최고 정확도와 메달(AUTO, CLEAR, S, FULL COMBO, PERFECT)은 각각 최고치를 저장합니다. AUTO는 최고 기록에 반영되지 않으며 주크박스에서는 포인트를 지급하지 않습니다.
- 일시정지하면 곡, 노트, 판정이 함께 멈추고, 계속하면 3초를 센 뒤 멈춘 자리에서 이어집니다. 다른 창으로 넘어가도 자동으로 멈춥니다. 롱노트 도중에 멈췄다면 세는 동안 그 키를 다시 누르고 있어야 합니다.

전투 키는 채보의 레인 수에 따라 바뀝니다. 키 위치는 물리 키 기준이라 한/영 상태와 상관없습니다.

| 레인 | 키 |
|---|---|
| 4 | D F J K (설정에서 A S ; ' · Z X . / 또는 **직접 설정**으로 원하는 4개 키 지정 가능) |
| 5 | D F Space J K |
| 6 | S D F J K L |
| 7 | S D F Space J K L |
| 8 (7키 + 스크래치) | Shift S D F Space J K L |
| 9 (PMS) | A S D F Space J K L ; |
| 10 | A S D F V N J K L ; |

- 메뉴(X)에서 상태(목표, 티어, 포인트), 옵션 장착, 아이템, 설정, 저장을 할 수 있습니다.
- 사돌 마을의 단말기: `자유곡`(곡 선택 후 연습 전투, MISS로 지지 않음), `싱크 보정`(분홍색, 아래 "싱크 보정" 참고), `V-ARCHIVE`(닉네임으로 4버튼 티어 조회).

## 게임 흐름

- 프롤로그에서 REMILIA에게 지고(강제 패배) 사돌이네 집에서 깨어납니다. 래더 티어를 올리며 9개 지역을 지나 스칼렛 성에서 REMILIA와 다시 겨룹니다.
- 리듬 전투는 스토리 12판입니다 (프롤로그 강제 패배 1판 + 이겨야 하는 11판). 난이도 표기는 `SCARLET ∞`, `STEP 1~3`, `GROOVE 1~3`, 레밀리아 단(`Rlpha`, `Reta`, `Ramma`, `Relta`, `Repsilon`)입니다.
- **마을별 스킨 상점**: 사돌 마을·황금 시장·백금 설원·스칼렛 성에서 캐릭터 도트 스킨 6종과 노트/레인 스킨 5종을 포인트(P)로 구매·장착할 수 있습니다.
- **탑다운 즐길거리**: 필드 `Shift` 대시, 사돌 마을·은빛 호수의 **물가 낚시**(`Liquid2D` 수면, 6종 어종 도감), 사돌 마을 광장 오락기의 **별똥별 코인 대시**(무적 대시 회피·수집 아케이드), 메뉴의 **수집 도감** 탭이 추가되었습니다.
- 판정 기준은 **DJMAX Respect V 노말** 판정(MAX 100% ±41.67ms, 20.83ms마다 10% 하락, BREAK > 208.33ms)입니다. 오디오 버퍼 크기는 `32 / 64 / 128 / 256 / 512`를 지원합니다.
- 지역 사이는 `래더 게이트`(진홍빛 포털)로 오갑니다. 전투를 이길 때마다 다음 지역이 열립니다 (`data/world.gd`의 `REGIONS`). 지역 보스를 이기면 보스 바로 옆에도 게이트가 열립니다. 다음 스토리 목적지가 목록에 있으면 `[목표]`가 붙은 지역이 먼저 선택됩니다.
- 전투 사이에는 바위 밀기, 레버, 얼음 미끄러지기, 수정 스위치, 룰렛 발판, 퀴즈, 물물교환, 징검다리 노래, 콤보 계단, 책장 뒤집기 같은 퍼즐과 이벤트가 있습니다. 지역마다 필수 퍼즐 맵이 하나씩 있습니다.
- 곁가지: 숨은 아기 사자 9마리 찾기(사돌이네 집에서 보상), 마을 우체부의 편지 4통 배달. 필드 메뉴의 수집 도감에서 다음 단서와 보상을 받을 곳을 확인할 수 있습니다.
- 전투 화면: 판정을 퍼센트로 보여 주고, 정확하게 칠수록 RUSH 단계(최대 x5)가 올라 피해가 늘어납니다. MISS면 x1로 돌아갑니다. 결과 화면에는 등급(S+~D), FULL COMBO, PERFECT PLAY와 판정별 개수가 표시됩니다. 롱노트 끝 판정은 정확도와 콤보에 포함되며 FAST/SLOW에는 넣지 않습니다.
- 예상 플레이 타임: 처음 하는 사람 기준 약 4~5시간 (추정, 직접 재 본 값은 아님).
- 룰렛 옵션 9개: 상자, 보상, 마을 미니게임(메트로놈 챌린지, 고수 찾기), 룰렛 상점에서 얻습니다. 직접 연주 시 위험 옵션을 끼면 포인트가 더 붙습니다. 랜덤과 미러를 함께 장착하면 랜덤만 적용됩니다.
- 엔딩 뒤 크레딧이 나오고, 저장하면 클리어 세이브로 이어할 수 있습니다.

## 채보

지원 형식:

| 형식 | 확장자 | 지원 범위 |
|---|---|---|
| osu!mania | `.osz`, `.osu` | Mode 3만. 키 수 = `CircleSize`. 일반 노트, 롱노트. 곡은 `AudioFilename` |
| BMS | `.bms`, `.bme`, `.bml`, `.pms` | 1P 5/7키 + 스크래치, PMS 9키. BPM 변경(03, 08), STOP(09), 마디 길이(02), 롱노트(`#LNTYPE 1`의 5x 채널, `#LNOBJ`), `#RANDOM`/`#IF`, BGM 채널(01) |

**키음**: FMOD Core로 재생합니다. 곡을 시작할 때 모든 키음을 PCM 샘플로 메모리에 올려 두고, 키를 누르면 그 레인의 다음 노트 소리를 바로 재생합니다. BGM 채널과 osu! 곡 오디오는 FMOD DSP 클럭에 샘플 단위로 예약합니다. 키음 파일은 `.wav`, `.ogg`, `.mp3`, `.flac`를 지원하고(FLAC은 FMOD 기능이지만 아직 실제 파일로 확인하지 않음), 파일 이름의 대소문자와 확장자(.wav ↔ .ogg)가 달라도 찾습니다.

곡을 넣는 곳:

- **내장 곡**: `songs/` 아래에 `.osz` 파일이나 BMS 폴더를 넣습니다. 3단계 하위 폴더까지 찾습니다.
- 타이틀에서 **자유 연주**를 선택하면 스토리 진행과 별개로 곡을 연습할 수 있습니다. 콤보, 판정, 키빔, FAST/SLOW 막대 표시를 설정에서 각각 조정할 수 있습니다.
- 선택 설치하는 개인 음원과 4키 채보는 로컬 `songs/extra/`에 두며 Git에는 포함하지 않습니다. 분석 도구와 생성 방법은 [자유 연주 안내](docs/FREE_PLAY.md)를 참고하세요.
- **플레이어 곡**: `user://songs` (Windows에서는 `%APPDATA%\Godot\app_userdata\<프로젝트 이름>\songs`). 정확한 경로는 곡 선택 화면 아래에 나옵니다.
- **스토리 곡**은 `songs/story/b01.osz`부터 `b12.osz`까지입니다. 게임 실행 시 별도 변환은 필요 없습니다. 체력과 포인트는 `data/battles.gd`, 곡과 난이도 정보는 `data/story_tracks.json`을 참조하세요.

### 채보 다시 만들기

Python 3.10 이상과 FFmpeg의 `ffmpeg`, `ffprobe`를 PATH에 설치한 뒤 프로젝트 루트에서 실행하세요. 현재 채보를 덮어쓰므로 직접 편집한 채보는 먼저 복사해 두세요.

```sh
python tools/build_all_charts.py
python tools/build_all_charts.py --only b12
```

- 별도 원본이 없으면 내장 OSZ의 `audio.ogg`를 그대로 재사용합니다. 시드는 전투 ID로 고정했습니다. 4키 패턴은 곡별 템포와 시작점에 맞춰 자동 생성합니다. 난이도는 설계 목표이며 공식 등급이나 사람의 클리어 실측값이 아닙니다.
- 새 음원을 쓸 때는 `raw_audio/b01.wav`, `raw_audio/b05.mp3`처럼 넣습니다. `Over Me - SSOMbo.wav`와 파일명에 Showtime이 포함된 음원도 인식합니다. 전체 빌드에서는 아래 표의 이름을 쓴 필드 음악도 OGG로 변환합니다. `b05`의 음원으로 사돌이 테마도 갱신합니다.
- 교체할 음원의 템포와 첫 박자 위치에 맞춰 JSON의 `bpm`과 `offset`(밀리초)을 수정하세요. 수록본은 공유된 생성곡 중 템포가 다른 곡의 속도를 목표 BPM에 맞춰 조정했습니다. b08에는 구간별 보정 `adjust_ms`가 있습니다. 각 항목은 밀리초 기준으로 [시작, 끝, 이동량]입니다. 새 음원으로 바꿀 때는 보정도 확인하세요.
- b01은 SSOMbo의 `Over Me` 원곡(160 BPM), b12는 같은 녹음의 보컬·리프를 다시 편집하고 오르간·하드코어 드럼을 얹은 `RE; OVER ME`(200 BPM)입니다. 두 채보는 악기별 타격 시점을 기록한 `tools/scores/`를 사용하므로 같은 음원과 함께 써야 합니다. 리믹스와 타격 시점을 다시 만들려면 Rubber Band를 지원하는 FFmpeg, `uv`, 44.1kHz 원본 WAV를 준비하고 `uv run tools/remix_over_me.py "raw_audio/Over Me - SSOMbo.wav"`를 먼저 실행하세요. 원본·중간 WAV는 커밋하지 않습니다.
- `--raw`로 입력 경로를, `--out`으로 저장할 프로젝트 폴더를 지정할 수 있습니다. 빌드한 뒤 Godot에서 다시 가져오세요. 변경 사항을 실행 파일에 반영하려면 다시 내보내세요.
- 사돌이 대사와 선택지에서는 Showtime이 이어지고 대화를 마치면 원래 음악이 멈췄던 지점에서 다시 시작합니다. b05는 독립적인 FMOD 전투입니다.

## 필드 음악

필드 BGM은 `music/<이름>.ogg`(또는 `.mp3`, `.wav`)에 넣으면 반복 재생됩니다. 파일이 없으면 조용히 넘어갑니다. 기본 BGM 10곡과 사돌이 테마 1곡을 포함합니다.

| 이름 | 쓰는 곳 |
|---|---|
| `title` | 타이틀 |
| `showtime` | 사돌이 대화 |
| `town` | 사돌 마을, 사돌이네 집, 룰렛 상점, 트기장 |
| `mine` | 고철 광산 |
| `highway` | 구릿빛 고속도로 |
| `lake` | 은빛 호수 |
| `market` | 황금 시장 |
| `snow` | 백금 설원 |
| `cave` | 다이아 동굴 |
| `tower` | 마스터의 탑 |
| `castle` | 스칼렛 성, 프롤로그 |

테스트용 채보: `songs/test_metronome.osz` (4키, 120BPM), `songs/test_bms/test_8k.bme` (7키 + 스크래치, BPM 변경, STOP, 롱노트, 키음).

## 레이턴시

- 판정과 입력 처리는 C++의 `_input`에서 바로 합니다. 노트 시간은 키를 누른 순간의 오디오 시계로 잽니다.
- 곡 시간은 FMOD DSP 클럭(키음 예약과 같은 시계)에서 계산하고, 블록 사이는 실제 시간으로 메웁니다.
- FMOD DSP 버퍼는 설정에서 `32 / 64 / 128 / 256 / 512` 샘플 × 4개(기본 256, 48kHz에서 약 21ms)를 고를 수 있고, 이 버퍼 길이만큼을 출력 지연으로 보고 뺍니다. 실제 기기 지연은 이 값과 다를 수 있어서 싱크 보정(`offset_ms`)으로 맞춥니다. 소리가 끊기면 버퍼 크기를 `256` 또는 `512`로 올립니다.
- 오디오 장치가 없으면 FMOD는 소리 없이 시계만 돌립니다 (경고 출력).
- 전투 중에는 VSync를 끄고, 필드로 돌아갈 때 원래대로 돌립니다.
- 판정 범위 (**DJMAX Respect V 노말 기준**): MAX 100%(PERFECT) ±41.67ms, GREAT ±104.17ms, GOOD ±166.67ms, BREAK(MISS) > 208.33ms (±41.67ms 초과 시 20.83ms마다 10% 하락). 롱노트는 끝나기 166.67ms 전보다 일찍 떼면 MISS입니다.

### 싱크 보정

1. 마을의 `싱크 보정 단말기`를 조사합니다.
2. 120BPM 메트로놈이 나옵니다. 처음 4박은 준비이고, 이어지는 32박에 맞춰 4키 전투 키(기본 D F J K) 또는 스페이스를 누릅니다. 화면에는 박자 표시가 없습니다(눈이 아니라 귀 기준으로 재기 위해).
3. 누른 시각과 박자의 차이를 중앙값으로 계산해 보정값을 보여 줍니다. ←→로 1ms씩 고치고 Z로 저장합니다.

- 보정값은 출력 장치 지연과 손 습관을 함께 담습니다. 양수면 노트가 더 늦게 내려옵니다.
- 저장 위치는 `user://settings.cfg`이고, 세이브 파일과 따로 저장됩니다. 이어폰이나 스피커를 바꾸면 다시 재는 것이 좋습니다.
- 평균 편차가 40ms보다 크면 다시 측정하라고 안내합니다. 8번보다 적게 누르면 측정하지 않고 기존 값을 유지합니다.

## 알려진 한계

- BMS 제목과 키음 파일 이름이 Shift-JIS나 EUC-KR이면 ASCII가 아닌 글자는 `?`로 나옵니다. 파일 이름이 ASCII가 아니면 키음을 못 찾을 수 있습니다.
- BMS DP(14키), BGA(영상, 이미지), osu! 표준/태고/캐치 모드는 지원하지 않습니다.
- Web 빌드는 만들지 않았습니다. FMOD 라이브러리는 Windows x64, Linux x86_64용만 넣었습니다.
- 내보낸 Windows 빌드는 Linux에서 만들어서 파일 구성만 확인했고, Windows에서 실행해 보지는 않았습니다.

## 배포 빌드 만들기

내보내기 설정은 `export_presets.cfg`에 있습니다 (`Windows`, `Linux`).

1. Godot 에디터에서 `에디터 → 내보내기 템플릿 관리`로 4.8 템플릿을 설치합니다.
2. `프로젝트 → 내보내기`에서 `Windows`를 고르고 `프로젝트 내보내기`를 누릅니다. `디버그와 함께 내보내기`는 끕니다.
   명령줄: `godot --headless --path . --export-release "Windows" build/windows/ShowToTheRemilia.exe`
3. `build/windows/`에 생긴 파일 4개를 같은 폴더에 둔 채로 압축해서 배포합니다.

| 파일 | 내용 |
|---|---|
| `ShowToTheRemilia.exe` | 게임 실행 파일 (Godot 릴리스 템플릿) |
| `ShowToTheRemilia.pck` | 게임 데이터 |
| `librhythm_core.windows.template_release.x86_64.dll` | C++ 리듬 코어 |
| `fmod.dll` | FMOD 런타임 |

- `.osz`, `.osu`, `.bms`, `.bme`, `.bml`, `.pms`는 Godot 리소스가 아니라서 내보내기 설정의 `리소스가 아닌 파일 포함`에 넣어 두었습니다. 키음 `.wav`는 가져오기 방식이 `Keep File`이라 원본 그대로 들어갑니다. 새 키음 파일도 가져오기 방식을 `Keep File`로 바꿔야 합니다.
- `build/`는 저장소에 넣지 않습니다.

## FMOD 라이선스

FMOD Engine은 [FMOD EULA](extern/fmod/LICENSE.TXT)에 따라 비상업용으로 무료로 씁니다.

- 게임 안에 "FMOD"와 "Firelight Technologies Pty Ltd."가 들어간 크레딧이 있어야 합니다. 지금은 전투 화면 오른쪽 아래와 크레딧 화면(`scenes/ending/credits.gd`)에 표시합니다.
- 비상업 조건에는 어떤 형태의 수익화, 후원, 홍보도 없어야 한다는 내용이 있습니다. 후원이나 판매가 생기면 상업용 조건(프로젝트 등록 등)을 확인해야 합니다.
- SDK 파일(헤더, `.lib`)은 런타임(`.dll`, `.so`)과 달리 재배포할 수 없습니다. 저장소를 공개로 바꾸기 전에 `extern/fmod/inc`와 `fmod_vc.lib`를 빼야 합니다.

## 폴더 구조

```
autoload/              게임 전체에서 쓰는 싱글톤
  audience.gd          시청자 투표, 리허설, 응원과 후원 알림
  game_state.gd        세이브 데이터(플래그, 아이템, 옵션, 티어, 포인트), settings.cfg
  game.gd              타이틀, 맵 이동, 필드 <-> 전투, 메뉴, 이벤트 실행, BGM
  dialogue.gd          대화창, 선택지, 토스트
  transition.gd        페이드
data/                  게임 데이터
  maps/<맵 이름>.gd    맵 40장 (레이아웃 + 이벤트)
  battles.gd           스토리 전투 12판
  cast.gd              등장인물 이름과 임시 그림
  world.gd             지역, 래더 게이트, 목표 문구
  items.gd, options.gd 아이템, 룰렛 옵션
scenes/title/          타이틀
scenes/field/          필드 (맵, 플레이어, 물체, MapScript)
scenes/battle/         리듬 전투 (HP, 콤보, 결과 화면)
scenes/menu/           메뉴 (상태, 옵션 장착, 아이템, 설정, 저장)
scenes/shop/           룰렛 상점
scenes/minigame/       메트로놈 챌린지, 고수 찾기
scenes/varchive/       V-ARCHIVE 단말기
scenes/ending/         크레딧
scenes/song_select/    곡 선택 화면
scenes/calibration/    싱크 보정 화면
scenes/audience/       치지직 로그인과 이벤트 수신, 시청자 참여 화면
scenes/settings/       설정 화면
scenes/ui/             공용 UI 함수
src/                   C++ 리듬 코어
  rhythm_chart.*       osu!/BMS 채보 파서
  fmod_keysounds.*     FMOD로 곡 오디오와 키음 재생, 곡 시계
  rhythm_playfield.*   판정, 입력, 노트 그리기, 전투 옵션 (Node2D)
bin/                   빌드된 GDExtension
extern/godot-cpp/      godot-cpp (서브모듈)
extern/fmod/           FMOD Engine 2.04.00 헤더와 라이브러리
songs/                 내장 곡과 채보 (story/에 스토리 곡)
assets/                폰트, 타일(tiles/), 싱크 보정용 메트로놈(calibration/)
tests/                 자동 테스트 씬
tools/                 맵 검사, 스토리 채보 빌더, 필드 타일셋 및 임시곡 생성 스크립트
```

## 맵 만들기

맵 하나는 `data/maps/<맵 이름>.gd` 파일 하나이고 `MapScript`(`scenes/field/map_script.gd`)를 상속합니다.

- `layout()`: 글자 한 개가 한 칸인 문자열 배열입니다. 타일 글자는 `scenes/field/tiles.gd` 맨 위에 있습니다 (`.`풀, `=`흙길, `T`나무, `~`물, `#`바위벽, `I`얼음 등). 지나갈 수 없는 타일은 `Tiles.SOLID`입니다.
- 숫자와 `@ $ % & ! ? + < > { } ( ) [ ] / ; _`는 위치 표시입니다. 그 칸에는 `base_tile()` 타일이 깔리고, `at("1")`, `all_at("1")`로 위치를 얻습니다.
  - 관례: `@` 시작/문으로 도착, `%` 래더 게이트, `+` 게이트로 도착, `< > { } ( )` 맵 사이 출구와 도착 칸.
- `setup()`에서 물체를 놓습니다: `person`, `talker`, `chest`, `pickup`, `door`, `exit_to`, `trigger`, `boulder`, `plate`, `gate`, `lever`, `block`, `crystal`, `car`, `pad`, `terminal`, `place_gate()`, `place_boss_gate()`(이긴 보스 `1`의 옆 칸). 보스를 막 이긴 이벤트에서는 `open_boss_gate(안내 문구)`를 부릅니다.
- 이벤트는 코루틴 함수입니다: `await say(...)`, `await ask(...)`, `await battle("b05")`, `flag()`, `set_flag()`, `go(맵, 표시)`.
- 맵을 고친 뒤 `python3 tools/check_maps.py`로 행 길이, 모르는 글자, 없는 표시, 끊긴 출구, 겹치는 상자 플래그를 검사합니다.
- 필드의 원본은 공유 Gemini 자료의 8×4 타일 시트(`assets/tiles/source/sheet.png`)입니다. Pillow가 설치된 Python에서 `python3 tools/gen_tiles.py`를 실행하면 게임용 48×48 타일 아틀라스를 만듭니다. 길, 카펫, 물가, 부두, 선로는 주변 타일에 맞춰 가장자리가 이어집니다. 맵 문자와 충돌 규칙은 동일합니다.
- REMILIA와 사돌이의 대화·전투 이미지 및 아기 사자 초상화도 공유 Gemini 자료를 게임 화면 규격에 맞춰 사용합니다.

## 테스트

```sh
python3 tools/check_maps.py
godot --headless --path . res://tests/audience.tscn        # 모의 채팅·후원과 전투 효과
godot --headless --path . res://tests/dialogue_tracks.tscn  # 루나 대화 분기와 설치된 추가곡
godot --headless --path . res://tests/arcade.tscn          # 실제 12곡과 사돌이 테마
godot --headless --path . res://tests/smoke_maps.tscn      # 모든 씬 로드, 모든 맵 열기
godot --headless --path . res://tests/battle_options.tscn  # 전투 옵션과 포인트 계산
godot --headless --path . res://tests/field_input.tscn     # 방향키 우선순위, 입력 기억, 걷는 속도
godot --headless --path . res://tests/battle_feel.tscn     # 타격 연출, 타격음, 일시정지와 이어 하기
godot --headless --path . res://tests/boss_gate.tscn       # 보스를 이기면 옆에 열리는 래더 게이트
godot --headless --path . res://tests/settings_apply.tscn  # 설정 변경이 필드·퍼즐·미니게임에 바로 반영되는지
XDG_DATA_HOME="$(mktemp -d)" godot --headless --path . res://tests/requests.tscn  # Linux, 빈 사용자 폴더에서 신청곡·앵콜·저장 확인
godot --headless --path . res://tests/walkthrough.tscn     # 새 게임부터 엔딩, 이어하기까지 자동 진행 (몇 분 걸림)
```

`walkthrough`는 전투를 곡 없이 이긴 것으로 처리하고(`Game.debug_auto_win`), 길찾기로 맵을 걸어 다니며 퍼즐을 풉니다. 마을 미니게임과 룰렛은 건너뜁니다. 실패가 있으면 종료 코드가 1입니다. **`walkthrough`는 `user://`의 세이브 파일을 덮어쓰므로** 실제로 플레이 중인 세이브가 있으면 먼저 백업하세요.

## 기술 스택

- 엔진: Godot 4.8 (Compatibility 렌더러)
- 2D 플러그인 연동(`PluginBridge` 자동 감지·폴백): Lit(2D 동적 조명·포스트 프로세스), Dialogue Manager(분기 대화), Controller Icons(키보드/패드 아이콘), Liquid2D(수면·RUSH 게이지 파동), ScalableVectorShape2D(타이틀·포털 벡터 장식), Godot MCP Toolkit(에디터 브리지)
- 리듬 코어: C++17, [godot-cpp](https://github.com/godotengine/godot-cpp) (GDExtension)
- 오디오: [FMOD Core API](https://www.fmod.com) 2.04.00 (C API)
- 필드, 대화: GDScript
- 폰트: [갈무리](https://github.com/quiple/galmuri) (SIL OFL 1.1, `assets/fonts/Galmuri-OFL.txt`)
- 무료 외부 에셋: [Ninja Adventure Asset Pack](https://pixel-boy.itch.io/ninja-adventure-asset-pack) (Pixel-boy & AAA, CC0 1.0), [pixel-asset-gen](https://github.com/MozeeB/pixel-asset-gen) (MozeeB, MIT License) — 상세 목록: `assets/third_party/THIRD_PARTY_LICENSES.txt`
- 음악: Over Me (SSOMbo), RE; OVER ME (SSOMbo 원곡 · Show to the Remilia 편곡), Showtime (Ruby Tuesday), 공유된 Gemini 생성 음악
- 외부 데이터: [V-ARCHIVE Open API](https://v-archive.net/info/manual/api) (읽기 전용)
- 빌드 대상: Windows (Web은 보류)

### Windows 배포
Windows 프리셋은 기존 레밀리아 도트 초상화를 EXE 아이콘으로 사용합니다. 내보낸 뒤 [게임 시작전 설명.txt](packaging/windows/게임%20시작전%20설명.txt)를 EXE 옆에 복사하고 PCK와 DLL 4개를 함께 압축하세요.
