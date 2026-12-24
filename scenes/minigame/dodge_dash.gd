extends CanvasLayer
## 탑다운 회피·수집 아케이드 "별똥별 코인 대시": 4K 외 탑다운 액션 미니게임.
## 방향키로 자유 이동, Shift/Z로 무적 대시하며 25초간 별똥별을 피해 코인을 모은다.
## closed(result): {"coins": int, "points": int, "best": int} 또는 취소 시 {}

signal closed(result: Dictionary)

const ARENA := Rect2(0, 0, 740, 380)
const ROUND_SEC := 25.0
const PLAYER_SPEED := 235.0
const DASH_SPEED := 520.0
const DASH_DUR := 0.16
const DASH_CD := 0.72
const MAX_HP := 3

var _state := "play" # play, over
var _time_left := ROUND_SEC
var _hp := MAX_HP
var _invuln := 0.0
var _player_pos := Vector2(370, 220)
var _facing := Vector2i.DOWN
var _dash_timer := 0.0
var _dash_cd := 0.0
var _dash_dir := Vector2.RIGHT
var _afterimages: Array = []
var _meteors: Array = [] # [pos, vel, radius]
var _coins_list: Array = [] # [pos, bob_phase]
var _coins := 0
var _spawn_meteor_acc := 0.0
var _spawn_coin_acc := 0.0
var _clock := 0.0
var _result: Dictionary = {}
var _last_drawn_hp := -1

var _canvas: Control
var _hud: Label
var _hearts_box: HBoxContainer
var _heart_full: Texture2D
var _heart_empty: Texture2D
var _coin_tex: Texture2D
var _star_tex: Texture2D
var _ring_node: Node2D = null


func _ready() -> void:
	Ui.push_layer(self, 24)
	var heart_strip := _load_tex("res://assets/third_party/ninja_adventure/heart.png")
	_heart_full = _frame_tex(heart_strip, 4)
	_heart_empty = _frame_tex(heart_strip, 0)
	_coin_tex = _frame_tex(_load_tex("res://assets/third_party/pixel_asset_gen/coin.png"), 0)
	_star_tex = _load_tex("res://assets/third_party/pixel_asset_gen/energy_orb.png")

	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.06, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var v := Ui.make_panel(self, Rect2(230, 56, 820, 608), "별똥별 코인 대시")
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	_hearts_box = HBoxContainer.new()
	_hearts_box.add_theme_constant_override("separation", 4)
	top.add_child(_hearts_box)
	_hud = Ui.label("", 18, ArcadeTheme.GOLD)
	_hud.autowrap_mode = TextServer.AUTOWRAP_OFF
	_hud.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_hud)
	v.add_child(top)

	_canvas = Control.new()
	_canvas.custom_minimum_size = ARENA.size
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_canvas.clip_contents = true
	_canvas.draw.connect(_draw_arena)
	v.add_child(_canvas)

	_ring_node = PluginBridge.spawn_vector_ellipse(_canvas, ARENA.size * 0.5, Vector2(236.0, 236.0), Color(0, 0, 0, 0), Color(ArcadeTheme.CRIMSON, 0.24), 2.5)

	v.add_child(Ui.hint_bar([
		[["move_up", "move_down", "move_left", "move_right"], "이동", "방향키"],
		["interact", "무적 대시 / 다시 하기", "SHIFT / Z"],
		["cancel", "나가기", "X / ESC"],
	], 15, ArcadeTheme.INK_MUTED))
	_reset_round()


func _load_tex(path: String) -> Texture2D:
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


func _frame_tex(tex: Texture2D, idx: int) -> Texture2D:
	if tex == null:
		return null
	var w := tex.get_width()
	var h := tex.get_height()
	if w > h and h > 0:
		var frames := maxi(1, int(w / h))
		var fi := clampi(idx, 0, frames - 1)
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(fi * h, 0, h, h)
		return atlas
	return tex


