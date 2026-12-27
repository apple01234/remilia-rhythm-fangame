extends Node
## 보스를 이기면 바로 옆에 래더 게이트가 열리는지 확인한다.
## 실행: godot --headless --path . res://tests/boss_gate.tscn

## [맵, 전투, 도전 조건 아이템, 도전 조건 플래그]
const ROOMS := [
	["mine_boss", "b03", "", ""],
	["highway_3", "b04", "blackbox", ""],
	["lake_dock", "b06", "silver_scale", ""],
	["market_hall", "b07", "trade_5", ""],
	["arena", "b08", "arena_ticket", "arena_entered"],
	["ice_stage", "b09", "", ""],
	["cave_boss", "b10", "", ""],
	["tower_top", "b11", "", ""],
	["noodle_temple", "b13", "", ""],
]
const SIDES := [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

var fails := 0


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


func boss() -> Vector2i:
	return Game.field.marks["1"][0]


func me() -> Vector2i:
	return Field.pos_to_cell(Game.field.player.position)


## 보스 양옆의 래더 게이트
func gates() -> Array:
	var found := []
	for side in [Vector2i.LEFT, Vector2i.RIGHT]:
		for a in Game.field.actors_at(boss() + side):
			if a.kind == "portal":
				found.append(a)
	return found


func enter(map: String, to: Variant) -> void:
	Game.busy = true
	await Game.change_map(map, to)
	Game.busy = false


func idle() -> void:
	for i in 3:
		await get_tree().process_frame
	while Game.busy or Dialogue.is_open or Game.field.player.moving:
		await get_tree().process_frame


func win_from(room: Array, side: Vector2i) -> void:
	GameState.reset()
	if room[2] != "":
		GameState.items[room[2]] = 1
	if room[3] != "":
		GameState.flags[room[3]] = true
	await enter(room[0], "2")
	Game.field.player.reset_to(boss() + side, -side)
	check(gates().is_empty(), "%s: 이기기 전에는 게이트가 없다" % room[0])
	await Game.run_event(Game.field.actor_at(boss()).on_interact)
	await idle()
	var opened := gates()
	check(GameState.won(room[1]) and opened.size() == 1, "%s: 이기면 보스 옆에 게이트 하나가 열린다" % room[0])
	if opened.is_empty():
		return
	var cell: Vector2i = opened[0].cell
	check(cell != me() and not Game.field.is_blocked(cell), "%s: 플레이어와 겹치지 않고 밟을 수 있다 %s" % [room[0], cell])

	# 다시 들어와도 같은 자리에 있고, 밟으면 고른 지역으로 간다
	await enter(room[0], "2")
	opened = gates()
	check(opened.size() == 1 and opened[0].cell == cell, "%s: 다시 들어와도 같은 자리에 있다" % room[0])
	Game.field.player.reset_to(cell + Vector2i.DOWN, Vector2i.UP)
	await Game.field.player.step(Vector2i.UP)
	await idle()
	check(Game.field.map_id == "town" and me() == Game.field.marks["+"][0], "%s: 밟으면 고른 지역으로 이동한다" % room[0])


## 실제 전투처럼 필드를 트리에서 뺐다가 되돌린다
func check_field_return() -> void:
	GameState.reset()
	await enter("mine_boss", "2")
	var f := Game.field
	var lights: int = f._lit_dynamic_lights.size()
	get_tree().root.remove_child(f)
	get_tree().root.add_child(f)
	await get_tree().process_frame
	await get_tree().process_frame
	check(f._lit_dynamic_lights.size() == lights, "전투 뒤 필드 조명 %d개가 돌아온다" % lights)
	check(GameState.post_fx_changed.is_connected(f._apply_post_fx) and GameState.skin_changed.is_connected(f._sync_player_skin_light), "전투 뒤에도 설정 변경이 필드에 적용된다")
	f.script_obj.open_boss_gate()
	check(f._lit_dynamic_lights.size() == lights + (1 if f._lit_root != null else 0), "새로 열린 게이트에 조명이 붙는다")


func _ready() -> void:
	await get_tree().process_frame
	get_tree().current_scene = null
	Dialogue.auto_advance = true
	Dialogue.auto_choice = func(_q: String, _o: Array) -> int: return 0
	Game.debug_auto_win = true
	for room in ROOMS:
		for side in SIDES:
			await win_from(room, side)

	# 최종전은 엔딩 뒤 타이틀로 가므로, 클리어 세이브로 돌아온 왕좌를 확인한다
	GameState.reset()
	await enter("throne", "{")
	check(gates().is_empty(), "throne: 이기기 전에는 게이트가 없다")
	GameState.records["b12"] = {}
	await enter("throne", "{")
	check(gates().size() == 1, "throne: 클리어 뒤에는 REMILIA 옆에 게이트가 있다")
	# 보스 방에는 자기 지역을 포함한 모든 입구와 취소가 표시된다.
	GameState.reset()
	for i in range(2, 12):
		GameState.records["b%02d" % i] = 95.0
	await enter("tower_top", "2")
	Dialogue.auto_choice = func(_q: String, choices: Array) -> int:
		check(choices.size() == World.REGIONS.size() + 1 and Dialogue._choice_panel.position.y >= 0, "전체 게이트 목록이 화면에 들어온다")
		var selected: int = Dialogue._choice_index
		check(choices[selected].contains("스칼렛 성") and choices[selected].contains("[목표]"), "다음 목표 지역이 기본 선택된다")
		return selected
	await Game.field.script_obj.ladder_gate()
	check(Game.field.map_id == "castle_gate", "목표를 선택하면 성 입구에 도착한다")
	await check_field_return()

	print("DONE fails=%d" % fails)
	Game.stop_bgm()
	# --fixed-fps에서도 오디오 스레드가 재생 객체를 정리할 실제 시간을 준다.
	OS.delay_msec(150)
	await get_tree().process_frame
	get_tree().quit(1 if fails else 0)
