extends CanvasLayer
## 브라우저에는 공개 Client ID만 전달한다. 이 창은 입력값을 파일에 쓰지 않는다.

signal closed

const A = preload("res://scenes/ui/arcade_theme.gd")
const Session = preload("res://scenes/audience/chzzk_session.gd")
# 앱 정보 주소에서 가져온 후보. 개발자 센터에 표시된 Client ID를 우선한다.
const APP_ID := "cedbea17-0079-426a-af8d-a4f9a291a6f4"
const DEVELOPERS := "https://developers.chzzk.naver.com/"

var with_donation := false
var _id: LineEdit
var _secret: LineEdit
var _note: Label


func _ready() -> void:
	Ui.push_layer(self, 28)
	var dim := ColorRect.new()
	dim.color = Color(A.BG_SHADOW, 0.91)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var heading := "채팅 + 후원 연결" if with_donation else "치지직 채팅 연결"
	var box := Ui.make_panel(self, Rect2(180, 70, 920, 580), heading)
	box.add_child(Ui.label("1   치지직 개발자 센터에 아래 로그인 리디렉션 URL을 등록하세요.", 20))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	var address := Ui.label(Session.REDIRECT, 21, A.MINT)
	address.add_theme_stylebox_override("normal", A.make_pixel_box(A.BASE))
	address.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(address)
	_button(row, "주소 복사", _copy_address)
	_button(row, "개발자 센터", _developers)
	box.add_spacer(false)
	box.add_child(Ui.label("2   앱 정보의 Client ID와 일치하는지 확인하세요.", 20))
	_id = _field(box, "Client ID", false)
	box.add_child(Ui.label("3   Client Secret을 입력한 뒤 방송자 계정으로 승인하세요.", 20))
	_secret = _field(box, "Client Secret", true)
	_id.text_submitted.connect(func(_v: String): _secret.grab_focus())
	_secret.text_submitted.connect(func(_v: String): _submit())
	_note = Ui.label("입력한 값은 이번 연결에만 사용합니다. 방송 화면에 앱 정보가 비치지 않게 주의하세요.", 18, A.INK_MUTED)
	_note.custom_minimum_size.y = 58
	box.add_child(_note)
	box.add_spacer(false)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	box.add_child(actions)
	var help := Ui.label("Tab 이동     Enter 결정     Esc 취소", 18, A.INK_MUTED)
	help.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	help.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(help)
	_button(actions, "취소", _close)
	_button(actions, "브라우저에서 승인", _submit, true)
	var settings := Session.local_settings()
	_id.text = APP_ID if settings.id.is_empty() else settings.id
	if not settings.secret.is_empty():
		_secret.text = settings.secret
		_note.text = "이 PC의 설정을 불러왔습니다. 여기서 바꾼 값은 저장하지 않습니다."
	_secret.grab_focus()
	_secret.edit()
	_secret.select_all()


func _field(box: VBoxContainer, hint: String, masked: bool) -> LineEdit:
	var field := LineEdit.new()
	field.placeholder_text = hint
	field.secret = masked
	field.secret_character = "*"
	field.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_PASSWORD if masked else LineEdit.KEYBOARD_TYPE_DEFAULT
	field.add_theme_font_size_override("font_size", 21)
	field.add_theme_stylebox_override("normal", A.make_pixel_box(A.BASE))
	field.add_theme_stylebox_override("focus", A.make_pixel_box(A.BASE, A.MINT))
	field.add_theme_color_override("font_color", A.INK)
	field.custom_minimum_size.y = 54
	box.add_child(field)
	return field


func _button(row: HBoxContainer, caption: String, action: Callable, primary := false) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(130, 50)
	button.add_theme_font_size_override("font_size", 19)
	button.add_theme_stylebox_override("normal", A.make_stamp(A.CRIMSON if primary else A.SURFACE_ALT))
	for state in ["hover", "focus", "pressed"]:
		button.add_theme_stylebox_override(state, A.make_pixel_box(A.SURFACE_ALT, A.GOLD))
	button.pressed.connect(action)
	row.add_child(button)


func _copy_address() -> void:
	DisplayServer.clipboard_set(Session.REDIRECT)
	_note.text = "로그인 리디렉션 URL을 복사했습니다. 개발자 센터에서 붙여넣고 저장하세요."


func _developers() -> void:
	var url := DEVELOPERS
	if _id.text == APP_ID:
		url += "application/detail/" + APP_ID + "/information"
	if OS.shell_open(url) != OK:
		_note.text = DEVELOPERS


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode in [KEY_ESCAPE, KEY_F9]:
		get_viewport().set_input_as_handled()
		if event.keycode == KEY_F9:
			Audience.stop()
		_close()


func _submit() -> void:
	var client_id := _id.text.strip_edges()
	var secret := _secret.text.strip_edges()
	if not Session.valid_id(client_id):
		_note.text = "Client ID에 앱 정보의 36자리 ID를 입력하세요. URL이나 Client Secret은 사용할 수 없습니다."
		_id.grab_focus()
		return
	if secret.is_empty() or secret.contains("://") or secret.contains('"') or secret.contains(" ") or secret == client_id:
		_note.text = "Client Secret을 따옴표나 공백 없이 입력하세요."
		_secret.grab_focus()
		_secret.select_all()
		return
	_close()
	Audience.connect_channel(with_donation, client_id, secret)


func _close() -> void:
	_secret.clear()
	hide()
	closed.emit()
	queue_free()
