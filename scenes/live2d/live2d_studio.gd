extends CanvasLayer
## Live2D 백스테이지 스튜디오 (3-Tab Hub)
##   Tab 1: 스튜디오 & 교감 (Touch & Bond Room, Expression/Motion/Param Inspector, Custom .moc3 Scanner)
##   Tab 2: 컷씬 시어터 (Cutscene Gallery backed by res://data/cutscenes.gd & /root/Cutscene)
##   Tab 3: Live2D 리듬 라이브 (Rhythm Live Stage launcher -> live2d_rhythm_show.tscn)

signal closed

const A = preload("res://scenes/ui/arcade_theme.gd")
const REGISTRY = preload("res://data/live2d_registry.gd")
const ACTOR_SCENE = preload("res://scenes/live2d/live2d_actor.tscn")
const RHYTHM_SHOW_SCENE = preload("res://scenes/live2d/live2d_rhythm_show.tscn")

const BACKDROPS := [
	{"name": "스튜디오 다크", "bg": Color("#120c1e"), "grid": Color(0.24, 0.16, 0.34, 0.35), "checker": false},
	{"name": "크림슨 스테이지", "bg": Color("#1d0a16"), "grid": Color(0.85, 0.18, 0.34, 0.25), "checker": false},
	{"name": "문라이트", "bg": Color("#0b1224"), "grid": Color(0.35, 0.65, 0.98, 0.25), "checker": false},
	{"name": "체크보드", "bg": Color("#2a2434"), "grid": Color(0.35, 0.30, 0.44, 1.0), "checker": true},
]

const LIVE_PERFORMERS := ["mao", "hiyori", "natori", "rice", "remilia", "luna", "icedj", "noodle_master"]
const LIVE_TRACKS := [
	["title", "SHOW TO THE REMILIA (132 BPM)"],
	["town", "사돌 마을의 오후 (116 BPM)"],
	["market", "네온 시장의 비트 (128 BPM)"],
	["snow", "백금 설원의 선율 (120 BPM)"],
	["tower", "홍마탑의 맥동 (138 BPM)"],
	["castle", "스칼렛 성의 전야 (144 BPM)"],
	["showtime", "Showtime! (150 BPM)"],
]

const PARAM_DEFS := [
	["ParamAngleX", "얼굴 X", -30.0, 30.0, 0.0],
	["ParamAngleY", "얼굴 Y", -30.0, 30.0, 0.0],
	["ParamAngleZ", "기울기 Z", -30.0, 30.0, 0.0],
	["ParamEyeBallX", "시선 X", -1.0, 1.0, 0.0],
	["ParamEyeLOpen", "왼눈 뜨기", 0.0, 1.0, 1.0],
	["ParamEyeROpen", "오른눈 뜨기", 0.0, 1.0, 1.0],
	["ParamMouthOpenY", "입 벌림", 0.0, 1.0, 0.0],
	["ParamBodyAngleZ", "몸 기울기", -10.0, 10.0, 0.0],
]

var _tab_index := 0
var _tab_btns: Array[Button] = []
var _tab_views: Array[Control] = []
var _header_panel: PanelContainer = null
var _photo_mode := false
var _child_open := false
var _backdrop_idx := 0
var _zoom := 1.0
var _current_char_id := "mao"
var _unlock_all_cutscenes := false
var _selected_cutscene_id := ""
var _live_char_id := "mao"
var _live_track_id := "title"

# Tab 1 nodes
var _left_panel: PanelContainer = null
var _right_panel: PanelContainer = null
var _stage_panel: Control = null
var _stage_bg: Control = null
var _actor_mount: Node2D = null
var _actor: Node2D = null
var _cast_list_box: VBoxContainer = null
var _model_badge: Label = null
var _bond_label: Label = null
var _bond_bar: ProgressBar = null
var _speech_label: Label = null
var _speech_timer := 0.0
var _expr_box: HFlowContainer = null
var _motion_box: HFlowContainer = null
var _param_sliders: Dictionary = {}
var _zoom_slider: HSlider = null
var _custom_status: Label = null
var _hearts: Array = [] # {"pos": Vector2, "vel": Vector2, "life": float, "size": float}
var _fx_canvas: Control = null
var _cast_mode_btn: Button = null
var _bust_toggle_btn: Button = null
var _cutin_toggle_btn: Button = null
var _title_partner_btn: Button = null
var _backdrop_btn: Button = null
var _photo_hint: Label = null

# Tab 2 nodes
var _cutscene_list_box: VBoxContainer = null
var _cutscene_detail: Label = null
var _cutscene_play_btn: Button = null
var _cutscene_unlock_btn: Button = null
var _cutscene_mode_btn: Button = null

# Tab 3 nodes
var _live_char_btns: Dictionary = {}
var _live_track_btns: Dictionary = {}
var _live_preview_mount: Node2D = null
var _live_preview_actor: Node2D = null
var _live_summary: Label = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_current_char_id = GameState.live2d_title_model if REGISTRY.has_actor(GameState.live2d_title_model) else "mao"
	_build_shell()
	_build_tab1_studio()
	_build_tab2_cutscenes()
	_build_tab3_live()
	_switch_tab(0)
	_rebuild_cast_list()
	_load_actor(_current_char_id)
	_refresh_settings_buttons()


