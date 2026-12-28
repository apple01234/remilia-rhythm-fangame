extends CanvasLayer

signal closed(id: String)

const Requests := preload("res://data/song_requests.gd")
const A := preload("res://scenes/ui/arcade_theme.gd")

var _list: ItemList
var _portrait: TextureRect
var _sender: Label
var _letter: Label
var _song: Label
var _rules: Label
var _progress: Label
var _ids := Requests.SONGS.keys()


func _ready() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.06, 0.86)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var left := Ui.make_panel(self, Rect2(44, 42, 465, 636), "사돌단 신청곡")
	var total := 0
	var first := -1
	_list = Ui.item_list([])
	_list.add_theme_font_size_override("font_size", 20)
	_list.add_theme_constant_override("v_separation", 11)
	for id in _ids:
		var i := _list.item_count
		var n := Requests.stars(id)
		total += n
		var track: Dictionary = Battles.TRACKS.data[id]
		var title: String = track.song if id != "b01" else "앵콜  ·  Over Me"
		if Requests.unlocked(id):
			_list.add_item(["☆☆", "★☆", "★★"][n] + "    " + title)
			if n == 2:
				_list.set_item_custom_fg_color(i, A.GOLD)
			if first < 0 and n == 0:
				first = i
		else:
			_list.add_item("잠김    " + (title if id == "b01" else track.tier))
			_list.set_item_custom_fg_color(i, A.INK_MUTED)
	left.add_child(Ui.label("클리어  %d / 12    ·    ★ %d / %d" % [Requests.cleared(), total, _ids.size() * 2], 18, A.GOLD))
	left.add_child(_list)
	left.add_child(Ui.hint_bar([
		[["move_up", "move_down"], "곡 선택", "↑↓"],
		["interact", "시작", "Z"], ["cancel", "닫기", "X"],
	], 16))

	var right := Ui.make_panel(self, Rect2(529, 42, 707, 636), "REMILIA   /   신청곡 방송")
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", A.make_pixel_box(A.BASE))
	right.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	card.add_child(row)
	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(144, 152)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	row.add_child(_portrait)
	var letter := VBoxContainer.new()
	letter.alignment = BoxContainer.ALIGNMENT_CENTER
	letter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	letter.add_theme_constant_override("separation", 8)
	row.add_child(letter)
	_sender = Ui.label("", 21, A.GOLD)
	letter.add_child(_sender)
	_letter = Ui.label("", 19)
	letter.add_child(_letter)
	_song = Ui.label("", 26)
	right.add_child(_song)
	_rules = Ui.label("", 19)
	_rules.add_theme_constant_override("line_spacing", 5)
	_rules.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_rules)
	_progress = Ui.label("", 18, A.MINT)
	_progress.add_theme_constant_override("line_spacing", 6)
	_progress.add_theme_stylebox_override("normal", A.make_pixel_box(A.BASE))
	right.add_child(_progress)
	right.add_child(Ui.label("AUTO 관람 중  ·  별과 보상은 직접 연주할 때만 지급됩니다." if GameState.auto_play else "새 별 1개당 %d P   ·   장착 옵션 대신 방송 옵션으로 연주합니다." % Requests.STAR_POINTS, 16, A.INK_MUTED))

	_list.select(maxi(0, first))
	_list.ensure_current_is_visible()
	_list.item_selected.connect(_show_post)
	_list.item_activated.connect(_play)
	_list.grab_focus()
	_show_post(maxi(0, first))


func _show_post(index: int) -> void:
	var id: String = _ids[index]
	var request: Dictionary = Requests.SONGS[id]
	var d := Requests.battle_def(id)
	var unlocked := Requests.unlocked(id)
	_portrait.texture = A.sprite("portraits", request.sender if unlocked else "remilia")
	_sender.text = Cast.name_of(request.sender) if unlocked else "REMILIA"
	_letter.text = request.post if unlocked else "아직 봉투를 안 뜯었어요. 선곡 순서가 오면 그때 같이 읽어요."
	_song.add_theme_color_override("font_color", Color(d.color))
	if not unlocked:
		_song.text = "앵콜  ·  Over Me" if id == "b01" else d.tier
		_rules.text = "스토리에서 %s 상대로 승리하면 열립니다." % Cast.name_of(d.enemy)
		if id == "b01":
			_rules.text = "왕좌와 신청곡 %d곡을 클리어하면 열립니다." % Requests.ENCORE_COUNT
		_progress.text = "앵콜 조건    왕좌 %s    ·    신청곡 %d / %d곡" % ["완료" if GameState.won("b12") else "미완료", mini(Requests.cleared(), Requests.ENCORE_COUNT), Requests.ENCORE_COUNT]
		return
	_song.text = "%s   ·   %s" % [d.tier, d.song]
	var names := PackedStringArray()
	for opt in request.options:
		names.append(Options.name_of(opt))
	_rules.text = "%d BPM    /    4K    /    VS  %s\n" % [d.bpm, Cast.name_of(d.enemy)]
	if d.has("gimmick"):
		_rules.text += "무대 효과    %s\n" % d.gimmick.desc
	_rules.text += "\n방송 옵션    " + "  +  ".join(names)
	for opt in request.options:
		_rules.text += "\n" + String(Options.ALL[opt].desc).split(" (위험")[0]
	if id == "b01":
		_rules.text += "\n앵콜에서는 MISS로 HP가 줄지 않습니다."
	var n := Requests.stars(id)
	_progress.text = "%s  곡 클리어  ·  목표 정확도 %d%%\n%s  클리어와 함께 %s" % [
		"★" if n >= 1 else "☆", d.clear_acc, "★" if n == 2 else "☆", Requests.target(id)]


func _play(index: int) -> void:
	var id: String = _ids[index]
	if not Requests.unlocked(id):
		Game.play_sfx("cancel", -3.0)
		return
	Game.play_sfx("confirm", -3.0)
	closed.emit(id)


func _input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed("cancel"):
		get_viewport().set_input_as_handled()
		closed.emit("")
	elif event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		var selected := _list.get_selected_items()
		if not selected.is_empty():
			_play(selected[0])
