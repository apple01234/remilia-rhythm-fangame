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
var _post_fx: Dictionary = {}


func _ready() -> void:
	layer = 0
	Game.play_bgm("title")
	var bg := TextureRect.new()
	bg.texture = BACKGROUND
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(bg)
	_setup_vector_accents()
	_apply_post_fx()
	GameState.post_fx_changed.connect(_apply_post_fx)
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
			Rect2(74, 58 + i * 96, 620, 122), [54, 98][i], [A.INK, A.RED][i])
		logo.add_theme_font_override("font", face)
		logo.add_theme_color_override("font_shadow_color", Color("#731a35"))
		logo.add_theme_constant_override("shadow_offset_y", 6)
		logo.add_theme_constant_override("shadow_offset_x", 4)
	var sub := A.text(self, "REMILIA 비공식 팬게임", Rect2(78, 294, 500, 32), 21, A.INK_MUTED)
	sub.add_theme_color_override("font_shadow_color", A.BG_SHADOW)
	sub.add_theme_constant_override("shadow_offset_x", 2)
	sub.add_theme_constant_override("shadow_offset_y", 2)

	var btn_count := 6 if _has_save else 5
	var panel := PanelContainer.new()
	panel.position = Vector2(76, 636 - btn_count * 41 - 14)
	panel.custom_minimum_size.x = 294
	panel.add_theme_stylebox_override("panel", A.make_pixel_box(A.SURFACE, A.CRIMSON, 3))
	add_child(panel)
	_menu.add_theme_constant_override("separation", 2)
	panel.add_child(_menu)
	_summary = A.text(self, "", Rect2(384, panel.position.y + 6, 460, 42), 15, A.INK, HORIZONTAL_ALIGNMENT_CENTER)
	var sum_box := A.make_pixel_box(Color(0.08, 0.05, 0.13, 0.88), A.BORDER, 1)
	sum_box.content_margin_left = 10
	sum_box.content_margin_right = 10
	sum_box.content_margin_top = 4
	sum_box.content_margin_bottom = 4
	_summary.add_theme_stylebox_override("normal", sum_box)
	_summary.clip_text = false
	_summary.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_summary.visible = false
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
	var hint_bg := PanelContainer.new()
	hint_bg.position = Vector2(76, 654)
	var hbox_style := A.make_pixel_box(Color(0.08, 0.05, 0.13, 0.82), A.BORDER, 1)
	hbox_style.content_margin_left = 12
	hbox_style.content_margin_right = 12
	hbox_style.content_margin_top = 5
	hbox_style.content_margin_bottom = 5
	hint_bg.add_theme_stylebox_override("panel", hbox_style)
	hint_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint_bg)
	var hint := Ui.hint_bar([
		[["move_up", "move_down"], "선택", "↑↓"],
		["interact", "결정", "Z"],
	], 18, A.INK)
	hint_bg.add_child(hint)


func _exit_tree() -> void:
	if GameState.post_fx_changed.is_connected(_apply_post_fx):
		GameState.post_fx_changed.disconnect(_apply_post_fx)


func _apply_post_fx() -> void:
	if _post_fx.has("root") and is_instance_valid(_post_fx["root"]):
		var old_fx: Node = _post_fx["root"]
		old_fx.queue_free()
		if old_fx.get_parent() == self:
			remove_child(old_fx)
	_post_fx = PluginBridge.setup_post_process(self, {
		"bloom": 0.20, "bloom_threshold": 0.86, "vignette": 0.18,
		"grade": {"exposure": 1.03, "contrast": 1.07, "saturation": 1.06, "tint": Color(1.03, 0.96, 1.00)},
	}, GameState.post_fx_mode)


## ScalableVectorShape2D로 타이틀 상단·판정선 엠블럼 곡선 장식을 그린다
func _setup_vector_accents() -> void:
	if not PluginBridge.has_vector_shapes():
		return
	var accent_root := Node2D.new()
	accent_root.name = "TitleVectorAccents"
	add_child(accent_root)
	PluginBridge.spawn_vector_curve(
		accent_root,
		PackedVector2Array([Vector2(66, 284), Vector2(280, 282), Vector2(560, 282), Vector2(680, 250)]),
		Color(A.CRIMSON, 0.75), 3.0)
	PluginBridge.spawn_vector_curve(
		accent_root,
		PackedVector2Array([Vector2(66, 290), Vector2(260, 290), Vector2(468, 288), Vector2(576, 276)]),
		Color(A.GOLD, 0.45), 1.8)


func _draw_mark(canvas: Control) -> void:
	# 타이틀 아래의 4키 판정선
	canvas.draw_rect(Rect2(76, 280, 390, 4), A.CRIMSON)
	for i in 4:
		canvas.draw_rect(Rect2(474 + 20 * i, 274, 14, 10), [A.INK, A.RED, A.RED, A.INK][i])


func _add(caption: String, action: Callable) -> void:
	var b := Button.new()
	b.text = "      " + caption
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.y = 39
	b.add_theme_font_size_override("font_size", 21)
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
		_summary.visible = not _summary.text.is_empty()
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
		var i: int = await Dialogue.choose("", "새 게임을 저장하거나 전투 승리 후 자동 저장하면 기존 기록을 덮어씁니다. 새로 시작할까요?", ["시작하기", "취소"])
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