func _reset_round() -> void:
	_state = "play"
	_time_left = ROUND_SEC
	_hp = MAX_HP
	_invuln = 0.0
	_player_pos = ARENA.size * 0.5
	_facing = Vector2i.DOWN
	_dash_timer = 0.0
	_dash_cd = 0.0
	_afterimages.clear()
	_meteors.clear()
	_coins_list.clear()
	_coins = 0
	_spawn_meteor_acc = 0.45
	_spawn_coin_acc = 0.2
	_result = {}
	_last_drawn_hp = -1
	for i in 3:
		_spawn_coin()
	_refresh_hud()


func _refresh_hud() -> void:
	if _hp != _last_drawn_hp:
		_last_drawn_hp = _hp
		for c in _hearts_box.get_children():
			c.queue_free()
		for i in MAX_HP:
			var tex := _heart_full if i < _hp else _heart_empty
			if tex != null:
				var r := TextureRect.new()
				r.texture = tex
				r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				r.custom_minimum_size = Vector2(24, 24)
				r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				_hearts_box.add_child(r)
			else:
				var lbl := Ui.label("♥" if i < _hp else "♡", 20, ArcadeTheme.RED if i < _hp else ArcadeTheme.INK_MUTED)
				_hearts_box.add_child(lbl)
	var best := GameState.get_var("dodge_best")
	if _state == "play":
		_hud.text = "남은 시간 %0.1f초   ·   코인 %d   ·   최고 %d" % [maxf(0.0, _time_left), _coins, best]
	else:
		_hud.text = "종료! 코인 %d (+%d P)   ·   최고 %d   ·   [Z] 다시 하기" % [_coins, _result.get("points", 0), _result.get("best", best)]


func _spawn_coin() -> void:
	if _coins_list.size() >= 6:
		return
	var p := Vector2(randf_range(44.0, ARENA.size.x - 44.0), randf_range(44.0, ARENA.size.y - 44.0))
	_coins_list.append([p, randf_range(0.0, TAU)])


func _spawn_meteor() -> void:
	var side := randi() % 4
	var pos := Vector2.ZERO
	match side:
		0: pos = Vector2(randf_range(20, ARENA.size.x - 20), -18)
		1: pos = Vector2(randf_range(20, ARENA.size.x - 20), ARENA.size.y + 18)
		2: pos = Vector2(-18, randf_range(20, ARENA.size.y - 20))
		3: pos = Vector2(ARENA.size.x + 18, randf_range(20, ARENA.size.y - 20))
	var aim := _player_pos + Vector2(randf_range(-85, 85), randf_range(-85, 85))
	var speed := randf_range(155.0, 235.0) + (ROUND_SEC - _time_left) * 3.8
	var vel := (aim - pos).normalized() * speed
	_meteors.append([pos, vel, randf_range(10.0, 15.0)])


func _end_round() -> void:
	_state = "over"
	var best := maxi(GameState.get_var("dodge_best"), _coins)
	GameState.set_var("dodge_best", best)
	var pts := mini(_coins * 5, 150)
	if pts > 0:
		GameState.points += pts
		Dialogue.toast("코인 대시 보상 +%d P!" % pts)
	_result = {"coins": _coins, "points": pts, "best": best}
	Game.play_sfx("battle_win" if _hp > 0 else "battle_lose", -3.0)
	_refresh_hud()


