# PixAI 일러스트 생성 프롬프트 가이드

`Show to the Remilia`에서 **높은 퀄리티가 필요한 일러스트**(타이틀 키아트, 대화 초상화, 보스 전신, 전투 배경)를 **PixAI**로 뽑을 때 바로 복사해서 사용할 수 있는 프롬프트 모음입니다.

> [!IMPORTANT]
> **원본 팬게임 에셋 보존 원칙**
> `remilia`, `lion`, `cub`의 기존 초상화 및 전투 스프라이트는 사용자 제공 원본으로 보존합니다. 이 문서의 프롬프트는 **추가 일러스트·팬아트·리마스터 후보**를 만들고 싶을 때나, 나머지 보스·배경을 업그레이드할 때 사용하세요.

## 권장 PixAI 공통 설정

| 항목 | 캐릭터 / 보스 전신 | 타이틀 키아트 / 전투 배경 |
|---|---|---|
| 추천 모델 | AnyLora 계열 / Counterfeit / Animagine XL 기반 최신 애니메 모델 | 동일 (배경 특화 LoRA 병행 가능) |
| 샘플러 | Euler a 또는 DPM++ 2M Karras | DPM++ 2M Karras |
| Steps / CFG | 28~35 / 6.0~7.5 | 30~40 / 6.5~7.5 |
| 해상도 | 정사각형 `1024×1024` 생성 후 투명 배경 제거 → `128×128`(또는 HD `512×512`) 리사이즈 | `1280×720` (16:9) |
| 교체 경로 | `assets/battle_sprites/<id>.png` / `assets/portraits/<id>.png` | `assets/ui/title_bg.png` / `assets/battle_bg/<bg>.png` |

### 공통 Negative Prompt
```text
lowres, bad anatomy, bad hands, text, watermark, signature, logo, username, blurry, jpeg artifacts, extra fingers, fewer digits, cropped, deformed, mutated, out of frame, 3d render, photorealistic, nsfw, ugly, duplicate, speech bubble
```

---

## 1. 타이틀 키아트 (`assets/ui/title_bg.png`, 16:9)

**Positive Prompt**
```text
masterpiece, best quality, 16:9 wide shot, anime key visual, dramatic night skyline with a grand gothic scarlet castle silhouette, glowing crimson arcade rhythm game highway floating in the sky with neon rose and gold light notes, backlit silver-white haired girl standing confidently on a grand stage balcony, red eyes, gothic scarlet and black cape, wind blowing hair and ribbons, floating glowing musical particles, deep indigo twilight sky, volumetric lighting, crisp cel shading, high contrast
```

---

## 2. 주요 캐릭터 (추가 아트워크용)

### 주인공 (`player`)
**Positive Prompt**
```text
masterpiece, best quality, anime character illustration, 1girl, youthful challenger, bright crimson hoodie with gold trim, sleek black gaming headset around neck, energetic determined smile, dynamic half-body pose pointing forward, clean dark violet background for easy cutout, crisp lineart, vibrant cel shading, arcade rhythm game aesthetic
```

### 루나 (`luna`, `assets/battle_sprites/luna.png` / `assets/portraits/luna.png`)
**Positive Prompt**
```text
masterpiece, best quality, anime character sheet, 1girl, silver fox kemonomimi, fluffy silver-white fox ears and bushy tail with violet tips, long silver hair, glowing amber-violet eyes, stylish dark purple and ruby sleeveless stage jacket, glowing rhythm equalizer hairclip, playful confident wink, simple solid dark background, full body centered, crisp anime shading
```

### 레밀리아 (`remilia`, 참고용 — 원본 보존)
**Positive Prompt**
```text
masterpiece, best quality, anime character illustration, 1girl, charismatic rhythm game champion, pale lavender-white hair, sharp crimson eyes, elegant scarlet and obsidian gothic stage coat with gold epaulets, confident smirk, holding a glowing crimson baton or microphone, dramatic spotlight rim lighting, simple dark background, full body
```

### 사돌이 (`lion`, 참고용 — 원본 보존)
**Positive Prompt**
```text
masterpiece, best quality, stylized mascot character illustration, cute cool golden-brown lion with spiky mane, wearing bright red bandana and retro arcade sneakers, cheerful grin giving thumbs up, dynamic pose, bold clean outlines, warm golden accents, simple dark background, full body
```

### 아기 사자 (`cub`, 참고용 — 원본 보존)
**Positive Prompt**
```text
masterpiece, best quality, cute chibi mascot illustration, tiny baby lion cub with oversized golden tuft, wide sparkling eyes, curious expression, sitting pose, small red ribbon scarf, soft clean shading, simple dark background
```

---

## 3. 보스 9인 전신 (`assets/battle_sprites/<id>.png`, 1:1)

### 광산 수습생 (`trainee` — b02)
```text
masterpiece, best quality, anime character, 1boy, young cheerful mine apprentice, yellow safety helmet tilted slightly, orange-brown work jacket, rolled up sleeves, holding a small wrench, bright friendly grin, full body centered, simple dark background, crisp cel shading
```

### 광산 반장 (`foreman` — b03)
```text
masterpiece, best quality, anime character, 1boy, burly veteran mine foreman, thick mustache, scarred brow, glowing red visor cap, heavy iron-plated leather apron, steel gauntlets, fierce confident stance, full body centered, simple dark background, warm amber rim light
```

