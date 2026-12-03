extends MapScript
## 갈대 늪: 징검다리 네 개(D F J K)를 악보 순서대로 밟으면 수문이 열린다

const MELODY := ["D", "J", "F", "K", "F", "J"]

var _progress := 0
var _stones := {}


func layout() -> Array:
	return [
		"~~~~~~~~~~~~~~~~~~~~~~",
		"~~~1~~2~~3~~4~~~~~~~~~",
		"~~,.,,.,,.,,.,~~~~!.~~",
		"<{..............~~..~~",
		"~~.5...;.....,...?.}>~",
		"~~~~..,..8.6..~~~~..~~",
		"~~~~~~~~~~~~~~~~~~~~~~",
	]


func title() -> String:
	return "갈대 늪"


func bgm() -> String:
	return "lake"


func setup() -> void:
	clue_npc("frog", at("6"), "frogs", "frog_reeds", ["개굴... 나는 '레'. 맨 마지막, 네 번째로 불러."], ["개굴... 갈대 소리가 좋아."])
	exit_to(at("<"), Vector2i.LEFT, "lake_islands", ")")
	exit_to(at(">"), Vector2i.RIGHT, "lake_dock", "{")
	gate(at("?"), "reeds_gate")
	var labels := ["D", "F", "J", "K"]
	for i in 4:
		var label: String = labels[i]
		_stones[label] = note(at(str(i + 1)), label, func(): await step_stone(label))
	person("reed_kid", at("5"), talk_kid, Vector2i.DOWN, not has_item("score_sheet"))
	sign_post(at(";"), ["\"갈대 늪 수문\"", "\"징검다리 노래를 끝까지 부르면 수문이 열린다\"", "\"틀리면 처음부터\""])
	talker("ranger", at("8"), [
		"수문 너머가 선착장이야. 낚시꾼이 거기서 기다려.",
		"징검다리는 리듬게임 레인처럼 왼쪽부터 D, F, J, K야.",
	])
	cub(at("!"), "lake", ["개구리 따라왔다가 수문에 갇혔어... 고마워!"])


func talk_kid() -> void:
	if flag("reeds_gate"):
		await say("reed_kid", ["와, 노래 끝까지 불렀구나! 갈대가 박수 치는 것 같지?"])
		return
	if has_item("score_sheet"):
		await say("reed_kid", ["악보대로야: D, J, F, K, F, J.", "틀리면 첨벙! 처음부터 다시야."])
		return
	await say("reed_kid", [
		"징검다리 노래 알아? 할머니가 알려 준 노래인데...",
		"순서대로 밟으면 수문이 열린대. 악보 줄게!",
	])
	give_item("score_sheet")
	unmark("reed_kid")
	await narrate(["악보에는 이렇게 적혀 있다: D  J  F  K  F  J"])


func step_stone(label: String) -> void:
	if flag("reeds_gate"):
		return
	if label == MELODY[_progress]:
		_progress += 1
		_stones[label].data["lit"] = true
		_stones[label].queue_redraw()
		Dialogue.toast("♪ %d / %d" % [_progress, MELODY.size()])
		if _progress == MELODY.size():
			set_flag("reeds_gate")
			_redraw_all()
			await narrate(["갈대가 바람에 맞춰 노래한다... 쿠르릉, 수문이 열렸다!"])
		return
	_progress = 0
	for s in _stones.values():
		s.data["lit"] = false
		s.queue_redraw()
	Dialogue.toast("첨벙! 처음부터 다시")
