extends Node2D
## 알만툴 스타일 격자 이동 플레이어. 방향키로 한 칸씩 이동, Z로 앞 칸 조사, X로 메뉴.
## 바위는 밀 수 있고, 얼음 위에서는 막힐 때까지 미끄러진다.

const MOVE_TIME := 0.16
const SLIDE_TIME := 0.09
const DIRECTIONS := {
	"move_up": Vector2i.UP,
	"move_down": Vector2i.DOWN,
	"move_left": Vector2i.LEFT,
	"move_right": Vector2i.RIGHT,
}

var facing := Vector2i.DOWN:
	set(v):
		facing = v
		queue_redraw()
var moving := false
var _bob := 0.0
var _tween: Tween

@onready var field: Field = owner


func _can_act() -> bool:
	return not moving and not Dialogue.is_open and not Game.busy


func _process(_delta: float) -> void:
	if not _can_act():
		return
	for action in DIRECTIONS:
		if Input.is_action_pressed(action):
			step(DIRECTIONS[action])
			return


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo() or not _can_act():
		return
	if event.is_action_pressed("interact"):
		var target := field.actor_at(Field.pos_to_cell(position) + facing)
		if target and target.on_interact.is_valid():
			get_viewport().set_input_as_handled()
			Game.run_event(target.on_interact)
	elif event.is_action_pressed("cancel"):
		get_viewport().set_input_as_handled()
		Game.open_menu()


func step(dir: Vector2i) -> void:
	facing = dir
	var to := Field.pos_to_cell(position) + dir
	var actor := field.actor_at(to)
	if actor and actor.is_blocking():
		if actor.kind == "boulder":
			await _push(actor, dir)
		elif actor.on_bump.is_valid():
			Game.run_event(actor.on_bump)
		return
	if field.is_blocked(to):
		return
	await _move_to(to, MOVE_TIME)
	await _arrive(to, dir)


func _move_to(to: Vector2i, time: float) -> void:
	moving = true
	_bob = 3.0
	queue_redraw()
	_tween = create_tween()
	_tween.tween_property(self, "position", Field.cell_to_pos(to), time)
	await _tween.finished
	_bob = 0.0
	queue_redraw()
	moving = false


func _arrive(cell: Vector2i, dir: Vector2i) -> void:
	for a in field.actors_at(cell):
		if a.on_step.is_valid():
			# 기다리지 않는다: 문이면 이 맵(과 플레이어)이 지워진다
			Game.run_event(a.on_step)
			return
	# 얼음: 막히거나 얼음이 끝날 때까지 미끄러진다
	if field.is_ice(cell) and is_inside_tree():
		var next := cell + dir
		if not field.is_blocked(next) and field.actor_at(next) == null:
			await _move_to(next, SLIDE_TIME)
			await _arrive(next, dir)


## 이동을 멈추고 바로 옮긴다 (교통사고, 텔레포트)
func reset_to(cell: Vector2i, dir: Vector2i) -> void:
	if _tween:
		_tween.kill()
	moving = false
	_bob = 0.0
	position = Field.cell_to_pos(cell)
	facing = dir
	var camera: Camera2D = $Camera2D
	camera.reset_smoothing()


func _push(boulder: Actor, dir: Vector2i) -> void:
	var to := boulder.cell + dir
	if field.is_blocked(to) or field.is_ice(to):
		return
	for a in field.actors_at(to):
		if a.kind != "plate":
			return
	moving = true
	var tween := create_tween()
	tween.tween_property(boulder, "position", Field.cell_to_pos(to), MOVE_TIME)
	await tween.finished
	boulder.cell = to
	for a in field.actors.get_children():
		if a is Actor and a.kind == "plate":
			a.queue_redraw()
	moving = false
	Game.run_event(field.script_obj.on_boulder_moved)


func _draw() -> void:
	Cast.draw_person(self, Cast.get_person("player"), facing, 1.0, _bob)
