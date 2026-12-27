extends CanvasLayer
## 사돌 마을 주크박스: 클리어한 스토리 곡을 리플레이(자유 플레이) 모드로 다시 플레이한다.
## 사용법: var pick: Dictionary = await open_screen("res://scenes/jukebox/jukebox.tscn")
## 취소 시 {} 반환, 선택 시 {"id": battle_id, "battle_def": replay_def} 반환.

signal closed(pick: Dictionary)

const A = preload("res://scenes/ui/arcade_theme.gd")
const STORY_ORDER := ["b02", "b03", "b04", "b05", "b06", "b07", "b08", "b09", "b10", "b11", "b12", "b13"]

var _entries: Array[Dictionary] = []
var _total_songs := 0
var _ready_done := false

var _list: ItemList
var _tier_stamp: Label
var _song_title: Label
var _song_artist: Label
var _portrait_frame: Panel
var _portrait: TextureRect
var _opponent_lbl: Label
var _stats_lbl: Label
var _gimmick_lbl: Label
var _note_lbl: Label
var _empty_lbl: Label
var _detail_box: VBoxContainer


func _ready() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.06, 0.88)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	_collect_cleared_songs()

	var left := Ui.make_panel(self, Rect2(44, 42, 540, 636), "♪ 사돌마을 주크박스")
	var sub := Ui.label("클리어 해금  %d / %d곡" % [_entries.size(), _total_songs], 18, A.MINT if not _entries.is_empty() else A.INK_MUTED)
	left.add_child(sub)

	_list = Ui.item_list([])
	for e in _entries:
		var best_str := "%.2f%% (%s)" % [e["best_acc"], e["best_rank"]] if e["best_acc"] > 0.0 else "CLEAR"
		_list.add_item("[%s]  %s   ·   %s" % [e["tier"], e["song"], best_str])
	if _entries.is_empty():
		_list.add_item("아직 해금된 곡이 없어요")
	_list.select(0)
	_list.item_selected.connect(_on_item_selected)
	_list.item_activated.connect(func(_idx: int): _launch_selected())
	left.add_child(_list)

	left.add_child(Ui.hint_bar([
		[["move_up", "move_down"], "선택", "↑↓"],
		["interact", "다시 플레이", "Z"],
		["cancel", "닫기", "X / ESC"],
	], 15, A.INK_MUTED))

	var right := Ui.make_panel(self, Rect2(604, 42, 632, 636), "")
	_detail_box = VBoxContainer.new()
	_detail_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_box.add_theme_constant_override("separation", 14)
	right.add_child(_detail_box)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 14)
	_detail_box.add_child(top_row)

	_tier_stamp = Label.new()
	_tier_stamp.custom_minimum_size = Vector2(142, 52)
	_tier_stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tier_stamp.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tier_stamp.add_theme_font_size_override("font_size", 20)
	_tier_stamp.add_theme_color_override("font_color", A.BG_SHADOW)
	top_row.add_child(_tier_stamp)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 4)
	top_row.add_child(title_col)

	_song_title = Ui.label("", 28, A.GOLD)
	title_col.add_child(_song_title)
	_song_artist = Ui.label("", 17, A.INK_MUTED)
	title_col.add_child(_song_artist)

	var opp_row := HBoxContainer.new()
	opp_row.add_theme_constant_override("separation", 16)
	_detail_box.add_child(opp_row)

	_portrait_frame = Panel.new()
	_portrait_frame.custom_minimum_size = Vector2(116, 116)
	_portrait_frame.add_theme_stylebox_override("panel", A.make_pixel_box(A.BASE, A.BORDER, 2))
	opp_row.add_child(_portrait_frame)

	_portrait = TextureRect.new()
	_portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_portrait.offset_left = 6
	_portrait.offset_top = 6
	_portrait.offset_right = -6
	_portrait.offset_bottom = -6
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait_frame.add_child(_portrait)

	var opp_col := VBoxContainer.new()
	opp_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opp_col.alignment = BoxContainer.ALIGNMENT_CENTER
	opp_col.add_theme_constant_override("separation", 6)
	opp_row.add_child(opp_col)

	_opponent_lbl = Ui.label("", 22, A.INK)
	opp_col.add_child(_opponent_lbl)
	_stats_lbl = Ui.label("", 19, A.INK)
	opp_col.add_child(_stats_lbl)

	var sep := ColorRect.new()
	sep.color = A.BORDER
	sep.custom_minimum_size = Vector2(0, 2)
	_detail_box.add_child(sep)

	_gimmick_lbl = Ui.label("", 18, A.GOLD)
	_detail_box.add_child(_gimmick_lbl)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_box.add_child(spacer)

	var note_panel := PanelContainer.new()
	note_panel.add_theme_stylebox_override("panel", A.make_pixel_box(A.BASE, A.BORDER, 2))
	_detail_box.add_child(note_panel)
	_note_lbl = Ui.label(
		"직접 연주로 최고 기록을 경신하면 자동 저장합니다.\nAUTO는 기록에 남지 않아요. 주크박스에서는 포인트를 주지 않아요.",
		16,
		A.INK_MUTED
	)
	note_panel.add_child(_note_lbl)

	_empty_lbl = Ui.label(
		"아직 클리어한 곡이 없어요!\n\n스토리 전투에서 이긴 곡들이 이곳 주크박스에 자동으로 등록됩니다.\n클리어한 곡은 언제든 다시 와서 연습하거나 더 높은 정확도에 도전해 보세요.\n\n먼저 마을 동쪽의 광산 수습생과 첫 승부를 겨뤄 보세요!",
		21,
		A.INK
	)
	_empty_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_empty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	right.add_child(_empty_lbl)

	_refresh_detail()
	_list.grab_focus()
	_ready_done = true


