extends CanvasLayer
## 리듬게임 설정: 2단 레이아웃 (좌측 설정 목록 + 우측 실시간 예상 플레이 화면).

signal closed

const CALIBRATION := preload("res://scenes/calibration/calibration.tscn")
const PLAYTEST := preload("res://scenes/playtest/playtest.tscn")
const A = preload("res://scenes/ui/arcade_theme.gd")

const ROW_AUDIO_MODE := 0
const ROW_AUDIO_DEVICE := 1
const ROW_DSP_BUFFER := 2
const ROW_POLLING := 3
const ROW_RESOLUTION := 4
const ROW_WINDOW_MODE := 5
const ROW_FPS := 6
const ROW_CALIBRATE := 7
const ROW_PLAYTEST := 8
const ROW_VISUAL_OFFSET := 9
const ROW_SPEED := 10
const ROW_KEY_BIND := 11
const ROW_NOTE_SHAPE := 12
const ROW_KEY_BEAM := 13
const ROW_BGA_DIM := 14
const ROW_LANE_COVER := 15
const ROW_JUDGE_LINE := 16
const ROW_COMBO_Y := 17
const ROW_JUDGE_Y := 18
const ROW_INDICATOR_Y := 19
const ROW_HIT_ERROR := 20
const ROW_VOLUME := 21
const ROW_KEYSOUND := 22
const ROW_POST_FX := 23
const ROW_AUDIENCE := 24
const ROW_AUTO_PLAY := 25
const ROW_CLOSE := 26

const DESCRIPTIONS := [
	"소리 출력 방식이에요. ASIO 장치가 없으면 WASAPI나 기본 출력으로 넘어갑니다.",
	"실제 소리를 내보낼 출력 장치(스피커/헤드셋)를 고릅니다.",
	"오디오 버퍼 크기예요. 낮출수록 입력 지연이 줄어듭니다. (소리가 끊기면 256)",
	"키보드 입력 폴링 레이트(Hz)를 설정합니다. (기본 8000 Hz)",
	"게임 화면 해상도를 변경합니다. (기본 1920 x 1080)",
	"전체화면 / 테두리 없는 창 / 창 모드를 선택합니다. (기본 전체화면)",
	"최대 주사율(FPS)을 설정합니다. (기본 240 FPS, 60은 수직 동기화 사용)",
	"메트로놈 박자에 맞춰 눌러 오디오 싱크(ms)를 맞춥니다. ←→ 1ms 조정(Shift+←→ 10ms), [Z] 측정.",
	"20초 동안 한 판 치면 싱크·배속·버퍼·노트 모양을 자동으로 맞춰 줍니다. [Z] 시작",
	"노트가 보이는 위치만 미세하게 맞춥니다. ←→ 1ms 조정(Shift+←→ 10ms) (+면 늦게, -면 빨리)",
	"DJMAX Respect V 공식 보정 배속이에요. (기본 6.0, 1.0~12.0)",
	"4K 키 배치예요. ←→로 프리셋을 고르거나, [Z]를 눌러 키 4개를 직접 지정하세요.",
	"노트 모양을 바형(BAR) 또는 써클(CIRCLE)로 바꿉니다. (기본 바형)",
	"키를 누를 때 레인 위로 올라오는 키빔 빛줄기를 켜거나 끕니다.",
	"플레이 배경(BGA)을 어둡게 눌러 노트가 더 잘 보이게 합니다. (0% ~ 95%)",
	"레인 위쪽을 가리는 SUDDEN+ 커버예요. 시선 고정할 때 유용합니다. (0% ~ 50%)",
	"판정선 세로 위치를 위아래로 맞춥니다. (-60px ~ +40px)",
	"콤보 숫자가 표시되는 세로 위치를 조정합니다. (-120px ~ +200px)",
	"정확도(%) 판정 글씨가 표시되는 세로 위치를 조정합니다. (-200px ~ +140px)",
	"바형 인디케이터 세로 위치를 조정합니다. 기본값은 콤보 바로 아래입니다.",
	"바형 FAST/SLOW 판정 인디케이터를 켜거나 끕니다.",
	"전체 음량을 조절합니다.",
	"노트 칠 때 나는 타격음 볼륨을 조절합니다. (싱크 조정 시 타격음 볼륨을 0%로 해주세요!!)",
	"표준은 조명·빛 번짐이 켜지고, 아케이드 CRT는 오락실 화면처럼 보입니다. (기본 아케이드 CRT)",
	"치지직 후원 금액별 패널티 리허설 설정을 엽니다.",
	"스토리와 자유곡에서 노트를 자동으로 누르고 뗍니다. 클리어와 포인트는 인정되며 최고 기록은 갱신하지 않습니다.",
	"설정을 저장하고 이전 화면으로 돌아갑니다.",
]

var _list: ItemList
var _desc: Label
var _preview: Node2D
var _preview_info: Label
var _preview_stage: Texture2D
var _preview_time := 0.0
var _preview_glow := [0.0, 0.0, 0.0, 0.0]
var _preview_combo := 128
var _preview_last_beat := -1
var _audio_drivers: PackedStringArray = PackedStringArray()
var _busy := false
var _ready_done := false
var _rebinding := false
var _rebind_keys: PackedInt32Array = PackedInt32Array()

