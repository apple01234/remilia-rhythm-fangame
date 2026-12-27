class_name Actor
extends Node2D
## 필드 위의 모든 물체: 사람, 표지판, 상자, 문, 바위, 발판, 차, 텔레포트 발판...
## 맵 스크립트(MapScript)의 도우미 함수로 만든다. 동작은 Callable로 넣는다.
##   on_interact: 플레이어가 바라보고 Z   on_step: 플레이어가 이 칸에 들어옴   on_bump: 막혀서 부딪힘

const IDLE_BOB_IDS := [
	"remilia", "lion", "luna", "trainee",
	"foreman", "wrecker", "fisher", "guild", "champ",
	"icedj", "magician", "keeper", "noodle_master",
	"dealer", "merchant", "arena_host",
]

var kind := "person"
var cell := Vector2i.ZERO:
	set(v):
		cell = v
		position = Field.cell_to_pos(v)
var facing := Vector2i.DOWN
var look: Dictionary = {}
var solid := true
var data: Dictionary = {}:
	set(v):
		data = v
		if is_inside_tree():
			sync_animation_state()
var on_interact: Callable
var on_step: Callable
var on_bump: Callable

var _time := 0.0
var _redraw_acc := 0.0
var _idle_phase := 0.0
var _portal_ring: Node2D = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	use_parent_material = true
	add_to_group("actors")
	_idle_phase = float((cell.x * 37 + cell.y * 19) % 62) * 0.1
	if kind == "portal" and PluginBridge.has_vector_shapes():
		_portal_ring = PluginBridge.spawn_vector_ellipse(
			self, Vector2.ZERO, Vector2(46, 46),
			Color(0.95, 0.18, 0.36, 0.18), Color(1.0, 0.78, 0.38, 0.85), 2.5)
		if _portal_ring:
			_portal_ring.z_index = -1
	sync_animation_state()
	call_deferred("sync_animation_state")


func _mark_glyph() -> String:
	var m: Variant = data.get("mark", false)
	if m is bool:
		return "!" if m else ""
	if m is String:
		var s := String(m)
		if s == "main":
			return "!"
		if s == "side":
			return "★"
		return s
	return ""


func _is_idle_bob_person() -> bool:
	return kind == "person" and String(data.get("id", "")) in IDLE_BOB_IDS


func _has_person_motion() -> bool:
	if GameState.post_fx_mode == GameState.POST_FX_OFF:
		return false
	return _is_idle_bob_person() or _mark_glyph() != ""


func sync_animation_state() -> void:
	if kind in ["car", "pad", "portal", "sparkle", "crystal"]:
		set_process(true)
		return
	if kind == "person":
		set_process(_has_person_motion())
		queue_redraw()
		return
	set_process(false)


## 지금 이 칸을 막고 있는지 (상태에 따라 바뀌는 문, 블록 포함)
func is_blocking() -> bool:
	match kind:
		"gate":
			return not GameState.flag(data["flag"])
		"block":
			return is_raised()
	return solid


func is_raised() -> bool:
	return (data["color"] == "red") == (GameState.get_var("toggle") == 0)


func _process(delta: float) -> void:
	_time += delta
	match kind:
		"car":
			_move_car(delta)
			queue_redraw()
		"pad", "portal", "sparkle", "crystal":
			_redraw_acc += delta
			if _redraw_acc < 0.033:
				return
			_redraw_acc = 0.0
			if _portal_ring != null:
				var pulse := 0.92 + 0.12 * sin(_time * 3.2)
				_portal_ring.scale = Vector2(pulse, pulse)
				_portal_ring.rotation = _time * 0.7
			queue_redraw()
		"person":
			if not _has_person_motion():
				set_process(false)
				queue_redraw()
				return
			_redraw_acc += delta
			if _redraw_acc < 0.05:
				return
			_redraw_acc = 0.0
			queue_redraw()


func _move_car(delta: float) -> void:
	if Game.busy or Dialogue.is_open:
		return
	data["t"] = data.get("t", 0.0) + delta
	if data["t"] < data["period"]:
		return
	data["t"] = 0.0
	var next: Vector2i = cell + data["dir"]
	if next.x < data["min"] or next.x > data["max"]:
		next.x = data["min"] if data["dir"].x > 0 else data["max"]
	cell = next
	var field := Game.field
	if field and Field.pos_to_cell(field.player.position) == cell:
		Game.run_event(field.script_obj.on_accident)


func pad_target() -> Vector2i:
	var targets: Array = data["targets"]
	return targets[int(_time / data["period"]) % targets.size()]


