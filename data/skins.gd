class_name Skins
## 각 마을 상점에서 포인트(P)로 구매·장착할 수 있는 캐릭터 도트 스킨 및 노트/레인 스킨.

const CHAR_SKINS := {
	"char_default": {
		"name": "진홍 후드 (기본)",
		"shop": "town",
		"price": 0,
		"desc": "처음부터 입고 있는 진홍색 후드와 헤드셋.",
		"hood_hi": Color("#ff5b6c"),
		"hood_mid": Color("#d42c3e"),
		"hood_lo": Color("#8e1828"),
		"light": Color(1.0, 0.94, 0.84),
	},
	"char_lion": {
		"name": "사돌단 골드 후드",
		"shop": "town",
		"price": 120,
		"desc": "사돌단 공식 굿즈 후드. 따뜻한 황금빛 포인트가 특징.",
		"hood_hi": Color("#ffd768"),
		"hood_mid": Color("#e09b28"),
		"hood_lo": Color("#945a12"),
		"light": Color(1.0, 0.90, 0.62),
	},
	"char_luna": {
		"name": "루나 미드나잇 후드",
		"shop": "town",
		"price": 150,
		"desc": "루나 스타일의 딥퍼플 & 루비 배색 후드.",
		"hood_hi": Color("#c86eff"),
		"hood_mid": Color("#7c38c2"),
		"hood_lo": Color("#461c74"),
		"light": Color(0.95, 0.78, 1.0),
	},
	"char_gold": {
		"name": "황금 시장 에메랄드 자켓",
		"shop": "market",
		"price": 220,
		"desc": "황금 시장 인기 1위 의상. 산뜻한 민트 에메랄드 컬러.",
		"hood_hi": Color("#6ef2c4"),
		"hood_mid": Color("#26b889"),
		"hood_lo": Color("#136b52"),
		"light": Color(0.76, 1.0, 0.90),
	},
	"char_frost": {
		"name": "백금 설원 프로스트 파카",
		"shop": "snow",
		"price": 280,
		"desc": "눈보라 속에서도 끄떡없는 시안 블루 방한 파카.",
		"hood_hi": Color("#8be4ff"),
		"hood_mid": Color("#3898e0"),
		"hood_lo": Color("#1c528c"),
		"light": Color(0.78, 0.94, 1.0),
	},
	"char_scarlet": {
		"name": "스칼렛 군주 코트",
		"shop": "castle",
		"price": 400,
		"desc": "스칼렛 성 정식 도전자에게만 허락되는 짙은 진홍 예복.",
		"hood_hi": Color("#ff3b6b"),
		"hood_mid": Color("#a80e34"),
		"hood_lo": Color("#54061c"),
		"light": Color(1.0, 0.68, 0.74),
	},
}

const NOTE_SKINS := {
	"note_classic": {
		"name": "클래식 블루 (기본)",
		"shop": "town",
		"price": 0,
		"index": 0,
		"desc": "화이트 & 스카이블루의 가장 익숙한 기본 노트 스킨.",
		"outer": Color(0.95, 0.95, 0.95),
		"inner": Color(0.45, 0.7, 1.0),
	},
	"note_scarlet": {
		"name": "스칼렛 루비 노트",
		"shop": "town",
		"price": 140,
		"index": 1,
		"desc": "아이보리 & 루비 크림슨 조합. 어두운 레인에서 선명해요.",
		"outer": Color(0.98, 0.92, 0.90),
		"inner": Color(0.95, 0.24, 0.38),
	},
	"note_gold": {
		"name": "골드 아케이드 노트",
		"shop": "market",
		"price": 200,
		"index": 3,
		"desc": "황금 시장 한정 제작. 묵직한 골드 & 앰버 배색.",
		"outer": Color(1.0, 0.95, 0.78),
		"inner": Color(1.0, 0.72, 0.22),
	},
	"note_ice": {
		"name": "아이스 크리스탈 노트",
		"shop": "snow",
		"price": 240,
		"index": 2,
		"desc": "설원의 얼음처럼 시원하고 눈에 잘 띄는 시안 & 사파이어.",
		"outer": Color(0.84, 0.96, 1.0),
		"inner": Color(0.32, 0.72, 1.0),
	},
	"note_neon": {
		"name": "네온 펄스 노트",
		"shop": "castle",
		"price": 350,
		"index": 4,
		"desc": "민트 & 마젠타의 강렬한 대비. 고속 패턴 가독성에 특화.",
		"outer": Color(0.42, 0.98, 0.82),
		"inner": Color(0.96, 0.38, 0.88),
	},
	"note_circle_prism": {
		"name": "스칼렛 써클 노트",
		"shop": "town",
		"price": 120,
		"index": 1,
		"shape": 1,
		"desc": "둥근 아케이드/리듬 원형 노트! 어떤 배속에서도 겹침 없이 선명하게 읽혀요.",
		"outer": Color(0.98, 0.92, 0.90),
		"inner": Color(0.95, 0.24, 0.38),
	},
}

