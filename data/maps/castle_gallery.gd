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
	sign_post(at("1"), ["초상화: 첫 래더", "어린 REMILIA가 Beginner 배지를 달고 활짝 웃고 있다."])
	sign_post(at("2"), ["초상화: 저격 환영", "\"누구든 와요! 한 판 해요!\" 래더 대기실에서 손을 흔드는 모습."])
	sign_post(at("3"), ["초상화: 웃음이 사라진 래더", "서로를 노려보는 도전자들. 액자 구석에 작은 금이 가 있다."])
	sign_post(at("4"), ["초상화 ‘기다림’", "텅 빈 래더를 혼자 내려다보는 REMILIA.", "시선이 입구에 머물러 있다."])
	chest(at("7"), "gallery_chest", {"points": 250})
	person("maid", at("8"), talk_maid)


func talk_maid() -> void:
	if GameState.won("b12"):
		await say("maid", [
			"아가씨께서 이제는 그 블랙박스 영상을 웃으면서 같이 보실 수 있게 됐어요.",
			"회랑의 마지막 초상화도 곧 새로 그리신다더군요. 정말 감사해요, {player}님.",
		])
		return
	if flag("gallery_open"):
		await say("maid", [
			"서고로 가는 문이 열렸어요. 그 블랙박스... 매치장 백업본을 아가씨도 혼자서 몇 번이나 돌려 보셨답니다.",
			"아가씨께서 밤새 새로 편곡하신 악보가 서고 너머 왕좌에 놓여 있어요. 꼭 직접 보여 드려 주세요.",
		])
		return
	if has_item("blackbox"):
		await say("maid", [
			"그 블랙박스... 래더가 닫히던 날 굴러떨어졌다던 그 기록이네요. 아가씨도 성에 남은 백업본을 매일 돌려 보셨어요.",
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
