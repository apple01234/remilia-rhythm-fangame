extends CanvasLayer
## 연결, 리허설, 투표 상태는 한 번의 실행에만 유지한다. 세이브에 계정 정보를 남기지 않는다.
signal status_changed
signal stopped

const Session = preload("res://scenes/audience/chzzk_session.gd")
const COMMANDS := ["!공격", "!방어", "!러시"]
const ROUND := 15.0
const MAX_VOTERS := 10000
const A = preload("res://scenes/ui/arcade_theme.gd")

var active := false
var demo := false
var status := "연결 안 됨"
var counts := [0, 0, 0]
var in_battle := false
var voting := false
var time_left := ROUND

var _client: Session
var _voters := {}
var _demo_id := 0
var _field_deadline := 0
var _banner: Label
var _badge: Label
var _until := 0
var _donations := 0
var _hearts := 0
var _pulse: Tween


func _ready() -> void:
	layer = 26
	_badge = A.text(self, "", Rect2(720, 18, 538, 38), 17, A.MINT, HORIZONTAL_ALIGNMENT_CENTER)
	_badge.add_theme_stylebox_override("normal", A.make_pixel_box())
	_badge.hide()
	_banner = A.text(self, "", Rect2(760, 66, 498, 50), 20, A.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_banner.add_theme_stylebox_override("normal", A.make_pixel_box(A.BASE, A.GOLD))
	_banner.hide()


func connect_channel(with_donation: bool, client_id: String, client_secret: String) -> void:
	stop()
	_client = Session.new()
	add_child(_client)
	_client.chat.connect(receive_chat)
	_client.donation.connect(receive_donation)
	_client.state_changed.connect(_set_status)
	_client.start(with_donation, client_id, client_secret)


func rehearse() -> void:
	stop()
	demo = true
	_set_status("리허설 중   F1~F3 투표   F6 후원 테스트", true)


func stop() -> void:
	if _client:
		_client.shutdown()
		_client.queue_free()
		_client = null
	demo = false
	_set_status("연결 안 됨", false)


func _set_status(message: String, online: bool) -> void:
	status = message
	active = online
	if not active:
		_clear_votes()
		_banner.hide()
		_until = 0
		stopped.emit()
	_refresh_badge()
	status_changed.emit()


func _refresh_badge() -> void:
	_badge.visible = active and not in_battle
	if _badge.visible:
		var mode := "리허설" if demo else "LIVE"
		_badge.text = "%s    다음 전투    !공격 %d   !방어 %d   !러시 %d" % [mode, counts[0], counts[1], counts[2]]


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or event.is_echo() or not event.pressed:
		return
	if event.keycode == KEY_F9 and (demo or _client):
		stop()
		Dialogue.toast("시청자 참여 종료")
	elif demo and event.keycode in [KEY_F1, KEY_F2, KEY_F3]:
		_demo_id += 1
		receive_chat(str(_demo_id), COMMANDS[event.keycode - KEY_F1])
	elif demo and event.keycode == KEY_F6:
		receive_donation(1000)
	else:
		return
	get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if _banner.visible and now >= _until:
		_banner.hide()
	if _field_deadline > 0 and now >= _field_deadline:
		_clear_votes()


func receive_chat(sender: String, command: String) -> void:
	if not active or sender.is_empty():
		return
	if command == "!응원":
		_thanks(0)
		return
	var choice := COMMANDS.find(command)
	if choice < 0 or (in_battle and not voting):
		return
	if _voters.has(sender):
		if _voters[sender] == choice:
			return
		counts[_voters[sender]] -= 1
	elif _voters.size() >= MAX_VOTERS:
		return
	if not in_battle and _voters.is_empty():
		_field_deadline = Time.get_ticks_msec() + 90000
	_voters[sender] = choice
	counts[choice] += 1
	_refresh_badge()


func receive_donation(amount: int) -> void:
	if active and amount > 0:
		_thanks(amount)


func _thanks(amount: int) -> void:
	# 여러 건을 한 줄로 합치고 시청자가 입력한 문자열은 그대로 출력하지 않는다.
	var now := Time.get_ticks_msec()
	if now >= _until or (amount > 0 and _donations == 0):
		_until = now + 4000
		_hearts = 0
		_donations = 0
	_hearts += 1
	_donations += amount
	_banner.position = Vector2(695, 363) if in_battle else Vector2(760, 66)
	var msg := "♥  응원 %d회  감사합니다!" % _hearts
	if _donations > 0:
		var won := str(_donations)
		for i in range(won.length() - 3, 0, -3):
			won = won.insert(i, ",")
		msg = "♥  %s원 후원 감사합니다!" % won
	_banner.text = ("[테스트]  " if demo else "") + msg
	if not _banner.visible:
		_banner.show()
		if _pulse:
			_pulse.kill()
		_banner.modulate = A.GOLD
		_pulse = create_tween()
		_pulse.tween_property(_banner, "modulate", Color.WHITE, 0.45)


func _clear_votes() -> void:
	_voters.clear()
	counts.fill(0)
	time_left = ROUND
	_field_deadline = 0
	_refresh_badge()


func begin_battle(allowed: bool) -> void:
	in_battle = true
	voting = allowed
	_banner.position = Vector2(695, 363)
	_refresh_badge()
	if allowed:
		if _field_deadline > Time.get_ticks_msec():
			time_left = 0.0
		else:
			_clear_votes()
		_field_deadline = 0


func end_battle() -> void:
	if voting:
		_clear_votes()
	in_battle = false
	voting = false
	_banner.position = Vector2(760, 66)
	_refresh_badge()


## 한 라운드에 한 번만 적용한다. 최다 득표가 동률이면 추첨한다.
func advance(seconds: float) -> String:
	if not active or not voting:
		return ""
	time_left -= seconds
	if time_left > 0:
		return ""
	var winners := []
	var best: int = counts.max()
	if best > 0:
		for i in counts.size():
			if counts[i] == best:
				winners.append(COMMANDS[i])
	_clear_votes()
	return "" if winners.is_empty() else winners.pick_random()
