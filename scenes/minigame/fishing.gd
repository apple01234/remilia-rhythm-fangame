extends CanvasLayer
## 탑다운 낚시 미니게임: Liquid2D 수면 + 가짜/진짜 입질 + 세로 릴 게이지 + 6종 물고기 도감.
## closed(result): {"caught": bool, "id": String, "name": String, "points": int} 또는 취소 시 {}

signal closed(result: Dictionary)

const SPECIES := [
	{"id": "carp", "name": "은빛 잉어", "points": 25, "weight": 34, "speed": 0.9, "color": Color("#b9d4ea")},
	{"id": "goldfish", "name": "황금 붕어", "points": 40, "weight": 26, "speed": 1.15, "color": Color("#ffd15c")},
	{"id": "trout", "name": "네온 송어", "points": 55, "weight": 18, "speed": 1.38, "color": Color("#54e6b8")},
	{"id": "catfish", "name": "수정 메기", "points": 75, "weight": 11, "speed": 1.62, "color": Color("#8b9dff")},
	{"id": "tuna", "name": "사돌 참치", "points": 100, "weight": 7, "speed": 1.88, "color": Color("#ff944d")},
	{"id": "scarlet_fish", "name": "전설의 스칼렛 피쉬", "points": 180, "weight": 4, "speed": 2.25, "color": Color("#ff476f")},
]

const POND_RECT := Rect2(24, 18, 490, 300)
const GAUGE_RECT := Rect2(560, 18, 130, 300)
const BAR_H := 0.30

var _state := "wait" # wait, fake, bite, reel, result
var _state_timer := 0.0
var _fakes_left := 1
var _clock := 0.0
var _target: Dictionary = {}
var _fish_pos := 0.5
var _fish_goal := 0.5
var _fish_goal_timer := 0.5
var _bar_pos := 0.5
var _bar_vel := 0.0
var _catch_prog := 0.36
var _bobber_y := 0.0
var _result: Dictionary = {}
var _last_caught := {}

var _canvas: Control
var _status: Label
var _log_lbl: Label
var _liquid: Node2D = null
var _coin_tex: Texture2D = null
var _leaf_tex: Texture2D = null


func _ready() -> void:
	Ui.push_layer(self, 24)
	_coin_tex = _first_frame(_load_tex("res://assets/third_party/pixel_asset_gen/coin.png"))
	_leaf_tex = _first_frame(_load_tex("res://assets/third_party/ninja_adventure/particle_leaf_pink.png"))

	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.05, 0.10, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var v := Ui.make_panel(self, Rect2(245, 76, 790, 568), "느긋한 물가 낚시")
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	_status = Ui.label("", 18, ArcadeTheme.GOLD)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_status)
	if _coin_tex != null:
		var icon := TextureRect.new()
		icon.texture = _coin_tex
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.custom_minimum_size = Vector2(22, 22)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		top.add_child(icon)
	_log_lbl = Ui.label("", 16, ArcadeTheme.INK_MUTED)
	_log_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	top.add_child(_log_lbl)
	v.add_child(top)

	_canvas = Control.new()
	_canvas.custom_minimum_size = Vector2(720, 336)
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_canvas.clip_contents = true
	_canvas.draw.connect(_draw_game)
	v.add_child(_canvas)

	if PluginBridge.has_liquid():
		_liquid = PluginBridge.spawn_liquid(
			_canvas, Rect2(POND_RECT.position.x, POND_RECT.position.y + 130, POND_RECT.size.x, 170),
			Color(0.32, 0.76, 1.0, 0.32), 0.035, 2.4, 0.5)

	v.add_child(Ui.hint_bar([
		["interact", "채기 / 릴 당기기 / 다시 던지기", "Z / SPACE"],
		["cancel", "그만하기", "X / ESC"],
	], 15, ArcadeTheme.INK_MUTED))
	_update_log_label()
	_start_cast()


func _load_tex(path: String) -> Texture2D:
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


