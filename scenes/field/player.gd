extends Node2D
## 알만툴 스타일 격자 이동 플레이어 + 4방향 보행/상호작용/밀기/미끄럼/피격 스프라이트 아틀라스 애니메이션.
## 방향키를 여러 개 누르면 가장 나중에 누른 키를 따르고, 그 키를 떼면 아직 누르고 있는 이전 키로 돌아간다.

signal _move_ended(id: int)

const MOVE_TIME := 0.16
const DASH_TIME := 0.10
const SLIDE_TIME := 0.09
## 걷는 중에 짧게 누른 키를 도착할 때까지 기억하는 시간(초). 한 칸을 걷는 시간보다 조금 길다
const INPUT_BUFFER := 0.18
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
var _held_dirs: Array[String] = [] # 누르고 있는 방향키. 누른 순서대로, 맨 뒤가 가장 최근
var _queued_dir := Vector2i.ZERO
var _queued_dir_time := 0.0
var _queued_interact_time := 0.0
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _move_time := MOVE_TIME
var _move_clock := 0.0
var _move_id := 0
var _carry := 0.0 # 칸에 도착하고 남은 시간. 바로 이어 걸을 때 다음 칸에 더해 속도를 고르게 한다
var _step_parity := 0
var _anim_state := "idle" # idle, walk, interact, push, slide, hurt
var _action_timer := 0.0
var _idle_time := 0.0
var _prompt: Node2D = null
var _prompt_icon: TextureRect = null

@onready var field: Field = owner


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	use_parent_material = true
	if not GameState.skin_changed.is_connected(queue_redraw):
		GameState.skin_changed.connect(queue_redraw)
	_setup_interact_prompt()


func _setup_interact_prompt() -> void:
	var tex := PluginBridge.make_input_icon_texture("interact")
	if tex == null:
		return
	_prompt = Node2D.new()
	_prompt.z_index = 12
	_prompt.use_parent_material = false
	_prompt.visible = false
	var bg := PanelContainer.new()
	bg.position = Vector2(-13, -13)
	bg.custom_minimum_size = Vector2(26, 26)
	var style := ArcadeTheme.make_pixel_box(Color(0.08, 0.05, 0.14, 0.92), ArcadeTheme.GOLD, 2)
	style.set_content_margin_all(2)
	bg.add_theme_stylebox_override("panel", style)
	_prompt_icon = TextureRect.new()
	_prompt_icon.texture = tex
	_prompt_icon.custom_minimum_size = Vector2(18, 18)
	_prompt_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_prompt_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bg.add_child(_prompt_icon)
	_prompt.add_child(bg)
	add_child(_prompt)


func _update_interact_prompt() -> void:
	if _prompt == null:
		return
	if not _can_act() or field == null:
		_prompt.visible = false
		return
	var target_cell := Field.pos_to_cell(position) + facing
	var target := field.actor_at(target_cell)
	if target != null and target.on_interact.is_valid():
		var bob := sin(_idle_time * 5.0) * 2.5
		var has_mark := target.kind == "person" and bool(target.data.get("mark", false))
		var offset := Vector2(20.0, -48.0 + bob) if has_mark else Vector2(0.0, -40.0 + bob)
		_prompt.global_position = Field.cell_to_pos(target_cell) + offset
		_prompt.visible = true
	else:
		_prompt.visible = false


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
	_track_input(delta)
	_advance_move(delta)
	if _can_act():
		if _queued_interact_time > 0.0 and _interact():
			return
		var dir := _next_direction()
		if dir != Vector2i.ZERO:
			_queued_dir_time = 0.0
			step(dir)
		elif _action_timer <= 0.0 and _anim_state in ["walk", "slide"]:
			_anim_state = "idle"
			queue_redraw()
	_update_interact_prompt()
	_carry = 0.0


## 방향키를 누른 순서와, 걷는 중에 짧게 누른 방향을 기억한다
func _track_input(delta: float) -> void:
	_queued_dir_time = maxf(0.0, _queued_dir_time - delta)
	_queued_interact_time = maxf(0.0, _queued_interact_time - delta)
	for action: String in DIRECTIONS:
		if Input.is_action_just_pressed(action):
			_held_dirs.erase(action)
			_held_dirs.append(action)
			if not Dialogue.is_open and not Game.busy:
				_queued_dir = DIRECTIONS[action]
				_queued_dir_time = INPUT_BUFFER
		elif not Input.is_action_pressed(action):
			_held_dirs.erase(action)
		elif not action in _held_dirs:
			_held_dirs.append(action)


