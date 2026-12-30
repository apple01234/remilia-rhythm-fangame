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
	cub(at("!"), "tower", ["계단이 자꾸 나오길래 계속 올라왔어. 근데… 내려갈 땐 어떻게 해?"])


func talk_sage() -> void:
	if GameState.won("b12"):
		await say("combo_sage", ["{player}, 성에서 마지막 음을 치고도 한참을 더 이어 가더군. 이번엔 자네 상대가 말일세."])
	elif flag("tower5_gate"):
		await say("combo_sage", ["스물다섯 칸, 한 번도 안 끊겼네. 위층은 Relta 승급전일세. 190 BPM이니 잠깐 숨부터 고르게."])
	else:
		await say("combo_sage", [
			"왔던 길을 돌아보게. 불이 켜진 칸이 보이나?",
			"한 칸에 한 번씩, 스물다섯 칸을 모두 밟아야 문이 열리네.",
			"첫걸음은 왼쪽으로 떼게. 기둥 사이로는 지그재그로 가고.",
			"두 번 밟아도 입구까지 갈 건 없네. 그 자리부터 다시 세면 되니까.",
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
