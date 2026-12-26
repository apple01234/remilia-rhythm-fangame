extends CanvasLayer
## Live2D 리듬 라이브 콘서트 미니게임.
## Center-stage Live2DActor driven by BPM beat sway & lip-sync, animated spotlights,
## audience glowsticks, and a compact 4-key cheering rhythm bar along the bottom.

signal closed

const A = preload("res://scenes/ui/arcade_theme.gd")
const REGISTRY = preload("res://data/live2d_registry.gd")
const ACTOR_SCENE = preload("res://scenes/live2d/live2d_actor.tscn")

const TRACK_LIST := [
	{"id": "title", "name": "SHOW TO THE REMILIA", "bpm": 132.0, "length_hint": 32.0, "accent": Color("#ff5b7e")},
	{"id": "town", "name": "사돌 마을의 오후", "bpm": 116.0, "length_hint": 32.0, "accent": Color("#ffcf76")},
	{"id": "market", "name": "네온 시장의 비트", "bpm": 128.0, "length_hint": 32.0, "accent": Color("#61e5bd")},
	{"id": "snow", "name": "백금 설원의 선율", "bpm": 120.0, "length_hint": 32.0, "accent": Color("#8ce0ff")},
	{"id": "tower", "name": "홍마탑의 맥동", "bpm": 138.0, "length_hint": 32.0, "accent": Color("#c878ff")},
	{"id": "castle", "name": "스칼렛 성의 전야", "bpm": 144.0, "length_hint": 32.0, "accent": Color("#ff4766")},
	{"id": "showtime", "name": "Showtime!", "bpm": 150.0, "length_hint": 36.0, "accent": Color("#ffcf44")},
]

const PERFECT_WIN := 0.085
const GREAT_WIN := 0.165
const MISS_WIN := 0.220
const LEAD_TIME := 1.45
const SHOW_DURATION := 34.0
const MILESTONES := [15, 30, 50]

var _char_id := "remilia"
var _track_id := "title"
var _track_info: Dictionary = {}
var _bpm := 132.0
var _accent := Color("#ff5b7e")
var _duration := SHOW_DURATION

var _stage_canvas: Control = null
var _actor_mount: Node2D = null
var _actor: Node2D = null
var _audio: AudioStreamPlayer = null

var _hud_top: Label = null
var _hud_score: Label = null
var _hud_combo: Label = null
var _hud_judge: Label = null
var _hud_fever_label: Label = null
var _hud_speech: Label = null
var _speech_timer := 0.0
var _judge_timer := 0.0
var _result_panel: PanelContainer = null
var _result_text: Label = null
var _result_btn: Button = null
var _finish_btn: Button = null

var _key_codes: PackedInt32Array = PackedInt32Array([KEY_D, KEY_F, KEY_J, KEY_K])
var _key_names: PackedStringArray = PackedStringArray(["D", "F", "J", "K"])
var _lane_flash := [0.0, 0.0, 0.0, 0.0]

var _notes: Array = [] # {"time": float, "lane": int, "hit": bool, "missed": bool}
var _song_time := 0.0
var _running := false
var _finished := false
var _rewards_applied := false
var _beat_idx := -1
var _beat_pulse := 0.0
var _fever := 0.0
var _fever_active := false
var _fever_timer := 0.0
var _burst_flash := 0.0
var _score := 0
var _combo := 0
var _max_combo := 0
var _perfects := 0
var _greats := 0
var _misses := 0
var _hit_milestones: Array = []
var _rng := RandomNumberGenerator.new()


