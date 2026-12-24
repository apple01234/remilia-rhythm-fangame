# PixAI 픽셀아트 일러스트 생성 프롬프트 가이드

`Show to the Remilia`의 모든 타이틀·초상화·보스 스프라이트·전투 배경을 **100% 픽셀아트**로 뽑을 때 바로 복사해 쓸 수 있는 PixAI 프롬프트 모음입니다.

> [!IMPORTANT]
> **원본 팬게임 에셋 보존 원칙**
> `remilia`, `lion`, `cub`의 기존 초상화 및 전투 스프라이트는 사용자 제공 원본으로 보존합니다. 아래의 해당 3종 프롬프트는 **추가 팬아트·리마스터 후보** 참고용이며, 기존 원본을 덮어쓰지 마세요.

## 권장 PixAI 공통 설정

| 항목 | 초상화 / 보스 전신 (픽셀 스프라이트) | 타이틀 키아트 / 전투 배경 (픽셀 씬) |
|---|---|---|
| 추천 모델 / LoRA | Anime/SDXL 베이스 + **Pixel Art XL / Retro 16-bit Pixel Art LoRA** (가중치 `0.75~0.9`) | 동일 |
| 샘플러 | Euler a 또는 DPM++ 2M Karras | DPM++ 2M Karras |
| Steps / CFG | 25~32 / 6.0~7.0 | 28~35 / 6.5~7.5 |
| 해상도 / 후처리 | `1024×1024` 생성 → 배경 투명 누끼 → **`Nearest-Neighbor`**로 전신 `128×128`(또는 `64×64`→2배 확대), 초상화 `64×64` | `1280×720` (16:9) 생성 → `320×180` 또는 `640×360` 다운샘플 후 **`Nearest-Neighbor`** 4배/2배 확대 |
| 교체 경로 | `assets/battle_sprites/<id>.png` / `assets/portraits/<id>.png` | `assets/ui/title_bg.png` / `assets/battle_bg/<bg>.png` |

> [!TIP]
> PixAI 결과를 바로 축소할 때 일반(Bicubic/Bilinear) 리사이즈를 쓰면 도트가 번집니다. 반드시 **Nearest-Neighbor(최단입점)** 옵션으로 축소하고, 필요하면 `pixel-cat`이나 `Pixelorama`로 팔레트를 32~48색으로 정리하세요.

### 공통 Negative Prompt
```text
smooth shading, cel shading, soft gradient, anti-aliasing, blurry, painterly, 3d render, vector art, high-res brush strokes, photorealistic, jpeg artifacts, lowres, bad anatomy, bad hands, extra fingers, fewer digits, text, watermark, signature, logo, sparkle logo, username, cropped, deformed, mutated, out of frame, nsfw, ugly, duplicate, speech bubble
```

---

## 1. 타이틀 키아트 (`assets/ui/title_bg.png`, 16:9)

```text
masterpiece, best quality, 16-bit retro JRPG pixel art, crisp pixel grid, sharp pixel edges, limited color palette, dithered pixel shading, nearest-neighbor, 16:9 wide shot, dramatic night skyline with a grand gothic scarlet castle silhouette, glowing crimson arcade rhythm game highway floating in the sky with neon rose and gold pixel light notes, backlit silver-white haired girl standing confidently on a stage balcony, red eyes, scarlet and black gothic cape, wind blowing hair and ribbons, floating pixel sparkles, deep indigo night sky, high contrast, no text, no watermark
```

---

## 2. 주요 캐릭터 (1:1 픽셀 스프라이트)

### 주인공 (`player` — `assets/battle_sprites/player.png` / `assets/portraits/player.png`)
```text
masterpiece, best quality, 16-bit retro JRPG pixel art, crisp pixel grid, sharp pixel edges, limited color palette, clean dark pixel outline, nearest-neighbor, 1girl, youthful challenger, bright crimson hoodie with gold pixel trim, sleek black gaming headset around neck, energetic determined smile, dynamic pose pointing forward, full body centered, solid flat dark violet background for easy cutout, no anti-aliasing, no text
```