func _process(delta: float) -> void:
	_clock += delta
	if is_instance_valid(_ring_node):
		_ring_node.rotation += delta * 0.25
	if _state != "play":
		_canvas.queue_redraw()
		return
	_time_left -= delta
	if _time_left <= 0.0:
		_time_left = 0.0
		_end_round()
		return
	_invuln = maxf(0.0, _invuln - delta)
	_dash_cd = maxf(0.0, _dash_cd - delta)

	var move := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if move.length() > 0.1:
		if absf(move.x) >= absf(move.y):
			_facing = Vector2i.RIGHT if move.x > 0 else Vector2i.LEFT
		else:
			_facing = Vector2i.DOWN if move.y > 0 else Vector2i.UP
	if _dash_timer > 0.0:
		_dash_timer = maxf(0.0, _dash_timer - delta)
		_player_pos += _dash_dir * DASH_SPEED * delta
		_afterimages.append([_player_pos, 0.20])
	else:
		_player_pos += move * PLAYER_SPEED * delta
	_player_pos.x = clampf(_player_pos.x, 22.0, ARENA.size.x - 22.0)
	_player_pos.y = clampf(_player_pos.y, 24.0, ARENA.size.y - 24.0)

	_afterimages = _afterimages.filter(func(a: Array) -> bool:
		a[1] -= delta
		return a[1] > 0.0)

	_spawn_meteor_acc -= delta
	if _spawn_meteor_acc <= 0.0:
		_spawn_meteor()
		_spawn_meteor_acc = maxf(0.28, 0.72 - (ROUND_SEC - _time_left) * 0.014)
	_spawn_coin_acc -= delta
	if _spawn_coin_acc <= 0.0:
		_spawn_coin()
		_spawn_coin_acc = 1.6

	var kept_m := []
	for m in _meteors:
		m[0] += m[1] * delta
		var p: Vector2 = m[0]
		var r: float = m[2]
		if p.x < -40 or p.x > ARENA.size.x + 40 or p.y < -40 or p.y > ARENA.size.y + 40:
			continue
		if _invuln <= 0.0 and _dash_timer <= 0.0 and p.distance_to(_player_pos) < r + 13.0:
			_hp -= 1
			_invuln = 1.05
			Game.play_sfx("damage", -3.0)
			if _hp <= 0:
				_end_round()
				return
			continue
		kept_m.append(m)
	_meteors = kept_m

	var kept_c := []
	for c in _coins_list:
		if Vector2(c[0]).distance_to(_player_pos) < 28.0:
			_coins += 1
			Game.play_sfx("cursor", -5.0)
		else:
			kept_c.append(c)
	_coins_list = kept_c
	_refresh_hud()
	_canvas.queue_redraw()