func setup(char_id := "remilia", track_id := "title") -> void:
	_char_id = char_id if not char_id.is_empty() else "remilia"
	_track_id = track_id if not track_id.is_empty() else "title"
	_track_info = _find_track(_track_id)
	_bpm = float(_track_info.get("bpm", 132.0))
	_accent = _track_info.get("accent", Color("#ff5b7e"))
	_duration = float(_track_info.get("length_hint", SHOW_DURATION))
	if is_node_ready():
		_init_show()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	if _track_info.is_empty():
		_track_info = _find_track(_track_id)
		_bpm = float(_track_info.get("bpm", 132.0))
		_accent = _track_info.get("accent", Color("#ff5b7e"))
		_duration = float(_track_info.get("length_hint", SHOW_DURATION))
	_sync_key_bindings()
	_build_ui()
	_init_show()


func _exit_tree() -> void:
	_running = false
	if _audio != null and is_instance_valid(_audio):
		_audio.stop()
		_audio.queue_free()
	_audio = null
	if _actor != null and is_instance_valid(_actor):
		_actor.queue_free()
	_actor = null


func _sync_key_bindings() -> void:
	if GameState != null and GameState.has_method("active_4k_keys"):
		_key_codes = GameState.active_4k_keys()
		_key_names = GameState.active_4k_key_names()


func _find_track(track_id: String) -> Dictionary:
	for t in TRACK_LIST:
		if String(t["id"]) == track_id:
			return t
	return TRACK_LIST[0]


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#0c0716")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_stage_canvas = Control.new()
	_stage_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_canvas.draw.connect(_draw_stage_back)
	add_child(_stage_canvas)

	_actor_mount = Node2D.new()
	_actor_mount.position = Vector2(640, 560)
	add_child(_actor_mount)

	var front_canvas := Control.new()
	front_canvas.name = "FrontCanvas"
	front_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	front_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	front_canvas.draw.connect(_draw_stage_front)
	add_child(front_canvas)

	# Top bar
	var top_bar := PanelContainer.new()
	top_bar.position = Vector2(24, 16)
	top_bar.size = Vector2(1232, 54)
	top_bar.add_theme_stylebox_override("panel", A.make_pixel_box(Color(0.10, 0.06, 0.16, 0.88), _accent, 2))
	add_child(top_bar)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	top_bar.add_child(h)
	_hud_top = Ui.label("", 20, A.GOLD)
	_hud_top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(_hud_top)
	_hud_score = Ui.label("SCORE 0", 20, A.INK)
	h.add_child(_hud_score)
	_finish_btn = Button.new()
	_finish_btn.text = "공연 종료 / 결과"
	_finish_btn.custom_minimum_size = Vector2(150, 32)
	_finish_btn.add_theme_font_size_override("font_size", 15)
	_finish_btn.add_theme_stylebox_override("normal", A.make_stamp(A.SURFACE_ALT))
	_finish_btn.add_theme_stylebox_override("hover", A.make_stamp(A.CRIMSON))
	_finish_btn.add_theme_stylebox_override("focus", A.make_stamp(A.CRIMSON))
	_finish_btn.pressed.connect(_finish_show)
	h.add_child(_finish_btn)

	# Combo & Fever side readouts
	_hud_combo = A.text(self, "", Rect2(44, 160, 260, 74), 52, A.GOLD, HORIZONTAL_ALIGNMENT_LEFT)
	_hud_combo.add_theme_constant_override("outline_size", 6)
	_hud_combo.add_theme_color_override("font_outline_color", A.BG_SHADOW)
	_hud_fever_label = A.text(self, "FEVER  0%", Rect2(44, 240, 280, 34), 19, A.MINT, HORIZONTAL_ALIGNMENT_LEFT)
	_hud_judge = A.text(self, "", Rect2(440, 444, 400, 46), 34, A.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_hud_judge.add_theme_constant_override("outline_size", 8)
	_hud_judge.add_theme_color_override("font_outline_color", A.BG_SHADOW)

	# Speech bubble on milestone / cheer
	_hud_speech = A.text(self, "", Rect2(790, 128, 430, 56), 17, A.INK, HORIZONTAL_ALIGNMENT_CENTER)
	_hud_speech.add_theme_stylebox_override("normal", A.make_pixel_box(Color(0.12, 0.08, 0.19, 0.90), A.GOLD, 2))
	_hud_speech.visible = false

	# Result Panel (hidden until finished)
	_result_panel = PanelContainer.new()
	_result_panel.position = Vector2(360, 150)
	_result_panel.size = Vector2(560, 410)
	_result_panel.add_theme_stylebox_override("panel", A.make_pixel_box(Color(0.09, 0.06, 0.15, 0.96), A.GOLD, 3))
	_result_panel.visible = false
	add_child(_result_panel)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 14)
	_result_panel.add_child(rv)
	var rtitle := Ui.label("★ LIVE SHOW RESULT ★", 28, A.GOLD)
	rtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rv.add_child(rtitle)
	_result_text = Ui.label("", 20, A.INK)
	_result_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_result_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rv.add_child(_result_text)
	_result_btn = Button.new()
	_result_btn.text = "돌아가기  [Z / X]"
	_result_btn.custom_minimum_size = Vector2(0, 46)
	_result_btn.add_theme_font_size_override("font_size", 19)
	_result_btn.add_theme_stylebox_override("normal", A.make_stamp(A.CRIMSON))
	_result_btn.add_theme_stylebox_override("hover", A.make_stamp(A.RED))
	_result_btn.add_theme_stylebox_override("focus", A.make_stamp(A.RED))
	_result_btn.pressed.connect(_close_show)
	rv.add_child(_result_btn)


