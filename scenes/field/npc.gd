extends Node2D
## 말을 거는 NPC. 플레이어가 바라보고 Z를 누르면 대사를 출력한다.

@export var display_name := "주민"
@export var color := Color.SKY_BLUE
@export var lines: PackedStringArray = []


func _ready() -> void:
	add_to_group("actors")


func interact() -> void:
	await Dialogue.show_lines(display_name, Array(lines), color)


func _draw() -> void:
	# 임시 그래픽
	draw_rect(Rect2(-14, -14, 28, 30), color)
	draw_circle(Vector2(0, -20), 11, color.lightened(0.4))
