extends CanvasLayer
## 연결, 리허설, 후원 패널티 상태는 한 번의 실행에만 유지한다. 세이브에 계정 정보를 남기지 않는다.
signal status_changed
signal stopped
signal donation_penalty(effect: Dictionary)

const Session = preload("res://scenes/audience/chzzk_session.gd")
const A = preload("res://scenes/ui/arcade_theme.gd")

const DEMO_KEYS := {
	KEY_F1: 1000,
	KEY_F2: 5000,
	KEY_F3: 10000,
	KEY_F4: 30000,
	KEY_F6: 50000,
}

const PENALTY_TIERS: Array[Dictionary] = [
	{
		"id": "speed",
		"min_amount": 1000,
		"range_label": "1,000~4,999원",
		"short_amount": "1천+",
		"name": "가속 패널티",
		"short_name": "가속",
		"hud_detail": "×1.25 8초",
		"desc": "8초간 스크롤 속도 ×1.25",
		"duration": 8.0,
		"speed_mult": 1.25,
	},
	{
		"id": "fade",
		"min_amount": 5000,
		"range_label": "5,000~9,999원",
		"short_amount": "5천+",
		"name": "시야 제한",
		"short_name": "시야",
		"hud_detail": "암전 -40",
		"desc": "10초간 페이드인(0.45) + 러시 -40",
		"duration": 10.0,
		"fade_in": 0.45,
		"rush_drain": 40.0,
	},
	{
		"id": "strict",
		"min_amount": 10000,
		"range_label": "10,000~29,999원",
		"short_amount": "1만+",
		"name": "보스 회복 & 엄격 판정",
		"short_name": "엄격",
		"hud_detail": "+8% ×.80",
		"desc": "보스 HP +8% + 10초간 판정 ×0.80",
		"duration": 10.0,
		"boss_heal_ratio": 0.08,
		"judge_scale": 0.80,
	},
	{
		"id": "curse",
		"min_amount": 30000,
		"range_label": "30,000~49,999원",
		"short_amount": "3만+",
		"name": "스칼렛 저주",
		"short_name": "저주",
		"hud_detail": "+15% 12초",
		"desc": "보스 +15% · HP -15 · 12초간 ×1.35/시야/엄격",
		"duration": 12.0,
		"boss_heal_ratio": 0.15,
		"speed_mult": 1.35,
		"fade_in": 0.48,
		"judge_scale": 0.78,
		"player_damage": 15.0,
	},
	{
		"id": "judgment",
		"min_amount": 50000,
		"range_label": "50,000원 이상",
		"short_amount": "5만+",
		"name": "진홍의 심판",
		"short_name": "심판",
		"hud_detail": "+25% 15초",
		"desc": "보스 +25% · HP -25 · 러시 0 · 15초간 ×1.45/시야/엄격",
		"duration": 15.0,
		"boss_heal_ratio": 0.25,
		"speed_mult": 1.45,
		"fade_in": 0.55,
		"judge_scale": 0.72,
		"rush_reset": true,
		"player_damage": 25.0,
	},
]

var active := false
var demo := false
var status := "연결 안 됨"
var in_battle := false
var penalties_allowed := false

var _client: Session
var _banner: Label
var _badge: Label
var _banner_gold_style: StyleBoxFlat
var _banner_crimson_style: StyleBoxFlat
var _until := 0
var _donations := 0
var _pulse: Tween


static func format_won(amount: int) -> String:
	var won := str(amount)
	for i in range(won.length() - 3, 0, -3):
		won = won.insert(i, ",")
	return won


static func penalty_for(amount: int) -> Dictionary:
	var matched: Dictionary = {}
	for tier in PENALTY_TIERS:
		if amount >= int(tier["min_amount"]):
			matched = tier
	if matched.is_empty():
		return {}
	var effect := matched.duplicate()
	effect["amount"] = amount
	return effect


