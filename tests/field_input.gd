extends Node
## 필드 이동 입력 확인: 방향키를 겹쳐 눌렀을 때의 우선순위, 짧게 누른 키 기억, 걷는 속도.
## 실행: godot --headless --path . res://tests/field_input.tscn

const KEYS := {"up": KEY_UP, "down": KEY_DOWN, "left": KEY_LEFT, "right": KEY_RIGHT, "z": KEY_Z}
const SIZE := 13
const START := Vector2i(6, 6)

var fails := 0


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


func key(id: String, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEYS[id]
	event.keycode = KEYS[id]
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func player() -> Node2D:
	return Game.field.player


func me() -> Vector2i:
	return Field.pos_to_cell(player().position)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## 빈 바닥에 walls만 벽으로 두고, 가운데에 플레이어를 세운다
func room(walls: Array = []) -> void:
	for id in KEYS:
		key(id, false)
	await frames(2)
	while player().moving:
		await get_tree().process_frame
	var rows := []
	for y in SIZE:
		var row := ""
		for x in SIZE:
			row += "#" if Vector2i(x, y) in walls or x in [0, SIZE - 1] or y in [0, SIZE - 1] else "."
		rows.append(row)
	Game.field.rows = rows
	player().reset_to(START, Vector2i.DOWN)
	await frames(2)


## 걷기 시작해 다음 칸에 반 넘게 들어설 때까지 기다린다
func mid_step() -> void:
	while not player().moving or player()._move_clock < player()._move_time * 0.6:
		await get_tree().process_frame


func _ready() -> void:
	await get_tree().process_frame
	get_tree().current_scene = null
	Dialogue.auto_advance = true
	GameState.reset()
	Game.busy = true
	await Game.change_map("town", "1")
	Game.busy = false
	for a in Game.field.actors.get_children():
		if a is Actor:
			a.free()

	await room()
	key("right", true)
	await mid_step()
	key("up", true)
	var x := me().x
	await wait_cells(3)
	check(me().x <= x + 1 and me().y <= START.y - 2, "오른쪽을 누른 채 위를 누르면 위로 간다 %s" % me())
	key("up", false)
	var y := me().y
	await wait_cells(3)
	check(me().x >= x + 2 and me().y >= y - 1, "위를 떼면 누르고 있던 오른쪽으로 돌아간다 %s" % me())

	await room()
	key("up", true)
	await mid_step()
	key("right", true)
	await wait_cells(3)
	check(me().x >= START.x + 2 and me().y >= START.y - 2, "위를 누른 채 오른쪽을 누르면 오른쪽으로 간다 %s" % me())

	await room()
	key("right", true)
	await mid_step()
	key("left", true)
	await wait_cells(4)
	check(me().x <= START.x - 1, "반대쪽을 누르면 멈추지 않고 돌아선다 %s" % me())

	# 위쪽이 벽: 나중에 누른 위가 막혀도 오른쪽으로 계속 간다
	var walls := []
	for i in SIZE:
		walls.append(START + Vector2i(i - 6, -1))
	walls.erase(START + Vector2i(3, -1))
	await room(walls)
	key("right", true)
	await frames(1)
	key("up", true)
	await wait_cells(5)
	check(me().x == START.x + 3 and me().y < START.y, "벽을 따라가다 뚫린 곳에서 위로 꺾는다 %s" % me())

	await room([START + Vector2i.UP])
	key("up", true)
	await frames(1)
	key("down", true)
	await mid_step()
	key("down", false)
	key("down", true)
	await wait_cells(1)
	key("up", false)
	key("up", true)
	await wait_cells(4)
	check(me() == START and player().facing == Vector2i.UP, "막힌 방향과 반대 방향을 같이 누르면 떨지 않고 선다 %s" % me())

	# 걷는 중에 짧게 누른 키
	await room()
	key("right", true)
	await mid_step()
	key("right", false)
	key("up", true)
	await frames(1)
	key("up", false)
	await frames(40)
	check(me() == START + Vector2i(1, -1), "걷는 중에 짧게 누른 위를 도착한 뒤 한 칸 걷는다 %s" % me())

	await room()
	key("right", true)
	await frames(1)
	key("right", false)
	await frames(40)
	check(me() == START + Vector2i.RIGHT, "톡 누르면 정확히 한 칸 %s" % me())

	# 걷는 중에 누른 조사 키
	await room()
	var talked := [0]
	var sign_post: Actor = Game.field.script_obj.spawn("sign", START + Vector2i(2, 0))
	sign_post.on_interact = func(): talked[0] += 1
	key("right", true)
	await mid_step()
	key("right", false)
	key("z", true)
	await frames(1)
	key("z", false)
	await frames(30)
	check(talked[0] == 1, "걷는 중에 누른 조사 키가 도착하자마자 한 번 먹힌다 (%d번)" % talked[0])
	sign_post.free()

	# 바위: 계속 누르면 밀면서 따라가고, 더 못 밀면 멈춘다
	await room([START + Vector2i(5, 0)])
	var boulder: Actor = Game.field.script_obj.spawn("boulder", START + Vector2i(1, 0))
	key("right", true)
	await frames(150)
	check(boulder.cell == START + Vector2i(4, 0) and me() == START + Vector2i(3, 0), "바위를 벽까지 민다 %s %s" % [boulder.cell, me()])
	key("up", true)
	await frames(1)
	key("right", false)
	await frames(1)
	key("right", true)
	await frames(8)
	check(me().y < START.y or player().facing == Vector2i.UP, "더 못 미는 바위 앞에서는 함께 누른 위로 비켜 간다 %s" % me())
	boulder.free()

	# 여러 칸을 이어 걸어도 칸마다 멈칫하지 않는다
	await room()
	player().reset_to(Vector2i(1, 6), Vector2i.RIGHT)
	key("right", true)
	var t := 0.0
	while me().x < 11 and t < 5.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	check(absf(t - 9.5 * 0.16) < 0.03 + 2.0 * get_process_delta_time(), "9칸 반을 걷는 시간 %.3f초 (기준 %.3f초)" % [t, 9.5 * 0.16])

	# 걷는 도중 옮겨지면 이전 걸음이 이어지지 않는다
	await room()
	key("right", true)
	await frames(4)
	key("right", false)
	player().reset_to(Vector2i(3, 3), Vector2i.DOWN)
	await frames(30)
	check(me() == Vector2i(3, 3) and not player().moving, "걷다가 순간이동하면 그 자리에 선다 %s" % me())

	# 상하좌우 이동 시 발 먼지 방향(rotation / flip_h) 확인
	await room()
	for pair in [
		[Vector2i.UP, PI * 0.5, false, "위"],
		[Vector2i.DOWN, -PI * 0.5, false, "아래"],
		[Vector2i.LEFT, 0.0, false, "왼쪽"],
		[Vector2i.RIGHT, 0.0, true, "오른쪽"],
	]:
		var before_cnt := Game.field.get_child_count()
		player().reset_to(START, pair[0])
		player().step(pair[0])
		await frames(2)
		var found_dust: Sprite2D = null
		for ch in Game.field.get_children():
			if ch is Sprite2D and ch.get_index() >= before_cnt:
				found_dust = ch
		check(found_dust != null and is_equal_approx(found_dust.rotation, float(pair[1])) and found_dust.flip_h == bool(pair[2]),
			"먼지 방향(%s): rot=%.2f flip_h=%s" % [pair[3], found_dust.rotation if found_dust else -9.0, str(found_dust.flip_h) if found_dust else "null"])
		while player().moving:
			await get_tree().process_frame

	print("DONE fails=%d" % fails)
	Game.stop_bgm()
	OS.delay_msec(150)
	await get_tree().process_frame
	get_tree().quit(1 if fails else 0)


func wait_cells(n: int) -> void:
	var t := 0.0
	while t < n * 0.16:
		await get_tree().process_frame
		t += get_process_delta_time()
