class_name MapScript
extends RefCounted
## 맵 하나의 레이아웃과 이벤트. data/maps/<맵 이름>.gd가 이 클래스를 상속한다.
## 알만툴의 "이벤트"에 해당하는 것을 GDScript 함수로 쓴다:
##   func setup(): person("lion", Vector2i(5, 3), talk_lion)
##   func talk_lion(): await say("lion", ["안녕!"])

var field: Field


# ---------------------------------------------------------------- 맵마다 고쳐 쓰는 함수

## 한 줄이 한 행. 문자는 Tiles 참고. Field.MARKS의 문자(숫자, @ 등)는 위치 표시: 그 칸에는 base_tile()이 깔린다
func layout() -> Array:
	return []


## 위치 표시 칸에 깔 타일
func base_tile() -> String:
	return "."


## 물체 배치
func setup() -> void:
	pass


## 맵 이름 (들어올 때 잠깐 표시). 빈 문자열이면 표시하지 않음
func title() -> String:
	return ""


## 필드 BGM 이름 (res://music/<이름>.ogg). 없으면 조용히 넘어간다
func bgm() -> String:
	return ""


## 맵에 들어온 직후 자동으로 실행 (컷신 등)
func on_enter() -> void:
	pass


## 바위를 민 뒤
func on_boulder_moved() -> void:
	pass


## 차에 부딪힘 (구릿빛 고속도로)
func on_accident() -> void:
	GameState.add_var("accidents", 1)
	await Transition.fade_out(0.2)
	field.player.reset_to(field.spawn_cell, field.spawn_facing)
	await Transition.fade_in(0.2)
	Dialogue.toast("교통사고! 입구로 돌아왔다 (%d번째)" % GameState.get_var("accidents"))


# ---------------------------------------------------------------- 물체 만들기

## 레이아웃의 표시 문자 위치 (첫 번째)
func at(mark: String) -> Vector2i:
	assert(field.marks.has(mark), "레이아웃에 '%s' 표시가 없습니다" % mark)
	return field.marks[mark][0]


## 레이아웃의 표시 문자 위치 전부
func all_at(mark: String) -> Array:
	return field.marks.get(mark, [])


func spawn(kind: String, cell: Vector2i, props := {}) -> Actor:
	var a := Actor.new()
	a.kind = kind
	a.cell = cell
	for k in props:
		a.set(k, props[k])
	field.actors.add_child(a)
	return a


## 사람. talk는 말을 걸면 실행할 함수
func person(id: String, cell: Vector2i, talk: Callable, facing := Vector2i.DOWN, mark := false) -> Actor:
	var a := spawn("person", cell, {"look": Cast.get_person(id), "facing": facing})
	a.data = {"id": id, "mark": mark}
	a.on_interact = func():
		a.facing = -field.player.facing
		a.queue_redraw()
		await talk.call()
	return a


## 정해진 대사만 하는 사람
func talker(id: String, cell: Vector2i, lines: Array, facing := Vector2i.DOWN) -> Actor:
	return person(id, cell, func(): await say(id, lines), facing)


func sign_post(cell: Vector2i, lines: Array) -> Actor:
	return spawn("sign", cell, {"on_interact": func(): await narrate(lines)})


## 상자: 한 번만 열린다. reward: {"points": 50} 또는 {"item": "id"} 또는 {"option": "id"}
func chest(cell: Vector2i, flag_id: String, reward: Dictionary) -> Actor:
	var a := spawn("chest", cell, {"data": {"flag": flag_id}})
	a.on_interact = func():
		if flag(flag_id):
			await narrate(["빈 상자다."])
			return
		set_flag(flag_id)
		a.queue_redraw()
		await _give_reward(reward)
	return a


## 반짝이는 물건: 주우면 사라진다. after: 주운 뒤 실행할 함수
func pickup(cell: Vector2i, flag_id: String, reward: Dictionary, after := Callable()) -> Actor:
	if flag(flag_id):
		return null
	var a := spawn("sparkle", cell, {"solid": false})
	a.on_step = func():
		set_flag(flag_id)
		a.queue_free()
		await _give_reward(reward)
		if after.is_valid():
			await after.call()
	return a


## 밟으면 다른 맵으로 (보이지 않음). to: 칸 또는 그 맵의 표시 문자
func door(cell: Vector2i, map: String, to: Variant, facing := Vector2i.DOWN) -> Actor:
	return spawn("door", cell, {"solid": false, "on_step": func(): await go(map, to, facing)})