func _next_direction() -> Vector2i:
	if _held_dirs.is_empty():
		return _queued_dir if _queued_dir_time > 0.0 else Vector2i.ZERO
	if _queued_dir_time > 0.0 and _can_walk(_queued_dir):
		return _queued_dir
	var latest: Vector2i = DIRECTIONS[_held_dirs[-1]]
	if _can_walk(latest) or _reacts_to_bump(latest):
		return latest
	# 벽에 막히면 함께 누르고 있는 옆 방향으로 비켜 간다. 반대 방향은 제자리에서 떨게 되므로 뺀다
	for i in range(_held_dirs.size() - 2, -1, -1):
		var other: Vector2i = DIRECTIONS[_held_dirs[i]]
		if other != -latest and _can_walk(other):
			return other
	return latest


func _can_walk(dir: Vector2i) -> bool:
	return not field.is_blocked(Field.pos_to_cell(position) + dir)


## 지금 밀 수 있는 바위나 부딪히면 반응하는 물체인지
func _reacts_to_bump(dir: Vector2i) -> bool:
	var actor := field.actor_at(Field.pos_to_cell(position) + dir)
	if actor == null:
		return false
	return _can_push(actor, dir) if actor.kind == "boulder" else actor.on_bump.is_valid()


func _interact() -> bool:
	_queued_interact_time = 0.0
	var target_cell := Field.pos_to_cell(position) + facing
	var target := field.actor_at(target_cell)
	if target == null or not target.on_interact.is_valid():
		return false
	play_action("interact", 0.26)
	field.spawn_vfx("interact_ring", Field.cell_to_pos(target_cell), 0.65, 1.15, 0.28)
	Game.run_event(target.on_interact)
	return true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if moving and not Dialogue.is_open and not Game.busy and event.is_action_pressed("interact"):
		_queued_interact_time = INPUT_BUFFER
		return
	if not _can_act():
		return
	if event.is_action_pressed("interact"):
		if _interact():
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("cancel"):
		get_viewport().set_input_as_handled()
		Game.open_menu()


func _is_dashing() -> bool:
	return Input.is_key_pressed(KEY_SHIFT)


func step(dir: Vector2i) -> void:
	facing = dir
	var to := Field.pos_to_cell(position) + dir
	var actor := field.actor_at(to)
	if actor and actor.is_blocking():
		if actor.kind == "boulder":
			if _can_push(actor, dir):
				await _push(actor, dir)
		elif actor.on_bump.is_valid():
			Game.run_event(actor.on_bump)
		return
	if field.is_blocked(to):
		return
	if await _move_to(to, DASH_TIME if _is_dashing() else MOVE_TIME, "walk"):
		await _arrive(to, dir)


## 한 칸을 옮긴다. 도중에 reset_to()로 끊기면 false
func _move_to(to: Vector2i, time: float, mode := "walk") -> bool:
	_step_parity = 1 - _step_parity
	if mode == "walk":
		var dust_offset := Vector2(0, 18) if facing == Vector2i.UP else (
			Vector2(0, 6) if facing == Vector2i.DOWN else Vector2(-facing.x * 8.0, 14.0))
		if time < MOVE_TIME:
			field.spawn_vfx("step_dust", position + dust_offset, 0.55, 1.0, 0.20, facing)
		else:
			field.spawn_vfx("step_dust", position + dust_offset, 0.45, 0.85, 0.24, facing)
		if field.has_method("ripple_nearby_water"):
			field.ripple_nearby_water(Field.cell_to_pos(to))
	elif mode == "slide":
		field.spawn_vfx("ice_sparkle", position + Vector2(0, 12), 0.55, 1.05, 0.28)
	return await _start_move(Field.cell_to_pos(to), time, mode)


func _start_move(to: Vector2, time: float, mode: String) -> bool:
	moving = true
	_move_id += 1
	var id := _move_id
	_from = position
	_to = to
	_move_time = time
	_move_clock = _carry
	_carry = 0.0
	_anim_state = mode
	if _move_clock > 0.0:
		position = _from.lerp(_to, minf(1.0, _move_clock / _move_time))
	queue_redraw()
	return id == await _move_ended


