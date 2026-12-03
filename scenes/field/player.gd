extends Node2D
## 알만툴 스타일 격자 이동 플레이어. 방향키로 한 칸씩 이동, Z/스페이스로 앞 칸 조사.

const MOVE_TIME := 0.16
const DIRECTIONS := {
	"move_up": Vector2i.UP,
	"move_down": Vector2i.DOWN,
	"move_left": Vector2i.LEFT,
	"move_right": Vector2i.RIGHT,
}

var facing := Vector2i.DOWN
var _moving := false

@onready var field: Field = owner


func _can_act() -> bool:
	return not _moving and not Dialogue.is_open and not Game.busy


func _process(_delta: float) -> void:
	if not _can_act():
		return
	for action in DIRECTIONS:
		if Input.is_action_pressed(action):
			_step(DIRECTIONS[action])
			return


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and not event.is_echo() and _can_act():
		var target := field.actor_at(Field.pos_to_cell(position) + facing)
		if target and target.has_method("interact"):
			target.interact()


func _step(dir: Vector2i) -> void:
	facing = dir
	queue_redraw()
	var to := Field.pos_to_cell(position) + dir
	var actor := field.actor_at(to)
	if actor:
		if actor.has_method("on_bump"):
			actor.on_bump()
		return
	if field.is_solid(to):
		return
	_moving = true
	var tween := create_tween()
	tween.tween_property(self, "position", Field.cell_to_pos(to), MOVE_TIME)
	await tween.finished
	_moving = false


func _draw() -> void:
	# 임시 그래픽: 몸통 + 머리 + 바라보는 방향 표시
	draw_rect(Rect2(-14, -14, 28, 30), Color(0.85, 0.15, 0.25))
	draw_circle(Vector2(0, -20), 11, Color(1, 0.85, 0.75))
	var tip := Vector2(facing) * 22
	draw_circle(tip, 5, Color.WHITE)
