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
	field.player.play_action("hurt", 0.35)
	field.spawn_vfx("hit_miss", field.player.position, 0.8, 1.45, 0.38)
	field.shake(11.0, 0.32)
	Game.play_sfx("damage", -2.0)
	await wait(0.14)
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
		field.spawn_vfx("chest_burst", a.position + Vector2(0, -10), 0.7, 1.45, 0.45)
		Game.play_sfx("chest", -2.0)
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
		field.spawn_vfx("chest_burst", a.position, 0.65, 1.35, 0.40)
		Game.play_sfx("chest", -3.0)
		await _give_reward(reward)
		if after.is_valid():
			await after.call()
	return a


## 밟으면 다른 맵으로 (보이지 않음). to: 칸 또는 그 맵의 표시 문자
func door(cell: Vector2i, map: String, to: Variant, facing := Vector2i.DOWN) -> Actor:
	return spawn("door", cell, {"solid": false, "on_step": func():
		Game.play_sfx("door", -3.0)
		await go(map, to, facing)
	})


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
		Game.play_sfx("puzzle_ok", -3.0)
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
		Game.play_sfx("puzzle_ok", -3.0)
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
	await Dialogue.show_lines(Cast.name_of(who), text, p["body"], who)


func narrate(lines: Array) -> void:
	await say("system", lines)


func ask(who: String, question: String, options: Array) -> int:
	var p := Cast.get_person(who)
	return await Dialogue.choose(Cast.name_of(who), question.replace("{player}", GameState.player_name()), options, p["body"], who)


func flag(id: String) -> bool:
	return GameState.flag(id)


func set_flag(id: String, value := true) -> void:
	var was := bool(GameState.flags.get(id, false))
	GameState.flags[id] = value
	if value and not was and field != null:
		for a in field.actors.get_children():
			if a is Actor and a.kind == "gate" and String(a.data.get("flag", "")) == id:
				Game.play_sfx("gate_open", -3.0)
				_redraw_all()
				break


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
		await narrate(["아이템 획득!  %s" % Items.name_of(reward["item"]), Items.desc_of(reward["item"])])
	if reward.has("option"):
		GameState.add_option(reward["option"])
		await narrate(["룰렛 옵션 획득!  [%s]" % Options.name_of(reward["option"]), "X로 메뉴를 열고 ‘옵션 장착’을 선택하자."])


## 스토리 전투. 지면 다시 할지 묻는다. 이기면 true
func battle(id: String) -> bool:
	var battle_def := Battles.get_def(id)
	while true:
		var result: String = await Game.start_battle(battle_def)
		if result == "win":
			return true
		if result == "quit" or battle_def.get("forced_loss", false):
			return false
		var choice: int = await Dialogue.choose(Cast.name_of("lion"), "한 판 더 갈까? AUTO로 치면 이 곡만 대신 연주해 줄게. 직접 친 기록은 그대로야!",
			["직접 다시 도전", "이번 곡만 AUTO", "전투 끝내기"], Cast.color_of("lion"), "lion", "showtime")
		if choice == 2:
			return false
		battle_def["auto_once"] = choice == 1
	return false


## 보스 방이 아닌 곳(마을)의 전투: 승리 대사와 보상 지급이 끝난 뒤 지역 입구에서 저장한다.
func return_after_win(region: String) -> void:
	await go(region, "+")
	Game.autosave()


func go(map: String, to: Variant, facing := Vector2i.DOWN) -> void:
	await Game.change_map(map, to, facing)


## 화면(CanvasLayer, signal closed)을 열고 닫힐 때까지 기다린다. closed의 값을 돌려준다
func open_screen(path: String) -> Variant:
	var s: Node = load(path).instantiate()
	field.get_tree().root.add_child(s)
	if s is CanvasLayer:
		Ui.push_layer(s)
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
			"Over Me가 끝난 직후다.",
			"결과창 아래로 내 손이 보인다. 아직도 건반을 두드리고 있다.",
			"레밀리아가 내 손을 보고 웃는다.",
			"소리가 잠깐 돌아온다. “다시 올라와요. 기다릴게요.”",
		])
	)