## 맵 가장자리 출구 (화살표 표시)
func exit_to(cell: Vector2i, dir: Vector2i, map: String, to: Variant) -> Actor:
	var a := door(cell, map, to, dir)
	a.kind = "exit"
	a.data = {"dir": dir}
	return a


## 밟으면 실행되는 보이지 않는 칸
func trigger(cell: Vector2i, event: Callable) -> Actor:
	return spawn("trigger", cell, {"solid": false, "on_step": event})


func terminal(cell: Vector2i, color: Color, use: Callable) -> Actor:
	return spawn("terminal", cell, {"look": {"body": color}, "on_interact": use})


func portal(cell: Vector2i, use: Callable) -> Actor:
	return spawn("portal", cell, {"solid": false, "on_step": use})


func boulder(cell: Vector2i) -> Actor:
	return spawn("boulder", cell)


func plate(cell: Vector2i) -> Actor:
	return spawn("plate", cell, {"solid": false})


## flag가 켜지면 열리는 문
func gate(cell: Vector2i, flag_id: String) -> Actor:
	return spawn("gate", cell, {"data": {"flag": flag_id}})


## 조사하면 flag를 켜고 끄는 레버
func lever(cell: Vector2i, flag_id: String, on_change := Callable()) -> Actor:
	var a := spawn("lever", cell, {"data": {"flag": flag_id}})
	a.on_interact = func():
		set_flag(flag_id, not flag(flag_id))
		_redraw_all()
		Dialogue.toast("철컥!")
		if on_change.is_valid():
			await on_change.call()
	return a


## 빨강/파랑 블록: 수정 스위치를 칠 때마다 올라오고 내려간다
func block(cell: Vector2i, color: String) -> Actor:
	return spawn("block", cell, {"data": {"color": color}})


func crystal(cell: Vector2i) -> Actor:
	var a := spawn("crystal", cell)
	a.on_interact = func():
		var player_cell := Field.pos_to_cell(field.player.position)
		for b in field.actors_at(player_cell):
			if b.kind == "block" and not b.is_raised():
				Dialogue.toast("블록 위에서는 칠 수 없다")
				return
		GameState.set_var("toggle", 1 - GameState.get_var("toggle"))
		_redraw_all()
		Dialogue.toast("띵!")
	return a


## 가로로 오가는 차. min_x~max_x를 돈다. period초마다 한 칸
func car(cell: Vector2i, dir: Vector2i, min_x: int, max_x: int, period: float, color: Color) -> Actor:
	var a := spawn("car", cell, {"look": {"body": color}, "data": {"dir": dir, "min": min_x, "max": max_x, "period": period}})
	a.on_bump = on_accident
	return a


## 룰렛 발판: 숫자가 계속 바뀌고, 밟은 순간의 숫자 칸으로 날아간다
func pad(cell: Vector2i, targets: Array, period := 0.7) -> Actor:
	var a := spawn("pad", cell, {"solid": false, "data": {"targets": targets, "period": period}})
	a.on_step = func():
		var to: Vector2i = a.pad_target()
		await Transition.fade_out(0.12)
		field.player.reset_to(to, field.player.facing)
		await Transition.fade_in(0.12)
	return a


# ---------------------------------------------------------------- 이벤트 도우미

func say(who: String, lines: Array) -> void:
	var p := Cast.get_person(who)
	var text := []
	for l in lines:
		text.append(String(l).replace("{player}", GameState.player_name()))
	await Dialogue.show_lines(Cast.name_of(who), text, p["body"])


func narrate(lines: Array) -> void:
	await say("system", lines)


func ask(who: String, question: String, options: Array) -> int:
	var p := Cast.get_person(who)
	return await Dialogue.choose(Cast.name_of(who), question.replace("{player}", GameState.player_name()), options, p["body"])


func flag(id: String) -> bool:
	return GameState.flag(id)


func set_flag(id: String, value := true) -> void:
	GameState.flags[id] = value


func has_item(id: String) -> bool:
	return GameState.items.get(id, 0) > 0


func give_item(id: String, count := 1) -> void:
	GameState.items[id] = GameState.items.get(id, 0) + count
	Dialogue.toast("%s 획득!" % Items.name_of(id))


func take_item(id: String, count := 1) -> void:
	GameState.items[id] = maxi(0, GameState.items.get(id, 0) - count)
	if GameState.items[id] == 0:
		GameState.items.erase(id)