func _collect_cleared_songs() -> void:
	_entries.clear()
	_total_songs = 0
	var ordered: Array[String] = []
	for id in STORY_ORDER:
		if Battles.ALL.has(id):
			ordered.append(id)
	for raw_id in Battles.ALL.keys():
		var id := String(raw_id)
		if not (id in ordered):
			ordered.append(id)

	for id in ordered:
		var raw: Dictionary = Battles.ALL[id]
		if raw.get("forced_loss", false):
			continue
		_total_songs += 1
		if not GameState.won(id):
			continue
		var def := Battles.get_def(id)
		var best_acc := float(GameState.records.get(id, 0.0))
		_entries.append({
			"id": id,
			"song": String(def.get("song", id)),
			"artist": String(def.get("artist", "Original")),
			"tier": String(def.get("tier", "FREE")),
			"color": Color(String(def.get("color", "#ffcf76"))),
			"enemy": String(def.get("enemy", "challenger")),
			"bpm": roundi(float(def.get("bpm", 120.0))),
			"clear_acc": float(def.get("clear_acc", 75.0)),
			"best_acc": best_acc,
			"best_rank": _rank_of(best_acc),
			"gimmick": def.get("gimmick", {}),
		})


func _on_item_selected(_idx: int) -> void:
	if _ready_done:
		Game.play_sfx("cursor", -4.0)
	_refresh_detail()


func _refresh_detail() -> void:
	if _entries.is_empty():
		_detail_box.visible = false
		_empty_lbl.visible = true
		return
	_detail_box.visible = true
	_empty_lbl.visible = false
	var sel := _list.get_selected_items()
	var idx: int = clampi(sel[0] if not sel.is_empty() else 0, 0, _entries.size() - 1)
	var e: Dictionary = _entries[idx]

	_tier_stamp.text = e["tier"]
	_tier_stamp.add_theme_stylebox_override("normal", A.make_stamp(e["color"]))
	_song_title.text = e["song"]
	_song_artist.text = "%s   |   %d BPM   |   4K" % [e["artist"], e["bpm"]]

	var tex := A.sprite("portraits", e["enemy"])
	if tex == null:
		tex = A.sprite("battle_sprites", e["enemy"])
	_portrait.texture = tex
	_portrait_frame.visible = tex != null

	_opponent_lbl.text = "상대: %s" % Cast.name_of(e["enemy"])
	var best_line := "최고 기록: %.2f%%  [%s]" % [e["best_acc"], e["best_rank"]] if e["best_acc"] > 0.0 else "AUTO 클리어  ·  직접 연주 기록 없음"
	_stats_lbl.text = "목표 정확도: %.0f%% 이상\n%s" % [e["clear_acc"], best_line]

	var g: Dictionary = e["gimmick"]
	if not g.is_empty():
		_gimmick_lbl.text = "■ 보스 기믹: %s\n   %s" % [String(g.get("name", "")), String(g.get("desc", ""))]
		_gimmick_lbl.add_theme_color_override("font_color", A.GOLD)
	else:
		_gimmick_lbl.text = "■ 보스 기믹: 없음 (순수 실력 승부)"
		_gimmick_lbl.add_theme_color_override("font_color", A.MINT)


func _launch_selected() -> void:
	if _entries.is_empty():
		Game.play_sfx("cancel", -3.0)
		return
	var sel := _list.get_selected_items()
	var idx: int = clampi(sel[0] if not sel.is_empty() else 0, 0, _entries.size() - 1)
	var id: String = _entries[idx]["id"]
	var replay_def: Dictionary = Battles.get_def(id)
	# id를 제거해 리플레이(자유 플레이) 모드로 실행한다 — 스토리 플래그/컷신/중복 진행 없음
	replay_def.erase("id")
	replay_def["replay_id"] = id
	Game.play_sfx("confirm", -3.0)
	closed.emit({"id": id, "battle_def": replay_def})


func _input(event: InputEvent) -> void:
	if event.is_echo():
		return
	var is_esc: bool = event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE
	if is_esc or event.is_action_pressed("cancel"):
		get_viewport().set_input_as_handled()
		Game.play_sfx("cancel", -3.0)
		closed.emit({})
	elif event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_launch_selected()


static func _rank_of(rate: float) -> String:
	for r in [[99.0, "S+"], [97.0, "S"], [93.0, "A"], [85.0, "B"], [75.0, "C"]]:
		if rate >= r[0]:
			return r[1]
	return "D"
