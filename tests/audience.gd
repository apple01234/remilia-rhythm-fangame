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


func tap_key(code: int) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _ready() -> void:
	await get_tree().process_frame
	GameState.reset()
	GameState.scroll_speed = 1.0

	# 1. 시청자 참여 메뉴 및 로그인 폼 검사 (후원 전용)
	var panel := preload("res://scenes/audience/audience.tscn").instantiate()
	add_child(panel)
	check(panel._list.item_count == 5 and panel._list.get_item_text(0) == "치지직 후원 연결", "메뉴가 후원 전용 5개 항목으로 구성됨")
	panel._choose(0)
	var form = panel._login
	check(form != null and not ("with_donation" in form) and form._secret.secret, "후원 전용 로그인 창 및 시크릿 마스킹")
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

	# 2. ChzzkSession 후원 전용 구독 및 프레임 파싱 검사
	var session := TestSession.new()
	add_child(session)
	check(not session.has_signal("chat") and session.has_signal("donation"), "채팅 시그널 제거, 후원 시그널 유지")
	session.donation.connect(Audience.receive_donation)
	session.state_changed.connect(Audience._set_status)
	session._state = "round"
	check(session._callback_code("GET /callback?state=other&code=abc HTTP/1.1") == "", "다른 로그인 요청 거부")
	check(session._callback_code("GET /callback?state=round&code=a%2Bb HTTP/1.1") == "a+b", "로그인 응답 해석")
	check(session._socket_address("https://ssio08.nchat.naver.com:443?auth=TEST") == "wss://ssio08.nchat.naver.com/socket.io/?auth=TEST&EIO=3&transport=websocket", "공식 소켓 주소")
	check(session._socket_address("http://example.net?auth=TEST").is_empty(), "비공식 주소 거부")

	session._handle_frame('42["SYSTEM",{"type":"connected","data":{"sessionKey":"abc+1"}}]')
	for i in 3:
		await get_tree().process_frame
	var path := "/open/v1/sessions/events/subscribe/"
	check(Audience.active and session.subscriptions == [path + "donation?sessionKey=abc%2B1"], "채팅 미구독·후원 단독 구독")
	check(Audience.status == "치지직 후원 연결됨", "후원 전용 연결 상태 문구")
	check(Audience._badge.visible and "후원 패널티 대기 중" in Audience._badge.text, "필드 배지 문구 표시")

	session._handle_frame('42["SYSTEM",{"type":"subscribed","data":{"channelId":"A","eventType":"DONATION"}}]')
	# 채팅 프레임은 어떤 형태든 완전히 무시되어야 함
	session._handle_frame('42["CHAT",{"channelId":"A","senderChannelId":"ab","content":"!공격"}]')
	session._handle_frame('42["CHAT",{"channelId":"A","senderChannelId":"ab","content":"!응원"}]')
	session._handle_frame('42["CHAT",{}]')
	session._handle_frame('42["CHAT",')
	check(not Audience._banner.visible, "CHAT 프레임 완전 무시")

	# 다른 채널 / 미지원 타입 후원 무시
	session._handle_frame("42" + JSON.stringify(["DONATION", {"donationType": "CHAT", "channelId": "B", "payAmount": "5000"}]))
	session._handle_frame("42" + JSON.stringify(["DONATION", {"donationType": "MISSION", "channelId": "A", "payAmount": "5000"}]))
	check(not Audience._banner.visible, "다른 채널·미지원 후원 타입 무시")

	# 문자열/숫자 후원 금액 파싱 + 익명 처리(닉네임·메시지 미노출)
	var emitted := []
	var cap := func(effect: Dictionary) -> void: emitted.append(effect)
	Audience.donation_penalty.connect(cap)
	var gift := {"donationType": "CHAT", "channelId": "A", "payAmount": "500", "donatorNickname": "secret_nick", "donationText": "raw_chat_text"}
	session._handle_frame("42" + JSON.stringify(["DONATION", gift]))
	gift.donationType = "VIDEO"
	gift.payAmount = 400
	session._handle_frame("42" + JSON.stringify(["DONATION", JSON.stringify(gift)]))
	check(Audience._banner.visible and Audience._banner.text == "♥  900원 후원 감사합니다!", "문자열·숫자 후원 합계 및 1,000원 미만 배너 전용")
	check(not Audience._banner.text.contains("secret_nick") and not Audience._banner.text.contains("raw_chat_text"), "닉네임·후원 메시지 원문 비노출")
	check(emitted.is_empty(), "전투 밖에서는 패널티 시그널 미발생")

	session._handle_frame('42["SYSTEM",{"type":"revoked","data":{}}]')
	check(not Audience.active and not Audience._banner.visible, "권한 취소 시 연결 해제 및 배너 숨김")
	session.queue_free()
	await get_tree().process_frame

	# 3. 프롤로그(forced_loss) 패널티 제외 검사
	Audience.rehearse()
	var b_pro := Game.BATTLE_SCENE.instantiate()
	b_pro.setup(Battles.get_def("b01"))
	add_child(b_pro)
	check(Audience.in_battle and not Audience.penalties_allowed, "프롤로그 전투는 패널티 비활성")
	var pro_hud_text := ""
	for child in b_pro._support.get_children():
		if child is Label:
			pro_hud_text += child.text + "\n"
	check("프롤로그 제외" in pro_hud_text, "프롤로그 HUD에 '프롤로그 제외' 표시")
	var pro_enemy_hp: float = b_pro.enemy_hp
	var pro_player_hp: float = b_pro.player_hp
	var pro_speed: float = b_pro.playfield.scroll_speed
	Audience.receive_donation(50000)
	check(emitted.is_empty() and b_pro.enemy_hp == pro_enemy_hp and b_pro.player_hp == pro_player_hp and is_equal_approx(b_pro.playfield.scroll_speed, pro_speed), "프롤로그에서는 50,000원 후원에도 패널티 미적용")
	b_pro.queue_free()
	await get_tree().process_frame

	# 4. 일반 전투에서 모든 5단계 후원 패널티 + 1,000원 미만 검사
	GameState.options_equipped = []
	GameState.scroll_speed = 1.0
	var b := Game.BATTLE_SCENE.instantiate()
	b.setup(Battles.get_def("b02"))
	add_child(b)
	check(Audience.in_battle and Audience.penalties_allowed and b._support != null, "일반 전투 후원 패널티 HUD 활성화")
	check(b._penalty_status.text == "대기 중", "초기 HUD 상태 '대기 중'")

	# 4-0. 1,000원 미만: 감사 배너만 표시
	emitted.clear()
	Audience.receive_donation(999)
	check(emitted.is_empty() and b._active_penalties.is_empty() and Audience._banner.visible and "999원" in Audience._banner.text, "1,000원 미만(999원): 배너만 표시, 패널티 없음")

	# 4-1. 1,000원: 가속 패널티 (speed, 8초, x1.25)
	Audience.receive_donation(1000)
	check(emitted.size() == 1 and emitted[-1]["id"] == "speed", "1,000원: speed 패널티 시그널")
	check(is_equal_approx(b.playfield.scroll_speed, 1.25) and "가속 8초" in b._penalty_status.text, "1,000원: 스크롤 x1.25 및 HUD 카운트다운")
	check("가속 패널티" in Audience._banner.text, "배너에 패널티 이름 표시")
	# 실시간 배속 조절(1/2키) 합성 및 만료 시 새 기본 배속 유지 검사
	b._adjust_live_speed(1)
	var adjusted_base: float = GameState.scroll_speed
	check(is_equal_approx(b.playfield.scroll_speed, adjusted_base * 1.25), "실시간 배속 변경 시 활성 패널티와 합성")
	b._tick_support(8.0)
	check(b._active_penalties.is_empty() and is_equal_approx(b.playfield.scroll_speed, adjusted_base), "8초 만료 후 변경된 기본 배속으로 정확 복원")
	check(b._penalty_status.text == "대기 중", "만료 후 HUD '대기 중' 복원")
	GameState.scroll_speed = 1.0
	b._base_scroll_speed = 1.0
	b._apply_penalty_modifiers()

	# 4-2. 5,000원: 시야 제한 (fade, 10초, fade_in=0.45, rush_gauge -40)
	b.rush_gauge = 65.0
	Audience.receive_donation(5000)
	check(is_equal_approx(b.playfield.fade_in, 0.45) and is_equal_approx(b.rush_gauge, 25.0), "5,000원: 페이드인 0.45 + 러시 게이지 -40")
	Audience.receive_donation(5000)
	check(is_equal_approx(b.rush_gauge, 0.0), "5,000원: 러시 게이지 0 하한 클램프")
	b._tick_support(10.0)
	check(is_equal_approx(b.playfield.fade_in, 0.0), "10초 만료 후 페이드인 원복")

	# 4-3. 10,000원: 보스 회복 & 엄격 판정 (strict, 10초, 보스 +8%, judge_scale 0.80)
	b._judged_count = 1
	b._accuracy_sum = 1.0
	b._enemy_hp_penalty = 0.0
	b._update_stats()
	check(b.enemy_hp > 95.0, "첫 노트 1타 PERFECT로 보스 HP가 즉시 0% 되지 않고 정상 점진 감소")
	b._judged_count = b._total_judgements
	b._accuracy_sum = float(b._total_judgements)
	b._update_stats()
	Audience.receive_donation(10000)
	check(is_equal_approx(b._enemy_hp_penalty, 8.0) and is_equal_approx(b.enemy_hp, 8.0) and is_equal_approx(b.playfield.judge_scale, 0.80), "10,000원: 보스 HP +8% 및 판정 x0.80")
	b._enemy_hp_penalty = 98.0
	Audience.receive_donation(10000)
	check(is_equal_approx(b.enemy_hp, 100.0), "10,000원: 보스 HP 최대치 상한 클램프")
	b._tick_support(10.0)
	check(is_equal_approx(b.playfield.judge_scale, 1.0), "10초 만료 후 판정 원복")

	# 4-4. 30,000원: 스칼렛 저주 (curse, 12초, 보스 +15%, x1.35, fade 0.48, judge 0.78, HP -15)
	b._enemy_hp_penalty = 0.0
	b.player_hp = 80.0
	Audience.receive_donation(30000)
	check(is_equal_approx(b._enemy_hp_penalty, 15.0) and is_equal_approx(b.enemy_hp, 15.0), "30,000원: 보스 HP +15%")
	check(is_equal_approx(b.playfield.scroll_speed, 1.35) and is_equal_approx(b.playfield.fade_in, 0.48) and is_equal_approx(b.playfield.judge_scale, 0.78), "30,000원: x1.35 / 페이드 0.48 / 판정 0.78")
	check(is_equal_approx(b.player_hp, 65.0), "30,000원: 플레이어 HP -15")
	# 비즉사 클램프 (HP 1 유지, 원라이프 포함)
	b.options = ["onelife"]
	b.player_hp = 10.0
	Audience.receive_donation(30000)
	check(is_equal_approx(b.player_hp, 1.0) and not b._ended, "30,000원: 플레이어 HP 최소 1 유지(원라이프에서도 즉사 방지)")
	b._tick_support(12.0)
	check(is_equal_approx(b.playfield.scroll_speed, 1.0) and is_equal_approx(b.playfield.fade_in, 0.0) and is_equal_approx(b.playfield.judge_scale, 1.0), "12초 만료 후 저주 전체 원복")

	# 4-5. 50,000원: 진홍의 심판 (judgment, 15초, 보스 +25%, x1.45, fade 0.55, judge 0.72, 러시 0, HP -25)
	b._enemy_hp_penalty = 0.0
	b.rush_gauge = 85.0
	b.player_hp = 50.0
	Audience.receive_donation(50000)
	check(is_equal_approx(b._enemy_hp_penalty, 25.0) and is_equal_approx(b.enemy_hp, 25.0), "50,000원: 보스 HP +25%")
	check(is_equal_approx(b.playfield.scroll_speed, 1.45) and is_equal_approx(b.playfield.fade_in, 0.55) and is_equal_approx(b.playfield.judge_scale, 0.72), "50,000원: x1.45 / 페이드 0.55 / 판정 0.72")
	check(is_equal_approx(b.rush_gauge, 0.0) and is_equal_approx(b.player_hp, 25.0), "50,000원: 러시 게이지 0 초기화 + 플레이어 HP -25")
	b.player_hp = 12.0
	Audience.receive_donation(50000)
	check(is_equal_approx(b.player_hp, 1.0) and not b._ended, "50,000원: 플레이어 HP 최소 1 유지(즉사 방지)")
	b._tick_support(15.0)
	check(is_equal_approx(b.playfield.scroll_speed, 1.0) and is_equal_approx(b.playfield.fade_in, 0.0) and is_equal_approx(b.playfield.judge_scale, 1.0), "15초 만료 후 심판 전체 원복")

	# 4-6. post_fx_mode == OFF(2) 시 번쩍임/흔들림 없음 검사
	var saved_fx := GameState.post_fx_mode
	GameState.post_fx_mode = GameState.POST_FX_OFF
	b._penalty_flash = 0.0
	b._player_hurt = 0.0
	Audience.receive_donation(50000)
	check(b._penalty_flash == 0.0 and b._player_hurt == 0.0, "화면 효과 끄기(post_fx_mode=2)에서는 번쩍임·피격 흔들림 비활성")
	GameState.post_fx_mode = saved_fx

	# 4-7. 리허설 단축키 F1~F4, F6 및 F9 종료 검사
	b._clear_penalties()
	emitted.clear()
	tap_key(KEY_F1)
	tap_key(KEY_F2)
	tap_key(KEY_F3)
	tap_key(KEY_F4)
	tap_key(KEY_F6)
	var key_ids := []
	for e in emitted:
		key_ids.append(e["id"])
	check(key_ids == ["speed", "fade", "strict", "curse", "judgment"], "리허설 단축키 F1~F4·F6로 5단계 패널티 실행")
	tap_key(KEY_F9)
	check(not Audience.active and b._support == null and b._active_penalties.is_empty(), "F9 종료 시 HUD 제거 및 패널티 즉시 해제")
	b.queue_free()
	await get_tree().process_frame

	# 5. 장착 옵션(fast, fade, lenient) 합성 + Audience.stop() 및 전투 종료 복원 검사
	GameState.scroll_speed = 1.0
	GameState.options_equipped = ["fast", "fade", "lenient"]
	Audience.rehearse()
	var b_opt := Game.BATTLE_SCENE.instantiate()
	b_opt.setup(Battles.get_def("b02"))
	add_child(b_opt)
	check(is_equal_approx(b_opt.playfield.scroll_speed, 1.5) and is_equal_approx(b_opt.playfield.fade_in, 0.45) and is_equal_approx(b_opt.playfield.judge_scale, 1.25), "옵션 기본값 확인 (fast/fade/lenient)")
	Audience.receive_donation(30000)
	check(is_equal_approx(b_opt.playfield.scroll_speed, 1.5 * 1.35) and is_equal_approx(b_opt.playfield.fade_in, 0.48) and is_equal_approx(b_opt.playfield.judge_scale, 1.25 * 0.78), "옵션 + 30,000원 저주 합성 적용")
	b_opt._process(0.05)
	Audience.stop()
	var ab_cleared: bool = is_equal_approx(float(b_opt._penalty_fx_timer), 0.0)
	if b_opt._post_fx.has("aberration"):
		var ab_node: Object = b_opt._post_fx["aberration"]
		if "intensity" in ab_node:
			ab_cleared = ab_cleared and is_equal_approx(float(ab_node.get("intensity")), 0.0)
		elif "amount" in ab_node:
			ab_cleared = ab_cleared and is_equal_approx(float(ab_node.get("amount")), 0.0)
		elif "strength" in ab_node:
			ab_cleared = ab_cleared and is_equal_approx(float(ab_node.get("strength")), 0.0)
	check(ab_cleared, "패널티 연출 도중 Audience.stop() 시 aberration 포스트 FX 초기화")
	check(is_equal_approx(b_opt.playfield.scroll_speed, 1.5) and is_equal_approx(b_opt.playfield.fade_in, 0.45) and is_equal_approx(b_opt.playfield.judge_scale, 1.25), "Audience.stop() 시 장착 옵션 값으로 정확 복원")
	Audience.rehearse()
	Audience.receive_donation(50000)
	check(is_equal_approx(b_opt.playfield.scroll_speed, 1.5 * 1.45) and is_equal_approx(b_opt.playfield.fade_in, 0.55) and is_equal_approx(b_opt.playfield.judge_scale, 1.25 * 0.72), "옵션 + 50,000원 심판 합성 적용")
	b_opt._finish("win")
	check(not Audience.in_battle and is_equal_approx(b_opt.playfield.scroll_speed, 1.5) and is_equal_approx(b_opt.playfield.fade_in, 0.45) and is_equal_approx(b_opt.playfield.judge_scale, 1.25), "전투 종료 시 옵션 기본값 복원 및 전투 상태 해제")
	await get_tree().create_timer(0.6).timeout
	b_opt.queue_free()
	Audience.donation_penalty.disconnect(cap)
	Audience.stop()
	await get_tree().process_frame
	for p in Game._sfx_pool:
		p.stop()
	OS.delay_msec(100)
	print("DONE audience failures=", fails)
	get_tree().quit(1 if fails else 0)