func give_points(n: int) -> void:
	GameState.points += n
	Dialogue.toast("%d P 획득! (보유 %d P)" % [n, GameState.points])


func _give_reward(reward: Dictionary) -> void:
	if reward.has("points"):
		give_points(reward["points"])
		await narrate(["%d P를 얻었다." % reward["points"]])
	if reward.has("item"):
		give_item(reward["item"])
		await narrate(["%s을(를) 얻었다." % Items.name_of(reward["item"]), Items.desc_of(reward["item"])])
	if reward.has("option"):
		GameState.add_option(reward["option"])
		await narrate(["룰렛 옵션 [%s]을(를) 얻었다!" % Options.name_of(reward["option"]), "메뉴(X)의 옵션 장착에서 낄 수 있다."])


## 스토리 전투. 지면 다시 할지 묻는다. 이기면 true
func battle(id: String) -> bool:
	while true:
		var result: String = await Game.start_battle(id)
		if result == "win":
			return true
		if Battles.get_def(id).get("forced_loss", false):
			return false
		var choice := await ask("lion", "교통사고 났네... 괜찮아? 다시 해 볼까?", ["바로 다시 도전", "정비하고 올게 (메뉴에서 옵션을 바꿀 수 있어)"])
		if choice == 1:
			return false
	return false


func go(map: String, to: Variant, facing := Vector2i.DOWN) -> void:
	await Game.change_map(map, to, facing)


## 화면(CanvasLayer, signal closed)을 열고 닫힐 때까지 기다린다. closed의 값을 돌려준다
func open_screen(path: String) -> Variant:
	var s: Node = load(path).instantiate()
	field.get_tree().root.add_child(s)
	var result = await s.closed
	s.queue_free()
	return result


## 블랙박스 조각 (구릿빛 고속도로에 3개). 다 모으면 블랙박스가 되고 영상을 본다
func blackbox_chip(cell: Vector2i, flag_id: String) -> void:
	pickup(cell, flag_id, {"item": "blackbox_chip"}, func():
		if GameState.items.get("blackbox_chip", 0) < 3:
			await narrate(["블랙박스 조각 %d / 3" % GameState.items["blackbox_chip"]])
			return
		take_item("blackbox_chip", 3)
		give_item("blackbox")
		await narrate([
			"조각 세 개를 맞추자 블랙박스가 켜졌다.",
			"영상 재생... 그날, 래더 매치장.",
			"화면 속 REMILIA가 쓰러진 {player}를 내려다보고 있다.",
			"...웃고 있다. 비웃음이 아니라, 반가운 얼굴로.",
			"소리는 없지만 입 모양이 이렇게 말했다. \"올라와요. 기다릴게요.\"",
		])
	)


## 숨은 아기 사자 (지역마다 하나). 말을 걸면 사자네 집으로 돌아가고, 거기서 보상을 받는다
const CUBS := ["town", "mine", "highway", "lake", "market", "snow", "cave", "tower", "castle"]


func cub(cell: Vector2i, id: String, lines: Array) -> void:
	if flag("cub_" + id):
		return
	var a := person("cub", cell, func(): pass)
	a.on_interact = func():
		await say("cub", lines + ["사자네 집? 거기가 우리 집이야! 먼저 가 있을게!"])
		set_flag("cub_" + id)
		remove(a)
		await narrate(["아기 사자가 사자네 집으로 돌아갔다. (%d / %d)" % [cubs_found(), CUBS.size()]])


static func cubs_found() -> int:
	var n := 0
	for id in CUBS:
		n += 1 if GameState.flag("cub_" + id) else 0
	return n


## 우편 배달 (마을 우체부의 부탁). 편지를 받은 뒤 이 사람에게 말을 걸면 전한다
const MAIL := ["mine_brother", "rest_clerk", "hermit", "librarian"]


func mail_person(id: String, cell: Vector2i, lines: Array, letter_lines: Array, facing := Vector2i.DOWN) -> Actor:
	var pending := func() -> bool: return flag("mail_got") and not flag("mail_" + id)
	return person(id, cell, func():
		if pending.call():
			set_flag("mail_" + id)
			unmark(id)
			await say(id, letter_lines)
			give_points(50)
			await narrate(["편지를 전했다. (%d / %d)" % [mail_done(), MAIL.size()]])
		else:
			await say(id, lines)
	, facing, pending.call())


static func mail_done() -> int:
	var n := 0
	for id in MAIL:
		n += 1 if GameState.flag("mail_" + id) else 0
	return n