func _init_show() -> void:
	_song_time = 0.0
	_running = true
	_finished = false
	_rewards_applied = false
	_beat_idx = -1
	_beat_pulse = 0.0
	_fever = 0.0
	_fever_active = false
	_fever_timer = 0.0
	_burst_flash = 0.0
	_score = 0
	_combo = 0
	_max_combo = 0
	_perfects = 0
	_greats = 0
	_misses = 0
	_hit_milestones.clear()
	_speech_timer = 0.0
	_judge_timer = 0.0
	if _result_panel:
		_result_panel.visible = false
	if _finish_btn:
		_finish_btn.visible = true

	# Mount Live2DActor
	if _actor != null and is_instance_valid(_actor):
		_actor.queue_free()
		_actor = null
	_actor = ACTOR_SCENE.instantiate() as Node2D
	_actor_mount.add_child(_actor)
	_actor.call("setup_character", _char_id, "", 490.0, -1)
	_actor.call("set_expression", "cheer")
	_actor.call("play_motion", "greet", false)

	var info: Dictionary = _actor.call("get_model_info")
	var actor_name := String(info.get("name", _char_id))
	if _hud_top:
		_hud_top.text = "LIVE ♪  %s  —  %s  (%d BPM)" % [actor_name, String(_track_info.get("name", _track_id)), roundi(_bpm)]

	# Generate musical beat-synced cheering cues
	_build_notes()
	_show_speech("자, 모두 응원봉 들어! 라이브 스타트~!", 2.4)

	# Play selected music track
	if _audio != null and is_instance_valid(_audio):
		_audio.stop()
		_audio.queue_free()
		_audio = null
	var music_path := "res://music/%s.ogg" % _track_id
	if ResourceLoader.exists(music_path):
		var stream := load(music_path) as AudioStream
		if stream != null:
			_audio = AudioStreamPlayer.new()
			_audio.stream = stream
			_audio.bus = "Master"
			add_child(_audio)
			_audio.play()


func _build_notes() -> void:
	_notes.clear()
	var beat_sec := 60.0 / maxf(60.0, _bpm)
	var t := 1.6
	var idx := 0
	var pattern := [0, 1, 2, 3, 2, 1, 0, 3, 1, 2, 0, 2, 3, 1]
	while t < _duration - 1.2:
		var lane := int(pattern[idx % pattern.size()])
		_notes.append({"time": t, "lane": lane, "hit": false, "missed": false})
		# Add an energetic off-beat double on higher phrases
		if idx % 8 == 3 or idx % 8 == 7:
			var lane2 := (lane + 2) % 4
			_notes.append({"time": t + beat_sec * 0.5, "lane": lane2, "hit": false, "missed": false})
		t += beat_sec
		idx += 1


