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
	cub(at("!"), "lake", ["개구리는 쏙 빠져나갔는데 나만 수문에 갇혔어!"])


func talk_ranger() -> void:
	if GameState.won("b12"):
		await say("ranger", ["성까지 갔다 왔어? 그럼 내 노래 아직 기억나? 같이 불러 보자!"])
		return
	if GameState.won("b06"):
		await say("ranger", ["낚시꾼 아저씨가 자꾸 손가락으로 이래. 네가 긴 걸 하나도 안 놓쳤대!"])
		return
	if not has_item("silver_scale"):
		if not has_item("fishing_rod"):
			await say("ranger", [
				"잠깐, 비늘은? 저 아저씨한테 은빛 비늘 보여 줘야 같이 놀아 주는데.",
				"서쪽 호숫가 왼쪽 위에 관리인 아저씨 있어. 낚싯대 빌려서 은빛 호수 섬 맨 끝에 가 봐!",
			])
		else:
			await say("ranger", [
				"어? 아직 은빛 비늘 못 찾았어?",
				"서쪽 섬 맨 끝에서 낚아 봐. 그걸 보여 줘야 저쪽 아저씨가 승부를 받아 준대.",
			])
		return
	if flag("reeds_gate"):
		await say("ranger", [
			"우와, 비늘 반짝인다! 근데 아저씨가 ‘대어 입질’ 할 때는 판정이 엄청 까다로워.",
			"PERFECT가 뜨면 체력이 차고, 하나도 안 놓치면 RUSH도 한 단계 오른대!",
		])
		return
	await say("ranger", [
		"수문 너머가 선착장이야. 낚시꾼이 거기서 기다려.",
		"징검다리는 왼쪽부터 %s 순서야. 손으로 먼저 쳐 볼래?" % GameState.key_text(GameState.active_4k_key_names()),
	])


func talk_kid() -> void:
	if flag("reeds_gate"):
		await say("reed_kid", ["들었어? 마지막에 갈대도 막 박수 쳤지?"])
		return
	if has_item("score_sheet"):
		await say("reed_kid", ["악보대로야: %s" % GameState.key_text(_melody_names()), "틀리면 첨벙! 처음부터 다시야."])
		return
	await say("reed_kid", [
		"징검다리 노래 알아? 우리 할머니가 가르쳐 주셨는데.",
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