## 지역 의뢰 (data/errands.gd). 맡을 때와 끝낼 때 부른다
func start_errand(id: String) -> void:
	set_flag("errand_" + id)
	await narrate(["의뢰를 맡았다: %s" % Errands.ALL[id][0], "(메뉴의 상태에서 진행 중인 의뢰를 볼 수 있다)"])


func finish_errand(id: String, points: int) -> void:
	set_flag("errand_%s_done" % id)
	give_points(points)
	await narrate(["의뢰 완료: %s (%d / %d)" % [Errands.ALL[id][0], Errands.done_count(), Errands.ALL.size()], "%d P를 받았다." % points])


## 의뢰를 맡은 뒤 말을 걸면 단서를 주는 인물. 들은 것은 heard 플래그로 남는다
func clue_npc(who: String, cell: Vector2i, errand_id: String, heard: String, clue: Array, idle: Array, facing := Vector2i.DOWN) -> Actor:
	var ref := [] # 람다는 만들 때의 값을 잡으므로 배열로 넘긴다
	ref.append(person(who, cell, func():
		if not Errands.started(errand_id) or Errands.done(errand_id):
			await say(who, idle)
			return
		set_flag(heard)
		ref[0].data["mark"] = false
		ref[0].queue_redraw()
		await say(who, clue)
	, facing, Errands.started(errand_id) and not Errands.done(errand_id) and not flag(heard)))
	return ref[0]


## 노트 칸: 밟으면 빛난다. on_step은 맵 스크립트가 정한다
func note(cell: Vector2i, label: String, on_step: Callable) -> Actor:
	return spawn("note", cell, {"solid": false, "data": {"label": label, "lit": false}, "on_step": on_step})


## 래더 게이트: 열린 지역으로 순간이동
func ladder_gate() -> void:
	var dests := []
	for r in World.open_regions():
		if r[1] != field.map_id:
			dests.append(r)
	var names := []
	for r in dests:
		names.append(r[0])
	names.append("그만두기")
	var i := await ask("system", "래더 게이트가 진홍빛으로 빛난다. 어디로 갈까?", names)
	if i < dests.size():
		await go(dests[i][1], "+", Vector2i.DOWN)


## 래더 게이트 놓기 (레이아웃의 "%")
func place_gate() -> void:
	portal(at("%"), ladder_gate)


## 자유곡 단말기: 곡을 골라 연습 상대와 한 판 (기록, 포인트 없음)
func free_play() -> void:
	var pick = await open_screen("res://scenes/song_select/song_select.tscn")
	if pick.is_empty():
		return
	await Game.start_battle({"name": "연습 상대", "look": Cast.get_person("challenger"),
		"chart_path": pick["path"], "chart_entry": pick["entry"], "attack": 0, "hp_ratio": 0.7})


func wait(sec: float) -> void:
	await field.get_tree().create_timer(sec).timeout


## "uurrd"처럼 방향 글자로 걷기
func walk(actor: Node2D, path: String, time := 0.2) -> void:
	for ch in path:
		var d: Vector2i = {"u": Vector2i.UP, "d": Vector2i.DOWN, "l": Vector2i.LEFT, "r": Vector2i.RIGHT}[ch]
		actor.facing = d
		actor.queue_redraw()
		var to := Field.pos_to_cell(actor.position) + d
		var tween := actor.create_tween()
		tween.tween_property(actor, "position", Field.cell_to_pos(to), time)
		await tween.finished
		if actor is Actor:
			actor.cell = to


func turn(actor: Node2D, dir: Vector2i) -> void:
	actor.facing = dir
	actor.queue_redraw()


func remove(actor: Node) -> void:
	if is_instance_valid(actor):
		actor.queue_free()


func set_tier(tier: int) -> void:
	GameState.tier = maxi(GameState.tier, tier)
	Dialogue.toast("티어 승급! → %s" % GameState.tier_name())


## 모든 칸에 바위가 올라가 있으면 true (발판 퍼즐)
func boulders_on(cells: Array) -> bool:
	for c in cells:
		var on := false
		for a in field.actors_at(c):
			on = on or a.kind == "boulder"
		if not on:
			return false
	return true


## 사람 머리 위 "!" 표시 끄기
func unmark(id: String) -> void:
	for a in field.actors.get_children():
		if a is Actor and a.kind == "person" and a.data.get("id", "") == id:
			a.data["mark"] = false
			a.queue_redraw()


func _redraw_all() -> void:
	for a in field.actors.get_children():
		a.queue_redraw()
