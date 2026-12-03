extends MapScript
## 마스터의 탑 3층: 수정 스위치로 빨강/파랑 블록을 바꿔 가며 올라간다


func layout() -> Array:
	return [
		"wwwwwwwwwwwwww",
		"wtttttLttttttw",
		"wwwwww?wwwwwww",
		"wttt1t}tttt2tw",
		"wtttttttttt4tw",
		"wwwww&wwwwwwww",
		"wttttttttttttw",
		"wtt3tt{tttt;tw",
		"wwwwww<wwwwwww",
	]


func base_tile() -> String:
	return "t"


func title() -> String:
	return "마스터의 탑 3층"


func bgm() -> String:
	return "tower"


func setup() -> void:
	person("examiner", at("4"), talk_examiner, Vector2i.LEFT, not Errands.done("exam"))
	GameState.set_var("toggle", 0)
	door(Vector2i(6, 1), "tower_4", "{", Vector2i.UP)
	exit_to(at("<"), Vector2i.DOWN, "tower_2", "}")
	block(at("?"), "blue")
	block(at("&"), "red")
	crystal(at("1"))
	crystal(at("3"))
	chest(at("2"), "tower3_chest", {"option": "heal"})
	sign_post(at(";"), ["\"빨강이 서면 파랑이 눕고, 파랑이 서면 빨강이 눕는다\""])


## 의뢰: 고수의 시험 (게임 규칙 문제 5개. 하나라도 틀리면 처음부터)
const EXAM := [
	["RUSH는 최대 몇 단계까지 오르지?", ["x3", "x5", "x9"], 1],
	["MISS를 내면 RUSH는 어떻게 되지?", ["x1로 돌아간다", "한 단계 내려간다", "그대로다"], 0],
	["결과 화면에 PERFECT PLAY가 뜨려면?", ["모든 판정이 100%", "MISS 없이 끝내기", "적을 곡 중간에 쓰러뜨리기"], 0],
	["룰렛 상점에서 한 번 돌리는 값은?", ["50 P", "100 P", "200 P"], 1],
	["전투 전에 옵션은 몇 개까지 낄 수 있지?", ["1개", "2개", "3개"], 1],
]


func talk_examiner() -> void:
	if Errands.done("exam"):
		await say("examiner", ["시험은 끝났네. 이제 남은 건 실전뿐이지."])
		return
	if not Errands.started("exam"):
		await say("examiner", [
			"탑을 오르는 자여, 손만 빠르다고 고수가 아니다. 규칙을 아는 자가 고수지.",
			"다섯 문제를 내겠다. 하나라도 틀리면 처음부터다.",
		])
		await start_errand("exam")
	for q in EXAM:
		var pick: int = await ask("examiner", q[0], q[1])
		if pick != q[2]:
			await say("examiner", ["틀렸다. 전투와 메뉴를 다시 살펴보고 오게."])
			return
	unmark("examiner")
	await say("examiner", ["만점이다. 규칙을 아는 손은 흔들리지 않지."])
	await finish_errand("exam", 200)
