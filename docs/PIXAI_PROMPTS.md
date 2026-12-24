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

## 5. 필드 NPC·오브젝트 전 40종 PixAI 프롬프트 (탑다운 2등신 픽셀 스프라이트)

> 사용자가 보내 준 참고 이미지(`image.png`) 형태의 **정면 2등신 치비 RPG 필드 스프라이트** 40종을 PixAI에서 직접 뽑아 `assets/sprites/<id>.png`에 넣을 수 있는 프롬프트입니다. **초상화(`assets/portraits/*`)와 전투 스프라이트(`assets/battle_sprites/*`)는 건드리지 마세요.**

### 권장 생성 · 후처리 설정
- **비율/해상도**: `1:1` (`1024×1024`) 생성 → 배경 투명 누끼 → 발 끝을 하단 여백 `4px`(`y=92`)에 맞추고 **`Nearest-Neighbor`**로 `96×96` PNG 저장
- **배경/그림자**: 단색 `#00FF00` (초록) 또는 `#FF00FF` (마젠타) 평면 배경 (`no ground shadow` 필수 — 엔진이 그림자를 따로 그립니다)
- **추천 LoRA**: Pixel Art XL / Retro 16-bit RPG Sprite LoRA (`0.75~0.9`)
- **적용 명령**: 파일을 `assets/sprites/<id>.png`에 덮어쓴 뒤 `python3 tools/build_atlases.py --only sprites` 실행 → Godot `--import`

#### 공통 스타일 접두어 (모든 프롬프트에 포함됨)
```text
masterpiece, best quality, 2D top-down RPG pixel art sprite, cute 2-head chibi proportion, front-facing standing idle pose, full body centered, crisp dark purple-brown outline, clean cel-shaded pixel lighting from top-left, no ground shadow, flat solid #00FF00 chroma green background, no anti-aliasing, no text, no watermark
```

#### 공통 Negative Prompt (필드 스프라이트 전용)
```text
ground shadow, drop shadow, cast shadow, realistic, 3d render, smooth gradient, blurry, painterly, side view, back view, cropped feet, cropped head, extra limbs, extra fingers, text, watermark, logo, speech bubble, props on floor, grass, background scenery, complex background, frame, border
```

### 전 40종 개별 프롬프트 (`assets/sprites/<id>.png`)