func _ready() -> void:
	layer = 29
	_badge = A.text(self, "", Rect2(738, 18, 520, 38), 17, A.MINT, HORIZONTAL_ALIGNMENT_CENTER)
	_badge.add_theme_stylebox_override("normal", A.make_pixel_box())
	_badge.hide()
	_banner_gold_style = A.make_pixel_box(A.BASE, A.GOLD)
	_banner_crimson_style = A.make_pixel_box(A.BASE, A.CRIMSON)
	_banner = A.text(self, "", Rect2(738, 66, 520, 50), 18, A.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_banner.add_theme_stylebox_override("normal", _banner_gold_style)
	_banner.hide()


func connect_channel(client_id: String, client_secret: String) -> void:
	stop()
	_client = Session.new()
	add_child(_client)
	_client.donation.connect(receive_donation)
	_client.state_changed.connect(_set_status)
	_client.start(client_id, client_secret)


func rehearse() -> void:
	stop()
	demo = true
	_set_status("리허설 중   F1~F4·F6 후원 패널티 테스트   F9 종료", true)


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
		_banner.hide()
		_until = 0
		_donations = 0
		stopped.emit()
	_refresh_badge()
	status_changed.emit()


func _refresh_badge() -> void:
	_badge.visible = active and not in_battle
	if _badge.visible:
		var mode := "리허설" if demo else "LIVE"
		_badge.text = "%s    후원 패널티 대기 중" % mode


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or event.is_echo() or not event.pressed:
		return
	if event.keycode == KEY_F9 and (demo or _client):
		stop()
		Dialogue.toast("시청자 참여 종료")
	elif demo and DEMO_KEYS.has(event.keycode):
		receive_donation(int(DEMO_KEYS[event.keycode]))
	else:
		return
	get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if _banner.visible and Time.get_ticks_msec() >= _until:
		_banner.hide()
		_donations = 0


func receive_donation(amount: int) -> void:
	if not active or amount <= 0:
		return
	var effect := penalty_for(amount)
	var trigger := in_battle and penalties_allowed and not effect.is_empty()
	_thanks(amount, effect if trigger else {})
	if trigger:
		donation_penalty.emit(effect)


func _apply_layout() -> void:
	if in_battle:
		_badge.position = Vector2(5, 8)
		_badge.size = Vector2(112, 48)
		_banner.position = Vector2(5, 508)
		_banner.size = Vector2(112, 96)
		_banner.clip_text = false
		_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_banner.add_theme_font_size_override("font_size", 13)
	else:
		_badge.position = Vector2(738, 18)
		_badge.size = Vector2(520, 38)
		_banner.position = Vector2(738, 66)
		_banner.size = Vector2(520, 50)
		_banner.clip_text = true
		_banner.autowrap_mode = TextServer.AUTOWRAP_OFF
		_banner.add_theme_font_size_override("font_size", 18)


func _thanks(amount: int, effect: Dictionary) -> void:
	# 시청자가 입력한 문자열이나 닉네임은 그대로 출력하지 않는다.
	var now := Time.get_ticks_msec()
	_apply_layout()
	var prefix := "[테스트]  " if demo else ""
	var is_penalty := not effect.is_empty()
	if is_penalty:
		_donations = 0
		_until = now + 4000
		_banner.add_theme_stylebox_override("normal", _banner_crimson_style)
		_banner.text = "%s♥ %s원 후원!  %s" % [prefix, format_won(amount), effect["name"]]
	else:
		if now >= _until or _donations == 0:
			_until = now + 4000
			_donations = 0
		_donations += amount
		_banner.add_theme_stylebox_override("normal", _banner_gold_style)
		_banner.text = "%s♥  %s원 후원 감사합니다!" % [prefix, format_won(_donations)]
	var was_visible := _banner.visible
	_banner.show()
	if not was_visible or is_penalty:
		if _pulse:
			_pulse.kill()
		_banner.modulate = A.CRIMSON if is_penalty else A.GOLD
		_pulse = create_tween()
		_pulse.tween_property(_banner, "modulate", Color.WHITE, 0.45)


func begin_battle(allowed: bool) -> void:
	in_battle = true
	penalties_allowed = allowed
	_apply_layout()
	_refresh_badge()


func end_battle() -> void:
	in_battle = false
	penalties_allowed = false
	_apply_layout()
	_refresh_badge()