func _show_speech(msg: String, dur := 1.9) -> void:
	if _hud_speech == null:
		return
	_hud_speech.text = msg
	_hud_speech.visible = true
	_speech_timer = dur
	if _actor != null and is_instance_valid(_actor):
		_actor.call("set_speaking", true)


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	for i in 4:
		_lane_flash[i] = maxf(0.0, float(_lane_flash[i]) - dt * 4.5)
	_beat_pulse = maxf(0.0, _beat_pulse - dt * 3.4)
	_burst_flash = maxf(0.0, _burst_flash - dt * 2.2)

	if _speech_timer > 0.0:
		_speech_timer -= dt
		if _speech_timer <= 0.0:
			_hud_speech.visible = false
			if _actor != null and is_instance_valid(_actor):
				_actor.call("set_speaking", false)

	if _judge_timer > 0.0:
		_judge_timer -= dt
		if _judge_timer <= 0.0:
			_hud_judge.text = ""

	if _running and not _finished:
		if _audio != null and is_instance_valid(_audio) and _audio.playing:
			_song_time = maxf(_song_time + dt, _audio.get_playback_position())
		else:
			_song_time += dt

		# BPM beat sync
		var beat_sec := 60.0 / maxf(60.0, _bpm)
		var cur_beat := int(floor(_song_time / beat_sec))
		if cur_beat > _beat_idx:
			_beat_idx = cur_beat
			var strength := 1.15 if _fever_active else (0.9 if cur_beat % 4 == 0 else 0.65)
			_beat_pulse = 1.0
			if _actor != null and is_instance_valid(_actor):
				_actor.call("pulse_beat", strength, cur_beat)

		# Energetic vocal lip-sync envelope
		if _actor != null and is_instance_valid(_actor):
			var phase := (_song_time / beat_sec) * PI * 2.0
			var mouth := clampf(0.18 + 0.52 * absf(sin(phase)) * (0.7 + 0.3 * sin(_song_time * 3.1)), 0.0, 0.95)
			_actor.call("set_lip_sync", mouth)

		# Fever decay while active
		if _fever_active:
			_fever_timer -= dt
			_fever = clampf((_fever_timer / 6.0) * 100.0, 0.0, 100.0)
			if _fever_timer <= 0.0:
				_fever_active = false
				_fever = 0.0

		# Auto-miss passed notes
		for n in _notes:
			if not n["hit"] and not n["missed"] and (_song_time - float(n["time"])) > MISS_WIN:
				n["missed"] = true
				_register_miss()

		if _song_time >= _duration:
			_finish_show()

	# Refresh readouts
	if _hud_score:
		_hud_score.text = "SCORE %d" % _score
	if _hud_combo:
		_hud_combo.text = "%d COMBO" % _combo if _combo >= 2 else ""
	if _hud_fever_label:
		_hud_fever_label.text = ("★ FEVER ON! ★" if _fever_active else "FEVER  %d%%" % roundi(_fever))
		_hud_fever_label.add_theme_color_override("font_color", A.GOLD if _fever_active else A.MINT)

	if _stage_canvas:
		_stage_canvas.queue_redraw()
	var front := get_node_or_null("FrontCanvas")
	if front != null:
		front.queue_redraw()