| # | 파일명 (`id`) | 역할 | PixAI 프롬프트 |
|---|---|---|---|
| 1 | `arena_host` | 트기장 사회자 | `2D top-down RPG pixel art sprite, cute 2-head chibi, front-facing standing full body, crisp dark outline, no shadow, solid #00FF00 background, 1boy, cheerful tournament MC host, neatly combed blonde hair, bright blue eyes, gold tuxedo jacket over white dress shirt, black bow tie, black slacks, confident friendly smile, centered` |
| 2 | `challenger` | 도전자 | `2D top-down RPG pixel art sprite, cute 2-head chibi, front-facing standing full body, crisp dark outline, no shadow, solid #00FF00 background, 1boy, cool young rival gamer, messy dark navy hair, sharp dark eyes, charcoal hoodie with hood up, black cargo pants, sneakers, determined smirk, centered` |
| 3 | `champ` | 트기장 챔피언 | `2D top-down RPG pixel art sprite, cute 2-head chibi, front-facing standing full body, crisp dark outline, no shadow, solid #00FF00 background, 1boy, charismatic arena champion, spiky golden blonde hair, royal purple and gold trimmed jacket over cream vest, dark trousers, energetic grin, centered` |
| 4 | `combo_sage` | 콤보 현자 | `2D top-down RPG pixel art sprite, cute 2-head chibi, front-facing standing full body, crisp dark outline, no shadow, solid #00FF00 background, 1boy, wise elderly sage, long flowing white hair and full white beard, pristine white and gold ornate robe, holding gnarled wooden staff, calm gentle expression, centered` |
| 5 | `cub` | 아기 사자 | `2D top-down RPG pixel art sprite, cute chibi baby lion cub mascot, front-facing sitting pose, smaller compact body, crisp dark outline, no shadow, solid #00FF00 background, fluffy golden-orange tuft and tiny mane, big sparkling dark eyes, happy smile, tiny curled tail, adorable, centered` |
| 6 | `dealer` | 룰렛 상인 | `2D top-down RPG pixel art sprite, cute 2-head chibi, front-facing standing full body, crisp dark outline, no shadow, solid #00FF00 background, 1boy, dapper casino roulette merchant, tall black top hat with emerald band, dark hair, emerald green tailored vest and bow tie, black trousers, sly confident grin, centered` |
| 7 | `driver` | 운전자 | `2D top-down RPG pixel art sprite, cute 2-head chibi, front-facing standing full body, crisp dark outline, no shadow, solid #00FF00 background, 1boy, tired calm highway driver, dark grey flat cap, short brown hair, slate-blue work jacket, brown scarf, denim jeans, dark boots, centered` |
| 8 | `elder` | 촌장 | `2D top-down RPG pixel art sprite, cute 2-head chibi, front-facing standing full body, crisp dark outline, no shadow, solid #00FF00 background, 1boy, kind village elder, long silver-white hair and fluffy white beard, muted lavender-purple robe with silver trim, holding curved wooden cane, warm gentle eyes, centered` |
| 9 | `fisher` | 낚시꾼 | `2D top-down RPG pixel art sprite, cute 2-head chibi, front-facing standing full body, crisp dark outline, no shadow, solid #00FF00 background, 1boy, relaxed veteran angler, wide woven straw hat, happy closed-eye smile, teal multi-pocket fishing vest over white shirt, blue jeans, bamboo fishing rod with tiny red bobber over shoulder, centered` |
| 10 | `foreman` | 광산 반장 | `2D top-down RPG pixel art sprite, cute 2-head chibi, front-facing standing full body, crisp dark outline, no shadow, solid #00FF00 background, 1boy, burly smiling mine foreman blacksmith, dark steel cap, bright red headband, thick dark mustache, burnt-orange work tee, bare tanned forearms, heavy charcoal leather apron, steel-toed boots, centered` |
| 11 | `guild` | 상인 조합장 | `2D top-down RPG pixel art sprite, cute 2-head chibi, front-facing standing full body, crisp dark outline, no shadow, solid #00FF00 background, 1boy, sharp-witted merchant guildmaster, black fedora hat with gold band, golden monocle with chain, tailored black and gold tailcoat over white ruffled cravat, dark trousers, smug grin, centered` |
| 12 | `hermit` | 얼음 동굴 은둔자 | `2D top-down RPG pixel art sprite, cute 2-head chibi, front-facing standing full body, crisp dark outline, no shadow, solid #00FF00 background, 1boy, mysterious ice cave hermit, snowy white hood and long white beard, pale icy-blue weathered robe, holding frost-tinted wooden staff, peaceful expression, centered` |
| 13 | `icedj` | 빙결 DJ | `2D top-down RPG pixel art sprite, cute 2-head chibi, front-facing standing full body, crisp dark outline, no shadow, solid #00FF00 background, 1girl, cool snowfield DJ, icy white hair, glowing cyan headphones, white and sky-blue winter parka with fur trim, cyan accents, dark winter boots, cool calm smirk, centered` |
| 14 | `keeper` | 탑 관리자 | `2D top-down RPG pixel art sprite, cute 2-head chibi, front-facing standing full body, crisp dark outline, no shadow, solid #00FF00 background, 1boy, stoic tower administrator, neat silver-grey short hair, crisp long silver-white double-breasted coat over dark vest, grey trousers, black boots, composed expression, centered` |
| 15 | `keeper_w` | 창고지기 | `2D top-down RPG pixel art sprite, cute 2-head chibi, front-facing standing full body, crisp dark outline, no shadow, solid #00FF00 background, 1boy, reliable warehouse keeper, grey hair and trimmed beard, brown leather vest over cream work shirt, holding brass keyring at hip, sturdy boots, friendly steady look, centered` |
| 16 | `kid` | 꼬마 | `2D top-down RPG pixel art sprite, cute 2-head chibi, front-facing standing full body, slightly shorter child height, crisp dark outline, no shadow, solid #00FF00 background, 1boy, energetic village kid, spiky brown hair, bright orange pullover hoodie, dark shorts, sneakers, cheerful wide smile, centered` |
| 17 | `librarian` | 서고지기 메이드 | `2D top-down RPG pixel art sprite, cute 2-head chibi, front-facing standing full body, crisp dark outline, no shadow, solid #00FF00 background, 1girl, quiet castle librarian maid, soft lavender bob hair, white frilly maid headband, dark plum-violet maid dress with white apron, hugging small brown leather book, gentle shy smile, centered` |
| 18 | `lion` | 사돌이 | `2D top-down RPG pixel art sprite, cute 2-head chibi mascot, front-facing standing full body, crisp dark outline, no shadow, solid #00FF00 background, friendly golden-orange lion mascot, fluffy layered orange-red mane, sparkling dark eyes, cheerful smile, bright red scarf tied around neck, brown adventurer vest, cute boots, curled tail, centered` |
| 19 | `luna` | 루나 | `2D top-down RPG pixel art sprite, cute 2-head chibi, front-facing standing full body, crisp dark outline, no shadow, solid #00FF00 background, 1girl, white-haired fox kemonomimi girl, fluffy white fox ears with pink inner ears, long white twintails dipping into crimson-red tips with red ribbons, sharp crimson eyes, small black headset mic, black and crimson frilly gothic dress, fluffy white-and-red fox tail, playful confident smile, centered` |
| 20 | `magician` | 룰렛 마술사 | `2D top-down RPG pixel art sprite, cute 2-head chibi, front-facing standing full body, crisp dark outline, no shadow, solid #00FF00 background, 1boy, flamboyant stage magician, tall dark top hat with crimson ribbon, dark purple-lined black cape and tailcoat, crimson vest, gold trim, confident theatrical grin, centered` |
| 21 | `maid` | 성의 메이드 | `2D top-down RPG pixel art sprite, cute 2-head chibi, front-facing standing full body, crisp dark outline, no shadow, solid #00FF00 background, 1girl, neat scarlet castle maid, sleek silver-white hair, white frilly maid headdress, classic black maid dress with crisp white apron and bow, polite calm smile, centered` |
| 22 | `merchant` | 상인 | `2D top-down RPG pixel art sprite, cute 2-head chibi, front-facing standing full body, crisp dark outline, no shadow, solid #00FF00 background, 1boy, cheerful market trader, brown cloth headscarf bandana, warm smile, reddish-brown leather apron over cream tunic, dark trousers, sturdy boots, centered` |
| 23 | `metronome` | 메트로놈 장인 | `2D top-down RPG pixel art sprite, cute 2-head chibi, front-facing standing full body, crisp dark outline, no shadow, solid #00FF00 background, 1boy, seasoned metronome craftsman, neatly combed silver-grey hair and mustache, brown leather craftsman apron over white rolled-sleeve shirt, dark trousers, focused warm smile, centered` |
| 24 | `mine_brother` | 광부 동생 | `2D top-down RPG pixel art sprite, cute 2-head chibi, front-facing standing full body, crisp dark outline, no shadow, solid #00FF00 background, 1boy, eager young miner boy, yellow safety helmet with tiny round headlamp, red bandana scarf, blue overalls over brown shirt, holding small steel pickaxe, bright determined smile, centered` |
| 25 | `miner` | 광부 | `2D top-down RPG pixel art sprite, cute 2-head chibi, front-facing standing full body, crisp dark outline, no shadow, solid #00FF00 background, 1boy, sturdy mine worker, yellow hard hat with headlamp, brown beard stubble, dark charcoal work overalls over tan shirt, heavy work gloves and boots, dependable smile, centered` |
| 26 | `miner_ghost` | 수정 광부 | `2D top-down RPG pixel art sprite, cute 2-head chibi ghost, front-facing floating pose, crisp glowing cyan-blue #3288b8 outline, no shadow, solid #00FF00 background, translucent pale ice-blue spectral miner spirit, glowing miner helmet with bright crystal headlamp, tapering ghostly wispy tail instead of legs, gentle melancholy expression, centered` |
| 27 | `player` | 신입 (주인공 기본) | `2D top-down RPG pixel art sprite, cute 2-head chibi, front-facing standing full body, crisp dark outline, no shadow, solid #00FF00 background, 1boy, youthful challenger, short dark brown hair, bright crimson red pullover hoodie with hood up, black gaming headset over hood, blue jeans, red-and-white sneakers, bright determined smile, centered` |
| 28 | `postman` | 우체부 | `2D top-down RPG pixel art sprite, cute 2-head chibi, front-facing standing full body, crisp dark outline, no shadow, solid #00FF00 background, 1boy, diligent village postman, dark green peaked cap, tidy forest-green postal uniform jacket with gold buttons, brown leather messenger satchel strap across chest, dark boots, friendly expression, centered` |
| 29 | `prop_chest` | 보물 상자 | `2D top-down RPG pixel art prop sprite, closed ornate wooden treasure chest, front-facing slightly elevated RPG view, crisp dark outline, no shadow, solid #00FF00 background, rich warm oak wood planks, polished gold metal bands and corner rivets, large central gold keyhole clasp, clean cel-shaded highlight, centered` |
| 30 | `prop_sign` | 표지판 | `2D top-down RPG pixel art prop sprite, wooden RPG town signpost, front-facing, crisp dark outline, no shadow, no grass, no dirt base, solid #00FF00 background, horizontal weathered oak board nailed to single vertical wooden post, subtle etched horizontal lines mimicking writing, clean edges, centered` |
| 31 | `ranger` | 호수 관리인 | `2D top-down RPG pixel art sprite, cute 2-head chibi, front-facing standing full body, crisp dark outline, no shadow, solid #00FF00 background, 1boy, calm lake park ranger, olive-green wide-brimmed ranger hat, matching olive utility vest and trousers, khaki shirt, leather belt, dependable calm smile, centered` |
| 32 | `reed_kid` | 갈대숲 아이 | `2D top-down RPG pixel art sprite, cute 2-head chibi, front-facing standing full body, slightly shorter child height, crisp dark outline, no shadow, solid #00FF00 background, 1boy, shy lakeside child, fluffy light brown hair, simple mint-green tunic with rope belt, tan shorts, tiny boots, curious gentle eyes, centered` |
| 33 | `remilia` | REMILIA | `2D top-down RPG pixel art sprite, cute 2-head chibi, front-facing standing full body, crisp dark outline, no shadow, solid #00FF00 background, 1girl, charismatic gothic rhythm game champion, silky long pale silver-lavender hair, sharp crimson red eyes, small dark red-black bat wings behind back, crimson military gothic coat-dress with gold epaulettes and black belt, dark boots, confident smirk, centered` |
| 34 | `rest_clerk` | 톨게이트 직원 | `2D top-down RPG pixel art sprite, cute 2-head chibi, front-facing standing full body, crisp dark outline, no shadow, solid #00FF00 background, 1boy, polite highway tollgate clerk, navy blue peaked uniform cap with silver badge, crisp navy blue service jacket with silver buttons and dark tie, matching slacks, neat attentive look, centered` |
| 35 | `snow` | 설원 주민 | `2D top-down RPG pixel art sprite, cute 2-head chibi, front-facing standing full body, crisp dark outline, no shadow, solid #00FF00 background, 1boy, cozy snowfield villager, white knitted pom-pom beanie hat, crimson-red padded winter coat with white fluffy fur trim, warm navy scarf, brown snow boots, cheerful rosy smile, centered` |
| 36 | `spelunker` | 탐험가 | `2D top-down RPG pixel art sprite, cute 2-head chibi, front-facing standing full body, crisp dark outline, no shadow, solid #00FF00 background, 1boy, curious cave explorer, tan safari pith helmet, khaki explorer jacket with utility pockets and rolled sleeves, brown belt, explorer boots, eager bright grin, centered` |
| 37 | `trainee` | 광산 수습생 | `2D top-down RPG pixel art sprite, cute 2-head chibi, front-facing standing full body, crisp dark outline, no shadow, solid #00FF00 background, 1boy, cheerful mine apprentice, bright yellow safety helmet with round headlamp, neat black bangs, burnt-orange work shirt, grey trousers, holding small silver wrench in hand, friendly smile, centered` |
| 38 | `villager` | 주민 | `2D top-down RPG pixel art sprite, cute 2-head chibi, front-facing standing full body, crisp dark outline, no shadow, solid #00FF00 background, 1boy, friendly town villager, tousled light brown hair, sky-blue short-sleeved shirt, tan casual trousers, brown shoes, warm approachable smile, centered` |
| 39 | `watcher` | 관전 고수 | `2D top-down RPG pixel art sprite, cute 2-head chibi, front-facing standing full body, crisp dark outline, no shadow, solid #00FF00 background, 1boy, quiet pro rhythm game spectator, tidy black hair, round dark-rimmed glasses, dark navy casual jacket over charcoal shirt, black trousers, composed analytical gaze, centered` |
| 40 | `wrecker` | 렉카 기사 | `2D top-down RPG pixel art sprite, cute 2-head chibi, front-facing standing full body, crisp dark outline, no shadow, solid #00FF00 background, 1boy, cool highway tow truck driver, spiky black hair with gold-rimmed sunglasses resting on brow, dark studded leather jacket over bright safety-orange tee, dark jeans, confident smirk, centered` |

