# Suno AI 수록곡 프롬프트

## 사용법

1. Custom 모드로 만들고 **Instrumental** 을 켭니다.
2. `Style` 칸에 아래 Style 프롬프트를 붙여 넣습니다. Suno는 영어 프롬프트가 가장 안정적입니다.
3. `Exclude styles`(지원되는 버전에서)에 공통 제외 태그를 넣습니다.
4. 여러 번 생성해서 **박자가 일정하고 킥이 선명한 것**을 고릅니다.

### 리듬게임용 곡을 고를 때 확인할 것

- BPM이 끝까지 일정한가 (중간에 빨라지거나 느려지면 채보가 어긋남)
- 킥, 스네어가 또렷해서 박자를 귀로 잡기 쉬운가
- 길이 1분 45초~2분 30초로 자를 수 있는가 (Audacity 등에서 자르고 페이드아웃)
- 실제 BPM을 다시 측정해서 채보 파일의 `bpm`, `offset_ms`에 기록

### 공통 제외 태그 (Exclude styles)

```
vocals, singing, lyrics, rap, spoken word, choir vocals, tempo change, ritardando, fade in
```

### 공통 꼬리 문구 (모든 Style 끝에 붙이기)

```
instrumental, steady 4/4, constant tempo, punchy defined drums, rhythm game track
```

---

## 수록곡 목록

| # | 가제 | 용도 | BPM | 장르 |
|---|---|---|---|---|
| 1 | SCARLET LADDER | 타이틀, 메뉴 | 128 | 심포닉 일렉트로 |
| 2 | 출근길 피아노 | 튜토리얼, 출근곡 | 120 | 피아노 하우스 |
| 3 | First Match | Beginner~Iron | 140 | 퓨처 베이스 |
| 4 | Black Box | Bronze~Silver | 150 | 일렉트로 하우스 |
| 5 | Sunday Arena | Gold (트기장 테마) | 160 | 해피 하드코어 |
| 6 | Cold Brew | Platinum | 174 | 리퀴드 드럼앤베이스 |
| 7 | Lion's Circus | 특수곡 (사자 밈 오마주) | 136 | 일렉트로 스윙 |
| 8 | Roulette Fever | Diamond | 180 | J-core |
| 9 | Crimson Rank | Master | 190 | 아트코어 |
| 10 | 레엄령 ~Scarlet Decree~ | 보스 | 200 | 고딕 심포닉 하드코어 |
| 11 | 결과 징글 | 결과 화면 | 128 | 짧은 루프 |

---

## 프롬프트

### 1. SCARLET LADDER (타이틀)

```
Style: cinematic symphonic electronica, gothic harpsichord arpeggio, warm synth pads, epic strings, light four-on-the-floor beat, scarlet vampire mood, loopable menu theme, 128 BPM, instrumental, steady 4/4, constant tempo, punchy defined drums, rhythm game track
```

### 2. 출근길 피아노 (튜토리얼)

레밀리아가 좋아하는 피아노 멜로디 중심의 잔잔한 곡입니다. 박자를 배우기 쉽게 단순한 리듬으로 요청합니다.

```
Style: bright piano house, clear lead piano melody, simple kick on every beat, soft clap on 2 and 4, gentle synth bass, morning commute feeling, easy to follow rhythm, 120 BPM, instrumental, steady 4/4, constant tempo, punchy defined drums, rhythm game track
```

### 3. First Match

```
Style: energetic future bass, supersaw chords, no vocal chops, bouncy drops, sparkling plucks, hopeful first battle mood, 140 BPM, instrumental, steady 4/4, constant tempo, punchy defined drums, rhythm game track
```

### 4. Black Box

래더에서 "교통사고"를 당하는 분위기의 곡입니다.

```
Style: aggressive electro house, distorted saw bass, siren synth fx, car-crash impact hits, tense build-up, heavy drop, dark neon highway mood, 150 BPM, instrumental, steady 4/4, constant tempo, punchy defined drums, rhythm game track
```

### 5. Sunday Arena (트기장 테마)

```
Style: euphoric happy hardcore, fast piano stabs, bright supersaw lead, crowd cheer fx, tournament hype, uplifting Sunday night energy, 160 BPM, instrumental, steady 4/4, constant tempo, punchy defined drums, rhythm game track
```

### 6. Cold Brew

```
Style: liquid drum and bass, rolling breakbeats, smooth rhodes piano chords, deep sub bass, icy chill atmosphere, iced coffee late night stream mood, 174 BPM, instrumental, steady 4/4, constant tempo, punchy defined drums, rhythm game track
```

### 7. Lion's Circus (사자 밈 오마주)

Showtime 밈을 떠올리게 하는 서커스풍 오리지널 곡입니다. 원곡의 멜로디나 구성을 따라하지 않도록 특정 곡 이름은 프롬프트에 넣지 않습니다.

```
Style: playful electro swing, circus brass section, swing hi-hats, walking upright bass, comic trombone slides, ringmaster showtime atmosphere, mischievous lion parade, 136 BPM, instrumental, steady 4/4, constant tempo, punchy defined drums, rhythm game track
```

### 8. Roulette Fever

룰렛 모디파이어 콘셉트의 곡입니다. 리듬게임에서 자주 나오는 빠른 J-core입니다.

```
Style: hyper J-core, frantic piano runs, chiptune arpeggios, spinning roulette fx, sudden stop-and-go hits, chaotic fun, 180 BPM, instrumental, steady 4/4, constant tempo, punchy defined drums, rhythm game track
```

### 9. Crimson Rank

```
Style: dramatic artcore, virtuosic piano and violin lead, orchestral hits, fast breakbeat drums, crimson night sky, final rank battle tension, 190 BPM, instrumental, steady 4/4, constant tempo, punchy defined drums, rhythm game track
```

### 10. 레엄령 ~Scarlet Decree~ (보스)

```
Style: gothic symphonic hardcore, pipe organ intro, baroque harpsichord riffs, massive choir pads without lyrics, heavy distorted kicks, blast of brass, vampire queen boss battle, scarlet moon, relentless intensity, 200 BPM, instrumental, steady 4/4, constant tempo, punchy defined drums, rhythm game track
```

`choir pads`가 가사를 부르는 결과가 나오면 `choir pads without lyrics`를 빼고 `string ensemble`로 바꿉니다.

### 11. 결과 징글

```
Style: short victory jingle, bright synth fanfare, harpsichord sparkle, warm pads, 8 bar loop, 128 BPM, instrumental, steady 4/4, constant tempo
```

---

## 구조 태그 (선택)

Instrumental을 끄고 가사 칸에 괄호 태그만 넣으면 구성을 지정할 수 있습니다. 대신 목소리가 섞일 수 있으니 Instrumental로 먼저 시도하고, 구성이 마음에 안 들 때만 씁니다.

```
[Intro]
[Build]
[Drop]
[Break]
[Build]
[Drop]
[Outro]
```
