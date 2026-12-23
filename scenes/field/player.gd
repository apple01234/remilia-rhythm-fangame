extends Node2D
## 알만툴 스타일 격자 이동 플레이어 + 4방향 보행/상호작용/밀기/미끄럼/피격 스프라이트 아틀라스 애니메이션.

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
var _step_parity := 0
var _anim_state := "idle" # idle, walk, interact, push, slide, hurt
var _action_timer := 0.0
var _idle_time := 0.0

@onready var field: Field = owner


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _can_act() -> bool:
	return not moving and not Dialogue.is_open and not Game.busy


func play_action(state: String, duration := 0.28) -> void:
	_anim_state = state
	_action_timer = maxf(_action_timer, duration)
	queue_redraw()


func _process(delta: float) -> void:
	_idle_time += delta
	if _action_timer > 0.0:
		_action_timer = maxf(0.0, _action_timer - delta)
		if _action_timer <= 0.0 and not moving:
			_anim_state = "idle"
			queue_redraw()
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
		var target_cell := Field.pos_to_cell(position) + facing
		var target := field.actor_at(target_cell)
		if target and target.on_interact.is_valid():
			get_viewport().set_input_as_handled()
			play_action("interact", 0.26)
			field.spawn_vfx("interact_ring", Field.cell_to_pos(target_cell), 0.65, 1.15, 0.28)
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
	await _move_to(to, MOVE_TIME, "walk")
	await _arrive(to, dir)


func _move_to(to: Vector2i, time: float, mode := "walk") -> void:
	moving = true
	_step_parity = 1 - _step_parity
	_anim_state = mode
	_bob = 2.0 if mode == "walk" else 0.0
	if mode == "walk":
		field.spawn_vfx("step_dust", position + Vector2(0, 14), 0.45, 0.85, 0.24)
	elif mode == "slide":
		field.spawn_vfx("ice_sparkle", position + Vector2(0, 12), 0.55, 1.05, 0.28)
	queue_redraw()
	_tween = create_tween()
	_tween.tween_property(self, "position", Field.cell_to_pos(to), time)
	await _tween.finished
	_bob = 0.0
	if _action_timer <= 0.0:
		_anim_state = "idle"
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
			await _move_to(next, SLIDE_TIME, "slide")
			await _arrive(next, dir)


## 이동을 멈추고 바로 옮긴다 (교통사고, 텔레포트)
func reset_to(cell: Vector2i, dir: Vector2i) -> void:
	if _tween:
		_tween.kill()
	moving = false
	_bob = 0.0
	_anim_state = "idle"
	_action_timer = 0.0
	position = Field.cell_to_pos(cell)
	facing = dir
	queue_redraw()
	if field != null and field.has_method("teleport_camera"):
		field.teleport_camera()
	else:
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
	_anim_state = "push"
	_action_timer = MOVE_TIME + 0.08
	field.spawn_vfx("step_dust", boulder.position + Vector2(0, 12), 0.6, 1.15, 0.30)
	queue_redraw()
	var tween := create_tween()
	tween.tween_property(boulder, "position", Field.cell_to_pos(to), MOVE_TIME)
	await tween.finished
	boulder.cell = to
	for a in field.actors.get_children():
		if a is Actor and a.kind == "plate":
			a.queue_redraw()
	_anim_state = "idle"
	queue_redraw()
	moving = false
	Game.run_event(field.script_obj.on_boulder_moved)


func _frame_info() -> Array:
	# [frame_key, flip_h]
	match _anim_state:
		"interact":
			return ["interact", facing == Vector2i.LEFT]
		"push":
			return ["push", facing == Vector2i.LEFT]
		"slide":
			return ["slide", facing == Vector2i.LEFT]
		"hurt":
			return ["hurt", false]
	var step_idx := (1 if _step_parity == 0 else 3) if _anim_state == "walk" else 0
	if facing == Vector2i.UP:
		return ["up_%d" % step_idx, false]
	if facing == Vector2i.LEFT:
		return ["left_%d" % step_idx, false]
	if facing == Vector2i.RIGHT:
		return ["left_%d" % step_idx, true]
	return ["down_%d" % step_idx, false]


func _draw() -> void:
	var info := _frame_info()
	var tex := ArcadeTheme.sprite("player_anim", String(info[0]))
	if tex != null:
		draw_circle(Vector2(0, 18), 12, Color(0, 0, 0, 0.28))
		var rect := Rect2(-24, -28 - _bob, 48, 48)
		if bool(info[1]):
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1.0, 1.0))
			draw_texture_rect(tex, rect, false)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			draw_texture_rect(tex, rect, false)
		return
	if not ArcadeTheme.draw_field_sprite(self, "player", facing, _bob):
		Cast.draw_person(self, Cast.get_person("player"), facing, 1.0, _bob)
