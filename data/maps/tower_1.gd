extends MapScript
## 마스터의 탑 1층 (Master 지역 1): 문지기의 퀴즈를 맞혀야 계단이 열린다

const QUIZ := [
	["지금까지 연주한 채보는 몇 키였지?", ["3개", "4개", "5개"], 1],
	["BPM 120이면 1초에 박자가 몇 번 올까?", ["1번", "2번", "4번"], 1],
	["롱노트는 어떻게 처리할까?", ["눌렀다가 바로 뗀다", "끝날 때까지 누르고 있는다", "두 번 누른다"], 1],
	["노트와 소리가 어긋나 보이면 어디로 가야 할까?", ["싱크 보정 단말기", "룰렛 상점", "트기장"], 0],
	["래더에서 진 다음에 가장 좋은 행동은?", ["상대 탓을 한다", "키보드를 던진다", "한 판 더 한다"], 2],
]


func layout() -> Array:
	return [
		"wwwwwwwwwwwwwwww",
		"wttttttLtttttttw",
		"wwwwwww!wwwwwwww",
		"wtttttt}tttttttw",
		"wtt1tttttttt2ttw",
		"wttttttttttttttw",
		"wttttttttttttttw",
		"wtt%ttttttt;tttw",
		"wtt+tttttttttttw",
		"wwwwwwwwwwwwwwww",
	]


func base_tile() -> String:
	return "t"


func title() -> String:
	return "마스터의 탑 1층 (Master)"


func bgm() -> String:
	return "tower"


func setup() -> void:
	door(Vector2i(7, 1), "tower_2", "{", Vector2i.UP)
	place_gate()
	gate(at("!"), "tower1_quiz")
	person("challenger", at("1"), talk_quiz, Vector2i.DOWN, not flag("tower1_quiz"))
	chest(at("2"), "tower1_chest", {"points": 150})
	sign_post(at(";"), [
		"마스터의 탑 — 다섯 시련의 탑",
		"제1시련: 기본기 (1층)  ·  제2시련: 배치 (2층)  ·  제3시련: 전환 (3층)  ·  제4시련: 타이밍 (4층)  ·  제5시련: 25노트 풀콤보 (5층)",
		"모든 시련을 넘어 꼭대기의 탑 관리자와 Relta 190 BPM 정면 승부를 치러라.",
	])


func talk_quiz() -> void:
	if flag("tower1_quiz"):
		if GameState.won("b12"):
			await say("challenger", ["{player}, 마지막 문제 기억나? 네가 레밀리아랑 ‘한 판 더’ 하는 걸 내가 직접 보게 될 줄은 몰랐어."])
		else:
			await say("challenger", ["위층에선 바위를 밀어야 돼. 어느 쪽으로 밀지 먼저 보고 움직여."])
		if flag("reached_tower_top"):
			if await ask("challenger", "꼭대기까지 갔다 왔네. 바로 올라가는 계단 알려 줄까?", ["걸어간다", "탑 꼭대기로 바로 이동"]) == 1:
				await go("tower_top", "{", Vector2i.UP)
		return
	await say("challenger", ["출입증 있네. 좋아, 첫 시련은 기본기야.", "내가 다섯 문제 낼게. 다 맞히면 위층으로 보내 줄게."])
	for q in QUIZ:
		var i := await ask("challenger", q[0], q[1])
		if i != q[2]:
			await say("challenger", ["땡! 아깝다. 첫 문제부터 다시 가자."])
			return
		Dialogue.toast("정답!")
	set_flag("tower1_quiz")
	_redraw_all()
	unmark("challenger")
	await say("challenger", ["다 맞혔어! 계단 열었으니까 올라가 봐."])