func _first_frame(tex: Texture2D) -> Texture2D:
	if tex == null:
		return null
	var w := tex.get_width()
	var h := tex.get_height()
	if w > h and h > 0:
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(0, 0, h, h)
		return atlas
	return tex


func _pick_species() -> Dictionary:
	var total := 0
	for s in SPECIES:
		total += int(s["weight"])
	var roll := randi_range(1, total)
	for s in SPECIES:
		roll -= int(s["weight"])
		if roll <= 0:
			return s
	return SPECIES[0]


func _update_log_label() -> void:
	var caught_types := 0
	for s in SPECIES:
		if int(GameState.fish_log.get(s["id"], 0)) > 0:
			caught_types += 1
	_log_lbl.text = "%d P  ·  도감 %d/%d" % [GameState.points, caught_types, SPECIES.size()]


func _start_cast() -> void:
	_state = "wait"
	_fakes_left = randi_range(1, 2)
	_state_timer = randf_range(0.9, 1.8)
	_target = _pick_species()
	_bobber_y = 0.0
	_status.text = "찌를 던졌어요. 물결을 잘 보다가 쑥 들어갈 때 누르세요!"
	_status.add_theme_color_override("font_color", ArcadeTheme.INK)
	PluginBridge.splash_liquid(_liquid, 0.5, 4.0)
	_canvas.queue_redraw()


func _start_reel() -> void:
	_state = "reel"
	_fish_pos = 0.5
	_fish_goal = randf_range(0.2, 0.8)
	_fish_goal_timer = 0.45
	_bar_pos = 0.5
	_bar_vel = 0.0
	_catch_prog = 0.38
	_status.text = "걸렸다! [Z / Space / ↑]를 눌러 초록 구역 안에 물고기를 맞춰요!"
	_status.add_theme_color_override("font_color", ArcadeTheme.MINT)
	Game.play_sfx("cursor", -2.0)
	PluginBridge.splash_liquid(_liquid, 0.5, -8.0)


func _finish_catch(ok: bool) -> void:
	_state = "result"
	if ok:
		var fid: String = _target["id"]
		var fname: String = _target["name"]
		var pts: int = int(_target["points"])
		var prev_cnt := int(GameState.fish_log.get(fid, 0))
		GameState.fish_log[fid] = prev_cnt + 1
		GameState.points += pts
		_result = {"caught": true, "id": fid, "name": fname, "points": pts}
		_last_caught = _target
		var new_tag := "  [신기록 어종!]" if prev_cnt == 0 else ""
		_status.text = "월척! %s (+%d P)%s" % [fname, pts, new_tag]
		_status.add_theme_color_override("font_color", ArcadeTheme.GOLD)
		Game.play_sfx("chest", -2.0)
		Dialogue.toast("%s 획득! (+%d P)" % [fname, pts])
	else:
		_result = {"caught": false}
		_last_caught = {}
		_status.text = "아깝다! 물고기가 빠져나갔어요. [Z]로 다시 던지기"
		_status.add_theme_color_override("font_color", ArcadeTheme.RED)
		Game.play_sfx("cancel", -3.0)
	_update_log_label()
	_canvas.queue_redraw()