func _exit_tree() -> void:
	if _actor != null and is_instance_valid(_actor):
		_actor.queue_free()
	_actor = null
	if _live_preview_actor != null and is_instance_valid(_live_preview_actor):
		_live_preview_actor.queue_free()
	_live_preview_actor = null


func _make_btn(text: String, active := false, min_h := 32) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = min_h
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_color_override("font_color", Color.WHITE if active else A.INK)
	var bg := A.CRIMSON if active else A.SURFACE_ALT
	b.add_theme_stylebox_override("normal", A.make_stamp(bg))
	b.add_theme_stylebox_override("hover", A.make_stamp(A.RED if active else A.CRIMSON.darkened(0.15)))
	b.add_theme_stylebox_override("pressed", A.make_stamp(A.CRIMSON))
	b.add_theme_stylebox_override("focus", A.make_stamp(A.CRIMSON))
	return b


func _build_shell() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#100a19")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_header_panel = PanelContainer.new()
	_header_panel.position = Vector2(18, 12)
	_header_panel.size = Vector2(1244, 54)
	_header_panel.add_theme_stylebox_override("panel", A.make_pixel_box(A.SURFACE, A.CRIMSON, 2))
	add_child(_header_panel)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	_header_panel.add_child(h)

	var title := Ui.label("★ Live2D 백스테이지 스튜디오", 20, A.GOLD)
	title.custom_minimum_size.x = 300
	h.add_child(title)

	var tab_names := ["1. 스튜디오 & 교감", "2. 컷씬 시어터", "3. Live2D 리듬 라이브"]
	for i in tab_names.size():
		var tb := _make_btn(tab_names[i], i == 0, 34)
		tb.custom_minimum_size.x = 205
		tb.pressed.connect(_switch_tab.bind(i))
		h.add_child(tb)
		_tab_btns.append(tb)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(spacer)

	var back_btn := _make_btn("닫기 [X / ESC]", false, 34)
	back_btn.custom_minimum_size.x = 148
	back_btn.pressed.connect(func(): closed.emit())
	h.add_child(back_btn)

	_photo_hint = A.text(self, "포토 모드 ON — [H] UI 복원  |  클릭: 교감  |  마우스: 시선 추적", Rect2(20, 14, 1240, 30), 15, A.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_photo_hint.add_theme_constant_override("outline_size", 5)
	_photo_hint.visible = false


func _switch_tab(idx: int) -> void:
	_tab_index = clampi(idx, 0, _tab_views.size() - 1)
	for i in _tab_views.size():
		_tab_views[i].visible = (i == _tab_index)
		var active := (i == _tab_index)
		_tab_btns[i].add_theme_stylebox_override("normal", A.make_stamp(A.CRIMSON if active else A.SURFACE_ALT))
		_tab_btns[i].add_theme_color_override("font_color", Color.WHITE if active else A.INK_MUTED)
	if _tab_index == 1:
		_refresh_cutscene_gallery()
	elif _tab_index == 2:
		_refresh_live_preview()


# ------------------------------------------------------------------------------
# Tab 1: 스튜디오 & 교감 (Touch & Bond Room)
# ------------------------------------------------------------------------------
func _build_tab1_studio() -> void:
	var root := Control.new()
	root.position = Vector2(0, 74)
	root.size = Vector2(1280, 646)
	add_child(root)
	_tab_views.append(root)

	# Center Interactive Stage (full height background behind sidebars)
	_stage_panel = Control.new()
	_stage_panel.position = Vector2(264, 0)
	_stage_panel.size = Vector2(676, 632)
	_stage_panel.clip_contents = true
	_stage_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_stage_panel.gui_input.connect(_on_stage_gui_input)
	root.add_child(_stage_panel)

	_stage_bg = Control.new()
	_stage_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_bg.draw.connect(_draw_stage_bg)
	_stage_panel.add_child(_stage_bg)

	_actor_mount = Node2D.new()
	_actor_mount.position = Vector2(338, 560)
	_stage_panel.add_child(_actor_mount)

	_fx_canvas = Control.new()
	_fx_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_canvas.draw.connect(_draw_hearts)
	_stage_panel.add_child(_fx_canvas)

	_model_badge = A.text(_stage_panel, "", Rect2(14, 12, 648, 28), 14, A.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_model_badge.add_theme_stylebox_override("normal", A.make_pixel_box(Color(0.08, 0.05, 0.13, 0.85), A.BORDER, 1))

	_speech_label = A.text(_stage_panel, "", Rect2(44, 48, 588, 54), 16, A.INK, HORIZONTAL_ALIGNMENT_CENTER)
	_speech_label.add_theme_stylebox_override("normal", A.make_pixel_box(Color(0.11, 0.07, 0.18, 0.92), A.GOLD, 2))
	_speech_label.visible = false

	# Bottom Bond Bar overlay on stage
	var bond_panel := PanelContainer.new()
	bond_panel.position = Vector2(18, 570)
	bond_panel.size = Vector2(640, 52)
	bond_panel.add_theme_stylebox_override("panel", A.make_pixel_box(Color(0.09, 0.06, 0.14, 0.90), A.CRIMSON, 2))
	_stage_panel.add_child(bond_panel)
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 10)
	bond_panel.add_child(bh)
	_bond_label = Ui.label("교감도 Lv.1  (0 / 100)", 14, A.GOLD)
	_bond_label.custom_minimum_size.x = 220
	bh.add_child(_bond_label)
	_bond_bar = ProgressBar.new()
	_bond_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bond_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bond_bar.custom_minimum_size.y = 14
	_bond_bar.show_percentage = false
	var sb_bg := StyleBoxFlat.new()
	sb_bg.bg_color = Color("#241830")
	var sb_fg := StyleBoxFlat.new()
	sb_fg.bg_color = A.CRIMSON
	_bond_bar.add_theme_stylebox_override("background", sb_bg)
	_bond_bar.add_theme_stylebox_override("fill", sb_fg)
	bh.add_child(_bond_bar)
	var photo_btn := _make_btn("포토 [H]", false, 28)
	photo_btn.custom_minimum_size.x = 84
	photo_btn.pressed.connect(_toggle_photo_mode)
	bh.add_child(photo_btn)

	# Left Cast Sidebar
	_left_panel = PanelContainer.new()
	_left_panel.position = Vector2(18, 0)
	_left_panel.size = Vector2(236, 632)
	_left_panel.add_theme_stylebox_override("panel", A.make_pixel_box(A.SURFACE, A.BORDER, 2))
	root.add_child(_left_panel)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 6)
	_left_panel.add_child(lv)
	lv.add_child(Ui.label("캐스트 선택", 17, A.GOLD))
	var lscroll := ScrollContainer.new()
	lscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(lscroll)
	_cast_list_box = VBoxContainer.new()
	_cast_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cast_list_box.add_theme_constant_override("separation", 4)
	lscroll.add_child(_cast_list_box)

	# Right Inspector Sidebar
	_right_panel = PanelContainer.new()
	_right_panel.position = Vector2(950, 0)
	_right_panel.size = Vector2(312, 632)
	_right_panel.add_theme_stylebox_override("panel", A.make_pixel_box(A.SURFACE, A.BORDER, 2))
	root.add_child(_right_panel)
	var rscroll := ScrollContainer.new()
	rscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right_panel.add_child(rscroll)
	var rv := VBoxContainer.new()
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.add_theme_constant_override("separation", 8)
	rscroll.add_child(rv)

	# Zoom controls
	rv.add_child(Ui.label("확대 / 축소", 14, A.GOLD))
	var zrow := HBoxContainer.new()
	zrow.add_theme_constant_override("separation", 6)
	rv.add_child(zrow)
	var zm_btn := _make_btn("-", false, 26)
	zm_btn.custom_minimum_size.x = 30
	zm_btn.pressed.connect(func(): _set_zoom(_zoom - 0.1))
	zrow.add_child(zm_btn)
	_zoom_slider = HSlider.new()
	_zoom_slider.min_value = 0.6
	_zoom_slider.max_value = 1.6
	_zoom_slider.step = 0.05
	_zoom_slider.value = 1.0
	_zoom_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_zoom_slider.value_changed.connect(func(v): _set_zoom(v))
	zrow.add_child(_zoom_slider)
	var zp_btn := _make_btn("+", false, 26)
	zp_btn.custom_minimum_size.x = 30
	zp_btn.pressed.connect(func(): _set_zoom(_zoom + 0.1))
	zrow.add_child(zp_btn)
	var zr_btn := _make_btn("1x", false, 26)
	zr_btn.custom_minimum_size.x = 38
	zr_btn.pressed.connect(func(): _set_zoom(1.0))
	zrow.add_child(zr_btn)

	# Expressions
	rv.add_child(Ui.label("표정 (Expression)", 14, A.GOLD))
	_expr_box = HFlowContainer.new()
	_expr_box.add_theme_constant_override("h_separation", 4)
	_expr_box.add_theme_constant_override("v_separation", 4)
	rv.add_child(_expr_box)

	# Motions
	rv.add_child(Ui.label("모션 (Motion)", 14, A.GOLD))
	_motion_box = HFlowContainer.new()
	_motion_box.add_theme_constant_override("h_separation", 4)
	_motion_box.add_theme_constant_override("v_separation", 4)
	rv.add_child(_motion_box)

	# Parameter Sliders
	var prow := HBoxContainer.new()
	rv.add_child(prow)
	var plbl := Ui.label("파라미터 미세 조절", 14, A.GOLD)
	plbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prow.add_child(plbl)
	var prst := _make_btn("초기화", false, 24)
	prst.custom_minimum_size.x = 64
	prst.pressed.connect(_reset_param_sliders)
	prow.add_child(prst)

	for pd in PARAM_DEFS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		rv.add_child(row)
		var l := Ui.label(String(pd[1]), 12, A.INK_MUTED)
		l.custom_minimum_size.x = 66
		row.add_child(l)
		var sl := HSlider.new()
		sl.min_value = float(pd[2])
		sl.max_value = float(pd[3])
		sl.step = 0.05 if float(pd[3]) <= 1.0 else 1.0
		sl.value = float(pd[4])
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pid := String(pd[0])
		sl.value_changed.connect(func(v):
			if _actor != null and is_instance_valid(_actor):
				_actor.call("set_parameter_override", pid, float(v))
		)
		row.add_child(sl)
		_param_sliders[pid] = sl

	# Studio options
	rv.add_child(Ui.label("연출 & 시스템 설정", 14, A.GOLD))
	_backdrop_btn = _make_btn("", false, 28)
	_backdrop_btn.pressed.connect(func():
		_backdrop_idx = (_backdrop_idx + 1) % BACKDROPS.size()
		_stage_bg.queue_redraw()
		_refresh_settings_buttons()
	)
	rv.add_child(_backdrop_btn)

	_cast_mode_btn = _make_btn("", false, 28)
	_cast_mode_btn.pressed.connect(func():
		GameState.live2d_cast_mode = 1 - GameState.live2d_cast_mode
		GameState.save_settings()
		_refresh_settings_buttons()
		_load_actor(_current_char_id)
	)
	rv.add_child(_cast_mode_btn)

	_bust_toggle_btn = _make_btn("", false, 28)
	_bust_toggle_btn.pressed.connect(func():
		GameState.live2d_dialogue_bust = not GameState.live2d_dialogue_bust
		GameState.save_settings()
		_refresh_settings_buttons()
	)
	rv.add_child(_bust_toggle_btn)

	_cutin_toggle_btn = _make_btn("", false, 28)
	_cutin_toggle_btn.pressed.connect(func():
		GameState.live2d_battle_cutin = not GameState.live2d_battle_cutin
		GameState.save_settings()
		_refresh_settings_buttons()
	)
	rv.add_child(_cutin_toggle_btn)

	_title_partner_btn = _make_btn("타이틀 파트너로 설정", true, 32)
	_title_partner_btn.pressed.connect(func():
		GameState.live2d_title_model = _current_char_id
		GameState.save_settings()
		_refresh_settings_buttons()
		_show_speech("타이틀 파트너가 [%s](으)로 변경되었어!" % _current_char_id, 2.2)
	)
	rv.add_child(_title_partner_btn)

	# Custom .moc3 guide + rescan
	rv.add_child(Ui.label("커스텀 .moc3 모델", 14, A.GOLD))
	var guide := Ui.label("폴더: user://live2d/<id>/*.model3.json\n넣고 아래 재스캔 버튼을 누르세요.", 11, A.INK_MUTED)
	rv.add_child(guide)
	var rescan_btn := _make_btn("커스텀 모델 재스캔", false, 28)
	rescan_btn.pressed.connect(func():
		var found: Dictionary = REGISTRY.scan_custom_models()
		_custom_status.text = "발견된 커스텀 모델: %d개" % found.size()
		_rebuild_cast_list()
	)
	rv.add_child(rescan_btn)
	_custom_status = Ui.label("발견된 커스텀 모델: 0개", 12, A.MINT)
	rv.add_child(_custom_status)


