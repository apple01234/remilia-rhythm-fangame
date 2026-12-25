extends CanvasLayer

const SETTINGS := preload("res://scenes/settings/settings.tscn")
const CREDITS := preload("res://scenes/ending/credits.tscn")
const LIVE2D_STUDIO := preload("res://scenes/live2d/live2d_studio.tscn")
const LIVE2D_ACTOR := preload("res://scenes/live2d/live2d_actor.tscn")
const LIVE2D_REGISTRY := preload("res://data/live2d_registry.gd")
const BACKGROUND := preload("res://assets/ui/title_bg.png")
const A = preload("res://scenes/ui/arcade_theme.gd")

const TITLE_PARTNERS := ["mao", "hiyori", "natori", "rice", "remilia", "luna"]

var _buttons: Array[Button] = []
var _busy := false
@onready var _menu := VBoxContainer.new()
var _summary: Label
var _has_save := false
var _ready_done := false
var _post_fx: Dictionary = {}
var _actor_mount: Node2D = null
var _actor: Node2D = null
var _actor_id := "mao"
var _partner_chip: Button = null
var _speech_label: Label = null
var _speech_timer := 0.0
var _sway_time := 0.0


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
	_setup_title_live2d()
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

	var btn_count := 7 if _has_save else 6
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
	_add("Live2D 스튜디오", _live2d_studio)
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


func _setup_title_live2d() -> void:
	_actor_mount = Node2D.new()
	_actor_mount.position = Vector2(960, 620)
	add_child(_actor_mount)
	var saved_model := GameState.live2d_title_model
	_actor_id = saved_model if LIVE2D_REGISTRY.has_actor(saved_model) else "mao"
	_mount_title_actor(_actor_id)

	_speech_label = A.text(self, "", Rect2(760, 56, 460, 54), 16, A.INK, HORIZONTAL_ALIGNMENT_CENTER)
	_speech_label.add_theme_stylebox_override("normal", A.make_pixel_box(Color(0.11, 0.07, 0.18, 0.90), A.GOLD, 2))
	_speech_label.visible = false

	_partner_chip = Button.new()
	_partner_chip.position = Vector2(944, 656)
	_partner_chip.size = Vector2(304, 38)
	_partner_chip.focus_mode = Control.FOCUS_NONE
	_partner_chip.add_theme_font_size_override("font_size", 15)
	_partner_chip.add_theme_color_override("font_color", A.GOLD)
	_partner_chip.add_theme_stylebox_override("normal", A.make_pixel_box(Color(0.10, 0.06, 0.16, 0.90), A.CRIMSON, 2))
	_partner_chip.add_theme_stylebox_override("hover", A.make_pixel_box(A.CRIMSON.darkened(0.35), A.GOLD, 2))
	_partner_chip.add_theme_stylebox_override("pressed", A.make_pixel_box(A.CRIMSON, A.GOLD, 2))
	_partner_chip.pressed.connect(_cycle_title_partner)
	add_child(_partner_chip)
	_update_partner_chip()


func _mount_title_actor(char_id: String) -> void:
	if _actor != null and is_instance_valid(_actor):
		_actor.queue_free()
		_actor = null
	_actor_id = char_id
	_actor = LIVE2D_ACTOR.instantiate() as Node2D
	_actor_mount.add_child(_actor)
	_actor.call("setup_character", _actor_id, "", 540.0, -1)
	_actor.call("set_expression", "smile")
	_actor.call("play_motion", "idle", true)
	_update_partner_chip()


func _partner_display_name(char_id: String) -> String:
	if LIVE2D_REGISTRY.CUBISM_MODELS.has(char_id):
		return String(LIVE2D_REGISTRY.CUBISM_MODELS[char_id]["name"]).split(" (")[0]
	if LIVE2D_REGISTRY.STORY_CAST.has(char_id):
		return String(LIVE2D_REGISTRY.STORY_CAST[char_id]["name"])
	return char_id


func _update_partner_chip() -> void:
	if _partner_chip:
		_partner_chip.text = "[Live2D: %s ⇄]" % _partner_display_name(_actor_id)


func _cycle_title_partner() -> void:
	var idx := TITLE_PARTNERS.find(_actor_id)
	var next_id: String = TITLE_PARTNERS[(idx + 1) % TITLE_PARTNERS.size()]
	GameState.live2d_title_model = next_id
	GameState.save_settings()
	_mount_title_actor(next_id)
	_actor.call("play_motion", "greet", false)
	_show_title_speech("안녕! %s(이)가 타이틀 파트너로 교대했어!" % _partner_display_name(next_id), 2.4)
	Game.play_sfx("cursor", -5.0)


func _show_title_speech(msg: String, dur := 2.4) -> void:
	if _speech_label == null:
		return
	_speech_label.text = msg
	_speech_label.visible = true
	_speech_timer = dur
	if _actor != null and is_instance_valid(_actor):
		_actor.call("set_speaking", true)


func _process(delta: float) -> void:
	if _busy:
		return
	_sway_time += delta
	if _actor_mount != null and is_instance_valid(_actor_mount):
		_actor_mount.position.x = 960.0 + sin(_sway_time * 0.9) * 8.0
		_actor_mount.position.y = 620.0 + sin(_sway_time * 1.4) * 3.0
	if _speech_timer > 0.0:
		_speech_timer -= delta
		if _speech_timer <= 0.0:
			if _speech_label:
				_speech_label.visible = false
			if _actor != null and is_instance_valid(_actor):
				_actor.call("set_speaking", false)


func _exit_tree() -> void:
	if GameState.post_fx_changed.is_connected(_apply_post_fx):
		GameState.post_fx_changed.disconnect(_apply_post_fx)
	if _actor != null and is_instance_valid(_actor):
		_actor.queue_free()
	_actor = null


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
	PluginBridge.spawn_vector_ellipse(
		accent_root, Vector2(960, 310), Vector2(360, 360),
		Color(0.85, 0.12, 0.28, 0.06), Color(1.0, 0.35, 0.48, 0.22), 2.0)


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
	if event is InputEventMouseMotion and _actor != null and is_instance_valid(_actor):
		var nx := clampf((event.position.x - 960.0) / 360.0, -1.0, 1.0)
		var ny := clampf((event.position.y - 310.0) / 300.0, -1.0, 1.0)
		_actor.call("set_look_target", Vector2(nx, ny))
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var actor_rect := Rect2(760, 110, 400, 520)
		if actor_rect.has_point(event.position) and _actor != null and is_instance_valid(_actor):
			var local_pos := _actor.to_local(event.position)
			var res: Dictionary = _actor.call("trigger_tap", local_pos)
			_show_title_speech(String(res.get("line", "반가워!")), 2.5)
			Game.play_sfx("cursor", -5.0)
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
		var i: int = await Dialogue.choose("", "새로 시작할까요? 직접 저장하기 전까지는 기존 기록이 남아요.", ["시작하기", "취소"])
		if i != 0:
			_busy = false
			return
	Game.new_game()


func _live2d_studio() -> void:
	if _actor_mount:
		_actor_mount.visible = false
	if _speech_label:
		_speech_label.visible = false
	if _partner_chip:
		_partner_chip.visible = false
	await _overlay(LIVE2D_STUDIO)
	if _actor_mount:
		_actor_mount.visible = true
	if _partner_chip:
		_partner_chip.visible = true
	var target_model := GameState.live2d_title_model
	if LIVE2D_REGISTRY.has_actor(target_model) and target_model != _actor_id:
		_mount_title_actor(target_model)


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