const SHOP_TITLES := {
	"town": "사돌 마을 스킨 샵",
	"market": "황금 시장 스킨 부티크",
	"snow": "백금 설원 의상 상점",
	"castle": "스칼렛 성 보급 상점",
	"all": "전체 스킨 상점",
}


static func shop_items(shop_id: String) -> Array:
	var out := []
	for id in CHAR_SKINS:
		var info: Dictionary = CHAR_SKINS[id]
		if info["price"] > 0 and (shop_id == "all" or info["shop"] == shop_id):
			out.append({"id": id, "kind": "char", "info": info})
	for id in NOTE_SKINS:
		var info: Dictionary = NOTE_SKINS[id]
		if info["price"] > 0 and (shop_id == "all" or info["shop"] == shop_id):
			out.append({"id": id, "kind": "note", "info": info})
	return out


static func char_info(id: String) -> Dictionary:
	return CHAR_SKINS.get(id, CHAR_SKINS["char_default"])


static func note_info(id: String) -> Dictionary:
	return NOTE_SKINS.get(id, NOTE_SKINS["note_classic"])


static func name_of(id: String) -> String:
	if CHAR_SKINS.has(id):
		return CHAR_SKINS[id]["name"]
	if NOTE_SKINS.has(id):
		return NOTE_SKINS[id]["name"]
	return id


## 플레이어 도트 스프라이트의 진홍 후드 픽셀만 선택된 스킨의 3단 명암으로 재채색해 캐시한다.
## Lit 2D 조명 머티리얼과 100% 호환되며 CPU 비용은 최초 1회만 든다.
static var _recolor_cache: Dictionary = {}


static func get_player_frame(frame_key: String, skin_id: String) -> Texture2D:
	var base := ArcadeTheme.sprite("player_anim", frame_key)
	if base == null or skin_id == "char_default" or not CHAR_SKINS.has(skin_id):
		return base
	var cache_key := skin_id + "/" + frame_key
	if _recolor_cache.has(cache_key):
		return _recolor_cache[cache_key]
	var img := base.get_image()
	if img == null:
		return base
	img = img.duplicate()
	var info: Dictionary = CHAR_SKINS[skin_id]
	var c_hi: Color = info["hood_hi"]
	var c_mid: Color = info["hood_mid"]
	var c_lo: Color = info["hood_lo"]
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a < 0.5:
				continue
			# 원래 빨간 후드 픽셀 판별 (R이 G·B보다 확연히 높고 피부색보다 채도가 진함)
			var red_dom := c.r - maxf(c.g, c.b)
			if c.r > 0.36 and red_dom > 0.16 and not (c.r > 0.78 and c.g > 0.55 and c.b > 0.40):
				var lum := c.r * 0.6 + c.g * 0.25 + c.b * 0.15
				var dst := c_hi if lum > 0.56 else (c_mid if lum > 0.38 else c_lo)
				img.set_pixel(x, y, Color(dst.r, dst.g, dst.b, c.a))
	var tex := ImageTexture.create_from_image(img)
	_recolor_cache[cache_key] = tex
	return tex
