extends CanvasLayer
## 타이틀 화면

const SETTINGS := preload("res://scenes/settings/settings.tscn")
const CREDITS := preload("res://scenes/ending/credits.tscn")

var _list: ItemList
var _actions: Array = []
var _busy := false
var _bg := Control.new()


func _ready() -> void:
	layer = 0
	Game.play_bgm("title")
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.draw.connect(_draw_bg)
	add_child(_bg)
	var title := Ui.label("레엄령\nSCARLET LADDER", 60, Color(1, 0.8, 0.85))
	title.position = Vector2(80, 90)
	title.add_theme_color_override("font_outline_color", Color(0.5, 0.0, 0.1))
	title.add_theme_constant_override("outline_size", 12)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF # 크기 없는 라벨은 줄바꿈하면 한 글자씩 꺾인다
	add_child(title)
	var sub := Ui.label("REMILIA 비공식 팬게임 (곡은 임시)", 18, Color(0.8, 0.7, 0.75))
	sub.position = Vector2(84, 260)
	sub.autowrap_mode = TextServer.AUTOWRAP_OFF
	add_child(sub)

	var v := Ui.make_panel(self, Rect2(80, 330, 520, 320), "")
	_list = Ui.item_list([])
	_list.add_theme_font_size_override("font_size", 24)
	v.add_child(_list)
	if GameState.has_save():
		_add("이어하기   " + GameState.save_summary(), _continue)
	_add("새로 시작", _new_game)
	_add("설정", _settings)
	_add("크레딧", _credits)
	_add("종료", func(): get_tree().quit())
	_list.select(0)
	_list.grab_focus()
	var hint := Ui.label("[↑↓] 선택  [Z] 결정", 16, Color(0.7, 0.7, 0.7))
	hint.position = Vector2(84, 664)
	hint.autowrap_mode = TextServer.AUTOWRAP_OFF
	add_child(hint)


func _add(text: String, action: Callable) -> void:
	_list.add_item(text)
	_actions.append(action)


func _process(_delta: float) -> void:
	_bg.queue_redraw()


func _draw_bg() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	_bg.draw_rect(Rect2(0, 0, 1280, 720), Color(0.05, 0.01, 0.04))
	_bg.draw_circle(Vector2(960, 260), 170, Color(0.55, 0.03, 0.1))
	_bg.draw_circle(Vector2(960, 260), 150, Color(0.75, 0.06, 0.15))
	# 성 실루엣
	var base := 720.0
	_bg.draw_rect(Rect2(760, 430, 420, 290), Color(0.02, 0.0, 0.02))
	for x in [760, 860, 1060, 1140]:
		_bg.draw_rect(Rect2(x, 360, 40, 80), Color(0.02, 0.0, 0.02))
		_bg.draw_colored_polygon(PackedVector2Array([Vector2(x - 6, 362), Vector2(x + 20, 310), Vector2(x + 46, 362)]), Color(0.02, 0.0, 0.02))
	_bg.draw_rect(Rect2(940, 300, 60, 140), Color(0.02, 0.0, 0.02))
	_bg.draw_colored_polygon(PackedVector2Array([Vector2(930, 302), Vector2(970, 220), Vector2(1010, 302)]), Color(0.02, 0.0, 0.02))
	# 박쥐
	for i in 5:
		var p := Vector2(700 + i * 120 + sin(t + i) * 30, 120 + cos(t * 1.3 + i * 2) * 40)
		var w := 10 + absf(sin(t * 8 + i)) * 8
		_bg.draw_colored_polygon(PackedVector2Array([p, p + Vector2(-w, -6), p + Vector2(-4, 2), p + Vector2(4, 2), p + Vector2(w, -6)]), Color(0.1, 0.0, 0.05))
	_bg.draw_line(Vector2(0, base - 1), Vector2(1280, base - 1), Color.BLACK)


func _input(event: InputEvent) -> void:
	if _busy or event.is_echo():
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		var sel := _list.get_selected_items()
		if not sel.is_empty():
			_actions[sel[0]].call()


func _continue() -> void:
	_busy = true
	Game.continue_game() # 맵을 열면서 이 화면(current_scene)을 지운다


func _new_game() -> void:
	if GameState.has_save():
		_busy = true
		var i: int = await Dialogue.choose("", "새로 시작하면 저장하기 전까지 기존 세이브는 그대로 남습니다. 시작할까요?", ["시작", "취소"])
		_busy = false
		if i != 0:
			return
	_busy = true
	Game.new_game()


func _settings() -> void:
	await _overlay(SETTINGS)


func _credits() -> void:
	await _overlay(CREDITS)


func _overlay(scene: PackedScene) -> void:
	_busy = true
	var s := scene.instantiate()
	add_child(s)
	await s.closed
	s.queue_free()
	_busy = false
	_list.grab_focus()
