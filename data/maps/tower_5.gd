extends MapScript
## 마스터의 탑 5층 (콤보 계단): 모든 노트 칸을 한 번씩만 밟아 콤보를 이으면 문이 열린다.
## 이미 밟은 칸을 다시 밟으면 콤보가 끊기고, 그 칸부터 다시 센다.

var _notes := {}


func layout() -> Array:
	return [
		"wwwwwwwwwwwwwwww",
		"wttttttL}ttttttw",
		"wt$ttttttttt!ttw",
		"wwwwwww?wwwwwwww",
		"wwww5555555wwwww",
		"wwwwP555P55wwwww",
		"wwww55P5555wwwww",
		"wwww5555555wwwww",
		"wtt;ttt{tttt4ttw",
		"wwwwwww<wwwwwwww",
	]


func base_tile() -> String:
	return "t"


func title() -> String:
	return "마스터의 탑 5층"


func bgm() -> String:
	return "tower"


func setup() -> void:
	door(Vector2i(7, 1), "tower_top", "{", Vector2i.UP)
	exit_to(at("<"), Vector2i.DOWN, "tower_4", "}")
	gate(at("?"), "tower5_gate")
	for c in all_at("5"):
		var cell: Vector2i = c
		_notes[cell] = note(cell, "♪", func(): await step_note(cell))
		_notes[cell].data["lit"] = flag("tower5_gate")
	sign_post(at(";"), [
		"마스터의 탑 제5시련 — 콤보 계단",
		"\"모든 노트 25칸을 단 한 번씩. 끊기지 않는 FULL COMBO가 Relta 정상의 마지막 관문이다.\"",
	])
	person("combo_sage", at("4"), talk_sage, Vector2i.LEFT)
	chest(at("$"), "tower5_chest", {"points": 150})
	cub(at("!"), "tower", ["계단을 올라오다 보니 너무 높이 와 버렸어... 내려갈 수가 없어."])


func talk_sage() -> void:
	if GameState.won("b12"):
		await say("combo_sage", ["끊기지 않는 마음으로 결국 스칼렛 성 정상까지 이었구먼, {player}. 훌륭한 풀 콤보 인생이야!"])
	elif flag("tower5_gate"):
		await say("combo_sage", ["25노트 FULL COMBO를 해냈군! 위층 탑 관리자의 190 BPM Relta 승부에서도 그 집중력을 잃지 말게."])
	else:
		await say("combo_sage", [
			"콤보란 끊기지 않는 것. 한 번 밟은 노트는 다시 밟지 말게.",
			"입구에서 시작해, 모든 노트를 딱 한 번씩 밟아야 문이 열리지.",
			"힌트를 주자면... 처음엔 왼쪽으로 가게. 기둥 사이는 지그재그로.",
			"끊기면 그 자리부터 다시 세니, 처음으로 돌아올 필요는 없네.",
		])


func step_note(cell: Vector2i) -> void:
	if flag("tower5_gate"):
		return
	if _notes[cell].data["lit"]:
		for a in _notes.values():
			a.data["lit"] = false
			a.queue_redraw()
		Dialogue.toast("콤보가 끊겼다! 여기서부터 다시")
	_notes[cell].data["lit"] = true
	_notes[cell].queue_redraw()
	var lit := 0
	for a in _notes.values():
		lit += 1 if a.data["lit"] else 0
	Dialogue.toast("%d / %d COMBO" % [lit, _notes.size()])
	if lit == _notes.size():
		set_flag("tower5_gate")
		_redraw_all()
		await narrate(["FULL COMBO! 위층 문이 열렸다."])
