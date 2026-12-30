extends CanvasLayer
## 곡 선택 화면. 내장 곡(res://songs)과 플레이어 폴더(user://songs)의 채보를 보여 준다.
## 사용법: var pick: Dictionary = await song_select.closed  # 취소하면 빈 딕셔너리

signal closed(pick: Dictionary)

const SONG_DIRS := {"res://songs/extra": "추가곡", "user://songs": "내 폴더", "res://songs/story": "스토리"}
const CHART_EXTENSIONS := ["osu", "bms", "bme", "bml", "pms"]
const MAX_DEPTH := 3

# 추가곡도 본편 무대와 상대 그림만 빌린다. 승급 조건과 기록은 넘기지 않는다.
const STAGES := [
	"b02", "luna", "b10", "b06", "b13", "b01", "b06", "b04", "b11",
	"b04", "b03", "b12", "b05", "b08", "b09", "b07", "b11", "b12",
]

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
	_title.text = "자유 연주"
	_hint.text = "체력이 줄지 않고 기록도 남지 않습니다.\n내 곡 추가   %s" % ProjectSettings.globalize_path("user://songs")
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
		if DirAccess.dir_exists_absolute(dir):
			_scan(dir, SONG_DIRS[dir], 0)
	for e in _entries:
		_list.add_item(e["label"])
		if e.source == "추가곡" and e.entry == "Light.osu":
			_list.set_item_custom_fg_color(_list.item_count - 1, ArcadeTheme.INK_MUTED)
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
			var entries := RhythmChart.list_osz_charts(path)
			var duration := 0
			if source == "추가곡":
				var archive := ZIPReader.new()
				if archive.open(path) == OK:
					if archive.file_exists("track.json"):
						var meta = JSON.parse_string(archive.read_file("track.json").get_string_from_utf8())
						if meta is Dictionary:
							duration = clampi(int(meta.get("duration_ms", 0)), 0, 3600000)
					archive.close()
				entries.sort()
				entries.reverse()
			for entry in entries:
				_add(path, entry, source, duration)
		elif ext in CHART_EXTENSIONS:
			_add(path, "", source)
	if depth < MAX_DEPTH:
		for sub in DirAccess.get_directories_at(dir):
			_scan(dir.path_join(sub), source, depth + 1)


func _add(path: String, entry: String, source: String, duration := 0) -> void:
	var chart := RhythmChart.load(path, entry)
	if chart.get_error() != "":
		push_warning("%s: %s" % [path, chart.get_error()])
		return
	var version := chart.get_version()
	if source == "추가곡":
		version = "일반   " if version == "Normal" else ("라이트" if version == "Light" else version)
	var label := "%s    %dK    %s    ·    %d BPM    ·    %s" % [
		source, chart.get_key_count(), version, roundi(chart.get_bpm()), chart.get_title()]
	_entries.append({
		"path": path,
		"entry": entry,
		"source": source, "duration_ms": duration, "label": label,
	})


func practice_battle(pick: Dictionary) -> Dictionary:
	var stage := String(pick.path).get_file().get_basename()
	if pick.source == "추가곡":
		var index := stage.trim_prefix("free_").to_int() - 1
		stage = STAGES[index] if index >= 0 and index < STAGES.size() else "luna"
	elif pick.source != "스토리":
		stage = "luna"
	var d := Battles.get_def(stage) if Battles.ALL.has(stage) else {}
	return {
		"chart_path": pick.path, "chart_entry": pick.entry, "duration_ms": pick.duration_ms,
		"practice_no_fail": true, "attack": 0, "enemy": d.get("enemy", "luna"),
		"bg": d.get("bg", "arena"), "tier": "LIGHT" if pick.entry == "Light.osu" else "FREE",
	}


func resume() -> void:
	show()
	set_process_input(true)
	_list.grab_focus()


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
