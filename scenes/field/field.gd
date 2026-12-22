class_name Field
extends Node2D
## 맵 하나. data/maps/<map_id>.gd(MapScript)의 레이아웃으로 타일을 깔고, setup()으로 물체를 놓는다.
## Game.change_map()이 만든다.

const TILE := 48
## 레이아웃 속 위치 표시 문자. 그 칸은 MapScript.base_tile()로 깔리고, at("1")로 좌표를 얻는다
const MARKS := "0123456789@$%&!?+<>{}()[]/;_"

var map_id := ""
## 들어올 칸. Vector2i 또는 표시 문자(String)
var spawn: Variant = Vector2i.ZERO
var spawn_cell := Vector2i.ZERO
var spawn_facing := Vector2i.DOWN
var script_obj: MapScript
var rows: Array = []
var marks: Dictionary = {} # 표시 문자 -> [Vector2i, ...]

@onready var ground: TileMapLayer = $Ground
@onready var actors: Node2D = $Actors
@onready var player: Node2D = $Actors/Player


func _ready() -> void:
	script_obj = load("res://data/maps/%s.gd" % map_id).new()
	script_obj.field = self
	var base := script_obj.base_tile()
	for raw: String in script_obj.layout():
		var y := rows.size()
		var row := ""
		for x in raw.length():
			if MARKS.contains(raw[x]):
				if not marks.has(raw[x]):
					marks[raw[x]] = []
				marks[raw[x]].append(Vector2i(x, y))
				row += base
			else:
				row += raw[x]
		rows.append(row)
	spawn_cell = spawn if spawn is Vector2i else marks[spawn][0]
	_paint_ground()
	var camera: Camera2D = $Actors/Player/Camera2D
	var bounds := Vector2(map_size() * TILE)
	var canvas := Vector2(1280, 720)
	# 작은 실내를 조금 확대해 빈 여백을 줄인다. 넓은 필드는 기본 배율로 스크롤한다.
	for zoom in [1.5, 1.25]:
		var scaled := bounds * float(zoom)
		if scaled.x <= canvas.x - 32 and scaled.y <= canvas.y - 32:
			camera.zoom = Vector2.ONE * float(zoom)
			break
	var visible_area := canvas / camera.zoom
	var extra := (visible_area - bounds).max(Vector2.ZERO) / 2.0
	camera.limit_left = floori(-extra.x)
	camera.limit_top = floori(-extra.y)
	camera.limit_right = ceili(bounds.x + extra.x)
	camera.limit_bottom = ceili(bounds.y + extra.y)
	script_obj.setup()
	player.position = cell_to_pos(spawn_cell)
	player.facing = spawn_facing
	camera.reset_smoothing()


func _paint_ground() -> void:
	# NPC와 상자 표시가 길, 선로, 부두 한가운데 놓여도 그림은 연결한다.
	# 충돌, 이동, 미끄럼 판정에는 기존 rows를 사용한다.
	var visual_rows := rows.duplicate()
	for cells in marks.values():
		for cell: Vector2i in cells:
			for direction in [Vector2i.RIGHT, Vector2i.DOWN]:
				var before := tile_at(cell - direction)
				var after := tile_at(cell + direction)
				var surface := ""
				if before in ["=", "C", "B", "r", "-"] and before == after:
					surface = before
				elif (before == "=" and after == "D") or (before == "D" and after == "="):
					surface = "="
				if not surface.is_empty():
					var row: String = visual_rows[cell.y]
					visual_rows[cell.y] = row.substr(0, cell.x) + surface + row.substr(cell.x + 1)
					break
	ground.tile_set = Tiles.tile_set()
	for y in visual_rows.size():
		for x in visual_rows[y].length():
			var cell := Vector2i(x, y)
			var tile: String = visual_rows[y][x]
			assert(Tiles.CHARS.contains(tile), "%s: 알 수 없는 타일 '%s' (%d, %d)" % [map_id, tile, x, y])
			var neighbors := 0
			if Tiles.CONNECTED.contains(tile):
				for side in Tiles.NEIGHBORS.size():
					var adjacent: Vector2i = cell + Tiles.NEIGHBORS[side]
					if Tiles.joins(tile, _read_tile(visual_rows, adjacent)):
						neighbors |= 1 << side
			ground.set_cell(cell, 0, Tiles.terrain_atlas(tile, neighbors))


func map_size() -> Vector2i:
	var w := 0
	for r in rows:
		w = maxi(w, r.length())
	return Vector2i(w, rows.size())


static func cell_to_pos(cell: Vector2i) -> Vector2:
	return Vector2(cell * TILE) + Vector2(TILE, TILE) / 2.0


static func pos_to_cell(pos: Vector2) -> Vector2i:
	return Vector2i((pos / TILE).floor())


func tile_at(cell: Vector2i) -> String:
	return _read_tile(rows, cell)


static func _read_tile(tile_rows: Array, cell: Vector2i) -> String:
	if cell.y < 0 or cell.y >= tile_rows.size() or cell.x < 0 or cell.x >= tile_rows[cell.y].length():
		return "O"
	return tile_rows[cell.y][cell.x]


func actors_at(cell: Vector2i) -> Array:
	var found := []
	for a in actors.get_children():
		if a is Actor and not a.is_queued_for_deletion() and a.cell == cell:
			found.append(a)
	return found


## 막고 있는 물체 또는 조사할 수 있는 물체. 없으면 null.
func actor_at(cell: Vector2i) -> Actor:
	var fallback: Actor = null
	for a in actors_at(cell):
		if a.is_blocking():
			return a
		if a.on_interact.is_valid():
			fallback = a
	return fallback


## 사람이나 바위가 이 칸에 들어갈 수 없으면 true
func is_blocked(cell: Vector2i) -> bool:
	if Tiles.is_solid(tile_at(cell)):
		return true
	for a in actors_at(cell):
		if a.is_blocking():
			return true
	return false


func is_ice(cell: Vector2i) -> bool:
	return tile_at(cell) == "I"