func _process(delta: float) -> void:
	_clock += delta
	match _state:
		"wait":
			_state_timer -= delta
			_bobber_y = sin(_clock * 3.4) * 3.5
			if _state_timer <= 0.0:
				if _fakes_left > 0:
					_fakes_left -= 1
					_state = "fake"
					_state_timer = 0.55
					_status.text = "찌가 살짝 흔들려요... 아직이에요!"
					PluginBridge.splash_liquid(_liquid, 0.5, 2.2)
				else:
					_state = "bite"
					_state_timer = 1.15
					_status.text = "입질이다! 지금 [Z / Space]!!"
					_status.add_theme_color_override("font_color", ArcadeTheme.GOLD)
					Game.play_sfx("confirm", -3.0)
					PluginBridge.splash_liquid(_liquid, 0.5, -10.0)
		"fake":
			_state_timer -= delta
			_bobber_y = 6.0 * sin(_clock * 14.0)
			if _state_timer <= 0.0:
				_state = "wait"
				_state_timer = randf_range(0.85, 1.55)
				_status.text = "다시 잠잠해졌어요. 조금만 더 기다려 보세요."
		"bite":
			_state_timer -= delta
			_bobber_y = 18.0 + sin(_clock * 28.0) * 3.0
			if _state_timer <= 0.0:
				_finish_catch(false)
		"reel":
			var spd: float = float(_target.get("speed", 1.1))
			_fish_goal_timer -= delta
			if _fish_goal_timer <= 0.0:
				_fish_goal_timer = randf_range(0.55, 1.15) / maxf(0.8, spd * 0.7)
				_fish_goal = randf_range(0.10, 0.90)
			_fish_pos = move_toward(_fish_pos, _fish_goal, delta * 0.34 * spd)
			var holding := Input.is_action_pressed("interact") or Input.is_action_pressed("move_up") or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_Z)
			_bar_vel += (1.75 if holding else -1.55) * delta
			_bar_vel = clampf(_bar_vel, -0.95, 0.95)
			_bar_pos = clampf(_bar_pos + _bar_vel * delta, BAR_H * 0.5, 1.0 - BAR_H * 0.5)
			if _bar_pos <= BAR_H * 0.5 + 0.001 or _bar_pos >= 1.0 - BAR_H * 0.5 - 0.001:
				_bar_vel = 0.0
			var inside := absf(_fish_pos - _bar_pos) <= BAR_H * 0.54
			_catch_prog += (0.34 if inside else -0.22) * delta
			if _catch_prog >= 1.0:
				_catch_prog = 1.0
				_finish_catch(true)
			elif _catch_prog <= 0.0:
				_catch_prog = 0.0
				_finish_catch(false)
	_canvas.queue_redraw()


