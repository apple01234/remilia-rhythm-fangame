extends MapScript
## 스칼렛 성 홀: 세 레버를 달의 노래대로 맞추면 위층 문이 열린다
## 정답: 붉은 레버(3) 위, 푸른 레버(4) 아래, 초록 레버(5) 위


func layout() -> Array:
	return [
		"XXXXXXXXXXXXXXXXXX",
		"XtttttttLttttttttX",
		"XXXXXXXX!XXXXXXXXX",
		"Xtttttt}CttttttttX",
		"Xt1tttttCttttt2ttX",
		"XtPtt3ttCtt4ttPttX",
		"XtttttttCttttttttX",
		"Xt;ttttt5ttttt6ttX",
		"XttttttttttttttttX",
		"XtttttttC{tttttttX",
		"XXXXXXXX<XXXXXXXXX",
	]


func base_tile() -> String:
	return "t"


func title() -> String:
	return "스칼렛 성 홀"


func bgm() -> String:
	return "castle"


func setup() -> void:
	door(Vector2i(8, 1), "castle_gallery", "{", Vector2i.UP)
	exit_to(at("<"), Vector2i.DOWN, "castle_gate", "}")
	gate(at("!"), "hall_open")
	lever(at("3"), "hall_red", check_levers)
	lever(at("4"), "hall_blue", check_levers)
	lever(at("5"), "hall_green", check_levers)
	person("maid", at("1"), talk_maid_left)
	person("maid", at("2"), talk_maid_right)
	sign_post(at(";"), ["달의 노래", "\"붉은 달은 떠오르고, 푸른 달은 잠들고, 초록 달은 떠오른다\""])
	chest(at("6"), "castle_chest", {"option": "onelife"})


func talk_maid_left() -> void:
	if GameState.won("b12"):
		await say("maid", ["그랜드 마스터 {player}님! 성 홀에 다시 도전자분들 발소리가 울려서 저희도 기뻐요."])
	elif flag("hall_open"):
		await say("maid", ["위층 회랑 문이 열렸어요! 아가씨의 옛 초상화들이 걸려 있으니 천천히 둘러보세요."])
	else:
		await say("maid", ["붉은 레버, 푸른 레버, 초록 레버... 아가씨가 지으신 달의 노래에 답이 있대요."])


func talk_maid_right() -> void:
	if GameState.won("b12"):
		await say("maid", ["아가씨께서 요즘 새 편곡 악보를 흥얼거리며 돌아다니신답니다. 다 {player}님 덕분이에요."])
	elif flag("hall_open"):
		await say("maid", ["달의 노래를 단번에 풀어 내셨네요. 위층으로 올라가시면 스칼렛 회랑이에요."])
	else:
		await say("maid", ["레버는 다시 당기면 원래대로 돌아가요. 천천히 해 보세요."])


func check_levers() -> void:
	var ok := flag("hall_red") and not flag("hall_blue") and flag("hall_green")
	if ok != flag("hall_open"):
		set_flag("hall_open", ok)
		_redraw_all()
		Dialogue.toast("위층 문이 열렸다!" if ok else "위층 문이 닫혔다...")