func _draw_overhead_mark(glyph: String, fx_on: bool) -> void:
	var bob := roundf(sin(_time * 4.2 + _idle_phase) * 2.5) if fx_on else 0.0
	var my := -50.0 - bob
	var is_main := glyph == "!"
	var box := Rect2(-10, my - 13, 20, 20)
	draw_rect(Rect2(box.position + Vector2(2, 2), box.size), ArcadeTheme.BG_SHADOW)
	if is_main:
		draw_rect(box, ArcadeTheme.CRIMSON)
		draw_rect(box, ArcadeTheme.GOLD, false, 2.0)
		draw_string(ThemeDB.fallback_font, Vector2(-10, my + 3), "!", HORIZONTAL_ALIGNMENT_CENTER, 20, 18, ArcadeTheme.GOLD)
	else:
		draw_rect(box, ArcadeTheme.BASE)
		draw_rect(box, ArcadeTheme.MINT, false, 2.0)
		draw_string(ThemeDB.fallback_font, Vector2(-10, my + 3), glyph, HORIZONTAL_ALIGNMENT_CENTER, 20, 16, ArcadeTheme.MINT)


func _draw() -> void:
	match kind:
		"person":
			var pid: String = data.get("id", "")
			var fx_on := GameState.post_fx_mode != GameState.POST_FX_OFF
			var idle_bob := roundf((0.5 + 0.5 * sin(_time * 2.8 + _idle_phase)) * 2.0) if (fx_on and _is_idle_bob_person()) else 0.0
			if pid == "" or not ArcadeTheme.draw_field_sprite(self, pid, facing, idle_bob):
				Cast.draw_person(self, look, facing, 1.0, idle_bob)
			var glyph := _mark_glyph()
			if glyph != "":
				_draw_overhead_mark(glyph, fx_on)
		"sign":
			var stex := ArcadeTheme.sprite("sprites", "prop_sign")
			if stex:
				draw_texture_rect(stex, Rect2(-22, -24, 44, 44), false)
			else:
				draw_rect(Rect2(-3, -2, 6, 20), Color(0.4, 0.25, 0.12))
				draw_rect(Rect2(-18, -20, 36, 20), Color(0.65, 0.45, 0.22))
				draw_rect(Rect2(-14, -15, 28, 3), Color(0.35, 0.22, 0.1))
				draw_rect(Rect2(-14, -9, 20, 3), Color(0.35, 0.22, 0.1))
		"chest":
			var opened: bool = GameState.flag(data["flag"])
			var ctex := ArcadeTheme.sprite("sprites", "prop_chest")
			if ctex:
				var mod := Color(0.55, 0.52, 0.60, 0.85) if opened else Color.WHITE
				draw_texture_rect(ctex, Rect2(-22, -22, 44, 44), false, mod)
				if opened:
					draw_rect(Rect2(-14, -10, 28, 5), Color(0.08, 0.06, 0.12, 0.78))
			else:
				draw_rect(Rect2(-18, -10, 36, 24), Color(0.55, 0.32, 0.12))
				draw_rect(Rect2(-18, -10, 36, 24), Color(0.85, 0.65, 0.2), false, 2)
				if opened:
					draw_rect(Rect2(-18, -20, 36, 10), Color(0.3, 0.16, 0.06))
				else:
					draw_rect(Rect2(-18, -16, 36, 8), Color(0.65, 0.4, 0.15))
					draw_rect(Rect2(-3, -6, 6, 6), Color(0.95, 0.8, 0.2))
		"terminal":
			draw_rect(Rect2(-16, -22, 32, 38), Color(0.2, 0.2, 0.25))
			draw_rect(Rect2(-12, -18, 24, 16), look.get("body", Color.CYAN))
			draw_rect(Rect2(-12, 4, 24, 4), Color(0.4, 0.4, 0.45))
		"boulder":
			_pixel_disc(Vector2(0, 2), 18, Color(0.45, 0.42, 0.4))
			_pixel_disc(Vector2(-6, -4), 8, Color(0.6, 0.57, 0.55))
		"plate":
			var pressed := _plate_pressed()
			draw_rect(Rect2(-18, -18, 36, 36), Color(0.3, 0.28, 0.26))
			draw_rect(Rect2(-14, -14, 28, 28), Color(0.95, 0.8, 0.2) if pressed else Color(0.6, 0.55, 0.45))
		"lever":
			var on: bool = GameState.flag(data["flag"])
			draw_rect(Rect2(-14, 6, 28, 10), Color(0.3, 0.3, 0.32))
			draw_line(Vector2(0, 10), Vector2(14 if on else -14, -16), Color(0.6, 0.6, 0.65), 4)
			_pixel_disc(Vector2(14 if on else -14, -16), 6, Color(0.9, 0.2, 0.2) if on else Color(0.5, 0.5, 0.5))
		"gate":
			if is_blocking():
				for x in range(-20, 24, 8):
					draw_rect(Rect2(x, -24, 4, 48), Color(0.35, 0.35, 0.4))
				draw_rect(Rect2(-24, -6, 48, 5), Color(0.25, 0.25, 0.3))
		"block":
			var c := Color(0.85, 0.2, 0.25) if data["color"] == "red" else Color(0.2, 0.4, 0.9)
			if is_raised():
				draw_rect(Rect2(-22, -22, 44, 44), c)
				draw_rect(Rect2(-22, -22, 44, 44), c.lightened(0.4), false, 3)
			else:
				draw_rect(Rect2(-20, -20, 40, 40), c, false, 2)
		"crystal":
			var c := Color(0.95, 0.25, 0.3) if GameState.get_var("toggle") == 0 else Color(0.3, 0.5, 1.0)
			var r := 12 + sin(_time * 4) * 2
			draw_rect(Rect2(-10, 8, 20, 10), Color(0.3, 0.3, 0.35))
			draw_colored_polygon(PackedVector2Array([Vector2(0, -24 - r / 4), Vector2(r, -8), Vector2(0, 8), Vector2(-r, -8)]), c)
		"car":
			var c: Color = look.get("body", Color.ORANGE_RED)
			var d: Vector2i = data["dir"]
			draw_rect(Rect2(-22, -16, 44, 30), c)
			draw_rect(Rect2(-14 + d.x * 6, -12, 16, 22), c.darkened(0.4))
			draw_rect(Rect2(18 * d.x - 3, -12, 6, 6), Color(1, 0.95, 0.6))
			draw_rect(Rect2(18 * d.x - 3, 4, 6, 6), Color(1, 0.95, 0.6))
		"pad":
			var targets: Array = data["targets"]
			var i := int(_time / data["period"]) % targets.size()
			_pixel_disc(Vector2.ZERO, 20, Color(0.15, 0.1, 0.2))
			for k in targets.size():
				var a := TAU * k / targets.size() - PI / 2
				var on := k == i
				_pixel_disc(Vector2(cos(a), sin(a)) * 13, 4 if on else 2, Color.from_hsv(float(k) / targets.size(), 0.7, 1.0) if on else Color(0.5, 0.5, 0.5))
			draw_string(ThemeDB.fallback_font, Vector2(-5, 6), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
		"portal":
			for k in 3:
				_pixel_ring(Vector2.ZERO, 8 + k * 6 + sin(_time * 3 + k) * 2, Color(0.9, 0.2, 0.35, 0.8 - k * 0.2))
		"note":
			var lit: bool = data.get("lit", false)
			draw_rect(Rect2(-20, -20, 40, 40), Color(0.12, 0.08, 0.12))
			draw_rect(Rect2(-16, -16, 32, 32), Color(1.0, 0.35, 0.45) if lit else Color(0.38, 0.32, 0.42))
			draw_string(ThemeDB.fallback_font, Vector2(-16, 7), data.get("label", ""), HORIZONTAL_ALIGNMENT_CENTER, 32, 20, Color.WHITE)
		"sparkle":
			var r := 6 + sin(_time * 6) * 3
			draw_line(Vector2(-r, 0), Vector2(r, 0), Color(1, 1, 0.7), 2)
			draw_line(Vector2(0, -r), Vector2(0, r), Color(1, 1, 0.7), 2)
		"exit":
			var d: Vector2i = data["dir"]
			var tip := Vector2(d) * 14
			var side := Vector2(-d.y, d.x) * 8
			draw_colored_polygon(PackedVector2Array([tip, -Vector2(d) * 2 + side, -Vector2(d) * 2 - side]), Color(1, 1, 1, 0.5))


func _pixel_disc(center: Vector2, radius: float, color: Color) -> void:
	var c := center.snapped(Vector2(2, 2))
	var r := maxf(2.0, snappedf(radius, 2.0))
	draw_rect(Rect2(c - Vector2(r - 2.0, r), Vector2((r - 2.0) * 2.0, r * 2.0)), color)
	draw_rect(Rect2(c - Vector2(r, r - 2.0), Vector2(r * 2.0, (r - 2.0) * 2.0)), color)


func _pixel_ring(center: Vector2, radius: float, color: Color) -> void:
	var c := center.snapped(Vector2(2, 2))
	var r := maxf(4.0, snappedf(radius, 2.0))
	draw_rect(Rect2(c + Vector2(-r + 2.0, -r), Vector2((r - 2.0) * 2.0, 2.0)), color)
	draw_rect(Rect2(c + Vector2(-r + 2.0, r - 2.0), Vector2((r - 2.0) * 2.0, 2.0)), color)
	draw_rect(Rect2(c + Vector2(-r, -r + 2.0), Vector2(2.0, (r - 2.0) * 2.0)), color)
	draw_rect(Rect2(c + Vector2(r - 2.0, -r + 2.0), Vector2(2.0, (r - 2.0) * 2.0)), color)


func _plate_pressed() -> bool:
	var field := Game.field
	if field == null:
		return false
	for a in field.actors_at(cell):
		if a.kind == "boulder":
			return true
	return false
