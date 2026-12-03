# 레엄령: SCARLET LADDER (가제)

리듬게임 스트리머 **레밀리아(REMILIA)** 의 비공식 팬게임입니다. Godot 4로 만드는 알만툴 스타일 탑다운 RPG이고, 전투는 4키 리듬게임입니다.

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

## 조작

| 키 | 필드 | 전투 |
|---|---|---|
| 방향키 | 한 칸씩 이동 | - |
| Z / 스페이스 / 엔터 | 조사, 대화 넘기기 | 결과 화면 넘기기 |
| D F J K | - | 1~4번 레인 |

마을 동쪽 길의 `광산 수습생`(머리 위 `!`)에게 부딪히면 전투가 시작됩니다.

## 폴더 구조

```
autoload/          게임 전체에서 쓰는 싱글톤
  game_state.gd    플래그(알만툴의 스위치), 싱크 보정값
  game.gd          필드 <-> 전투 화면 전환
  dialogue.tscn    대화창
  transition.gd    페이드
scenes/field/      필드 (맵, 플레이어, NPC, 적 심볼)
scenes/battle/     리듬 전투
scripts/chart.gd   채보 로더, 임시 메트로놈
charts/            채보 JSON
assets/            폰트, 임시 타일
```

## 맵 만들기

- 맵은 `TileMapLayer`(Ground)에 타일을 칠해서 만듭니다. 지금 타일은 임시 색 블록입니다 (`assets/placeholder/`).
- 타일셋의 커스텀 데이터 `solid`가 켜진 타일은 지나갈 수 없습니다.
- NPC는 `Actors` 아래에 Node2D를 만들고 `npc.gd`를 붙인 뒤, 인스펙터에서 이름, 색, 대사를 입력합니다. 위치는 칸 가운데(48의 배수 + 24)에 둡니다.
- 적은 `enemy_symbol.gd`를 붙이고 채보 경로, HP, 공격력, 플래그 ID를 입력합니다.

## 채보 형식

```json
{
  "title": "곡 제목",
  "bpm": 120,
  "offset_ms": 0,
  "audio": "res://songs/곡.ogg",
  "notes": [{"t_ms": 2000, "lane": 0, "len_ms": 0}]
}
```

- `t_ms`: 오디오 시작 기준 노트 시각(ms). `lane`: 0~3. `len_ms`: 0이면 일반 노트, 0보다 크면 롱노트.
- `audio`가 비어 있으면 BPM에 맞춘 메트로놈 소리로 대신합니다 (`charts/test_120bpm.json`).

## 기술 스택

- 엔진: Godot 4.7.2 (GDScript, Compatibility 렌더러)
- 폰트: [갈무리](https://github.com/quiple/galmuri) (SIL OFL 1.1, `assets/fonts/Galmuri-OFL.txt`)
- 음악: Suno AI (대부분 Instrumental)
- 외부 데이터: [V-ARCHIVE Open API](https://v-archive.net/info/manual/api) (읽기 전용)
- 빌드 대상: Windows, Web(HTML5)
