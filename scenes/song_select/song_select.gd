extends CanvasLayer
## 곡 선택 화면. 내장 곡(res://songs)과 플레이어 폴더(user://songs)의 채보를 보여 준다.
## 사용법: var pick: Dictionary = await song_select.closed  # 취소하면 빈 딕셔너리

signal closed(pick: Dictionary)

const SONG_DIRS := {"res://songs": "내장", "user://songs": "내 폴더"}
const CHART_EXTENSIONS := ["osu", "bms", "bme", "bml", "pms"]
const MAX_DEPTH := 3

var _entries: Array[Dictionary] = []
var _ready_done := false

@onready var _panel: Panel = $Panel
@onready var _title: Label = $Panel/Title
@onready var _list: ItemList = $Panel/List
@onready var _hint: Label = $Panel/Hint


func _ready() -> void:
	Ui.push_layer(self, 20)
	_panel.add_theme_stylebox_override("panel", ArcadeTheme.make_pixel_box())
	_title.add_theme_color_override("font_color", ArcadeTheme.GOLD)
	_title.add_theme_font_size_override("font_size", 30)
	_hint.add_theme_color_override("font_color", ArcadeTheme.INK_MUTED)
	_hint.add_theme_font_size_override("font_size", 15)
	_list.add_theme_stylebox_override("panel", ArcadeTheme.make_pixel_box(ArcadeTheme.BASE))
	_list.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for state in ["selected", "selected_focus", "hovered_selected", "hovered_selected_focus"]:
		_list.add_theme_stylebox_override(state, ArcadeTheme.make_stamp(ArcadeTheme.CRIMSON))
	_list.add_theme_font_size_override("font_size", 20)
	_list.add_theme_constant_override("v_separation", 6)
	_list.add_theme_color_override("font_color", ArcadeTheme.INK)
	_list.add_theme_color_override("font_selected_color", ArcadeTheme.INK)

	DirAccess.make_dir_recursive_absolute("user://songs")
	_hint.text = "osz 파일이나 BMS 폴더를 여기에 넣으세요: %s" % ProjectSettings.globalize_path("user://songs")
	var bar := Ui.hint_bar([
		[["move_up", "move_down"], "선택", "↑↓"],
		["interact", "시작", "Z"],
		["cancel", "닫기", "X"],
	], 16, ArcadeTheme.INK_MUTED)
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_left = 24
	bar.offset_right = -24
	bar.offset_top = -38
	bar.offset_bottom = -12
	_panel.add_child(bar)
	for dir in SONG_DIRS:
		_scan(dir, SONG_DIRS[dir], 0)
	for e in _entries:
		_list.add_item(e["label"])
	if _entries.is_empty():
		_list.add_item("채보가 없습니다")
	_list.item_selected.connect(func(_idx: int):
		if _ready_done:
			Game.play_sfx("cursor", -4.0)
	)
	_list.select(0)
	_list.grab_focus()
	_ready_done = true


func _scan(dir: String, source: String, depth: int) -> void:
	for file in DirAccess.get_files_at(dir):
		var path := dir.path_join(file)
		var ext := file.get_extension().to_lower()
		if ext == "osz":
			for entry in RhythmChart.list_osz_charts(path):
				_add(path, entry, source)
		elif ext in CHART_EXTENSIONS:
			_add(path, "", source)
	if depth < MAX_DEPTH:
		for sub in DirAccess.get_directories_at(dir):
			_scan(dir.path_join(sub), source, depth + 1)


func _add(path: String, entry: String, source: String) -> void:
	var chart := RhythmChart.load(path, entry)
	if chart.get_error() != "":
		push_warning("%s: %s" % [path, chart.get_error()])
		return
	_entries.append({
		"path": path,
		"entry": entry,
		"label": "%s - %s [%s]  %dK  (%s)" % [chart.get_artist(), chart.get_title(), chart.get_version(), chart.get_key_count(), source],
	})


func _input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed("cancel"):
		get_viewport().set_input_as_handled()
		Game.play_sfx("cancel", -3.0)
		closed.emit({})
	elif event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		var selected := _list.get_selected_items()
		if not _entries.is_empty() and not selected.is_empty():
			Game.play_sfx("confirm", -3.0)
			closed.emit(_entries[selected[0]])
		else:
			Game.play_sfx("cancel", -4.0)