func _input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed("cancel") or (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		Game.play_sfx("cancel", -3.0)
		closed.emit(_result)
		return
	var press_hit: bool = event.is_action_pressed("interact") or (event is InputEventKey and event.pressed and (event.keycode == KEY_SPACE or event.keycode == KEY_Z))
	if not press_hit:
		return
	get_viewport().set_input_as_handled()
	match _state:
		"wait", "fake":
			_finish_catch(false)
		"bite":
			_start_reel()
		"result":
			_start_cast()


func _draw_game() -> void:
	# 왼쪽 연못 뷰
	_canvas.draw_rect(POND_RECT, Color("#112844"))
	_canvas.draw_rect(Rect2(POND_RECT.position.x, POND_RECT.position.y, POND_RECT.size.x, 128), Color("#1f4466"))
	_canvas.draw_rect(Rect2(POND_RECT.position.x, POND_RECT.position.y + 128, POND_RECT.size.x, 172), Color("#184f78"))
	_canvas.draw_rect(POND_RECT, ArcadeTheme.BORDER, false, 2)
	# 잔물결 선
	for i in 5:
		var wy := POND_RECT.position.y + 150.0 + i * 28.0
		var wx := POND_RECT.position.x + 28.0 + fmod(_clock * 18.0 + i * 97.0, POND_RECT.size.x - 100.0)
		_canvas.draw_rect(Rect2(wx, wy, 44, 3), Color(0.68, 0.90, 1.0, 0.25))
	# 수면 벚잎 장식 (CC0 Ninja Adventure)
	if _leaf_tex != null:
		for i in 3:
			var lx := POND_RECT.position.x + 70.0 + i * 150.0 + sin(_clock + i) * 8.0
			var ly := POND_RECT.position.y + 170.0 + (i % 2) * 60.0 + cos(_clock * 0.8 + i) * 3.0
			_canvas.draw_texture_rect(_leaf_tex, Rect2(lx, ly, 16, 16), false)

	# 낚싯줄과 찌
	var rod_tip := Vector2(POND_RECT.position.x + 88, POND_RECT.position.y + 52)
	var bobber := Vector2(POND_RECT.position.x + 265, POND_RECT.position.y + 166 + _bobber_y)
	_canvas.draw_line(Vector2(POND_RECT.position.x + 12, POND_RECT.position.y + 110), rod_tip, Color("#8b5a2b"), 5.0)
	_canvas.draw_line(rod_tip, bobber, Color(0.92, 0.96, 1.0, 0.82), 1.5)
	_canvas.draw_rect(Rect2(bobber.x - 6, bobber.y - 6, 12, 6), Color.WHITE)
	_canvas.draw_rect(Rect2(bobber.x - 8, bobber.y - 4, 16, 4), Color.WHITE)
	_canvas.draw_rect(Rect2(bobber.x - 8, bobber.y, 16, 4), Color(0.95, 0.28, 0.35))
	_canvas.draw_rect(Rect2(bobber.x - 6, bobber.y + 4, 12, 4), Color(0.95, 0.28, 0.35))
	_canvas.draw_rect(Rect2(bobber.x - 4, bobber.y - 4, 2, 2), Color(1.0, 0.96, 0.96))
	if _state == "bite":
		_canvas.draw_rect(Rect2(bobber.x - 12, bobber.y - 54, 24, 34), ArcadeTheme.GOLD)
		_canvas.draw_string(ThemeDB.fallback_font, Vector2(bobber.x - 7, bobber.y - 28), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, ArcadeTheme.BG_SHADOW)
	if _state == "result" and not _last_caught.is_empty():
		var fc: Color = _last_caught["color"]
		var cx := POND_RECT.position.x + POND_RECT.size.x * 0.5
		var cy := POND_RECT.position.y + 112.0 + sin(_clock * 5.0) * 6.0
		_canvas.draw_rect(Rect2(cx - 34, cy - 16, 68, 32), fc)
		_canvas.draw_rect(Rect2(cx - 50, cy - 22, 18, 44), fc.darkened(0.2))
		_canvas.draw_rect(Rect2(cx + 16, cy - 8, 8, 8), ArcadeTheme.BG_SHADOW)

	# 오른쪽 세로 릴 게이지
	_canvas.draw_rect(GAUGE_RECT, Color("#10101d"))
	_canvas.draw_rect(GAUGE_RECT, ArcadeTheme.BORDER, false, 2)
	var track := Rect2(GAUGE_RECT.position.x + 22, GAUGE_RECT.position.y + 18, 44, GAUGE_RECT.size.y - 36)
	_canvas.draw_rect(track, Color("#1d2638"))
	# 초록 포획 구간
	var bar_h := track.size.y * BAR_H
	var bar_y := track.position.y + track.size.y * (1.0 - _bar_pos) - bar_h * 0.5
	var inside := _state == "reel" and absf(_fish_pos - _bar_pos) <= BAR_H * 0.54
	_canvas.draw_rect(Rect2(track.position.x + 2, bar_y, track.size.x - 4, bar_h), Color("#46e08c") if inside else Color("#2f9f6d"))
	_canvas.draw_rect(Rect2(track.position.x + 2, bar_y, track.size.x - 4, bar_h), Color.WHITE, false, 2)
	# 물고기 마커
	var fy := track.position.y + track.size.y * (1.0 - _fish_pos)
	var fcol: Color = _target.get("color", ArcadeTheme.GOLD)
	_canvas.draw_rect(Rect2(track.position.x + 8, fy - 10, track.size.x - 16, 20), fcol)
	_canvas.draw_rect(Rect2(track.position.x + 12, fy - 4, 6, 6), ArcadeTheme.BG_SHADOW)
	# 진행률 막대
	var prog_bg := Rect2(GAUGE_RECT.position.x + 82, track.position.y, 26, track.size.y)
	_canvas.draw_rect(prog_bg, Color("#181426"))
	var ph := prog_bg.size.y * clampf(_catch_prog, 0.0, 1.0)
	_canvas.draw_rect(Rect2(prog_bg.position.x, prog_bg.position.y + prog_bg.size.y - ph, prog_bg.size.x, ph), ArcadeTheme.GOLD)
	_canvas.draw_rect(prog_bg, ArcadeTheme.BORDER, false, 2)