func _advance_move(delta: float) -> void:
	if not moving:
		return
	_move_clock += delta
	position = _from.lerp(_to, minf(1.0, _move_clock / _move_time))
	queue_redraw()
	if _move_clock < _move_time:
		return
	_carry = minf(_move_clock - _move_time, _move_time * 0.5)
	moving = false
	_move_ended.emit(_move_id)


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
			if await _move_to(next, SLIDE_TIME, "slide"):
				await _arrive(next, dir)


## 이동을 멈추고 바로 옮긴다 (교통사고, 텔레포트)
func reset_to(cell: Vector2i, dir: Vector2i) -> void:
	var interrupted := moving
	moving = false
	_carry = 0.0
	_queued_dir_time = 0.0
	_queued_interact_time = 0.0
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
	if interrupted:
		_move_ended.emit(0)


func _can_push(boulder: Actor, dir: Vector2i) -> bool:
	var to := boulder.cell + dir
	if field.is_blocked(to) or field.is_ice(to):
		return false
	return field.actors_at(to).all(func(a: Actor) -> bool: return a.kind == "plate")


func _push(boulder: Actor, dir: Vector2i) -> void:
	facing = dir
	var to := boulder.cell + dir
	field.spawn_vfx("step_dust", boulder.position + Vector2(0, 12), 0.6, 1.15, 0.30, dir)
	Game.play_sfx("push", -5.0)
	var tween := create_tween()
	tween.tween_property(boulder, "position", Field.cell_to_pos(to), MOVE_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await _start_move(position, MOVE_TIME, "push")
	tween.kill()
	boulder.cell = to
	for a in field.actors.get_children():
		if a is Actor and a.kind == "plate":
			a.queue_redraw()
	Game.run_event(field.script_obj.on_boulder_moved)


func _is_striding() -> bool:
	return moving and _anim_state == "walk" and _move_clock < _move_time * 0.55


func _frame_info() -> Array:
	# [frame_key, flip_h]
	match _anim_state:
		"interact":
			if facing == Vector2i.UP:
				return ["up_0", false]
			if facing == Vector2i.DOWN:
				return ["down_0", false]
			return ["interact", facing == Vector2i.LEFT]
		"push":
			var push_step := 1 if _step_parity == 0 else 3
			if facing == Vector2i.UP:
				return ["up_%d" % push_step, false]
			if facing == Vector2i.DOWN:
				return ["down_%d" % push_step, false]
			return ["push", facing == Vector2i.LEFT]
		"slide":
			if facing == Vector2i.UP:
				return ["up_0", false]
			if facing == Vector2i.DOWN:
				return ["down_0", false]
			return ["slide", facing == Vector2i.LEFT]
		"hurt":
			return ["hurt", false]
	# 칸의 앞쪽 절반은 발을 내딛고 뒤쪽 절반은 모은다. 계속 걸어도 발이 번갈아 나온다
	var step_idx := (1 if _step_parity == 0 else 3) if _is_striding() else 0
	if facing == Vector2i.UP:
		return ["up_%d" % step_idx, false]
	if facing == Vector2i.LEFT:
		return ["left_%d" % step_idx, false]
	if facing == Vector2i.RIGHT:
		return ["left_%d" % step_idx, true]
	return ["down_%d" % step_idx, false]


func _draw() -> void:
	var info := _frame_info()
	var bob := 0.0
	var lean := Vector2.ZERO
	if moving and _anim_state == "walk":
		var u := clampf(_move_clock / maxf(_move_time, 0.001), 0.0, 1.0)
		bob = sin(u * PI) * 2.0
	elif _anim_state == "push":
		var pu := sin(clampf(_move_clock / maxf(_move_time, 0.001), 0.0, 1.0) * PI)
		lean = Vector2(facing) * (3.5 * pu)
	var tex := Skins.get_player_frame(String(info[0]), GameState.equipped_char_skin)
	if tex != null:
		ArcadeTheme.draw_pixel_shadow(self)
		var rect := Rect2(-24 + lean.x, -28 - bob + lean.y, 48, 48)
		if bool(info[1]):
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1.0, 1.0))
			draw_texture_rect(tex, Rect2(-24 - lean.x, -28 - bob + lean.y, 48, 48), false)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			draw_texture_rect(tex, rect, false)
		return
	if not ArcadeTheme.draw_field_sprite(self, "player", facing, bob):
		Cast.draw_person(self, Cast.get_person("player"), facing, 1.0, bob)