### 루나 (`luna` — `assets/battle_sprites/luna.png` / `assets/portraits/luna.png`)
```text
masterpiece, best quality, 16-bit retro JRPG pixel art, crisp pixel grid, sharp pixel edges, limited color palette, clean dark pixel outline, nearest-neighbor, 1girl, silver fox kemonomimi, fluffy silver-white fox ears and bushy tail with crimson tips, silver twin-tails with red ribbons, glowing amber eyes, dark gothic red and black stage outfit with black headset, playful confident smile, full body centered, solid flat dark background for easy cutout, no anti-aliasing, no text
```

### 레밀리아 (`remilia`, 참고용 — 기존 원본 보존)
```text
masterpiece, best quality, 16-bit retro JRPG pixel art, crisp pixel grid, sharp pixel edges, limited color palette, clean dark pixel outline, nearest-neighbor, 1girl, charismatic rhythm game champion, pale lavender-white hair, sharp crimson eyes, elegant scarlet and obsidian gothic stage coat with gold epaulets, confident smirk, holding a glowing crimson baton, full body centered, solid flat dark background, no anti-aliasing, no text
```

### 사돌이 (`lion`, 참고용 — 기존 원본 보존)
```text
masterpiece, best quality, 16-bit retro JRPG pixel art, crisp pixel grid, sharp pixel edges, limited color palette, clean dark pixel outline, nearest-neighbor, stylized mascot character, cute cool golden-brown lion with spiky mane, wearing bright red bandana and retro arcade sneakers, cheerful grin giving thumbs up, full body centered, solid flat dark background, no anti-aliasing, no text
```

### 아기 사자 (`cub`, 참고용 — 기존 원본 보존)
```text
masterpiece, best quality, 16-bit retro JRPG pixel art, crisp pixel grid, sharp pixel edges, limited color palette, clean dark pixel outline, nearest-neighbor, cute chibi mascot, tiny baby lion cub with oversized golden tuft, wide sparkling eyes, curious expression, sitting pose, small red ribbon scarf, centered, solid flat dark background, no anti-aliasing, no text
```

---

## 3. 스토리 보스 9인 (1:1 픽셀 스프라이트)

### 광산 수습생 (`trainee` — b02, STEP 1)
```text
masterpiece, best quality, 16-bit retro JRPG pixel art, crisp pixel grid, sharp pixel edges, limited color palette, clean dark pixel outline, nearest-neighbor, 1boy, young cheerful mine apprentice, yellow safety helmet tilted slightly, orange-brown work jacket, rolled up sleeves, holding a small pixel wrench, bright friendly grin, full body centered, solid flat dark background, no anti-aliasing
```

### 광산 반장 (`foreman` — b03, STEP 2)
```text
masterpiece, best quality, 16-bit retro JRPG pixel art, crisp pixel grid, sharp pixel edges, limited color palette, clean dark pixel outline, nearest-neighbor, 1boy, burly veteran mine foreman, thick mustache, scarred brow, glowing red visor cap, heavy iron-plated leather apron, steel gauntlets, fierce confident stance, full body centered, solid flat dark background, no anti-aliasing
```

### 렉카 기사 (`wrecker` — b04, STEP 3)
```text
masterpiece, best quality, 16-bit retro JRPG pixel art, crisp pixel grid, sharp pixel edges, limited color palette, clean dark pixel outline, nearest-neighbor, 1boy, cool street highway tow truck driver, sunglasses pushed up on spiky dark hair, oil-stained leather bomber jacket with reflective yellow stripes, fingerless gloves, confident smirk, full body centered, solid flat dark background, no anti-aliasing
```

### 낚시꾼 (`fisher` — b06, GROOVE 2)
```text
masterpiece, best quality, 16-bit retro JRPG pixel art, crisp pixel grid, sharp pixel edges, limited color palette, clean dark pixel outline, nearest-neighbor, 1boy, calm veteran lake angler, straw hat with silver lure pin, dark teal fishing vest with pockets, holding a fishing rod over shoulder, serene knowing smile, full body centered, solid flat dark background, no anti-aliasing
```

### 길드장 (`guild` — b07, GROOVE 3)
```text
masterpiece, best quality, 16-bit retro JRPG pixel art, crisp pixel grid, sharp pixel edges, limited color palette, clean dark pixel outline, nearest-neighbor, 1boy, sharp-witted golden market guildmaster, tailored black and gold merchant coat, monocle with chain, fan of golden tickets in hand, smug charismatic grin, full body centered, solid flat dark background, no anti-aliasing
```

