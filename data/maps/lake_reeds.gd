extends MapScript
## 갈대 늪: 징검다리 네 개를 악보 순서대로 밟으면 수문이 열린다. 돌 이름은 전투에서 쓰는 4K 키를 따른다

const MELODY := [0, 2, 1, 3, 1, 2] # 왼쪽부터 센 레인

var _progress := 0
var _stones := []


func layout() -> Array:
	return [
		"~~~~~~~~~~~~~~~~~~~~~~",
		"~~~1~~2~~3~~4~~~~~~~~~",
		"~~,.,,.,,.,,.,~~~~!.~~",
		"<{..............~~..~~",
		"~~.5...;.....,...?.}>~",
		"~~~~..,..8....~~~~..~~",
		"~~~~~~~~~~~~~~~~~~~~~~",
	]


func title() -> String:
	return "갈대 늪"


func bgm() -> String:
	return "lake"


func setup() -> void:
	exit_to(at("<"), Vector2i.LEFT, "lake_islands", ")")
	exit_to(at(">"), Vector2i.RIGHT, "lake_dock", "{")
	gate(at("?"), "reeds_gate")
	var keys := GameState.active_4k_key_names()
	for i in 4:
		_stones.append(note(at(str(i + 1)), keys[i], func(): await step_stone(i)))
	GameState.key_preset_changed.connect(_relabel_stones)
	person("reed_kid", at("5"), talk_kid, Vector2i.DOWN, not has_item("score_sheet"))
	sign_post(at(";"), ["\"갈대 늪 수문\"", "\"징검다리 노래를 끝까지 부르면 수문이 열린다\"", "\"틀리면 처음부터\""])
	person("ranger", at("8"), talk_ranger)
	cub(at("!"), "lake", ["개구리 따라왔다가 수문에 갇혔어... 고마워!"])


func talk_ranger() -> void:
	if GameState.won("b12"):
		await say("ranger", ["스칼렛 성 정복자가 갈대 늪까지 다시 와 줬네! 수문 너머 선착장도 요즘 활기가 넘쳐."])
		return
	if GameState.won("b06"):
		await say("ranger", ["낚시꾼을 이기고 Silver 승급까지 했구나! 그 양반, 네 롱노트 솜씨에 혀를 내두르더라."])
		return
	if not has_item("silver_scale"):
		if not has_item("fishing_rod"):
			await say("ranger", [
				"잠깐! 선착장 낚시꾼은 전설의 은빛 비늘이 없으면 승부를 안 받아 줘.",
				"먼저 서쪽 '은빛 호수 기슭' 북서쪽 관리인에게 낚싯대를 빌리고, '은빛 호수 섬' 끝에서 비늘을 낚아 와!",
			])
		else:
			await say("ranger", [
				"잠깐! 아직 전설의 은빛 비늘이 없네?",
				"수문 너머 낚시꾼은 비늘이 있어야 상대해 줘. 서쪽 '은빛 호수 섬' 맨 끝 낚시 포인트에서 비늘부터 낚아 와!",
			])
		return
	if flag("reeds_gate"):
		await say("ranger", [
			"수문도 열렸고 은빛 비늘도 챙겼네! 선착장 낚시꾼은 롱노트 기술과 '대어 입질' 정밀 판정이 특기야.",
			"'대어 입질' 땐 PERFECT로 체력을 회복하고, 노미스로 버티면 RUSH 단계까지 오른다니 끝까지 놓지 말고 버텨 봐!",
		])
		return
	await say("ranger", [
		"수문 너머가 선착장이야. 낚시꾼이 거기서 기다려.",
		"징검다리는 리듬게임 레인처럼 왼쪽부터 %s야." % GameState.key_text(GameState.active_4k_key_names()),
	])


func talk_kid() -> void:
	if flag("reeds_gate"):
		await say("reed_kid", ["와, 노래 끝까지 불렀구나! 갈대가 박수 치는 것 같지?"])
		return
	if has_item("score_sheet"):
		await say("reed_kid", ["악보대로야: %s" % GameState.key_text(_melody_names()), "틀리면 첨벙! 처음부터 다시야."])
		return
	await say("reed_kid", [
		"징검다리 노래 알아? 할머니가 알려 준 노래인데...",
		"순서대로 밟으면 수문이 열린대. 악보 줄게!",
	])
	give_item("score_sheet")
	unmark("reed_kid")
	await narrate(["악보에는 이렇게 적혀 있다: %s" % GameState.key_text(_melody_names())])


## 메뉴에서 키 배치를 바꾸면 돌에 적힌 키도 따라 바뀐다
func _relabel_stones() -> void:
	if not is_instance_valid(field):
		return
	var keys := GameState.active_4k_key_names()
	for i in _stones.size():
		_stones[i].data["label"] = keys[i]
		_stones[i].queue_redraw()


func _melody_names() -> PackedStringArray:
	var keys := GameState.active_4k_key_names()
	var names := PackedStringArray()
	for lane in MELODY:
		names.append(keys[lane])
	return names


func step_stone(lane: int) -> void:
	if flag("reeds_gate"):
		return
	if lane == MELODY[_progress]:
		_progress += 1
		_stones[lane].data["lit"] = true
		_stones[lane].queue_redraw()
		Dialogue.toast("♪ %d / %d" % [_progress, MELODY.size()])
		if _progress == MELODY.size():
			set_flag("reeds_gate")
			_redraw_all()
			await narrate(["갈대가 바람에 맞춰 노래한다... 쿠르릉, 수문이 열렸다!"])
		return
	_progress = 0
	for s in _stones:
		s.data["lit"] = false
		s.queue_redraw()
	Dialogue.toast("첨벙! 처음부터 다시")
