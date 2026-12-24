extends CanvasLayer

signal closed

const Session = preload("res://scenes/audience/chzzk_session.gd")
const Login = preload("res://scenes/audience/channel_login.gd")
const A = preload("res://scenes/ui/arcade_theme.gd")

var _login: Login
var _list: ItemList
var _status: Label
var _hint: Label
var _previous_focus: Control


func _ready() -> void:
	_previous_focus = get_viewport().gui_get_focus_owner()
	var dim := ColorRect.new()
	dim.color = Color(A.BG_SHADOW, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var box := Ui.make_panel(self, Rect2(110, 76, 1060, 576), "시청자 참여")
	_status = Ui.label("", 20, A.MINT)
	box.add_child(_status)
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
	_list = Ui.item_list(["치지직 후원 연결", "리허설 시작", "참여 종료", "설정 폴더 열기", "돌아가기"])
	_list.custom_minimum_size.x = 300
	_list.add_theme_constant_override("v_separation", 14)
	row.add_child(_list)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	row.add_child(right)
	right.add_child(Ui.label("후원 금액별 전투 패널티 (채팅 연동 미사용)", 21, A.GOLD))
	var tiers := GridContainer.new()
	tiers.columns = 2
	tiers.add_theme_constant_override("h_separation", 16)
	tiers.add_theme_constant_override("v_separation", 8)
	right.add_child(tiers)
	for tier in Audience.PENALTY_TIERS:
		var is_top := int(tier["min_amount"]) >= 30000
		var tag := A.text(tiers, String(tier["range_label"]), Rect2(), 16, A.GOLD if is_top else A.MINT, HORIZONTAL_ALIGNMENT_CENTER)
		tag.custom_minimum_size = Vector2(158, 36)
		tag.add_theme_stylebox_override("normal", A.make_stamp(A.CRIMSON if int(tier["min_amount"]) >= 50000 else A.SURFACE_ALT))
		var detail := Ui.label("%s: %s" % [tier["name"], tier["desc"]], 16)
		detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detail.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tiers.add_child(detail)
	right.add_child(Ui.label("1,000원 미만은 감사 배너만 표시되며, 프롤로그는 제외돼요.\n후원 피해로 플레이어 HP는 1 미만으로 내려가지 않아요.", 16, A.INK_MUTED))
	_hint = Ui.label("", 17, A.GOLD)
	right.add_child(_hint)
	box.add_child(Ui.label("↑↓ 선택     Z 결정     X 돌아가기     F9 즉시 연결 해제", 17, A.INK_MUTED))
	_list.item_selected.connect(_describe)
	_list.item_activated.connect(_choose)
	_list.grab_focus()
	Audience.status_changed.connect(_refresh)
	_refresh()
	_describe(0)


func _refresh() -> void:
	_status.text = Audience.status


func _describe(index: int) -> void:
	_hint.text = [
		"앱 정보를 입력하고 브라우저에서 승인하세요.\n후원 조회 권한만 필요해요. 수익화 전 음원과 FMOD 조건을 확인하세요.",
		"F1 1천원   F2 5천원   F3 1만원   F4 3만원   F6 5만원   F9 종료\n리허설에서는 채널 연결과 실제 결제가 없어요.",
		"연결과 리허설을 멈추고 적용 중인 패널티와 임시 인증 정보를 지웁니다.",
		"선택 사항입니다. chzzk.cfg에 저장한 앱 정보를\n연결 화면에서 불러옵니다.",
		"현재 참여 모드를 유지하고 게임으로 돌아갑니다."
	][index]


func _input(event: InputEvent) -> void:
	if _login or event.is_echo():
		return
	if event.is_action_pressed("cancel"):
		get_viewport().set_input_as_handled()
		_choose(4)
	elif event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		var selected := _list.get_selected_items()
		if not selected.is_empty():
			_choose(selected[0])


func _choose(index: int) -> void:
	match index:
		0:
			_login = Login.new()
			add_child(_login)
			await _login.closed
			_login = null
			_list.grab_focus()
		1:
			Audience.rehearse()
			_describe(1)
		2:
			Audience.stop()
		3:
			_open_config()
		4:
			if is_instance_valid(_previous_focus):
				_previous_focus.grab_focus()
			closed.emit()


func _open_config() -> void:
	if not FileAccess.file_exists(Session.CONFIG):
		var cfg := ConfigFile.new()
		cfg.set_value("chzzk", "client_id", "")
		cfg.set_value("chzzk", "client_secret", "")
		if cfg.save(Session.CONFIG) != OK:
			_hint.text = "설정 파일을 만들 수 없습니다."
			return
	OS.shell_show_in_file_manager(ProjectSettings.globalize_path(Session.CONFIG))
