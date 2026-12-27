extends MapScript
## 마스터의 탑 1층 (Master 지역 1): 문지기의 퀴즈를 맞혀야 계단이 열린다

const QUIZ := [
	["4버튼 리듬게임의 키는 몇 개일까?", ["3개", "4개", "5개"], 1],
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
			await say("challenger", ["스칼렛 성 정복자 {player}! 5번 문제의 답처럼 진짜 끝까지 ‘한 판 더’를 증명해 냈군!"])
		else:
			await say("challenger", ["위층부터는 머리와 손끝을 함께 써야 할 거다. 행운을 빈다."])
		if flag("reached_tower_top"):
			if await ask("challenger", "꼭대기까지 다녀온 실력자군. 직통 계단으로 바로 올라가겠나?", ["걸어간다", "탑 꼭대기로 바로 이동"]) == 1:
				await go("tower_top", "{", Vector2i.UP)
		return
	await say("challenger", ["탑 출입증 확인... 좋아.", "하지만 마스터의 탑 제1시련은 기본기다. 다섯 문제를 모두 맞히면 계단을 열어 주마."])
	for q in QUIZ:
		var i := await ask("challenger", q[0], q[1])
		if i != q[2]:
			await say("challenger", ["땡! 처음부터 다시 도전해라."])
			return
		Dialogue.toast("정답!")
	set_flag("tower1_quiz")
	_redraw_all()
	unmark("challenger")
	await say("challenger", ["전부 정답! 계단을 열었다. 올라가라."])
