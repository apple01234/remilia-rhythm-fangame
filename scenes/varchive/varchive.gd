extends CanvasLayer
## V-ARCHIVE 단말기: 닉네임을 넣으면 V-Archive 공개 API로 4버튼 티어와 DJ CLASS를 불러온다.
## 닉네임은 게임 속 이름으로도 쓴다. 인터넷이 없어도 닉네임만 저장할 수 있다.

signal closed

const API := "https://v-archive.net/api/v2/archive/%s/%s/4"

@onready var _edit := LineEdit.new()
var _info: Label
@onready var _http := HTTPRequest.new()
var _busy := false


func _ready() -> void:
	Ui.push_layer(self, 20)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.06, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var v := Ui.make_panel(self, Rect2(240, 100, 800, 500), "V-ARCHIVE 단말기")
	v.add_child(Ui.label("V-ARCHIVE 닉네임을 입력하세요. 게임 속 이름이 됩니다.", 20, ArcadeTheme.INK))
	_edit.text = GameState.nickname
	_edit.max_length = 20
	_edit.placeholder_text = "닉네임"
	_edit.add_theme_font_size_override("font_size", 26)
	_edit.add_theme_stylebox_override("normal", ArcadeTheme.make_pixel_box(ArcadeTheme.BASE, ArcadeTheme.BORDER, 2))
	_edit.add_theme_stylebox_override("focus", ArcadeTheme.make_pixel_box(ArcadeTheme.BASE, ArcadeTheme.CRIMSON, 2))
	_edit.add_theme_stylebox_override("read_only", ArcadeTheme.make_pixel_box(ArcadeTheme.SURFACE_ALT, ArcadeTheme.BORDER, 2))
	_edit.add_theme_color_override("font_color", ArcadeTheme.INK)
	_edit.add_theme_color_override("font_placeholder_color", ArcadeTheme.INK_MUTED)
	_edit.add_theme_color_override("caret_color", ArcadeTheme.GOLD)
	_edit.add_theme_color_override("selection_color", Color(ArcadeTheme.CRIMSON, 0.55))
	_edit.text_submitted.connect(func(_t): _lookup())
	v.add_child(_edit)
	_info = Ui.label("", 20, ArcadeTheme.GOLD)
	_info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_info)
	v.add_child(Ui.hint_bar([
		["key/enter_alt", "조회하고 저장", "Enter"],
		["key/esc", "닫기", "Esc"],
	], 16, ArcadeTheme.INK_MUTED))
	_http.timeout = 10.0
	add_child(_http)
	_show_card()
	_edit.grab_focus()


func _show_card() -> void:
	if GameState.varchive.is_empty():
		_info.text = "저장된 카드가 없습니다."
	else:
		_info.text = "%s\n4B 티어: %s\n4B DJ CLASS: %s" % [GameState.nickname, GameState.varchive.get("tier", "-"), GameState.varchive.get("dj_class", "-")]


func _input(event: InputEvent) -> void:
	if _busy:
		return
	# LineEdit가 Z, X, 스페이스를 글자로 받으므로 닫기는 Esc만 쓴다
	var key := event as InputEventKey
	if key and key.pressed and key.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		Game.play_sfx("cancel", -3.0)
		closed.emit()


func _lookup() -> void:
	var nick := _edit.text.strip_edges()
	if nick == "" or _busy:
		return
	Game.play_sfx("confirm", -3.0)
	_busy = true
	_edit.editable = false
	GameState.nickname = nick
	_info.text = "조회 중..."
	var tier := await _fetch("tier", nick)
	var card := {}
	if tier.has("error"):
		_info.text = "%s\n닉네임만 저장했습니다." % tier["error"]
	else:
		card["tier"] = _tier_text(tier)
		var dj := await _fetch("djClass", nick)
		card["dj_class"] = _dj_text(dj) if not dj.has("error") else "-"
		GameState.varchive = card
		Game.play_sfx("puzzle_ok", -3.0)
		_show_card()
	_edit.editable = true
	_edit.grab_focus()
	_busy = false


## 응답 JSON 딕셔너리. 실패하면 {"error": 설명}
func _fetch(kind: String, nick: String) -> Dictionary:
	if _http.request(API % [nick.uri_encode(), kind]) != OK:
		return {"error": "요청을 보내지 못했습니다."}
	var r: Array = await _http.request_completed
	var result: int = r[0]
	var code: int = r[1]
	if result != HTTPRequest.RESULT_SUCCESS:
		return {"error": "V-ARCHIVE에 연결하지 못했습니다. (인터넷 연결 확인)"}
	var data = JSON.parse_string((r[3] as PackedByteArray).get_string_from_utf8())
	if typeof(data) != TYPE_DICTIONARY:
		return {"error": "응답을 읽지 못했습니다. (HTTP %d)" % code}
	if code != 200 or not data.get("success", true):
		match int(data.get("errorCode", 0)):
			101:
				return {"error": "V-ARCHIVE에 없는 닉네임입니다."}
			111:
				return {"error": "4버튼 기록이 없습니다."}
		return {"error": "조회하지 못했습니다. (HTTP %d)" % code}
	return data


func _tier_text(d: Dictionary) -> String:
	var t = d.get("tier", {})
	if t is Dictionary:
		return "%s (%d)" % [t.get("name", "-"), int(d.get("tierPoint", 0))]
	return str(t)


func _dj_text(d: Dictionary) -> String:
	return str(d.get("djClass", "-"))