### 렉카 기사 (`wrecker` — b04)
```text
masterpiece, best quality, anime character, 1boy, cool street highway tow truck driver, sunglasses pushed up on spiky dark hair, oil-stained leather bomber jacket with reflective yellow stripes, fingerless gloves, confident smirk, full body centered, simple dark background, neon highway accent light
```

### 낚시꾼 (`fisher` — b06)
```text
masterpiece, best quality, anime character, 1boy, calm veteran lake angler, straw hat with silver lure pin, dark teal fishing vest with many pockets, holding a sleek carbon fishing rod over shoulder, serene knowing smile, full body centered, simple dark background, cool silver-blue rim light
```

### 길드장 (`guild` — b07)
```text
masterpiece, best quality, anime character, 1boy, sharp-witted golden market guildmaster, tailored black and gold merchant coat, monocle with chain, fan of golden tickets in hand, smug charismatic grin, full body centered, simple dark background, golden spotlight
```

### 설원 챔피언 (`champ` — b08)
```text
masterpiece, best quality, anime character, 1girl, proud platinum snowfield champion, white fur-trimmed azure winter coat, ice-blue scarf fluttering, glowing championship medal on chest, piercing cool gaze, full body centered, simple dark background, frost sparkle
```

### 아이스 DJ (`icedj` — b09)
```text
masterpiece, best quality, anime character, 1girl, cool underground ice cave DJ, cyan glowing headphones, translucent holographic visor, white and neon-blue cyber parka, hand raised as if dropping a beat, energetic pose, full body centered, simple dark background, cyan neon glow
```

### 룰렛 마술사 (`magician` — b10)
```text
masterpiece, best quality, anime character, 1boy, flamboyant stage magician, tall top hat with crimson card emblem, violet and gold tailcoat, floating glowing playing cards and dice swirling around hands, theatrical grin, full body centered, simple dark background, purple magic sparks
```

### 문지기 (`keeper` — b11)
```text
masterpiece, best quality, anime character, 1girl, stoic scarlet castle gatekeeper, ornate dark crimson and silver knight armor, flowing cape, holding a tall halberd shaped like a tuning fork, calm resolute expression, full body centered, simple dark background, crimson backlight
```

---

## 4. 전투 배경 5종 (`assets/battle_bg/<bg>.png`, 16:9)

> 노트 레인 시인성을 위해 **중앙~하단을 과하게 밝게 하지 말고**, 깊이감 있는 어두운 배경 톤을 유지하세요.

### 트기장 / 사돌 마을 (`arena.png`)
```text
masterpiece, best quality, 16:9 anime background, grand open-air tournament stage at night, warm gold and crimson spotlights cutting through faint mist, cheering crowd silhouettes far below, wooden and brass arcade stage arches, rich twilight purple sky, no characters, no text, balanced dark midtones
```

### 고철 광산 (`industrial.png`)
```text
masterpiece, best quality, 16:9 anime background, atmospheric underground scrap mine cavern, steel girders, warm amber hanging lamps, minecart rails vanishing into darkness, subtle glowing embers and dust motes in the air, gritty industrial anime style, no characters, no text
```

### 백금 설원 / 얼음 동굴 (`frost.png`)
```text
masterpiece, best quality, 16:9 anime background, sparkling crystal ice cave under aurora light, jagged translucent sapphire and cyan ice pillars, soft falling snow particles, cool deep blue shadows, clean anime background art, no characters, no text
```

### 스칼렛 성 (`castle.png`)
```text
masterpiece, best quality, 16:9 anime background, vast gothic throne hall inside a crimson castle, tall stained glass windows glowing deep red and gold, dark marble pillars, floating embers and rose petals, dramatic chiaroscuro lighting, no characters, no text
```

### 구릿빛 고속도로 / 야간 무대 (추가 후보)
```text
masterpiece, best quality, 16:9 anime background, elevated coastal highway at sunset turning to night, glowing copper-gold streetlights, blurred light trails, distant city skyline over calm dark sea, sleek anime scenery, no characters, no text
```

---

## 5. 무료 오픈소스 도트 · 스프라이트 도구 파이프라인 (유료 API 키 없음)

일러스트 외에 **필드 캐릭터·아이콘·소품 도트 시트**를 추가로 제작하거나 수정할 때 아래 무료 오픈소스 도구를 바로 조합해 쓸 수 있습니다.

| 도구 | 라이선스 | 용도 |
|---|---|---|
| [pixel-asset-gen](https://github.com/MozeeB/pixel-asset-gen) | MIT | `python generate_assets.py --look vivid --godot`으로 아이콘·소품·타일 207종 즉시 생성 (본 프로젝트의 코인·별똥별 등 UI 보조 아이콘에 활용) |
| [pixel-cat](https://github.com/pyros-projects/pixel-cat) | MIT | 네트워크 호출 없는 오프라인 이미지→도트 격자 변환 |
| [codixel](https://github.com/mankidev/codixel) | MIT | 참고 그림을 코드로 픽셀화하고 뼈대 기반으로 변형 |
| [nb3-pixel-character-craft](https://github.com/cayden970207/nb3-pixel-character-craft) | CC0 + MIT | 8방향 보행 IK 시트 제작 (Mode B 무료) |
| [SpriteCast](https://github.com/Sunghwan0112/spritecast) | MIT (동작 CC0) | 3D 마네킹 기반 동작 프리뷰 및 수동 도트 출력 |
| [Pixelorama](https://github.com/Orama-Interactive/Pixelorama) | MIT | 무료 오픈소스 도트 편집기 (`winget install pixelorama`) |

