class_name Tiles
## 맵 레이아웃 문자와 그림. tools/gen_tiles.py와 배열 순서를 맞춘다.
##   .풀 ,꽃 =흙길 T나무 ~물 W벽돌 R지붕 D문 F마루 #바위벽 :광산바닥 r레일 A아스팔트 -차선
##   |가드레일 S눈 I얼음 ^설송 B다리 s모래 G시장바닥 K노점 c동굴바닥 *수정 t대리석
##   X성벽 C레드카펫 P기둥 O어둠 n탁자 L계단 w실내벽

const CHARS := ".,=T~WRDF#:rA-|SI^BsGKc*tXCPOnLw"
# 기본 32칸 뒤에 지형마다 북/동/남/서 접속 비트 16가지가 이어진다.
const CONNECTED := "=C~Br"
const NEIGHBORS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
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
		for i in CHARS.length() + 16 * CONNECTED.length():
			src.create_tile(atlas(i))
	return _tile_set


static func atlas(index: int) -> Vector2i:
	return Vector2i(index % COLUMNS, index / COLUMNS)


static func terrain_atlas(tile: String, neighbors: int) -> Vector2i:
	var group := CONNECTED.find(tile)
	if group >= 0:
		return atlas(CHARS.length() + 16 * group + neighbors)
	return atlas(CHARS.find(tile))


static func joins(tile: String, neighbor: String) -> bool:
	match tile:
		"=":
			return neighbor in ["=", "D", "r"]
		"~":
			return neighbor in ["~", "B"]
		"B":
			# 물 쪽에만 난간을 둔다. 부두 안쪽과 육지 입구는 이어진다.
			return neighbor != "~"
	return tile == neighbor


static func is_solid(ch: String) -> bool:
	return SOLID.contains(ch)