func _input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed("cancel") or (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		Game.play_sfx("cancel", -3.0)
		closed.emit(_result)
		return
	var dash_pressed: bool = event.is_action_pressed("interact") or (event is InputEventKey and event.pressed and (event.keycode == KEY_SHIFT or event.keycode == KEY_SPACE or event.keycode == KEY_Z))
	if not dash_pressed:
		return
	get_viewport().set_input_as_handled()
	if _state == "over":
		_reset_round()
	elif _dash_cd <= 0.0 and _dash_timer <= 0.0:
		var move := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		_dash_dir = move.normalized() if move.length() > 0.1 else Vector2(_facing)
		_dash_timer = DASH_DUR
		_dash_cd = DASH_CD
		Game.play_sfx("push", -6.0)


func _draw_arena() -> void:
	_canvas.draw_rect(ARENA, Color("#120f20"))
	for x in range(0, int(ARENA.size.x), 40):
		_canvas.draw_line(Vector2(x, 0), Vector2(x, ARENA.size.y), Color(1, 1, 1, 0.04))
	for y in range(0, int(ARENA.size.y), 40):
		_canvas.draw_line(Vector2(0, y), Vector2(ARENA.size.x, y), Color(1, 1, 1, 0.04))
	_canvas.draw_rect(ARENA, ArcadeTheme.BORDER, false, 2)

	# 대시 잔상 (픽셀 블록)
	for a in _afterimages:
		var ap: Vector2 = Vector2(a[0]).snapped(Vector2(2, 2))
		_canvas.draw_rect(Rect2(ap - Vector2(10, 14), Vector2(20, 28)), Color(ArcadeTheme.MINT, float(a[1]) * 1.4))

	# 코인
	for c in _coins_list:
		var p: Vector2 = c[0] + Vector2(0, sin(_clock * 5.0 + float(c[1])) * 3.0)
		if _coin_tex != null:
			_canvas.draw_texture_rect(_coin_tex, Rect2(p - Vector2(12, 12), Vector2(24, 24)), false)
		else:
			var cp := p.snapped(Vector2(2, 2))
			_canvas.draw_rect(Rect2(cp - Vector2(8, 10), Vector2(16, 20)), ArcadeTheme.GOLD)
			_canvas.draw_rect(Rect2(cp - Vector2(10, 8), Vector2(20, 16)), ArcadeTheme.GOLD)
			_canvas.draw_rect(Rect2(cp - Vector2(4, 6), Vector2(8, 12)), Color("#fff3b0"))

	# 별똥별
	for m in _meteors:
		var p: Vector2 = m[0]
		var r: float = m[2]
		_canvas.draw_line(p, p - Vector2(m[1]).normalized() * 24.0, Color(ArcadeTheme.RED, 0.5), 4.0)
		if _star_tex != null:
			var sw := _star_tex.get_width()
			var sh := _star_tex.get_height()
			if sw > sh and sh > 0:
				var frames := maxi(1, int(sw / sh))
				var fi := int(_clock * 8.0) % frames
				_canvas.draw_texture_rect_region(_star_tex, Rect2(p - Vector2(r, r), Vector2(r * 2.0, r * 2.0)), Rect2(fi * sh, 0, sh, sh))
			else:
				_canvas.draw_texture_rect(_star_tex, Rect2(p - Vector2(r, r), Vector2(r * 2.0, r * 2.0)), false)
		else:
			var mp := p.snapped(Vector2(2, 2))
			var rs := roundf(r)
			_canvas.draw_rect(Rect2(mp - Vector2(rs - 2, rs), Vector2((rs - 2) * 2.0, rs * 2.0)), Color("#ff476f"))
			_canvas.draw_rect(Rect2(mp - Vector2(rs, rs - 2), Vector2(rs * 2.0, (rs - 2) * 2.0)), Color("#ff476f"))
			_canvas.draw_rect(Rect2(mp - Vector2(rs * 0.5, rs * 0.5), Vector2(rs, rs)), Color("#ffd166"))

	# 플레이어 (현재 장착 스킨 반영)
	var blink := _invuln > 0.0 and int(_invuln * 16.0) % 2 == 0
	if not blink:
		var frame_key := "up_0" if _facing == Vector2i.UP else ("left_0" if _facing.x != 0 else "down_0")
		var tex := Skins.get_player_frame(frame_key, GameState.equipped_char_skin)
		if _dash_timer > 0.0:
			var pp := _player_pos.snapped(Vector2(2, 2))
			_canvas.draw_rect(Rect2(pp - Vector2(20, 20), Vector2(40, 40)), ArcadeTheme.MINT, false, 2.0)
		if tex != null:
			var rect := Rect2(_player_pos - Vector2(20, 22), Vector2(40, 40))
			if _facing == Vector2i.RIGHT:
				_canvas.draw_set_transform(_player_pos, 0.0, Vector2(-1.0, 1.0))
				_canvas.draw_texture_rect(tex, Rect2(Vector2(-20, -22), Vector2(40, 40)), false)
				_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			else:
				_canvas.draw_texture_rect(tex, rect, false)
		else:
			_canvas.draw_rect(Rect2(_player_pos.snapped(Vector2(2, 2)) - Vector2(12, 12), Vector2(24, 24)), ArcadeTheme.CRIMSON)
	# 대시 쿨다운 미니 바
	var ready_ratio := 1.0 - clampf(_dash_cd / DASH_CD, 0.0, 1.0)
	_canvas.draw_rect(Rect2(_player_pos.x - 16, _player_pos.y + 20, 32, 4), Color(0, 0, 0, 0.6))
	_canvas.draw_rect(Rect2(_player_pos.x - 16, _player_pos.y + 20, 32 * ready_ratio, 4), ArcadeTheme.MINT if ready_ratio >= 1.0 else ArcadeTheme.GOLD)
