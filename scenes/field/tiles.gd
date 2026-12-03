class_name Tiles
## 맵 레이아웃 문자와 타일. 순서는 assets/tiles/tiles.png(tools/gen_tiles.py)와 같다.
##   .풀 ,꽃 =흙길 T나무 ~물 W벽돌 R지붕 D문 F마루 #바위벽 :광산바닥 r레일 A아스팔트 -차선
##   |가드레일 S눈 I얼음 ^설송 B다리 s모래 G시장바닥 K노점 c동굴바닥 *수정 t대리석
##   X성벽 C레드카펫 P기둥 O어둠 n탁자 L계단 w실내벽

const CHARS := ".,=T~WRDF#:rA-|SI^BsGKc*tXCPOnLw"
const SOLID := "T~WR#|^K*XPOnw"
const COLUMNS := 8
const SIZE := 48

static var _tile_set: TileSet


static func tile_set() -> TileSet:
	if _tile_set == null:
		_tile_set = TileSet.new()
		_tile_set.tile_size = Vector2i(SIZE, SIZE)
		var src := TileSetAtlasSource.new()
		src.texture = load("res://assets/tiles/tiles.png")
		src.texture_region_size = Vector2i(SIZE, SIZE)
		_tile_set.add_source(src, 0)
		for i in CHARS.length():
			src.create_tile(atlas(i))
	return _tile_set


static func atlas(index: int) -> Vector2i:
	return Vector2i(index % COLUMNS, index / COLUMNS)


static func is_solid(ch: String) -> bool:
	return SOLID.contains(ch)
