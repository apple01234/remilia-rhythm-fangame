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
		"Xttttttttttttttt7X",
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
	pickup(at("7"), "ribbon_2", {"item": "ribbon"})
	door(Vector2i(8, 1), "castle_gallery", "{", Vector2i.UP)
	exit_to(at("<"), Vector2i.DOWN, "castle_gate", "}")
	gate(at("!"), "hall_open")
	lever(at("3"), "hall_red", check_levers)
	lever(at("4"), "hall_blue", check_levers)
	lever(at("5"), "hall_green", check_levers)
	talker("maid", at("1"), ["붉은 레버, 푸른 레버, 초록 레버... 아가씨가 지으신 달의 노래에 답이 있대요."])
	talker("maid", at("2"), ["레버는 다시 당기면 원래대로 돌아가요. 천천히 해 보세요."])
	sign_post(at(";"), ["달의 노래", "\"붉은 달은 떠오르고, 푸른 달은 잠들고, 초록 달은 떠오른다\""])
	chest(at("6"), "castle_chest", {"option": "onelife"})


func check_levers() -> void:
	var ok := flag("hall_red") and not flag("hall_blue") and flag("hall_green")
	if ok != flag("hall_open"):
		set_flag("hall_open", ok)
		_redraw_all()
		Dialogue.toast("위층 문이 열렸다!" if ok else "위층 문이 닫혔다...")
