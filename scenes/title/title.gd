extends CanvasLayer

const SETTINGS := preload("res://scenes/settings/settings.tscn")
const CREDITS := preload("res://scenes/ending/credits.tscn")
const BACKGROUND := preload("res://assets/ui/title_bg.png")
const A = preload("res://scenes/ui/arcade_theme.gd")

var _buttons: Array[Button] = []
var _busy := false
@onready var _menu := VBoxContainer.new()
var _summary: Label
var _has_save := false
var _ready_done := false


func _ready() -> void:
	layer = 0
	Game.play_bgm("title")
	var bg := TextureRect.new()
	bg.texture = BACKGROUND
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(bg)
	_has_save = GameState.has_save()
	var mark := Control.new()
	add_child(mark)
	mark.draw.connect(_draw_mark.bind(mark))
	var face := FontVariation.new()
	face.base_font = preload("res://assets/fonts/Galmuri11.ttf")
	face.variation_embolden = 0.7
	face.spacing_glyph = 5
	for i in 2:
		var logo := A.text(self, ["SHOW TO THE", "REMILIA"][i],
			Rect2(74, 66 + i * 98, 620, 122), [54, 98][i], [A.INK, A.RED][i])
		logo.add_theme_font_override("font", face)
		logo.add_theme_color_override("font_shadow_color", Color("#731a35"))
		logo.add_theme_constant_override("shadow_offset_y", 6)
		logo.add_theme_constant_override("shadow_offset_x", 4)
	var sub := A.text(self, "REMILIA 비공식 팬게임", Rect2(78, 308, 500, 36), 22, A.INK_MUTED)
	sub.add_theme_color_override("font_shadow_color", A.BG_SHADOW)
	sub.add_theme_constant_override("shadow_offset_x", 2)
	sub.add_theme_constant_override("shadow_offset_y", 2)

	var panel := PanelContainer.new()
	panel.position = Vector2(76, 624 - (6 if _has_save else 5) * 46)
	panel.custom_minimum_size.x = 294
	panel.add_theme_stylebox_override("panel", A.make_pixel_box(A.SURFACE, A.CRIMSON, 3))
	add_child(panel)
	_menu.add_theme_constant_override("separation", 2)
	panel.add_child(_menu)
	_summary = A.text(self, "", Rect2(388, panel.position.y + 12, 580, 44), 20)
	_summary.add_theme_constant_override("outline_size", 6)
	if _has_save:
		_add("이어하기", _continue)
	_add("시작하기", _new_game)
	_add("시청자 참여", _audience)
	_add("설정", _settings)
	_add("크레딧", _credits)
	_add("나가기", _quit)
	_buttons[0].focus_neighbor_top = _buttons[0].get_path_to(_buttons[-1])
	_buttons[-1].focus_neighbor_bottom = _buttons[-1].get_path_to(_buttons[0])
	_buttons[0].grab_focus()
	_ready_done = true
	var hint := A.text(self, "↑↓ 선택   Z 결정", Rect2(78, 656, 480, 32), 19, A.INK_MUTED)
	hint.add_theme_color_override("font_shadow_color", A.BG_SHADOW)
	hint.add_theme_constant_override("shadow_offset_x", 2)
	hint.add_theme_constant_override("shadow_offset_y", 2)


func _draw_mark(canvas: Control) -> void:
	# 타이틀 아래의 4키 판정선
	canvas.draw_rect(Rect2(76, 290, 390, 4), A.CRIMSON)
	for i in 4:
		canvas.draw_rect(Rect2(474 + 20 * i, 284, 14, 10), [A.INK, A.RED, A.RED, A.INK][i])


func _add(caption: String, action: Callable) -> void:
	var b := Button.new()
	b.text = "      " + caption
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.y = 44
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_color_override("font_color", A.INK_MUTED)
	b.add_theme_color_override("font_focus_color", Color.WHITE)
	for state in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.add_theme_stylebox_override("focus", A.make_stamp(A.CRIMSON))
	_menu.add_child(b)
	_buttons.append(b)
	b.focus_entered.connect(func():
		b.text = "  ▶  " + caption
		_summary.text = GameState.save_summary() if _has_save and b == _buttons[0] else ""
		if _ready_done:
			Game.play_sfx("cursor", -4.0)
	)
	b.focus_exited.connect(func(): b.text = "      " + caption)
	b.mouse_entered.connect(func():
		if not _busy:
			b.grab_focus()
	)
	b.pressed.connect(func():
		if not _busy:
			Game.play_sfx("confirm", -3.0)
			action.call()
	)


func _input(event: InputEvent) -> void:
	if _busy or event.is_echo():
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		for b in _buttons:
			if b.has_focus():
				b.pressed.emit()
				return


func _quit() -> void:
	_busy = true
	Game.stop_bgm()
	await Transition.fade_out(0.15)
	get_tree().quit()


func _continue() -> void:
	_busy = true
	if not await Game.continue_game():
		_busy = false
		Dialogue.toast("저장 파일을 읽을 수 없어요.")


func _new_game() -> void:
	_busy = true
	if GameState.has_save():
		var i := await Dialogue.choose("", "새로 시작할까요? 직접 저장하기 전까지는 기존 기록이 남아요.", ["시작하기", "취소"])
		if i != 0:
			_busy = false
			return
	Game.new_game()


func _audience() -> void:
	await _overlay(preload("res://scenes/audience/audience.tscn"))


func _settings() -> void:
	await _overlay(SETTINGS)


func _credits() -> void:
	await _overlay(CREDITS)


func _overlay(scene: PackedScene) -> void:
	_busy = true
	var focus := get_viewport().gui_get_focus_owner()
	if focus:
		focus.release_focus()
	var s := scene.instantiate()
	add_child(s)
	await s.closed
	s.queue_free()
	_busy = false
	if focus:
		focus.grab_focus()
