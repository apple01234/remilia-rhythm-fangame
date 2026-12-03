class_name Field
extends Node2D
## 필드 맵 공통 스크립트. 맵 씬의 루트에 붙인다.
## 구조: Field(이 스크립트) > Ground(TileMapLayer), Actors(Node2D, y정렬) > Player, NPC...

const TILE := 48

@onready var ground: TileMapLayer = $Ground


func _ready() -> void:
	var camera: Camera2D = $Actors/Player/Camera2D
	var rect := ground.get_used_rect()
	camera.limit_left = rect.position.x * TILE
	camera.limit_top = rect.position.y * TILE
	camera.limit_right = rect.end.x * TILE
	camera.limit_bottom = rect.end.y * TILE


static func cell_to_pos(cell: Vector2i) -> Vector2:
	return Vector2(cell * TILE) + Vector2(TILE, TILE) / 2.0


static func pos_to_cell(pos: Vector2) -> Vector2i:
	return Vector2i((pos / TILE).floor())


## 타일이 없거나 타일의 커스텀 데이터 solid가 true면 지나갈 수 없다.
func is_solid(cell: Vector2i) -> bool:
	var data := ground.get_cell_tile_data(cell)
	return data == null or data.get_custom_data("solid")


## 해당 칸에 있는 NPC/적. 없으면 null.
func actor_at(cell: Vector2i) -> Node2D:
	for actor in get_tree().get_nodes_in_group("actors"):
		if pos_to_cell(actor.position) == cell:
			return actor
	return null