func _refresh_settings_buttons() -> void:
	if _backdrop_btn:
		_backdrop_btn.text = "배경: %s ⇄" % String(BACKDROPS[_backdrop_idx]["name"])
	if _cast_mode_btn:
		var mode_txt := "전체 Cubism .moc3" if GameState.live2d_cast_mode == 1 else "하이브리드 (스토리 리그)"
		_cast_mode_btn.text = "캐스트 모드: %s" % mode_txt
	if _bust_toggle_btn:
		_bust_toggle_btn.text = "대화창 버스트업: %s" % ("ON" if GameState.live2d_dialogue_bust else "OFF")
	if _cutin_toggle_btn:
		_cutin_toggle_btn.text = "전투 컷인 배너: %s" % ("ON" if GameState.live2d_battle_cutin else "OFF")
	if _title_partner_btn:
		var is_cur := GameState.live2d_title_model == _current_char_id
		_title_partner_btn.text = "★ 현재 타이틀 파트너" if is_cur else "타이틀 파트너로 설정"
	if _cutscene_mode_btn:
		var cm := "전체 Cubism .moc3" if GameState.live2d_cast_mode == 1 else "하이브리드"
		_cutscene_mode_btn.text = "캐스트 모드: %s" % cm


func _rebuild_cast_list() -> void:
	if _cast_list_box == null:
		return
	for c in _cast_list_box.get_children():
		c.queue_free()
	var cubism_ids: Array = REGISTRY.list_cubism_ids()
	var story_ids: Array = REGISTRY.list_story_ids()
	var custom_map: Dictionary = REGISTRY.scan_custom_models()
	if _custom_status:
		_custom_status.text = "발견된 커스텀 모델: %d개" % custom_map.size()

	_add_cast_header("Cubism 5 (.moc3)")
	for cid in cubism_ids:
		var meta: Dictionary = REGISTRY.CUBISM_MODELS.get(cid, {})
		_add_cast_button(String(cid), String(meta.get("name", cid)), "[.moc3]")

	_add_cast_header("스토리 캐스트")
	for cid in story_ids:
		var meta: Dictionary = REGISTRY.STORY_CAST.get(cid, {})
		var tag := "[CUSTOM]" if custom_map.has(cid) else "[2.5D]"
		_add_cast_button(String(cid), String(meta.get("name", cid)), tag)

	var extra_custom := []
	for cid in custom_map.keys():
		if not cid in cubism_ids and not cid in story_ids:
			extra_custom.append(cid)
	if not extra_custom.is_empty():
		_add_cast_header("커스텀 (.moc3)")
		for cid in extra_custom:
			_add_cast_button(String(cid), String(cid), "[USER]")


