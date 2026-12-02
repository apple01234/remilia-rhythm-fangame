# V-ARCHIVE Open API 정리와 게임 연동 설계

출처: https://v-archive.net/info/manual/api , https://github.com/djmax-in/openapi/wiki

## 1. 정책 (OPEN API 정책 요약)

- 개인 프로젝트로 제공되며, 구조와 데이터가 예고 없이 바뀌거나 중단될 수 있습니다.
- 정확성과 가용성은 보장되지 않습니다.
- 과도한 트래픽이나 악용 시 접근이 제한될 수 있습니다.
- 통계용 API는 동시 2회 이상 호출 시 `429 Too Many Requests`가 날 수 있습니다.

게임에서는 **요청을 하나씩 순서대로** 보내고, 결과를 캐시하며, 실패하면 오프라인으로 계속 진행합니다.

## 2. 게임에서 쓸 엔드포인트 (전부 GET, 읽기 전용)

Base URL: `https://v-archive.net`

| 용도 | URL | 인증 |
|---|---|---|
| 티어 | `/api/v2/archive/{nickname}/tier/{button}` | 없음 |
| DJ CLASS | `/api/v2/archive/{nickname}/djClass/{button}` | 없음 |
| 버튼별 기록 | `/api/v2/archive/{nickname}/button/{button}` | 없음 |
| 티어 목록 | `/db/tiers.json` | 없음 |
| 서열(floor) 목록 | `/db/floors.json` | 없음 |

- `button`: 4, 5, 6, 8. 이 게임은 4키이므로 기본값은 **4**.
- `nickname`은 `String.uri_encode()`로 인코딩합니다.
- 헤더: `Content-Type: application/json`

### 사용하지 않는 것

- **기록 등록 API** (`POST /client/open/{userNo}/score`): 쓰기 API이고 토큰이 필요합니다. 이 게임의 기록은 DJMAX 기록이 아니므로 절대 보내지 않습니다.
- **조회토큰 API** (`/api/v2/open-token/...`): 닉네임 조회로 충분합니다. 토큰을 게임에 넣어 배포하지 않습니다.

## 3. 응답 예시

### 티어 (`/tier/4`)

2026-12-02에 `REMILIA` 닉네임으로 실제 호출한 결과입니다.

```json
{"success":true,"userNo":19247,"nickname":"REMILIA","top50sum":9877,
 "tierPoint":10008.1061,"tier":{"rating":9950,"name":"Grand Master","code":"GM"},"next":{}}
```

- 최고 티어이면 `next`가 빈 객체입니다.
- 이 계정이 스트리머 본인인지는 아직 확인하지 않았습니다.

### DJ CLASS

```json
{"success":true,"userNo":1,"nickname":"DEV","djPowerSum":7707.418,
 "djPowerConversion":8385.9047,"maxDjPower":9190.92,"djClass":"HIGH CLASS II"}
```

### 오류

| HTTP | errorCode | 의미 | 게임 처리 |
|---|---|---|---|
| 404 | 101 | 유저 없음 | "닉네임을 찾을 수 없어요" 표시 |
| 404 | 111 | 해당 버튼 티어/DJ CLASS 정보 없음 | Beginner로 시작 |
| 400 | 900 | 잘못된 버튼 | 개발 버그. 로그 |
| 429 | - | 너무 많은 요청 | 몇 초 뒤 1회 재시도 |
| 500 | 999 | 서버 오류 | 오프라인 모드 |

## 4. 게임 연동 기능

| 기능 | 사용 데이터 | 설명 |
|---|---|---|
| 플레이어 카드 | tier, djClass | 닉네임 입력 시 V-Archive 티어와 DJ CLASS를 카드에 표시 |
| 래더 시작 위치 | tier.name | 실제 티어에 맞춰 시작 티어와 추천 난이도를 정함 (선택 사항, 처음부터도 가능) |
| 래더 사다리 이름 | tiers.json | 티어 이름 체계를 받아 래더 단계로 사용 |
| 보스 카드 | REMILIA의 tier | 본인 계정이 확인되면 보스전에 실제 티어 표시 |
| 추천 난이도 | button 기록의 floor 분포 | 상위 기록의 평균 서열로 기본 난이도 추천 (후순위) |

## 5. Godot 구현 메모

- `HTTPRequest` 노드 하나를 큐로 돌려 요청을 하나씩 보냅니다.
- 응답 파싱: `JSON.parse_string(body.get_string_from_utf8())`
- 캐시: `user://varchive_cache.json`에 닉네임별 결과와 시각을 저장하고, 24시간 안이면 재사용합니다.
- 웹 빌드: 응답에 `access-control-allow-origin: *` 헤더가 있어 브라우저에서도 호출됩니다 (2026-12-02 확인).
- 타임아웃: `HTTPRequest.timeout = 10.0`

```gdscript
# 예시: 티어 조회
func fetch_tier(nickname: String, button: int = 4) -> void:
    var url := "https://v-archive.net/api/v2/archive/%s/tier/%d" % [nickname.uri_encode(), button]
    $HTTPRequest.request(url, ["Content-Type: application/json"], HTTPClient.METHOD_GET)

func _on_request_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
    if result != HTTPRequest.RESULT_SUCCESS:
        return  # 오프라인 모드
    var data = JSON.parse_string(body.get_string_from_utf8())
    if code == 200 and data and data.get("success"):
        print(data["tier"]["name"])
```
