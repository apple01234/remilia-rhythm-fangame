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
	var box := Ui.make_panel(self, Rect2(130, 86, 1020, 560), "시청자 참여")
	_status = Ui.label("", 21, A.MINT)
	box.add_child(_status)
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 28)
	box.add_child(row)
	_list = Ui.item_list(["치지직 채팅 연결", "채팅 + 후원 연결", "리허설 시작", "참여 종료", "설정 폴더 열기", "돌아가기"])
	_list.custom_minimum_size.x = 328
	_list.add_theme_constant_override("v_separation", 13)
	row.add_child(_list)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 12)
	row.add_child(right)
	right.add_child(Ui.label("15초마다 한 사람 한 표", 22, A.GOLD))
	var commands := GridContainer.new()
	commands.columns = 2
	commands.add_theme_constant_override("h_separation", 20)
	commands.add_theme_constant_override("v_separation", 9)
	right.add_child(commands)
	var names := ["!공격", "!방어", "!러시", "!응원"]
	var effects := ["10초간 공격력 15% 증가", "다음 MISS 한 번의 HP 피해 방어", "RUSH 한 단계 상승", "하트로 응원 보내기"]
	for i in names.size():
		var tag := A.text(commands, names[i], Rect2(), 18, A.MINT, HORIZONTAL_ALIGNMENT_CENTER)
		tag.custom_minimum_size = Vector2(94, 36)
		tag.add_theme_stylebox_override("normal", A.make_stamp(A.SURFACE_ALT))
		var detail := Ui.label(effects[i], 20)
		detail.custom_minimum_size.x = 434
		detail.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		commands.add_child(detail)
	right.add_child(Ui.label("전투 전 투표는 90초간 유효하며 프롤로그는 제외돼요.\n채팅·영상 후원은 감사 인사로 표시돼요.", 18, A.INK_MUTED))
	_hint = Ui.label("", 18, A.GOLD)
	right.add_child(_hint)
	box.add_child(Ui.label("↑↓ 선택     Z 결정     X 돌아가기     F9 즉시 연결 해제", 18, A.INK_MUTED))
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
		"앱 정보를 입력하고 브라우저에서 승인하세요.\n채팅 메시지 조회 권한이 필요해요.",
		"채팅 메시지 조회와 후원 조회 권한이 필요해요.\n수익화 전 음원과 FMOD 사용 조건을 확인하세요.",
		"F1 공격  /  F2 방어  /  F3 러시  /  F6 모의 후원\n리허설에서는 채널 연결과 실제 결제가 없어요.",
		"연결과 리허설을 멈추고 투표와 임시 인증 정보를 지웁니다.",
		"선택 사항입니다. chzzk.cfg에 저장한 앱 정보를\n연결 화면에서 불러옵니다.",
		"현재 참여 모드를 유지하고 게임으로 돌아갑니다."
	][index]


func _input(event: InputEvent) -> void:
	if _login or event.is_echo():
		return
	if event.is_action_pressed("cancel"):
		get_viewport().set_input_as_handled()
		_choose(5)
	elif event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		var selected := _list.get_selected_items()
		if not selected.is_empty():
			_choose(selected[0])


func _choose(index: int) -> void:
	match index:
		0, 1:
			_login = Login.new()
			_login.with_donation = index == 1
			add_child(_login)
			await _login.closed
			_login = null
			_list.grab_focus()
		2:
			Audience.rehearse()
			_describe(2)
		3:
			Audience.stop()
		4:
			_open_config()
		5:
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