func _add_cast_header(label_text: String) -> void:
	var l := Ui.label("── %s ──" % label_text, 12, A.INK_MUTED)
	_cast_list_box.add_child(l)


func _add_cast_button(cid: String, display_name: String, tag: String) -> void:
	var short_name := display_name.split(" (")[0]
	var b := _make_btn("%s  %s" % [tag, short_name], cid == _current_char_id, 30)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 13)
	b.pressed.connect(func():
		_load_actor(cid)
		_rebuild_cast_list()
	)
	_cast_list_box.add_child(b)


func _load_actor(cid: String) -> void:
	_current_char_id = cid
	if _actor != null and is_instance_valid(_actor):
		_actor.queue_free()
		_actor = null
	_actor = ACTOR_SCENE.instantiate() as Node2D
	_actor_mount.add_child(_actor)
	_actor.call("setup_character", cid, "", 480.0, -1)
	_set_zoom(_zoom)

	var info: Dictionary = _actor.call("get_model_info")
	var kind := "Cubism .moc3"
	if not bool(info.get("is_cubism_native", false)):
		var parts_n := int(info.get("part_count", 1))
		kind = ("2.5D Layered Rig (%d Parts)" % parts_n) if bool(info.get("is_layered_rig", false)) else "2.5D Mesh Rig"
	var pcount := int(info.get("parameter_count", 0))
	_model_badge.text = "%s  |  %s  |  Params: %d" % [String(info.get("name", cid)), kind, pcount]

	_rebuild_expr_motion_buttons()
	_reset_param_sliders()
	_refresh_bond_ui()
	_refresh_settings_buttons()
	_show_speech("안녕! 터치하거나 표정·모션을 눌러 교감해 봐!", 2.4)


