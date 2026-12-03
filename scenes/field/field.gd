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
	ground.tile_set = Tiles.tile_set()
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var i := Tiles.CHARS.find(row[x])
			assert(i >= 0, "%s: 알 수 없는 타일 '%s' (%d, %d)" % [map_id, row[x], x, y])
			ground.set_cell(Vector2i(x, y), 0, Tiles.atlas(i))
	var camera: Camera2D = $Actors/Player/Camera2D
	var size := map_size()
	# 화면보다 작은 맵은 가운데에 둔다
	var view := Vector2(1280, 720)
	var extra := (view - Vector2(size * TILE)).max(Vector2.ZERO) / 2
	camera.limit_left = int(-extra.x)
	camera.limit_top = int(-extra.y)
	camera.limit_right = int(size.x * TILE + extra.x)
	camera.limit_bottom = int(size.y * TILE + extra.y)
	script_obj.setup()
	player.position = cell_to_pos(spawn_cell)
	player.facing = spawn_facing
	camera.reset_smoothing()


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
	if cell.y < 0 or cell.y >= rows.size() or cell.x < 0 or cell.x >= rows[cell.y].length():
		return "O"
	return rows[cell.y][cell.x]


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