### 설원 챔피언 (`champ` — b08, Rlpha)
```text
masterpiece, best quality, 16-bit retro JRPG pixel art, crisp pixel grid, sharp pixel edges, limited color palette, clean dark pixel outline, nearest-neighbor, 1girl, proud platinum snowfield champion, white fur-trimmed azure winter coat, ice-blue scarf fluttering, glowing championship medal on chest, cool gaze, full body centered, solid flat dark background, no anti-aliasing
```

### 아이스 DJ (`icedj` — b09, Reta)
```text
masterpiece, best quality, 16-bit retro JRPG pixel art, crisp pixel grid, sharp pixel edges, limited color palette, clean dark pixel outline, nearest-neighbor, 1girl, cool underground ice cave DJ, cyan glowing headphones, translucent pixel visor, white and neon-blue cyber parka, hand raised dropping a beat, energetic pose, full body centered, solid flat dark background, no anti-aliasing
```

### 룰렛 마술사 (`magician` — b10, Ramma)
```text
masterpiece, best quality, 16-bit retro JRPG pixel art, crisp pixel grid, sharp pixel edges, limited color palette, clean dark pixel outline, nearest-neighbor, 1boy, flamboyant stage magician, tall top hat with crimson card emblem, violet and gold tailcoat, floating pixel playing cards and dice swirling around hands, theatrical grin, full body centered, solid flat dark background, no anti-aliasing
```

### 문지기 (`keeper` — b11, Relta)
```text
masterpiece, best quality, 16-bit retro JRPG pixel art, crisp pixel grid, sharp pixel edges, limited color palette, clean dark pixel outline, nearest-neighbor, 1girl, stoic scarlet castle gatekeeper, ornate dark crimson and silver knight armor, flowing cape, holding a tall halberd shaped like a tuning fork, calm resolute expression, full body centered, solid flat dark background, no anti-aliasing
```

---

## 4. 전투 배경 5종 (`assets/battle_bg/<bg>.png`, 16:9 픽셀 배경)

> 노트 레인 시인성을 위해 **중앙~하단은 어두운 중간톤**을 유지하고, 모든 배경에 `dithered pixel shading`으로 깊이감을 주세요.

### 트기장 / 사돌 마을 (`arena.png`)
```text
masterpiece, best quality, 16-bit retro JRPG pixel art, crisp pixel grid, sharp pixel edges, limited color palette, dithered pixel shading, nearest-neighbor, 16:9 wide background, grand open-air tournament stage at night, warm gold and crimson pixel spotlights cutting through faint mist, pixel crowd silhouettes far below, arcade stage arches and speakers, twilight purple sky, no characters, no text, balanced dark midtones
```

### 고철 광산 (`industrial.png`)
```text
masterpiece, best quality, 16-bit retro JRPG pixel art, crisp pixel grid, sharp pixel edges, limited color palette, dithered pixel shading, nearest-neighbor, 16:9 wide background, atmospheric underground scrap mine cavern, steel girders, warm amber hanging lamps, minecart rails vanishing into darkness, subtle pixel embers and dust motes, gritty retro industrial style, no characters, no text
```

### 백금 설원 / 얼음 동굴 (`frost.png`)
```text
masterpiece, best quality, 16-bit retro JRPG pixel art, crisp pixel grid, sharp pixel edges, limited color palette, dithered pixel shading, nearest-neighbor, 16:9 wide background, sparkling crystal ice cave under aurora light, jagged sapphire and cyan pixel ice pillars, soft falling pixel snow, cool deep blue shadows, no characters, no text
```

### 스칼렛 성 (`castle.png`)
```text
masterpiece, best quality, 16-bit retro JRPG pixel art, crisp pixel grid, sharp pixel edges, limited color palette, dithered pixel shading, nearest-neighbor, 16:9 wide background, vast gothic throne hall inside a crimson castle, tall stained glass windows glowing deep red and gold, dark marble pillars, floating pixel embers and rose petals, dramatic pixel lighting, no characters, no text
```

### 구릿빛 고속도로 / 야간 무대 (추가 후보)
```text
masterpiece, best quality, 16-bit retro JRPG pixel art, crisp pixel grid, sharp pixel edges, limited color palette, dithered pixel shading, nearest-neighbor, 16:9 wide background, elevated coastal highway at sunset turning to night, glowing copper-gold pixel streetlights, light trails, distant city skyline over calm dark sea, no characters, no text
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