func _rebuild_expr_motion_buttons() -> void:
	for c in _expr_box.get_children():
		c.queue_free()
	for c in _motion_box.get_children():
		c.queue_free()
	if _actor == null or not is_instance_valid(_actor):
		return

	var exprs: Array = _actor.call("get_expressions_list")
	if exprs.is_empty():
		exprs = ["normal", "smile", "angry", "shock", "sad", "cheer", "blush"]
	for e in exprs:
		var ename := String(e)
		var b := _make_btn(ename, false, 24)
		b.add_theme_font_size_override("font_size", 11)
		b.pressed.connect(func():
			if _actor != null and is_instance_valid(_actor):
				_actor.call("set_expression", ename)
		)
		_expr_box.add_child(b)

	var motions: Array = _actor.call("get_motions_list")
	if motions.is_empty():
		motions = ["idle", "tap", "greet", "cheer", "attack", "shock"]
	for m in motions:
		var mname := String(m)
		var b := _make_btn(mname, false, 24)
		b.add_theme_font_size_override("font_size", 11)
		b.pressed.connect(func():
			if _actor != null and is_instance_valid(_actor):
				_actor.call("play_motion", mname, false)
		)
		_motion_box.add_child(b)


func _reset_param_sliders() -> void:
	if _actor != null and is_instance_valid(_actor):
		_actor.call("clear_parameter_overrides")
	for pd in PARAM_DEFS:
		var pid := String(pd[0])
		if _param_sliders.has(pid):
			var sl: HSlider = _param_sliders[pid]
			sl.set_value_no_signal(float(pd[4]))


func _set_zoom(val: float) -> void:
	_zoom = clampf(val, 0.6, 1.6)
	if _actor_mount:
		_actor_mount.scale = Vector2.ONE * _zoom
	if _zoom_slider:
		_zoom_slider.set_value_no_signal(_zoom)


func _refresh_bond_ui(leveled_up := false) -> void:
	var bond := GameState.get_bond(_current_char_id)
	var lv := int(bond["level"])
	var xp := int(bond["xp"])
	var next_xp := int(bond["next_xp"])
	var suffix := "  ★LEVEL UP!★" if leveled_up else ""
	_bond_label.text = "교감도 Lv.%d  (%d / %d)%s" % [lv, xp, next_xp, suffix]
	_bond_bar.max_value = float(maxi(1, next_xp))
	_bond_bar.value = float(xp)


func _show_speech(msg: String, dur := 2.2) -> void:
	if _speech_label == null:
		return
	_speech_label.text = msg
	_speech_label.visible = true
	_speech_timer = dur
	if _actor != null and is_instance_valid(_actor):
		_actor.call("set_speaking", true)


func _toggle_photo_mode() -> void:
	_photo_mode = not _photo_mode
	_header_panel.visible = not _photo_mode
	_left_panel.visible = not _photo_mode
	_right_panel.visible = not _photo_mode
	_photo_hint.visible = _photo_mode
	if _photo_mode:
		_stage_panel.position = Vector2(0, 0)
		_stage_panel.size = Vector2(1280, 720)
		_actor_mount.position = Vector2(640, 650)
	else:
		_stage_panel.position = Vector2(264, 0)
		_stage_panel.size = Vector2(676, 632)
		_actor_mount.position = Vector2(338, 560)
	_stage_bg.queue_redraw()


