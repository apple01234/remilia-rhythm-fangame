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
		await say("maid", ["{player} 님, 이 발소리 들리세요? 예전엔 이 넓은 홀을 저희끼리만 오갔답니다."])
	elif flag("hall_open"):
		await say("maid", ["위층 회랑이 열렸어요. 방장님이 처음 방송하셨을 때 그림도 있답니다."])
	else:
		await say("maid", ["빨강, 파랑, 초록… 레버가 셋이라 헷갈리시죠? 방장님이 지으신 ‘달의 노래’를 읽어 보세요."])


func talk_maid_right() -> void:
	if GameState.won("b12"):
		await say("maid", ["방장님이 요즘 복도를 지나실 때마다 같은 곡을 흥얼거리세요. 어제는 끝부분을 또 바꾸셨더라고요."])
	elif flag("hall_open"):
		await say("maid", ["벌써 푸셨어요? 위층으로 올라가시면 스칼렛 회랑이에요."])
	else:
		await say("maid", ["레버는 다시 당기면 원래대로 돌아가요. 천천히 해 보세요."])


func check_levers() -> void:
	var ok := flag("hall_red") and not flag("hall_blue") and flag("hall_green")
	if ok != flag("hall_open"):
		set_flag("hall_open", ok)
		_redraw_all()
		Dialogue.toast("위층 문이 열렸다!" if ok else "위층 문이 닫혔다...")