func _input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if _finished:
		if event.is_action_pressed("cancel") or event.is_action_pressed("interact"):
			get_viewport().set_input_as_handled()
			_close_show()
		return
	if event.is_action_pressed("cancel") or (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		_finish_show()
		return
	if event is InputEventKey and event.pressed:
		for lane in 4:
			if event.keycode == _key_codes[lane]:
				get_viewport().set_input_as_handled()
				_press_lane(lane)
				return


func _press_lane(lane: int) -> void:
	_lane_flash[lane] = 1.0
	var best_idx := -1
	var best_diff := 999.0
	for i in _notes.size():
		var n: Dictionary = _notes[i]
		if n["hit"] or n["missed"] or int(n["lane"]) != lane:
			continue
		var diff := absf(float(n["time"]) - _song_time)
		if diff <= MISS_WIN and diff < best_diff:
			best_diff = diff
			best_idx = i
	if best_idx < 0:
		return
	var note: Dictionary = _notes[best_idx]
	note["hit"] = true
	if best_diff <= PERFECT_WIN:
		_perfects += 1
		_register_hit("PERFECT", 300, A.GOLD, 9.0)
	elif best_diff <= GREAT_WIN:
		_greats += 1
		_register_hit("GREAT", 180, A.MINT, 5.5)
	else:
		_misses += 1
		_register_miss()


func _register_hit(label_text: String, pts: int, col: Color, fever_gain: float) -> void:
	_combo += 1
	_max_combo = maxi(_max_combo, _combo)
	var mult := 2 if _fever_active else 1
	_score += pts * mult + _combo * 5
	if not _fever_active:
		_fever = minf(100.0, _fever + fever_gain)
		if _fever >= 100.0:
			_trigger_fever("FEVER TIME! 조명 풀 버스트~!")
	_show_judge(label_text, col)
	if _actor != null and is_instance_valid(_actor):
		_actor.call("react_hit", false)
	if Game != null and Game.has_method("play_sfx"):
		Game.play_sfx("hit_perfect" if label_text == "PERFECT" else "hit_great", -7.0)
	if _combo in MILESTONES and not _combo in _hit_milestones:
		_hit_milestones.append(_combo)
		_burst_flash = 1.0
		if _actor != null and is_instance_valid(_actor):
			_actor.call("set_expression", "cheer")
			_actor.call("play_motion", "cheer", false)
		_show_speech("%d 콤보 돌파! 최고야, 계속 가자~!" % _combo, 2.2)
		if Game != null and Game.has_method("play_sfx"):
			Game.play_sfx("rush_up", -4.0)


func _register_miss() -> void:
	_combo = 0
	_misses += 1
	_show_judge("MISS", Color("#a99bb8"))
	if _actor != null and is_instance_valid(_actor):
		_actor.call("react_hit", true)


func _trigger_fever(line: String) -> void:
	_fever_active = true
	_fever_timer = 6.0
	_burst_flash = 1.0
	if _actor != null and is_instance_valid(_actor):
		_actor.call("set_expression", "cheer")
		_actor.call("play_motion", "cheer", false)
	_show_speech(line, 2.3)


func _show_judge(txt: String, col: Color) -> void:
	if _hud_judge == null:
		return
	_hud_judge.text = txt
	_hud_judge.add_theme_color_override("font_color", col)
	_judge_timer = 0.55


func _finish_show() -> void:
	if _finished:
		return
	_running = false
	_finished = true
	if _audio != null and is_instance_valid(_audio):
		_audio.stop()
	if _finish_btn:
		_finish_btn.visible = false
	if _actor != null and is_instance_valid(_actor):
		_actor.call("set_lip_sync", 0.0)
		_actor.call("set_expression", "smile")
		_actor.call("play_motion", "cheer", false)

	var bond_xp := clampi(20 + _perfects * 3 + _greats * 2 + _max_combo, 20, 180)
	var reward_pts := clampi(30 + _score / 120, 30, 300)
	var bond_res := {"level": 1, "xp": 0, "next_xp": 100, "leveled_up": false}
	if not _rewards_applied and GameState != null:
		_rewards_applied = true
		GameState.points += reward_pts
		if GameState.has_method("add_bond_xp"):
			bond_res = GameState.add_bond_xp(_char_id, bond_xp)
		if Game != null and Game.has_method("play_sfx"):
			Game.play_sfx("battle_win", -3.0)

	var lv_note := "\n★ 교감도 LEVEL UP! Lv.%d ★" % int(bond_res["level"]) if bool(bond_res.get("leveled_up", false)) else ""
	var total_hit := _perfects + _greats
	_result_text.text = (
		"최종 스코어: %d\n최대 콤보: %d   (성공 %d / 미스 %d)\n"
		+ "PERFECT %d   GREAT %d\n\n"
		+ "보상: +%d P   |   교감도 XP +%d\n"
		+ "현재 교감도: Lv.%d  (%d / %d)%s"
	) % [
		_score, _max_combo, total_hit, _misses,
		_perfects, _greats,
		reward_pts, bond_xp,
		int(bond_res["level"]), int(bond_res["xp"]), int(bond_res["next_xp"]), lv_note
	]
	_result_panel.visible = true
	_result_btn.grab_focus()


func _close_show() -> void:
	if _audio != null and is_instance_valid(_audio):
		_audio.stop()
	closed.emit()


func _draw_stage_back() -> void:
	var c := _stage_canvas
	if c == null:
		return
	var w := 1280.0
	var h := 720.0
	var beat := _beat_pulse
	var glow_col := A.GOLD if _fever_active else _accent

	# Concert backdrop bands
	c.draw_rect(Rect2(0, 0, w, h), Color("#0d0818"))
	c.draw_rect(Rect2(0, 0, w, 420), Color("#170d28").lerp(glow_col.darkened(0.75), 0.25 + beat * 0.18))
	c.draw_rect(Rect2(0, 420, w, 300), Color("#140b20"))

	# Sweeping concert spotlights
	for i in 4:
		var anchor_x := 160.0 + i * 320.0
		var sway := sin(_song_time * (1.2 + i * 0.25) + i * 1.7) * 200.0
		var col := glow_col if i % 2 == 0 else Color("#61e5bd")
		var alpha := (0.14 if not _fever_active else 0.24) + beat * 0.08 + _burst_flash * 0.15
		var poly := PackedVector2Array([
			Vector2(anchor_x - 24, 0),
			Vector2(anchor_x + 24, 0),
			Vector2(640 + sway + 140, 580),
			Vector2(640 + sway - 140, 580),
		])
		c.draw_colored_polygon(poly, Color(col, alpha))

	# LED Equalizer bars on the rear stage wall
	for bi in 24:
		var bx := 68.0 + bi * 48.0
		var amp := 0.22 + 0.78 * absf(sin(_song_time * 4.5 + bi * 0.55)) * (0.65 + beat * 0.55)
		var bh := clampf(amp * 140.0, 12.0, 155.0)
		var bcol := _accent.lerp(A.GOLD, float(bi) / 23.0)
		c.draw_rect(Rect2(bx, 412 - bh, 28, bh), Color(bcol, 0.28 + (0.18 if _fever_active else 0.0)))

	# Stage floor circle
	var ring_r := 215.0 + beat * 16.0
	c.draw_circle(Vector2(640, 540), ring_r, Color(glow_col, 0.09 + _burst_flash * 0.15))
	c.draw_arc(Vector2(640, 540), ring_r, 0.0, TAU, 48, Color(glow_col, 0.45), 3.0)

	# Burst flash overlay
	if _burst_flash > 0.01:
		c.draw_rect(Rect2(0, 0, w, h), Color(A.GOLD, _burst_flash * 0.14))


func _draw_stage_front() -> void:
	var c := get_node_or_null("FrontCanvas") as Control
	if c == null:
		return
	var glow_col := A.GOLD if _fever_active else _accent

	# Audience glowsticks along left/right foreground flanks
	for side in 2:
		for gi in 9:
			var gx := (32.0 + gi * 36.0) if side == 0 else (960.0 + gi * 36.0)
			var wave := sin(_song_time * (6.2 if _fever_active else 4.2) + gi * 0.7 + side * 2.0) * 18.0
			var gy := 598.0 + absf(sin(_song_time * 5.0 + gi)) * -10.0
			var gcol := _accent if (gi + side) % 2 == 0 else Color("#61e5bd")
			if _fever_active:
				gcol = A.GOLD.lerp(gcol, 0.35)
			c.draw_line(Vector2(gx, 668), Vector2(gx + wave, gy), Color(gcol, 0.82), 6.0)
			c.draw_circle(Vector2(gx + wave, gy), 5.0, Color(Color.WHITE, 0.85))

	# Compact 4-key cheering rhythm bar
	var bar_x := 360.0
	var bar_y := 520.0
	var bar_w := 560.0
	var lane_h := 34.0
	var hit_x := bar_x + 92.0
	var total_h := lane_h * 4.0 + 18.0

	c.draw_rect(Rect2(bar_x - 6, bar_y - 6, bar_w + 12, total_h + 12), Color(0.06, 0.03, 0.10, 0.90))
	c.draw_rect(Rect2(bar_x - 6, bar_y - 6, bar_w + 12, total_h + 12), glow_col, false, 2.0)

	# Fever progress strip along top of bar
	var f_ratio := clampf(_fever / 100.0, 0.0, 1.0)
	c.draw_rect(Rect2(bar_x, bar_y, bar_w, 8), Color(0.18, 0.12, 0.28))
	c.draw_rect(Rect2(bar_x, bar_y, bar_w * f_ratio, 8), A.GOLD if _fever_active else A.MINT)

	var lane_top := bar_y + 14.0
	var lane_cols := [Color("#ff6370"), Color("#ffcf76"), Color("#61e5bd"), Color("#78c2ff")]
	for i in 4:
		var ly := lane_top + i * lane_h
		var lcol: Color = lane_cols[i]
		c.draw_rect(Rect2(bar_x, ly + 2, bar_w, lane_h - 4), Color(0.14, 0.10, 0.22, 0.85))
		var flash := float(_lane_flash[i])
		if flash > 0.01:
			c.draw_rect(Rect2(bar_x, ly + 2, bar_w, lane_h - 4), Color(lcol, flash * 0.35))
		# Key label badge
		var krect := Rect2(bar_x + 8, ly + 4, 52, lane_h - 8)
		c.draw_rect(krect, lcol if flash > 0.2 else Color(0.24, 0.18, 0.34))
		c.draw_string(ThemeDB.fallback_font, Vector2(krect.position.x + 19, krect.position.y + 19), String(_key_names[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
		# Hit zone receptor
		c.draw_rect(Rect2(hit_x - 8, ly + 4, 16, lane_h - 8), Color(lcol, 0.90), false, 2.5)

	# Hit line
	c.draw_line(Vector2(hit_x, lane_top), Vector2(hit_x, lane_top + lane_h * 4.0), Color(Color.WHITE, 0.72), 2.0)

	# Scrolling cheering beat cues
	var travel_w := (bar_x + bar_w - 22.0) - hit_x
	for n in _notes:
		if n["hit"] or n["missed"]:
			continue
		var dt := float(n["time"]) - _song_time
		if dt < -MISS_WIN or dt > LEAD_TIME:
			continue
		var ratio := dt / LEAD_TIME
		var nx := hit_x + ratio * travel_w
		var lane := int(n["lane"])
		var ny := lane_top + lane * lane_h + lane_h * 0.5
		var ncol: Color = lane_cols[lane]
		c.draw_rect(Rect2(nx - 10, ny - 10, 20, 20), ncol)
		c.draw_rect(Rect2(nx - 6, ny - 6, 12, 12), Color.WHITE)

	# Song progress bar
	var p_ratio := clampf(_song_time / maxf(1.0, _duration), 0.0, 1.0)
	c.draw_rect(Rect2(bar_x, bar_y + total_h + 12, bar_w, 6), Color(0.18, 0.12, 0.28))
	c.draw_rect(Rect2(bar_x, bar_y + total_h + 12, bar_w * p_ratio, 6), A.GOLD)