func _on_stage_gui_input(event: InputEvent) -> void:
	if _actor == null or not is_instance_valid(_actor):
		return
	if event is InputEventMouseMotion:
		var sz := _stage_panel.size
		var nx := clampf((event.position.x / maxf(1.0, sz.x)) * 2.0 - 1.0, -1.0, 1.0)
		var ny := clampf((event.position.y / maxf(1.0, sz.y)) * 2.0 - 1.0, -1.0, 1.0)
		_actor.call("set_look_target", Vector2(nx, ny))
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var local_pos := _actor.to_local(_stage_panel.get_global_transform() * event.position)
		var res: Dictionary = _actor.call("trigger_tap", local_pos)
		var gain_xp := int(res.get("xp", 5))
		var bond_res := GameState.add_bond_xp(_current_char_id, gain_xp)
		_refresh_bond_ui(bool(bond_res.get("leveled_up", false)))
		var line := String(res.get("line", "반가워!"))
		_show_speech("%s   (+%d XP)" % [line, gain_xp], 2.2)
		_spawn_hearts(event.position, 7)
		if Game != null and Game.has_method("play_sfx"):
			Game.play_sfx("cursor", -5.0)


func _spawn_hearts(origin: Vector2, count: int) -> void:
	for i in count:
		_hearts.append({
			"pos": origin + Vector2(randf_range(-24.0, 24.0), randf_range(-16.0, 16.0)),
			"vel": Vector2(randf_range(-42.0, 42.0), randf_range(-115.0, -60.0)),
			"life": randf_range(0.7, 1.25),
			"size": randf_range(14.0, 24.0),
		})


func _draw_stage_bg() -> void:
	var cfg: Dictionary = BACKDROPS[_backdrop_idx]
	var sz := _stage_bg.size
	_stage_bg.draw_rect(Rect2(Vector2.ZERO, sz), cfg["bg"])
	if bool(cfg.get("checker", false)):
		var cell := 28.0
		var c2: Color = cfg["grid"]
		var cols := ceili(sz.x / cell)
		var rows := ceili(sz.y / cell)
		for y in rows:
			for x in cols:
				if (x + y) % 2 == 0:
					_stage_bg.draw_rect(Rect2(x * cell, y * cell, cell, cell), c2)
	else:
		var gcol: Color = cfg["grid"]
		var step := 48.0
		for x in range(0, int(sz.x) + 1, int(step)):
			_stage_bg.draw_line(Vector2(x, 0), Vector2(x, sz.y), gcol, 1.0)
		for y in range(0, int(sz.y) + 1, int(step)):
			_stage_bg.draw_line(Vector2(0, y), Vector2(sz.x, y), gcol, 1.0)
		_stage_bg.draw_circle(Vector2(sz.x * 0.5, sz.y * 0.56), 210.0, Color(gcol.r, gcol.g, gcol.b, 0.14))


func _draw_hearts() -> void:
	for h in _hearts:
		var alpha := clampf(float(h["life"]) / 0.8, 0.0, 1.0)
		var pos: Vector2 = h["pos"]
		var fsize := int(h["size"])
		_fx_canvas.draw_string(ThemeDB.fallback_font, pos, "♥", HORIZONTAL_ALIGNMENT_CENTER, -1, fsize, Color(1.0, 0.42, 0.62, alpha))


# ------------------------------------------------------------------------------
# Tab 2: 컷씬 시어터 (Cutscene Gallery)
# ------------------------------------------------------------------------------
func _build_tab2_cutscenes() -> void:
	var root := Control.new()
	root.position = Vector2(0, 74)
	root.size = Vector2(1280, 646)
	root.visible = false
	add_child(root)
	_tab_views.append(root)

	var left := PanelContainer.new()
	left.position = Vector2(18, 0)
	left.size = Vector2(560, 632)
	left.add_theme_stylebox_override("panel", A.make_pixel_box(A.SURFACE, A.BORDER, 2))
	root.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	left.add_child(lv)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	lv.add_child(top)
	var hdr := Ui.label("컷씬 갤러리", 18, A.GOLD)
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(hdr)
	_cutscene_unlock_btn = _make_btn("전체 미리보기 해금: OFF", false, 28)
	_cutscene_unlock_btn.pressed.connect(func():
		_unlock_all_cutscenes = not _unlock_all_cutscenes
		_cutscene_unlock_btn.text = "전체 미리보기 해금: %s" % ("ON" if _unlock_all_cutscenes else "OFF")
		_refresh_cutscene_gallery()
	)
	top.add_child(_cutscene_unlock_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(scroll)
	_cutscene_list_box = VBoxContainer.new()
	_cutscene_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cutscene_list_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_cutscene_list_box)

	var right := PanelContainer.new()
	right.position = Vector2(594, 0)
	right.size = Vector2(668, 632)
	right.add_theme_stylebox_override("panel", A.make_pixel_box(A.SURFACE, A.CRIMSON, 2))
	root.add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 14)
	right.add_child(rv)
	rv.add_child(Ui.label("상세 정보 & 재생", 20, A.GOLD))
	_cutscene_detail = Ui.label("왼쪽 목록에서 재생할 컷씬을 선택하세요.", 18, A.INK)
	_cutscene_detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(_cutscene_detail)
	_cutscene_mode_btn = _make_btn("캐스트 모드: 하이브리드", false, 36)
	_cutscene_mode_btn.pressed.connect(func():
		GameState.live2d_cast_mode = 1 - GameState.live2d_cast_mode
		GameState.save_settings()
		_refresh_settings_buttons()
	)
	rv.add_child(_cutscene_mode_btn)
	_cutscene_play_btn = _make_btn("▶ 선택한 컷씬 재생", true, 48)
	_cutscene_play_btn.add_theme_font_size_override("font_size", 19)
	_cutscene_play_btn.pressed.connect(_play_selected_cutscene)
	rv.add_child(_cutscene_play_btn)