## 숨은 아기 사자 (지역마다 하나). 말을 걸면 사돌이네 집으로 돌아가고, 거기서 보상을 받는다
const CUBS := {
	"town": "사돌 마을 연못", "mine": "고철 광산 3층", "highway": "구릿빛 톨게이트",
	"lake": "갈대 늪", "market": "황금 시장 창고", "snow": "얼음 동굴",
	"cave": "수정 미궁", "tower": "마스터의 탑 5층", "castle": "스칼렛 서고",
}


func cub(cell: Vector2i, id: String, lines: Array) -> void:
	if flag("cub_" + id):
		return
	var a := person("cub", cell, func(): pass)
	a.on_interact = func():
		await say("cub", lines + ["사돌이네 집? 거기가 우리 집이야! 먼저 가 있을게!"])
		set_flag("cub_" + id)
		remove(a)
		await narrate(["아기 사자가 사돌이네 집으로 돌아갔다. (%d / %d)" % [cubs_found(), CUBS.size()]])


static func cubs_found() -> int:
	var n := 0
	for id in CUBS:
		n += 1 if GameState.flag("cub_" + id) else 0
	return n


## 우편 배달 (마을 우체부의 부탁). 편지를 받은 뒤 이 사람에게 말을 걸면 전한다
const MAIL := {
	"mine_brother": "고철 광산 3층", "rest_clerk": "구릿빛 톨게이트",
	"hermit": "얼음 동굴", "librarian": "스칼렛 서고",
}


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
	var goal := World.next_objective()
	var selected := 0
	for r in dests:
		if not goal.is_empty() and r[1] == goal[1]:
			selected = names.size()
			names.append("%s  [목표]" % r[0])
		else:
			names.append(r[0])
	names.append("그만두기")
	var prompt := "래더 게이트가 진홍빛으로 빛난다. 어디로 갈까?"
	if not goal.is_empty():
		prompt = "래더 게이트   ·   %s\n%s" % [field.script_obj.title(), goal[2]]
	var i: int = await Dialogue.choose("", prompt, names, Color.DIM_GRAY, "system", "", selected)
	if i < dests.size():
		field.spawn_vfx("portal_warp", field.player.position, 0.6, 1.6, 0.38)
		await wait(0.18)
		await go(dests[i][1], "+", Vector2i.DOWN)


## 래더 게이트 놓기 (레이아웃의 "%")
func place_gate() -> void:
	portal(at("%"), ladder_gate)


## 이긴 보스 바로 옆의 래더 게이트. 이긴 뒤 다시 들어온 보스 맵의 setup()에서 부른다
func place_boss_gate() -> Actor:
	var side := Vector2i.LEFT if flag(_boss_gate_left_flag()) else Vector2i.RIGHT
	return portal(at("1") + side, ladder_gate)


## 승리 대사와 보상 지급이 끝난 뒤 보스 옆에 래더 게이트를 열고 저장한다. 플레이어가 서 있는 쪽은 피한다
func open_boss_gate(message := "보스 옆에 래더 게이트가 열렸다!") -> void:
	if Field.pos_to_cell(field.player.position) == at("1") + Vector2i.RIGHT:
		set_flag(_boss_gate_left_flag())
	var opened := place_boss_gate()
	field.add_portal_light(opened)
	field.spawn_vfx("portal_warp", opened.position, 0.6, 1.6, 0.38)
	Game.play_sfx("gate_open", -3.0)
	Dialogue.toast(message)
	Game.autosave()


func _boss_gate_left_flag() -> String:
	return "boss_gate_left_" + field.map_id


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
	Game.play_sfx("puzzle_ok", -2.0)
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


## 스킨 상점을 연다 (shop_id: "town", "market", "snow", "castle", "all")
func open_skin_shop(shop_id: String) -> void:
	var s: Node = load("res://scenes/shop/skin_shop.tscn").instantiate()
	s.call("setup", shop_id)
	field.get_tree().root.add_child(s)
	if s is CanvasLayer:
		Ui.push_layer(s)
	await s.closed
	s.queue_free()


## Dialogue Manager .dialogue 리소스 재생 헬퍼
func play_dialogue(res_path: String, title := "start", extra_states: Array = []) -> void:
	await Dialogue.play_resource(res_path, title, extra_states)
