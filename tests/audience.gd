extends Node
## 오프라인 검사. 실제 브라우저, 결제, 방송 계정을 사용하지 않는다.

class TestSession extends "res://scenes/audience/chzzk_session.gd":
	var subscriptions := []

	func _api(path: String, method: int, _payload := {}) -> Dictionary:
		await get_tree().process_frame
		if method == HTTPClient.METHOD_POST:
			subscriptions.append(path)
		return {"status": 204}


var fails := 0


func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		fails += 1


func _ready() -> void:
	await get_tree().process_frame
	GameState.reset()
	var panel := preload("res://scenes/audience/audience.tscn").instantiate()
	add_child(panel)
	panel._choose(1)
	var form = panel._login
	check(form.with_donation and form._secret.secret, "후원 연결 선택 및 입력 마스킹")
	form._id.text = "https://example.invalid/"
	form._secret.text = "input-check"
	form._submit()
	check(panel._login == form and not Audience.active, "ID 칸에 붙인 URL로 브라우저를 열지 않음")
	form._id.text = "00000000-0000-4000-8000-000000000001"
	form._secret.clear()
	form._submit()
	check(panel._login == form and form._secret.has_focus(), "비어 있는 시크릿 거부")
	form._secret.text = "input-check"
	form._close()
	check(panel._login == null and form._secret.text.is_empty() and panel._list.has_focus(), "취소 시 입력 제거와 초점 복원")
	panel.queue_free()
	await get_tree().process_frame
	var session := TestSession.new()
	add_child(session)
	session.chat.connect(Audience.receive_chat)
	session.donation.connect(Audience.receive_donation)
	session.state_changed.connect(Audience._set_status)
	session._state = "round"
	check(session._callback_code("GET /callback?state=other&code=abc HTTP/1.1") == "", "다른 로그인 요청 거부")
	check(session._callback_code("GET /callback?state=round&code=a%2Bb HTTP/1.1") == "a+b", "로그인 응답 해석")
	check(session._socket_address("https://ssio08.nchat.naver.com:443?auth=TEST") == "wss://ssio08.nchat.naver.com/socket.io/?auth=TEST&EIO=3&transport=websocket", "공식 소켓 주소")
	check(session._socket_address("http://example.net?auth=TEST").is_empty(), "비공식 주소 거부")
	session._with_donation = true
	session._handle_frame('42["SYSTEM",{"type":"connected","data":{"sessionKey":"abc+1"}}]')
	for i in 3:
		await get_tree().process_frame
	var path := "/open/v1/sessions/events/subscribe/"
	check(Audience.active and session.subscriptions == [path + "chat?sessionKey=abc%2B1", path + "donation?sessionKey=abc%2B1"], "채팅과 후원 구독")
	session._handle_frame('42["SYSTEM",{"type":"subscribed","data":{"channelId":"A","eventType":"CHAT"}}]')
	session._handle_frame('42["CHAT",{"channelId":"B","senderChannelId":"wrong","content":"!방어"}]')
	session._handle_frame('42["CHAT",{"channelId":"A","senderChannelId":"ab","content":"!공격 xxx"}]')
	session._handle_frame('42["CHAT",{}]')
	session._handle_frame('42["CHAT",')
	check(Audience.counts == [0,0,0], "다른 채널, 불완전한 메시지, 일반 채팅 무시")
	var msg := {"channelId":"A", "senderChannelId":"ab", "content":" !방어 "}
	session._handle_frame("42" + JSON.stringify(["CHAT", JSON.stringify(msg)]))
	session._handle_frame("42" + JSON.stringify(["CHAT", msg]))
	check(Audience.counts == [0,1,0], "문자열과 객체 형식, 중복 투표")
	msg.content = "!공격"
	session._handle_frame("42" + JSON.stringify(["CHAT", msg]))
	check(Audience.counts == [1,0,0], "투표 변경")
	var gift := {"donationType":"CHAT","channelId":"A","payAmount":"1000","donatorNickname":"name","donationText":"text"}
	session._with_donation = false
	session._handle_frame("42" + JSON.stringify(["DONATION",gift]))
	check(not Audience._banner.visible, "후원 수신 끄기")
	session._with_donation = true
	session._handle_frame("42" + JSON.stringify(["DONATION",gift]))
	gift.donationType = "VIDEO"
	gift.payAmount = 1000
	session._handle_frame("42" + JSON.stringify(["DONATION",JSON.stringify(gift)]))
	check(Audience._banner.text == "♥  2,000원 후원 감사합니다!" and Audience.counts == [1,0,0], "익명 후원 합계와 투표 분리")
	session._handle_frame('42["SYSTEM",{"type":"revoked","data":{}}]')
	check(not Audience.active and not Audience._banner.visible and Audience._voters.is_empty(), "권한 취소")
	session.queue_free()

	Audience.rehearse()
	Audience.receive_chat("aa","!러시")
	Audience._field_deadline = Time.get_ticks_msec() - 1
	Audience.begin_battle(true)
	check(Audience.advance(15) == "", "대기 중 투표 만료")
	Audience.end_battle()
	Audience.receive_chat("aa","!공격")
	Audience.begin_battle(false)
	check(Audience.advance(30) == "" and Audience.counts[0] == 1, "프롤로그 투표 보류")
	Audience.end_battle()
	var b := Game.BATTLE_SCENE.instantiate()
	b.setup(Battles.get_def("b02"))
	add_child(b)
	b._tick_support(0.0)
	var hp: float = b.enemy_hp
	b._on_judged("PERFECT", 1.0, 0)
	check(is_equal_approx(hp - b.enemy_hp, 10.1*1.15) and b._boost == 10.0, "공격 15% 증가")
	Audience.receive_chat("ab","!방어")
	b._tick_support(10.0)
	check(b._boost == 0.0 and not b._shield, "10초 후 공격 종료, 15초 전 미집계")
	b._tick_support(5.0)
	var start: float = b.player_hp
	b._on_judged("MISS",0.0,1)
	check(b.player_hp == start and b.combo == 0 and not b._shield, "실수 1회 HP 방어, 콤보 초기화")
	b._on_judged("MISS",0.0,2)
	check(b.player_hp < start, "방어 소모")
	for i in 7:
		Audience.receive_chat("ab","!러시")
		b._tick_support(15.0)
		check(b.rush_level == mini(2+i,5), "러시 %d회 적용" % (i + 1))
	Audience.receive_chat("ab","!방어")
	b._tick_support(15.0)
	Audience.receive_chat("ab","!공격")
	b._tick_support(15.0)
	Audience.stop()
	check(not b._support and not b._shield and b._boost == 0.0, "종료 시 임시 효과 제거")
	Audience.rehearse()
	Audience.receive_chat("ab","!방어")
	b._tick_support(15.0)
	b.options = ["onelife"]
	b._on_judged("MISS",0.0,3)
	check(b.player_hp > 0.0 and not b._ended and not b._shield, "방어 1회는 한 목숨 옵션의 MISS도 막음")
	b._on_judged("MISS",0.0,3)
	check(b.player_hp == 0.0 and b._ended and not Audience.in_battle, "한 목숨 옵션 유지")
	await get_tree().create_timer(0.6).timeout
	b.queue_free()
	Audience.stop()
	await get_tree().process_frame
	print("DONE audience failures=", fails)
	get_tree().quit(1 if fails else 0)