func _load_cutscenes_data() -> Dictionary:
	if not ResourceLoader.exists("res://data/cutscenes.gd"):
		return {"order": [], "all": {}}
	var script := load("res://data/cutscenes.gd")
	if script == null:
		return {"order": [], "all": {}}
	var order = script.get("ORDER")
	var all = script.get("ALL")
	return {
		"order": order if typeof(order) == TYPE_ARRAY else [],
		"all": all if typeof(all) == TYPE_DICTIONARY else {},
	}


func _refresh_cutscene_gallery() -> void:
	if _cutscene_list_box == null:
		return
	for c in _cutscene_list_box.get_children():
		c.queue_free()
	var data := _load_cutscenes_data()
	var order: Array = data["order"]
	var all: Dictionary = data["all"]
	if order.is_empty():
		order = all.keys()
	if order.is_empty():
		_cutscene_list_box.add_child(Ui.label("등록된 컷씬 데이터가 없습니다. (res://data/cutscenes.gd)", 15, A.INK_MUTED))
		_cutscene_play_btn.disabled = true
		return
	if _selected_cutscene_id.is_empty() or not all.has(_selected_cutscene_id):
		_selected_cutscene_id = String(order[0])
	for cid_raw in order:
		var cid := String(cid_raw)
		if not all.has(cid):
			continue
		var entry: Dictionary = all[cid]
		var seen := GameState.has_seen_cutscene(cid)
		var unlocked := seen or _unlock_all_cutscenes
		var badge := "[시청함]" if seen else ("[미리보기]" if unlocked else "[잠김]")
		var chapter := String(entry.get("chapter", ""))
		var title := String(entry.get("title", cid))
		var b := _make_btn("%s  %s  %s" % [badge, chapter, title], cid == _selected_cutscene_id, 38)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(func():
			_selected_cutscene_id = cid
			_refresh_cutscene_gallery()
		)
		_cutscene_list_box.add_child(b)
	_update_cutscene_detail(all)


func _update_cutscene_detail(all: Dictionary) -> void:
	if not all.has(_selected_cutscene_id):
		_cutscene_detail.text = "컷씬을 선택해 주세요."
		_cutscene_play_btn.disabled = true
		return
	var entry: Dictionary = all[_selected_cutscene_id]
	var seen := GameState.has_seen_cutscene(_selected_cutscene_id)
	var unlocked := seen or _unlock_all_cutscenes
	var cast_arr: Array = entry.get("cast", [])
	var cast_str := ", ".join(PackedStringArray(cast_arr)) if not cast_arr.is_empty() else "-"
	var steps: Array = entry.get("steps", [])
	_cutscene_detail.text = (
		"챕터: %s\n제목: %s\nID: %s\n상태: %s\n\n"
		+ "등장인물: %s\n장면 수: %d\n\n"
		+ "%s"
	) % [
		String(entry.get("chapter", "-")),
		String(entry.get("title", _selected_cutscene_id)),
		_selected_cutscene_id,
		"시청 완료" if seen else ("미리보기 가능" if unlocked else "미시청 (스토리 진행 또는 미리보기 해금)"),
		cast_str,
		steps.size(),
		String(entry.get("summary", "Live2D 연출과 대사가 어우러진 이벤트 컷씬입니다.")),
	]
	_cutscene_play_btn.disabled = not unlocked


func _play_selected_cutscene() -> void:
	if _selected_cutscene_id.is_empty():
		return
	var cs := get_node_or_null("/root/Cutscene")
	if cs == null or not cs.has_method("play"):
		_cutscene_detail.text += "\n\n(Cutscene 오토로드를 아직 찾을 수 없습니다.)"
		return
	_child_open = true
	await cs.call("play", _selected_cutscene_id, GameState.live2d_cast_mode)
	_child_open = false
	_refresh_cutscene_gallery()


