extends MapScript
## 스칼렛 성 회랑: 초상화로 REMILIA의 지난 이야기를 보고, 바위로 발판을 눌러 왕좌로 가는 문을 연다


func layout() -> Array:
	return [
		"XXXXXXXXXXXXXXXXXXXX",
		"XtttttttttLttttttttX",
		"XXXXXXXXXX!XXXXXXXXX",
		"Xt1tt2tttt}ttt3tt4tX",
		"XttttttttttttttttttX",
		"XtttttCCCCCCCCtttttX",
		"Xtt5ttttt6tttttt7ttX",
		"XttttttttttttttttttX",
		"Xtttttttt{tttttt8ttX",
		"XXXXXXXXX<XXXXXXXXXX",
	]


func base_tile() -> String:
	return "t"


func title() -> String:
	return "스칼렛 회랑"


func bgm() -> String:
	return "castle"


func setup() -> void:
	door(Vector2i(10, 1), "castle_library", "{", Vector2i.UP)
	exit_to(at("<"), Vector2i.DOWN, "castle_hall", "}")
	gate(at("!"), "gallery_open")
	plate(at("6"))
	boulder(at("6") if flag("gallery_open") else at("5"))
	sign_post(at("1"), ["첫 방송", "2019년 12월 20일. 모니터보다 마이크가 더 크게 나왔다."])
	sign_post(at("2"), ["저격 환영", "레밀리아가 손을 흔든다. 화면 구석에 매칭 대기 시간이 찍혀 있다. 00:01."])
	sign_post(at("3"), ["신고 내역", "채팅창에 같은 닉네임이 몇 줄씩 보인다. 붉은 펜으로 전부 지워 놨다."])
	sign_post(at("4"), ["기다림", "빈 의자 두 개. 한쪽 키보드에만 먼지 덮개가 씌워져 있다."])
	chest(at("7"), "gallery_chest", {"points": 250})
	person("maid", at("8"), talk_maid)


func talk_maid() -> void:
	if GameState.won("b12"):
		await say("maid", [
			"방장님께서 이제는 그 블랙박스 영상을 웃으면서 같이 보실 수 있게 됐어요.",
			"회랑의 마지막 초상화도 곧 새로 그리신다더군요. 정말 감사해요, {player}님.",
		])
		return
	if flag("gallery_open"):
		await say("maid", [
			"서고 문 열렸어요. 위에서 들리는 건 첫날 방송 다시보기예요.",
			"같은 부분만 자꾸 들려요. 곡은 다 끝났는데 키보드 소리만 나는 데요.",
		])
		return
	if has_item("blackbox"):
		await say("maid", [
			"그거 첫날 블랙박스죠? 방장님 책상에도 똑같은 영상이 있어요.",
			"서고로 가는 문은 저 발판을 바위로 눌러야 열려요.",
		])
	else:
		await say("maid", ["서고로 가는 문은 저 발판을 눌러야 열려요."])


func on_boulder_moved() -> void:
	if flag("gallery_open") or not boulders_on([at("6")]):
		return
	set_flag("gallery_open")
	_redraw_all()
	Dialogue.toast("왕좌로 가는 문이 열렸다!")