---

## 6. 무료 오픈소스 도트 · 스프라이트 도구 파이프라인 (유료 API 키 없음)

일러스트 외에 **필드 캐릭터·아이콘·소품 도트 시트**를 추가로 제작하거나 수정할 때 아래 무료 오픈소스 도구를 바로 조합해 쓸 수 있습니다.

| 도구 | 라이선스 | 용도 |
|---|---|---|
| [pixel-asset-gen](https://github.com/MozeeB/pixel-asset-gen) | MIT | `python generate_assets.py --look vivid --godot`으로 아이콘·소품·타일 207종 즉시 생성 (본 프로젝트의 코인·별똥별 등 UI 보조 아이콘에 활용) |
| [pixel-cat](https://github.com/pyros-projects/pixel-cat) | MIT | 네트워크 호출 없는 오프라인 이미지→도트 격자 변환 |
| [codixel](https://github.com/mankidev/codixel) | MIT | 참고 그림을 코드로 픽셀화하고 뼈대 기반으로 변형 |
| [nb3-pixel-character-craft](https://github.com/cayden970207/nb3-pixel-character-craft) | CC0 + MIT | 8방향 보행 IK 시트 제작 (Mode B 무료) |
| [SpriteCast](https://github.com/Sunghwan0112/spritecast) | MIT (동작 CC0) | 3D 마네킹 기반 동작 프리뷰 및 수동 도트 출력 |
| [Pixelorama](https://github.com/Orama-Interactive/Pixelorama) | MIT | 무료 오픈소스 도트 편집기 (`winget install pixelorama`) |