# ------------------------------------------------------------------------------
# Tab 3: Live2D 리듬 라이브 (Rhythm Live Stage)
# ------------------------------------------------------------------------------
func _build_tab3_live() -> void:
	var root := Control.new()
	root.position = Vector2(0, 74)
	root.size = Vector2(1280, 646)
	root.visible = false
	add_child(root)
	_tab_views.append(root)

	var left := PanelContainer.new()
	left.position = Vector2(18, 0)
	left.size = Vector2(420, 632)
	left.add_theme_stylebox_override("panel", A.make_pixel_box(A.SURFACE, A.BORDER, 2))
	root.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	left.add_child(lv)

	lv.add_child(Ui.label("퍼포머 선택", 17, A.GOLD))
	var pflow := HFlowContainer.new()
	pflow.add_theme_constant_override("h_separation", 6)
	pflow.add_theme_constant_override("v_separation", 6)
	lv.add_child(pflow)
	for cid in LIVE_PERFORMERS:
		var cname := String(cid)
		if REGISTRY.CUBISM_MODELS.has(cid):
			cname = String(REGISTRY.CUBISM_MODELS[cid]["name"]).split(" (")[0]
		elif REGISTRY.STORY_CAST.has(cid):
			cname = String(REGISTRY.STORY_CAST[cid]["name"])
		var b := _make_btn(cname, cid == _live_char_id, 34)
		b.custom_minimum_size.x = 120
		b.pressed.connect(func():
			_live_char_id = cid
			_refresh_live_preview()
		)
		pflow.add_child(b)
		_live_char_btns[cid] = b

	lv.add_child(Ui.label("라이브 트랙 선택", 17, A.GOLD))
	for t in LIVE_TRACKS:
		var tid := String(t[0])
		var tb := _make_btn(String(t[1]), tid == _live_track_id, 34)
		tb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tb.pressed.connect(func():
			_live_track_id = tid
			_refresh_live_preview()
		)
		lv.add_child(tb)
		_live_track_btns[tid] = tb

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(spacer)

	var launch := _make_btn("♪ 라이브 콘서트 시작! ♪", true, 50)
	launch.add_theme_font_size_override("font_size", 19)
	launch.pressed.connect(_launch_live_show)
	lv.add_child(launch)

	var right := PanelContainer.new()
	right.position = Vector2(454, 0)
	right.size = Vector2(808, 632)
	right.add_theme_stylebox_override("panel", A.make_pixel_box(Color("#12091d"), A.CRIMSON, 2))
	root.add_child(right)
	var stage_area := Control.new()
	stage_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_area.clip_contents = true
	right.add_child(stage_area)
	_live_preview_mount = Node2D.new()
	_live_preview_mount.position = Vector2(404, 520)
	stage_area.add_child(_live_preview_mount)
	_live_summary = A.text(stage_area, "", Rect2(20, 14, 740, 44), 17, A.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	var keys_hint := A.text(stage_area, "4키 응원 모드 (%s)  |  15 / 30 / 50 콤보 피버 버스트!  |  완료 시 교감도 XP + 포인트 획득" % GameState.active_4k_display(), Rect2(20, 540, 740, 32), 14, A.INK_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	keys_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _refresh_live_preview() -> void:
	for cid in _live_char_btns.keys():
		var active: bool = (cid == _live_char_id)
		_live_char_btns[cid].add_theme_stylebox_override("normal", A.make_stamp(A.CRIMSON if active else A.SURFACE_ALT))
	for tid in _live_track_btns.keys():
		var active: bool = (tid == _live_track_id)
		_live_track_btns[tid].add_theme_stylebox_override("normal", A.make_stamp(A.CRIMSON if active else A.SURFACE_ALT))
	if _live_preview_actor != null and is_instance_valid(_live_preview_actor):
		_live_preview_actor.queue_free()
		_live_preview_actor = null
	_live_preview_actor = ACTOR_SCENE.instantiate() as Node2D
	_live_preview_mount.add_child(_live_preview_actor)
	_live_preview_actor.call("setup_character", _live_char_id, "", 440.0, -1)
	_live_preview_actor.call("set_expression", "cheer")
	var tname := _live_track_id
	for t in LIVE_TRACKS:
		if String(t[0]) == _live_track_id:
			tname = String(t[1])
	var info: Dictionary = _live_preview_actor.call("get_model_info")
	_live_summary.text = "STAGE PREVIEW  —  %s  ♪  %s" % [String(info.get("name", _live_char_id)), tname]


func _launch_live_show() -> void:
	_child_open = true
	var show := RHYTHM_SHOW_SCENE.instantiate()
	add_child(show)
	if show is CanvasLayer:
		Ui.push_layer(show, 45)
	show.call("setup", _live_char_id, _live_track_id)
	await show.closed
	show.queue_free()
	_child_open = false
	_refresh_bond_ui()


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	if _speech_timer > 0.0:
		_speech_timer -= dt
		if _speech_timer <= 0.0:
			_speech_label.visible = false
			if _actor != null and is_instance_valid(_actor):
				_actor.call("set_speaking", false)
	if not _hearts.is_empty():
		for i in range(_hearts.size() - 1, -1, -1):
			_hearts[i]["pos"] += _hearts[i]["vel"] * dt
			_hearts[i]["life"] -= dt
			if float(_hearts[i]["life"]) <= 0.0:
				_hearts.remove_at(i)
		_fx_canvas.queue_redraw()


func _input(event: InputEvent) -> void:
	if _child_open or event.is_echo():
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_H and _tab_index == 0:
		get_viewport().set_input_as_handled()
		_toggle_photo_mode()
		return
	if event.is_action_pressed("cancel") or (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		if _photo_mode:
			_toggle_photo_mode()
		else:
			if Game != null and Game.has_method("play_sfx"):
				Game.play_sfx("cancel", -3.0)
			closed.emit()