# 반복 재생되는 가상의 4K 데모 노트: [시간(ms), 레인, 롱노트 끝(ms, 0이면 일반)]
const DEMO_LOOP_MS := 4000.0
const CIRCLE_LN_ARC_SEGS := 24
const CIRCLE_FILL_SEGS := 36
const PERFECT_WINDOW_MS := 48.0
const DEMO_NOTES := [
	[200.0, 0, 0.0],
	[450.0, 1, 0.0],
	[700.0, 2, 0.0],
	[950.0, 3, 0.0],
	[1200.0, 2, 1650.0],
	[1200.0, 0, 0.0],
	[1450.0, 1, 0.0],
	[1700.0, 3, 0.0],
	[1950.0, 0, 0.0],
	[1950.0, 2, 0.0],
	[2200.0, 1, 0.0],
	[2450.0, 3, 2900.0],
	[2700.0, 0, 0.0],
	[2950.0, 2, 0.0],
	[3200.0, 1, 0.0],
	[3450.0, 0, 0.0],
	[3450.0, 3, 0.0],
	[3700.0, 2, 0.0],
]


func _ready() -> void:
	Ui.push_layer(self, 24)
	_preview_stage = load("res://assets/battle_bg/arena.png")
	_reload_audio_drivers()

	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.03, 0.07, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	# 좌측: 설정 목록
	var v := Ui.make_panel(self, Rect2(24, 24, 656, 672), "게임 설정")
	_list = Ui.item_list([])
	_list.add_theme_font_size_override("font_size", 18)
	v.add_child(_list)
	_desc = Ui.label("", 15, ArcadeTheme.GOLD)
	_desc.custom_minimum_size = Vector2(0, 52)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_desc)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	footer.add_child(Ui.hint_bar([
		[["move_up", "move_down"], "항목", "↑↓"],
		[["move_left", "move_right"], "변경", "←→"],
		["interact", "실행", "Z"],
		["cancel", "닫기", "X"],
	], 14, ArcadeTheme.INK_MUTED))
	v.add_child(footer)

	# 우측: 실시간 예상 플레이 화면
	var pv_box := Panel.new()
	pv_box.position = Vector2(698, 24)
	pv_box.size = Vector2(558, 672)
	pv_box.clip_contents = true
	pv_box.add_theme_stylebox_override("panel", ArcadeTheme.make_pixel_box(A.BASE, A.CRIMSON, 3))
	add_child(pv_box)
	var pv_title := A.text(pv_box, "실시간 플레이 미리보기", Rect2(14, 10, 530, 30), 20, A.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	pv_title.add_theme_stylebox_override("normal", A.make_stamp(Color(0.16, 0.08, 0.14, 0.9)))
	_preview = Node2D.new()
	_preview.position = Vector2(14, 46)
	_preview.draw.connect(_draw_preview)
	pv_box.add_child(_preview)
	_preview_info = A.text(pv_box, "", Rect2(12, 628, 534, 34), 14, A.INK_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_preview_info.add_theme_stylebox_override("normal", A.make_pixel_box(Color(0.06, 0.04, 0.10, 0.92), A.BORDER, 1))

	_list.item_selected.connect(func(idx):
		if _ready_done:
			Game.play_sfx("cursor", -4.0)
		_update_desc(idx)
	)
	_refresh()
	_list.grab_focus()
	_list.get_v_scroll_bar().set_deferred("value", 0.0)
	_ready_done = true


func _process(delta: float) -> void:
	_preview_time = fmod(_preview_time + delta * 1000.0, DEMO_LOOP_MS)
	for lane in 4:
		_preview_glow[lane] = maxf(0.0, _preview_glow[lane] - delta / 0.16)
	var beat_idx := int(_preview_time / 250.0)
	if beat_idx != _preview_last_beat:
		_preview_last_beat = beat_idx
		for note in DEMO_NOTES:
			var nt: float = note[0]
			var diff := absf(_preview_time - nt)
			if diff < 90.0:
				_preview_glow[int(note[1])] = 1.0
				_preview_combo = 100 + (beat_idx % 88)
	for note in DEMO_NOTES:
		var nt: float = note[0]
		var end_ms: float = note[2]
		if end_ms > nt and _preview_time >= nt and _preview_time <= end_ms:
			_preview_glow[int(note[1])] = 1.0
	_preview.queue_redraw()


func _preview_lane_color(lane: int, is_circle := false) -> Color:
	var outer := lane == 0 or lane == 3
	var skin_idx := GameState.equipped_note_skin_index()
	if is_circle and skin_idx == 0:
		return Color(1.0, 1.0, 1.0) if outer else Color(0.7765, 0.9843, 0.8235)
	match skin_idx:
		1: return Color(0.98, 0.92, 0.90) if outer else Color(0.95, 0.24, 0.38)
		2: return Color(0.84, 0.96, 1.0) if outer else Color(0.32, 0.72, 1.0)
		3: return Color(1.0, 0.95, 0.78) if outer else Color(1.0, 0.72, 0.22)
		4: return Color(0.42, 0.98, 0.82) if outer else Color(0.96, 0.38, 0.88)
		_: return Color(0.95, 0.95, 0.95) if outer else Color(0.45, 0.70, 1.0)


func _build_circle_ln_polygon(cx: float, top_y: float, bot_y: float, r: float, round_bottom: bool) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var has_span := (bot_y - top_y) > 1e-4
	for i in range(CIRCLE_LN_ARC_SEGS + 1):
		var a := PI + PI * (float(i) / float(CIRCLE_LN_ARC_SEGS))
		pts.append(Vector2(cx + r * cos(a), top_y + r * sin(a)))
	if round_bottom:
		var start_i := 0 if has_span else 1
		var end_i := CIRCLE_LN_ARC_SEGS if has_span else (CIRCLE_LN_ARC_SEGS - 1)
		for i in range(start_i, end_i + 1):
			var a := PI * (float(i) / float(CIRCLE_LN_ARC_SEGS))
			pts.append(Vector2(cx + r * cos(a), bot_y + r * sin(a)))
	elif has_span:
		pts.append(Vector2(cx + r, bot_y))
		pts.append(Vector2(cx - r, bot_y))
	return pts


func _build_circle_ln_outline(cx: float, top_y: float, bot_y: float, r: float, round_bottom: bool) -> PackedVector2Array:
	if round_bottom:
		var loop_pts := _build_circle_ln_polygon(cx, top_y, bot_y, r, true)
		if not loop_pts.is_empty():
			loop_pts.append(loop_pts[0])
		return loop_pts
	var pts := PackedVector2Array()
	var has_span := (bot_y - top_y) > 1e-4
	if has_span:
		pts.append(Vector2(cx - r, bot_y))
	for i in range(CIRCLE_LN_ARC_SEGS + 1):
		var a := PI + PI * (float(i) / float(CIRCLE_LN_ARC_SEGS))
		pts.append(Vector2(cx + r * cos(a), top_y + r * sin(a)))
	if has_span:
		pts.append(Vector2(cx + r, bot_y))
	return pts


func _build_circle_polygon(cx: float, cy: float, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(CIRCLE_FILL_SEGS):
		var a := TAU * (float(i) / float(CIRCLE_FILL_SEGS))
		pts.append(Vector2(cx + r * cos(a), cy + r * sin(a)))
	return pts


func _clip_polygon_below_y(pts: PackedVector2Array, min_y: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := pts.size()
	if n < 3:
		return out
	for i in range(n):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % n]
		var a_in := a.y >= min_y
		var b_in := b.y >= min_y
		if a_in:
			if out.is_empty() or out[out.size() - 1].distance_squared_to(a) > 1e-4:
				out.append(a)
		if a_in != b_in:
			var dy := b.y - a.y
			var t := (min_y - a.y) / dy if absf(dy) > 1e-9 else 0.0
			var ix := Vector2(a.x + (b.x - a.x) * t, min_y)
			if out.is_empty() or out[out.size() - 1].distance_squared_to(ix) > 1e-4:
				out.append(ix)
	if out.size() >= 2 and out[0].distance_squared_to(out[out.size() - 1]) <= 1e-4:
		out.resize(out.size() - 1)
	return out


func _draw_clipped_polyline(pts: PackedVector2Array, min_y: float, color: Color, width: float) -> void:
	var n := pts.size()
	if n < 2:
		return
	var run := PackedVector2Array()
	for i in range(n - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var a_in := a.y >= min_y
		var b_in := b.y >= min_y
		if a_in and b_in:
			if run.is_empty():
				run.append(a)
			if run[run.size() - 1].distance_squared_to(b) > 1e-4:
				run.append(b)
		elif a_in and not b_in:
			var dy := b.y - a.y
			var t := (min_y - a.y) / dy if absf(dy) > 1e-9 else 0.0
			var ix := Vector2(a.x + (b.x - a.x) * t, min_y)
			if run.is_empty():
				run.append(a)
			if run[run.size() - 1].distance_squared_to(ix) > 1e-4:
				run.append(ix)
			if run.size() >= 2:
				_preview.draw_polyline(run, color, width, true)
			run.clear()
		elif not a_in and b_in:
			var dy := b.y - a.y
			var t := (min_y - a.y) / dy if absf(dy) > 1e-9 else 0.0
			var ix := Vector2(a.x + (b.x - a.x) * t, min_y)
			run.append(ix)
			if ix.distance_squared_to(b) > 1e-4:
				run.append(b)
		else:
			if run.size() >= 2:
				_preview.draw_polyline(run, color, width, true)
			run.clear()
	if run.size() >= 2:
		_preview.draw_polyline(run, color, width, true)


func _draw_clipped_circle(cx: float, cy: float, r: float, clip_y: float, col: Color) -> void:
	if cy + r <= clip_y:
		return
	if cy - r >= clip_y:
		_preview.draw_circle(Vector2(cx, cy), r, col, true, -1.0, true)
		return
	var poly := _clip_polygon_below_y(_build_circle_polygon(cx, cy, r), clip_y)
	if poly.size() >= 3:
		_preview.draw_colored_polygon(poly, col)


func _draw_circle_long_note(cx: float, raw_tail_y: float, body_bottom: float, clip_y: float, circ_r: float) -> void:
	if body_bottom <= clip_y or body_bottom <= raw_tail_y:
		return
	var cap_r := circ_r
	var body_col := Color(0.50, 0.52, 0.55, 0.92)
	var border_col := Color(0.76, 0.78, 0.82, 0.95)
	var body_poly := _clip_polygon_below_y(_build_circle_ln_polygon(cx, raw_tail_y, body_bottom, cap_r, false), clip_y)
	if body_poly.size() >= 3:
		_preview.draw_colored_polygon(body_poly, body_col)
	var border_line := _build_circle_ln_outline(cx, raw_tail_y, body_bottom, cap_r - 0.7, false)
	_draw_clipped_polyline(border_line, clip_y, border_col, 1.6)


func _draw_preview() -> void:
	var pw := 530.0
	var ph := 574.0
	var sx := ph / 720.0 # 실제 720p 높이 기준 스케일
	var lane_w := 300.0
	var x0 := (pw - lane_w) * 0.5
	var w := lane_w / 4.0
	var judge_y := (600.0 + GameState.judge_line_offset) * sx
	var is_circle := GameState.note_shape == 1 or GameState.equipped_note_skin == "note_circle_prism"
	var circ_r := w * 0.45

	# 배경 (BGA + BGA DIM 실시간 반영)
	_preview.draw_rect(Rect2(0, 0, pw, ph), Color(0.05, 0.03, 0.09))
	if _preview_stage:
		_preview.draw_texture_rect(_preview_stage, Rect2(0, 0, pw, ph), false, Color(1, 1, 1, 0.85))
	if GameState.bga_dim > 0.01:
		_preview.draw_rect(Rect2(0, 0, pw, ph), Color(0.04, 0.02, 0.08, GameState.bga_dim * 0.78))

	# 레인 프레임 + 배경 + 키빔
	_preview.draw_rect(Rect2(x0 - 5, 0, lane_w + 10, ph), A.BORDER)
	var line_col := Color(0.20, 0.19, 0.23) if is_circle else Color(0.30, 0.20, 0.25)
	var lane_idle := Color(0.045, 0.04, 0.055, 0.96) if is_circle else Color(0.11, 0.07, 0.11, 0.94)
	var lane_lit := Color(0.13, 0.10, 0.14, 0.96) if is_circle else Color(0.24, 0.10, 0.16, 0.94)
	for lane in 4:
		var x := x0 + lane * w
		var lc := _preview_lane_color(lane, is_circle)
		var g: float = _preview_glow[lane]
		var bg := lane_idle.lerp(lane_lit, g if GameState.key_beam else 0.0)
		_preview.draw_rect(Rect2(x, 0, w, ph), bg)
		if GameState.key_beam and g > 0.01:
			for i in 5:
				var fade := 1.0 - float(i) / 5.0
				_preview.draw_rect(Rect2(x, judge_y - (i + 1) * 28.0, w, 28.0), Color(lc, (0.22 if is_circle else 0.34) * fade * fade * g))
		_preview.draw_line(Vector2(x, 0), Vector2(x, ph), line_col, 1.5)
	_preview.draw_line(Vector2(x0 + lane_w, 0), Vector2(x0 + lane_w, ph), line_col, 1.5)

	# 판정선 (BAR는 상단 엣지 = judge_y, CIRCLE은 깔끔한 원형 링 수용체)
	var skin_idx := GameState.equipped_note_skin_index()
	var jcol := Color(0.55, 0.92, 1.0) if skin_idx == 2 else (Color(0.95, 0.38, 0.88) if skin_idx == 4 else A.GOLD)
	if is_circle:
		for lane in 4:
			var rc := Vector2(x0 + (lane + 0.5) * w, judge_y)
			var lc := _preview_lane_color(lane, true)
			var g: float = _preview_glow[lane]
			var interior := Color(0.03, 0.03, 0.04, 0.94).lerp(lc, g)
			var ring_col := Color(0.45, 0.46, 0.49, 0.95).lerp(lc, g)
			_preview.draw_circle(rc, circ_r - 0.8, interior, true, -1.0, true)
			_preview.draw_arc(rc, circ_r - 1.0, 0.0, TAU, 36, ring_col, 2.2, true)
	else:
		_preview.draw_rect(Rect2(x0, judge_y, lane_w, 5.0), jcol)
		_preview.draw_rect(Rect2(x0, judge_y, lane_w, 2.0), Color(1, 1, 1, 0.9))

	# 떨어지는 데모 노트 (실제 GameState.scroll_speed + visual_offset_ms 반영)
	var spd := GameState.scroll_speed * sx
	var hide_y := judge_y * GameState.lane_cover
	var clip_y := maxf(0.0, hide_y)
	var t := _preview_time - GameState.visual_offset_ms
	for note in DEMO_NOTES:
		var dt := fmod(float(note[0]) - t + DEMO_LOOP_MS * 2.0, DEMO_LOOP_MS)
		if dt > DEMO_LOOP_MS * 0.5:
			dt -= DEMO_LOOP_MS
		var head_y := judge_y - dt * spd
		var lane := int(note[1])
		var end_ms := float(note[2])
		var is_ln := end_ms > float(note[0])
		var raw_tail_y := judge_y - (dt + (end_ms - float(note[0]))) * spd if is_ln else head_y
		var is_holding := is_ln and head_y >= judge_y and raw_tail_y <= judge_y
		var x := x0 + lane * w
		var cx := x + w * 0.5
		var lc := _preview_lane_color(lane, is_circle)
		var c_hi := lc.lightened(0.6)
		if is_ln:
			var body_b := judge_y if is_holding else head_y
			var hc := Color(lc.lightened(0.25), 0.85) if is_holding else Color(lc, 0.52)
			if is_circle:
				if raw_tail_y < ph and body_b > clip_y:
					_draw_circle_long_note(cx, raw_tail_y, body_b, clip_y, circ_r)
				if is_holding:
					_draw_clipped_circle(cx, judge_y, circ_r, clip_y, lc)
			else:
				var tail_y := maxf(hide_y, raw_tail_y)
				if body_b > tail_y and tail_y < ph:
					_preview.draw_rect(Rect2(x + w * 0.24, tail_y, w * 0.52, body_b - tail_y), hc)
		if is_holding:
			continue
		if is_circle:
			if head_y + circ_r < clip_y or head_y > judge_y + 18.0:
				continue
			_draw_clipped_circle(cx, head_y, circ_r, clip_y, lc)
		else:
			if head_y < hide_y or head_y > judge_y + 18.0:
				continue
			var bar_height := 22.0 * sx
			_preview.draw_rect(Rect2(x + 4, head_y - bar_height, w - 8, bar_height), lc)
			_preview.draw_rect(Rect2(x + 4, head_y - bar_height, w - 8, 2.5), c_hi)
			_preview.draw_rect(Rect2(x + 4, head_y - 2.5, w - 8, 2.5), Color(1, 1, 1, 0.85))

	# SUDDEN+ 레인 커버
	if GameState.lane_cover > 0.01:
		var cover_h := judge_y * GameState.lane_cover
		_preview.draw_rect(Rect2(x0, 0, lane_w, cover_h), Color(0.06, 0.04, 0.10, 0.96))
		_preview.draw_rect(Rect2(x0, cover_h - 3.0, lane_w, 3.0), A.CRIMSON)

	# 키캡 표시 (써클 스킨은 원형 수용체 아래에 겹치지 않도록 배치)
	var key_names := GameState.active_4k_key_names()
	var font: Font = ThemeDB.fallback_font
	var key_base_y := (judge_y + circ_r + 6.0) if is_circle else (judge_y + 24.0)
	for lane in 4:
		var x := x0 + lane * w
		var ky := key_base_y + 2.5 * float(_preview_glow[lane])
		var lc := _preview_lane_color(lane, is_circle)
		var cap := Color(0.20, 0.14, 0.20).lerp(lc, float(_preview_glow[lane]))
		_preview.draw_rect(Rect2(x + 8, ky, w - 16, 18), cap)
		if font:
			var kn := key_names[lane] if lane < key_names.size() else "?"
			var txt_col := Color(0.08, 0.05, 0.10) if float(_preview_glow[lane]) > 0.5 else Color.WHITE
			_preview.draw_string(font, Vector2(x, ky + 14), kn, HORIZONTAL_ALIGNMENT_CENTER, w, 13, txt_col)

	# 콤보, 판정, 바형 인디케이터 위치 실시간 반영
	var combo_y := clampf(170.0 + GameState.combo_y_offset, 30.0, 520.0)
	var combo_py := combo_y * sx
	if font:
		_preview.draw_string(font, Vector2(x0, combo_py + 46.0), str(_preview_combo), HORIZONTAL_ALIGNMENT_CENTER, lane_w, 40, Color(1, 1, 1, 0.65))
		var judge_txt_y := clampf(380.0 + GameState.judge_y_offset, 120.0, 560.0) * sx
		_preview.draw_string(font, Vector2(x0, judge_txt_y + 20.0), "100%", HORIZONTAL_ALIGNMENT_CENTER, lane_w, 22, Color(1.0, 0.35, 0.45))

	if GameState.show_hit_error:
		var bar_w := lane_w * 0.78
		var bar_h := 8.0
		var bar_x := x0 + (lane_w - bar_w) * 0.5
		var bar_y := clampf(combo_y + 84.0 + GameState.indicator_y_offset, 40.0, 680.0) * sx
		_preview.draw_rect(Rect2(bar_x - 2, bar_y - 2, bar_w + 4, bar_h + 4), Color(0.05, 0.03, 0.09, 0.92))
		_preview.draw_rect(Rect2(bar_x, bar_y, bar_w, bar_h), Color(0.11, 0.08, 0.17, 0.90))
		var sweet_half := (PERFECT_WINDOW_MS / 120.0) * (bar_w * 0.5)
		var mid_x := bar_x + bar_w * 0.5
		_preview.draw_rect(Rect2(bar_x, bar_y + bar_h - 2.5, mid_x - sweet_half - bar_x, 2.5), Color(0.35, 0.85, 1.0, 0.7))
		_preview.draw_rect(Rect2(mid_x - sweet_half, bar_y + bar_h - 2.5, sweet_half * 2.0, 2.5), Color(A.GOLD, 0.9))
		_preview.draw_rect(Rect2(mid_x + sweet_half, bar_y + bar_h - 2.5, (bar_x + bar_w) - (mid_x + sweet_half), 2.5), Color(A.RED, 0.7))
		_preview.draw_rect(Rect2(mid_x - 1.0, bar_y - 3.0, 2.0, bar_h + 6.0), Color(1.0, 0.95, 0.8, 0.95))
		var tick_x := mid_x + sin(_preview_time * 0.004) * sweet_half * 0.45
		_preview.draw_rect(Rect2(tick_x - 1.5, bar_y - 1.0, 3.0, bar_h + 2.0), Color(A.GOLD, 0.95))


func _reload_audio_drivers() -> void:
	_audio_drivers = PackedStringArray([""])
	var seen := {}
	if ClassDB.class_has_method("RhythmPlayfield", "get_audio_drivers"):
		var fmod_list: PackedStringArray = ClassDB.class_call_static("RhythmPlayfield", "get_audio_drivers", GameState.audio_output_mode)
		for i in range(1, fmod_list.size()):
			var d := String(fmod_list[i])
			if not d.is_empty() and not seen.has(d):
				seen[d] = true
				_audio_drivers.append(d)
	for d in AudioServer.get_output_device_list():
		if d == "Default" or d.is_empty() or seen.has(d):
			continue
		seen[d] = true
		_audio_drivers.append(d)


func _audio_device_label() -> String:
	return "시스템 기본 장치" if GameState.audio_device.is_empty() else GameState.audio_device


func _resolution_label() -> String:
	var res: Vector2i = GameState.RESOLUTIONS[clampi(GameState.resolution_index, 0, GameState.RESOLUTIONS.size() - 1)]
	return "%d x %d" % [res.x, res.y]


func _update_desc(idx: int) -> void:
	if _rebinding:
		var chosen := PackedStringArray()
		for c in _rebind_keys:
			chosen.append("[%s]" % GameState.key_short_name(c))
		var cur_txt := " ".join(chosen) if not chosen.is_empty() else "없음"
		_desc.text = "%d번 레인 키를 누르세요!  (지정됨: %s  /  [ESC] 취소)" % [_rebind_keys.size() + 1, cur_txt]
		return
	if idx >= 0 and idx < DESCRIPTIONS.size():
		_desc.text = DESCRIPTIONS[idx]


func _key_preset_label() -> String:
	if GameState.key_preset == GameState.KEY_PRESET_CUSTOM:
		return "직접 (%s)" % GameState.active_4k_display()
	return GameState.KEY_PRESET_NAMES[GameState.key_preset]


func _fps_label() -> String:
	return "무제한" if GameState.max_fps == 0 else "%d FPS" % GameState.max_fps


func _refresh() -> void:
	var sel := _list.get_selected_items()
	var idx := sel[0] if not sel.is_empty() else 0
	_list.clear()
	_list.add_item("오디오 출력 방식   ◀ %s ▶" % GameState.AUDIO_MODES[GameState.audio_output_mode])
	_list.add_item("오디오 출력 장치   ◀ %s ▶" % _audio_device_label())
	_list.add_item("오디오 버퍼 크기   ◀ %d samples ▶" % GameState.dsp_buffer_size)
	_list.add_item("폴링 레이트 (Hz)   ◀ %d Hz ▶" % GameState.polling_rate_hz)
	_list.add_item("해상도   ◀ %s ▶" % _resolution_label())
	_list.add_item("화면 모드   ◀ %s ▶" % GameState.WINDOW_MODES[GameState.window_mode])
	_list.add_item("최대 주사율 (FPS)   ◀ %s ▶" % _fps_label())
	_list.add_item("오디오 싱크 보정   ◀ %+d ms ▶  [Z 측정]" % roundi(GameState.audio_offset_ms))
	_list.add_item("플레이테스트 자동 설정   [Z 시작]")
	_list.add_item("시각 판정 오프셋   ◀ %+d ms ▶" % roundi(GameState.visual_offset_ms))
	_list.add_item("노트 배속 (SPEED)   ◀ %.1f ▶" % GameState.display_speed())
	_list.add_item("4K 키 배치   ◀ %s ▶  [Z 직접 지정]" % _key_preset_label())
	_list.add_item("노트 모양   ◀ %s ▶" % GameState.NOTE_SHAPES[GameState.note_shape])
	_list.add_item("키빔 표시   ◀ %s ▶" % ("ON" if GameState.key_beam else "OFF"))
	_list.add_item("배경 어둡기 (BGA DIM)   ◀ %d%% ▶" % roundi(GameState.bga_dim * 100.0))
	_list.add_item("레인 커버 (SUDDEN+)   ◀ %d%% ▶" % roundi(GameState.lane_cover * 100.0))
	_list.add_item("판정선 높이   ◀ %+d px ▶" % roundi(GameState.judge_line_offset))
	_list.add_item("콤보 표시 위치   ◀ %+d px ▶" % roundi(GameState.combo_y_offset))
	_list.add_item("판정 표시 위치   ◀ %+d px ▶" % roundi(GameState.judge_y_offset))
	_list.add_item("인디케이터 위치   ◀ %+d px ▶" % roundi(GameState.indicator_y_offset))
	_list.add_item("바형 판정 인디케이터   ◀ %s ▶" % ("ON" if GameState.show_hit_error else "OFF"))
	_list.add_item("전체 음량   ◀ %d%% ▶" % roundi(GameState.volume * 100.0))
	_list.add_item("타격음 볼륨   ◀ %d%% ▶" % roundi(GameState.keysound_volume * 100.0))
	_list.add_item("화면 효과   ◀ %s ▶" % GameState.POST_FX_MODES[GameState.post_fx_mode])
	_list.add_item("시청자 후원 설정   [Z 열기]")
	_list.add_item("AUTO 모드 (자동 연주)   ◀ %s ▶" % ("ON" if GameState.auto_play else "OFF"))
	_list.add_item("닫기")
	idx = clampi(idx, 0, _list.item_count - 1)
	_list.select(idx)
	_list.ensure_current_is_visible()
	_update_desc(idx)
	var is_circle := GameState.note_shape == 1 or GameState.equipped_note_skin == "note_circle_prism"
	_preview_info.text = "SPD %.1f | %s | %s | %s | %dHz | KS %d%%" % [
		GameState.display_speed(),
		"CIRCLE" if is_circle else "BAR",
		_resolution_label().replace(" ", ""),
		_fps_label(),
		GameState.polling_rate_hz,
		roundi(GameState.keysound_volume * 100.0),
	]


func _handle_rebind_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	if code == KEY_ESCAPE:
		_rebinding = false
		_rebind_keys.clear()
		Game.play_sfx("cancel", -3.0)
		_refresh()
		return
	if code == KEY_NONE or code == KEY_UNKNOWN:
		return
	if code in _rebind_keys:
		Game.play_sfx("cancel", -4.0)
		_desc.text = "[%s] 키는 이미 지정됐어요! 다른 키를 눌러 주세요. ([ESC] 취소)" % GameState.key_short_name(code)
		return
	_rebind_keys.append(code)
	Game.play_sfx("cursor", -3.0)
	if _rebind_keys.size() >= 4:
		_rebinding = false
		GameState.set_custom_4k_keys(_rebind_keys)
		GameState.save_settings()
		_rebind_keys.clear()
		Game.play_sfx("confirm", -2.0)
		_refresh()
		_desc.text = "4K 키 배치가 [%s]로 저장됐어요!" % GameState.active_4k_display()
	else:
		_update_desc(ROW_KEY_BIND)


func _open_modal(scene: PackedScene) -> void:
	_busy = true
	var c := scene.instantiate()
	add_child(c)
	if c is CanvasLayer:
		Ui.push_layer(c)
	await c.closed
	c.queue_free()
	_busy = false
	_refresh()
	_list.grab_focus()


func _input(event: InputEvent) -> void:
	if _busy:
		return
	if _rebinding:
		_handle_rebind_input(event)
		return
	var sel := _list.get_selected_items()
	if sel.is_empty():
		return
	var i: int = sel[0]
	if event.is_echo() and (i == ROW_SPEED or not (event.is_action("move_left") or event.is_action("move_right"))):
		return
	if event.is_action_pressed("move_left") or event.is_action_pressed("move_right") or (i == ROW_AUTO_PLAY and event.is_action_pressed("interact")):
		var dir := 1 if event.is_action_pressed("move_right") else -1
		var changed := true
		match i:
			ROW_AUDIO_MODE:
				GameState.audio_output_mode = posmod(GameState.audio_output_mode + dir, GameState.AUDIO_MODES.size())
				_reload_audio_drivers()
			ROW_AUDIO_DEVICE:
				if not _audio_drivers.is_empty():
					var di := _audio_drivers.find(GameState.audio_device)
					di = posmod((di if di >= 0 else 0) + dir, _audio_drivers.size())
					GameState.audio_device = _audio_drivers[di]
			ROW_DSP_BUFFER:
				var bi := GameState.DSP_BUFFERS.find(GameState.dsp_buffer_size)
				bi = clampi((bi if bi >= 0 else 3) + dir, 0, GameState.DSP_BUFFERS.size() - 1)
				GameState.dsp_buffer_size = GameState.DSP_BUFFERS[bi]
			ROW_POLLING:
				var pi := GameState.POLLING_RATES.find(GameState.polling_rate_hz)
				pi = clampi((pi if pi >= 0 else 3) + dir, 0, GameState.POLLING_RATES.size() - 1)
				GameState.polling_rate_hz = GameState.POLLING_RATES[pi]
			ROW_RESOLUTION:
				GameState.resolution_index = posmod(GameState.resolution_index + dir, GameState.RESOLUTIONS.size())
			ROW_WINDOW_MODE:
				GameState.window_mode = posmod(GameState.window_mode + dir, GameState.WINDOW_MODES.size())
			ROW_FPS:
				var fi := GameState.FPS_LIMITS.find(GameState.max_fps)
				fi = posmod((fi if fi >= 0 else 4) + dir, GameState.FPS_LIMITS.size())
				GameState.max_fps = GameState.FPS_LIMITS[fi]
			ROW_CALIBRATE:
				var offset_step := 10.0 if Input.is_key_pressed(KEY_SHIFT) else 1.0
				GameState.audio_offset_ms = clampf(GameState.audio_offset_ms + dir * offset_step, -250.0, 250.0)
			ROW_VISUAL_OFFSET:
				var vis_step := 10.0 if Input.is_key_pressed(KEY_SHIFT) else 1.0
				GameState.visual_offset_ms = clampf(GameState.visual_offset_ms + dir * vis_step, -100.0, 100.0)
			ROW_SPEED:
				GameState.step_scroll_speed(dir)
			ROW_KEY_BIND:
				GameState.key_preset = posmod(GameState.key_preset + dir, GameState.KEY_PRESET_NAMES.size())
			ROW_NOTE_SHAPE:
				GameState.note_shape = posmod(GameState.note_shape + dir, GameState.NOTE_SHAPES.size())
			ROW_KEY_BEAM:
				GameState.key_beam = not GameState.key_beam
			ROW_AUTO_PLAY:
				GameState.auto_play = not GameState.auto_play
			ROW_BGA_DIM:
				GameState.bga_dim = clampf(GameState.bga_dim + dir * 0.05, 0.0, 0.95)
			ROW_LANE_COVER:
				GameState.lane_cover = clampf(GameState.lane_cover + dir * 0.05, 0.0, 0.50)
			ROW_JUDGE_LINE:
				GameState.judge_line_offset = clampf(GameState.judge_line_offset + dir * 10.0, -60.0, 40.0)
			ROW_COMBO_Y:
				GameState.combo_y_offset = clampf(GameState.combo_y_offset + dir * 10.0, -120.0, 200.0)
			ROW_JUDGE_Y:
				GameState.judge_y_offset = clampf(GameState.judge_y_offset + dir * 10.0, -200.0, 140.0)
			ROW_INDICATOR_Y:
				GameState.indicator_y_offset = clampf(GameState.indicator_y_offset + dir * 10.0, -160.0, 400.0)
			ROW_HIT_ERROR:
				GameState.show_hit_error = not GameState.show_hit_error
			ROW_VOLUME:
				GameState.volume = clampf(GameState.volume + dir * 0.05, 0.0, 1.0)
			ROW_KEYSOUND:
				GameState.keysound_volume = clampf(GameState.keysound_volume + dir * 0.05, 0.0, 1.0)
			ROW_POST_FX:
				GameState.post_fx_mode = posmod(GameState.post_fx_mode + dir, GameState.POST_FX_MODES.size())
			_:
				changed = false
		if changed:
			Game.play_sfx("cursor", -4.0)
			GameState.save_settings()
			_refresh()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		match i:
			ROW_KEY_BIND:
				Game.play_sfx("confirm", -3.0)
				_rebinding = true
				_rebind_keys = PackedInt32Array()
				_update_desc(ROW_KEY_BIND)
			ROW_CALIBRATE:
				Game.play_sfx("confirm", -3.0)
				_open_modal(CALIBRATION)
			ROW_PLAYTEST:
				Game.play_sfx("confirm", -3.0)
				_open_modal(PLAYTEST)
			ROW_AUDIENCE:
				Game.play_sfx("confirm", -3.0)
				_open_modal(preload("res://scenes/audience/audience.tscn"))
			ROW_NOTE_SHAPE:
				Game.play_sfx("cursor", -4.0)
				GameState.note_shape = posmod(GameState.note_shape + 1, GameState.NOTE_SHAPES.size())
				GameState.save_settings()
				_refresh()
			ROW_KEY_BEAM:
				Game.play_sfx("cursor", -4.0)
				GameState.key_beam = not GameState.key_beam
				GameState.save_settings()
				_refresh()
			ROW_HIT_ERROR:
				Game.play_sfx("cursor", -4.0)
				GameState.show_hit_error = not GameState.show_hit_error
				GameState.save_settings()
				_refresh()
			ROW_POST_FX:
				Game.play_sfx("cursor", -4.0)
				GameState.post_fx_mode = posmod(GameState.post_fx_mode + 1, GameState.POST_FX_MODES.size())
				GameState.save_settings()
				_refresh()
			ROW_CLOSE:
				Game.play_sfx("cancel", -3.0)
				closed.emit()
	elif event.is_action_pressed("cancel"):
		get_viewport().set_input_as_handled()
		Game.play_sfx("cancel", -3.0)
		closed.emit()
