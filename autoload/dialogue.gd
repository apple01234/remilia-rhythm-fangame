extends CanvasLayer
## 알만툴 스타일 대화창. 사용법:
##   await Dialogue.show_lines("사돌이", ["안녕!", "반가워."], Color.GOLDENROD, "lion")
##   var i: int = await Dialogue.choose("사돌이", "어디 갈래?", ["광산", "마을"], Color.GOLDENROD, "lion")
##   Dialogue.toast("100 P 획득!")  # 기다리지 않는 짧은 알림

signal _advanced
signal _chosen(index: int)

const CHARS_PER_SEC := 40.0
const LIVE2D_ACTOR := preload("res://scenes/live2d/live2d_actor.tscn")
const LIVE2D_REGISTRY := preload("res://data/live2d_registry.gd")

var is_open := false
## 테스트용: 대사를 바로 넘긴다
var auto_advance := false

var _choices: Array = []
var _choice_index := -1
var _blip_cooldown := 0.0
var _prev_visible_chars := 0
var _choice_panel := PanelContainer.new()
var _choice_list := VBoxContainer.new()
var _toast_box := VBoxContainer.new()
var _bust_mount: Node2D = null
var _bust_actor: Node2D = null
var _bust_speaker_id := ""
var _bust_lip := 0.0

@onready var _box: Control = $Box
@onready var _face: Panel = $Box/Face
var _portrait: Texture2D
var _look := {}
@onready var _name: Label = $Box/Name
@onready var _text: Label = $Box/Text
@onready var _arrow: Label = $Box/Arrow
var _arrow_icon: TextureRect = null


func _ready() -> void:
	layer = 35
	process_mode = Node.PROCESS_MODE_ALWAYS
	_box.hide()
	_box.draw.connect(ArcadeTheme.draw_quill.bind(_box, Vector2(1120, 36)))
	_box.add_theme_stylebox_override("panel", ArcadeTheme.make_pixel_box())
	_face.add_theme_stylebox_override("panel", ArcadeTheme.make_pixel_box(ArcadeTheme.SURFACE_ALT))
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_face.draw.connect(_draw_face)
	_name.add_theme_stylebox_override("normal", ArcadeTheme.make_stamp(ArcadeTheme.CRIMSON))
	_text.add_theme_color_override("font_color", ArcadeTheme.INK)
	_arrow.add_theme_color_override("font_color", ArcadeTheme.GOLD)
	var icon_tex := PluginBridge.make_input_icon_texture("interact")
	if icon_tex != null:
		_arrow.text = "다음  ▼"
		_arrow_icon = TextureRect.new()
		_arrow_icon.texture = icon_tex
		_arrow_icon.position = Vector2(1018, 125)
		_arrow_icon.size = Vector2(24, 24)
		_arrow_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_arrow_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_arrow_icon.visible = false
		_box.add_child(_arrow_icon)
	_choice_panel.add_theme_stylebox_override("panel", _box.get_theme_stylebox("panel"))
	_choice_panel.position = Vector2(760, 0)
	_choice_panel.hide()
	_choice_list.add_theme_constant_override("separation", 6)
	_choice_panel.add_child(_choice_list)
	add_child(_choice_panel)
	_bust_mount = Node2D.new()
	_bust_mount.name = "Live2DBustMount"
	_bust_mount.position = Vector2(1070, 560)
	_bust_mount.visible = false
	add_child(_bust_mount)
	move_child(_bust_mount, 0)
	_toast_box.position = Vector2(0, 16)
	_toast_box.size = Vector2(1280, 0)
	_toast_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast_box)


func _exit_tree() -> void:
	_clear_live2d_bust()


func _expressive_portrait(speaker_id: String, text: String) -> Texture2D:
	if speaker_id.is_empty():
		return null
	if speaker_id == "remilia":
		for soft_kw in ["고마워", "즐거웠", "또 와", "기다릴게"]:
			if text.contains(soft_kw):
				var chibi := ArcadeTheme.sprite("portraits", "remilia_chibi")
				if chibi != null:
					return chibi
	for kw in ["!", "?", "쇼타임", "덤벼", "월척", "승급", "최고"]:
		if text.contains(kw):
			var alt := ArcadeTheme.sprite("portraits", speaker_id + "_alt")
			if alt != null:
				return alt
	return ArcadeTheme.sprite("portraits", speaker_id)


func show_lines(speaker: String, lines: Array, face_color: Color = Color.DIM_GRAY, speaker_id := "", mood := "") -> void:
	is_open = true
	layer = maxi(35, Ui.top_layer() + 4)
	_focus_active_field()
	_set_speaker(speaker, face_color, speaker_id, mood)
	_box.show()
	for line in lines:
		var line_str := _format_dialogue_text(String(line))
		if speaker_id == "lion" and mood.is_empty():
			Game.set_dialogue_audio(_infer_lion_mood(line_str))
		var expr := _expressive_portrait(speaker_id, line_str)
		if expr != null:
			_portrait = expr
			_face.queue_redraw()
		_update_live2d_bust_expr(line_str, mood)
		_arrow.hide()
		if _arrow_icon:
			_arrow_icon.hide()
		_text.text = line_str
		_text.visible_ratio = 0.0
		_prev_visible_chars = 0
		_blip_cooldown = 0.0
		if auto_advance:
			await get_tree().process_frame
		else:
			await _advanced
	_box.hide()
	_hide_live2d_bust()
	# 대화를 닫은 키 입력이 같은 프레임에 다시 조사로 처리되지 않도록 한 프레임 쉰다.
	_release_active_field()
	await get_tree().process_frame
	is_open = false
	_restore_music.call_deferred()


## 선택지. 고른 번호(0부터)를 돌려준다. X를 누르면 마지막 선택지.
func choose(speaker: String, question: String, options: Array, face_color: Color = Color.DIM_GRAY, speaker_id := "", mood := "", initial_choice := 0) -> int:
	is_open = true
	layer = maxi(35, Ui.top_layer() + 4)
	_focus_active_field()
	_set_speaker(speaker, face_color, speaker_id, mood)
	question = _format_dialogue_text(question)
	if speaker_id == "lion" and mood.is_empty():
		Game.set_dialogue_audio(_infer_lion_mood(question))
	var expr := _expressive_portrait(speaker_id, question)
	if expr != null:
		_portrait = expr
		_face.queue_redraw()
	_update_live2d_bust_expr(question, mood)
	_box.show()
	_text.text = question
	_text.visible_ratio = 1.0
	_arrow.hide()
	if _arrow_icon:
		_arrow_icon.hide()
	_choices = options
	_choice_index = initial_choice
	for c in _choice_list.get_children():
		_choice_list.remove_child(c)
		c.queue_free()
	for o in options:
		var l := Label.new()
		l.custom_minimum_size = Vector2(228, 34 if options.size() > 10 else 38)
		l.add_theme_font_size_override("font_size", 20)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_choice_list.add_child(l)
	_refresh_choices()
	_choice_panel.reset_size()
	await get_tree().process_frame
	_choice_panel.reset_size()
	_choice_panel.position = Vector2(1226 - _choice_panel.size.x, 480 - _choice_panel.size.y)
	_choice_panel.show()
	var picked: int
	if auto_advance:
		await get_tree().process_frame
		picked = auto_choice.call(question, options)
	else:
		picked = await _chosen
	_choices = []
	_choice_panel.hide()
	_box.hide()
	_hide_live2d_bust()
	_release_active_field()
	await get_tree().process_frame
	is_open = false
	_restore_music.call_deferred()
	return picked


## 테스트에서 바꿔 끼우는 자동 선택 (기본: 첫 번째)
var auto_choice: Callable = func(_q, _o): return 0


func toast(text: String, seconds := 2.2) -> void:
	var l := Label.new()
	l.add_theme_stylebox_override("normal", ArcadeTheme.make_pixel_box())
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", ArcadeTheme.GOLD)
	_toast_box.add_child(l)
	var tween := l.create_tween()
	tween.tween_interval(seconds)
	tween.tween_property(l, "modulate:a", 0.0, 0.4)
	tween.tween_callback(l.queue_free)


func _restore_music() -> void:
	if not is_open:
		Game.set_dialogue_audio("normal")


func _infer_lion_mood(text: String) -> String:
	for kw in ["쇼타임", "폭사", "크하", "푸하", "하하", "놀려", "꼴", "박살", "구경", "팝콘", "웰컴", "빵터"]:
		if text.contains(kw):
			return "showtime"
	return "silence"


func _set_speaker(speaker: String, face_color: Color, id: String, mood := "") -> void:
	if id == "lion":
		if mood == "showtime":
			Game.set_dialogue_audio("showtime")
		else:
			Game.set_dialogue_audio("silence")
	else:
		Game.set_dialogue_audio("normal")
	_name.visible = speaker != ""
	_name.text = speaker
	_name.size.x = maxf(136, _name.get_minimum_size().x + 20)
	_face.visible = _name.visible
	_portrait = ArcadeTheme.sprite("portraits", id)
	_look = Cast.get_person(id) if id != "" else {"body": face_color}
	_face.queue_redraw()
	_text.offset_left = 166.0 if _face.visible else 32.0
	_show_live2d_bust(id, mood)


func _show_live2d_bust(speaker_id: String, mood := "") -> void:
	if _bust_mount == null:
		return
	if auto_advance or not GameState.live2d_dialogue_bust or speaker_id.is_empty() or not LIVE2D_REGISTRY.has_genuine_live2d(speaker_id):
		_hide_live2d_bust()
		return
	if _bust_actor == null or not is_instance_valid(_bust_actor) or _bust_speaker_id != speaker_id:
		_clear_live2d_bust()
		_bust_speaker_id = speaker_id
		_bust_actor = LIVE2D_ACTOR.instantiate() as Node2D
		_bust_mount.add_child(_bust_actor)
		_bust_actor.call("setup_character", speaker_id, "", 390.0, 0)
	_bust_mount.visible = true
	_bust_mount.modulate.a = 1.0
	_bust_lip = 0.0
	_update_live2d_bust_expr("", mood)


func _update_live2d_bust_expr(text: String, mood := "") -> void:
	if _bust_actor == null or not is_instance_valid(_bust_actor) or not _bust_mount.visible:
		return
	var expr := "normal"
	match mood.to_lower():
		"showtime", "cheer": expr = "cheer"
		"angry", "battle": expr = "angry"
		"shock": expr = "shock"
		"sad": expr = "sad"
		"blush": expr = "blush"
		"smug": expr = "smug"
		"smile": expr = "smile"
		_:
			if text.contains("화났") or text.contains("각오") or text.contains("덤벼"):
				expr = "angry"
			elif text.contains("?") and text.contains("!"):
				expr = "shock"
			elif text.contains("고마워") or text.contains("반가워") or text.contains("최고") or text.contains("축하"):
				expr = "smile"
			elif text.contains("쇼타임") or text.contains("월척") or text.contains("승급"):
				expr = "cheer"
			elif text.contains("미안") or text.contains("아쉽") or text.contains("슬프"):
				expr = "sad"
	_bust_actor.call("set_expression", expr)


func _hide_live2d_bust() -> void:
	_bust_lip = 0.0
	if _bust_actor != null and is_instance_valid(_bust_actor):
		_bust_actor.call("set_lip_sync", 0.0)
		_bust_actor.call("set_speaking", false)
	if _bust_mount != null:
		_bust_mount.visible = false


func _clear_live2d_bust() -> void:
	if _bust_actor != null and is_instance_valid(_bust_actor):
		_bust_actor.queue_free()
	_bust_actor = null
	_bust_speaker_id = ""
	if _bust_mount != null:
		_bust_mount.visible = false


func _draw_face() -> void:
	if _portrait:
		_face.draw_texture_rect(_portrait, Rect2(4, 4, 116, 116), false)
	else:
		Cast.draw_person(_face, _look, Vector2i.DOWN, 1.5, 0, Vector2(62, 72))


func _refresh_choices() -> void:
	for i in _choice_list.get_child_count():
		var label: Label = _choice_list.get_child(i)
		var active := i == _choice_index
		label.text = ("▶  " if active else "    ") + str(_choices[i])
		label.add_theme_stylebox_override("normal", ArcadeTheme.make_stamp(ArcadeTheme.CRIMSON if active else ArcadeTheme.SURFACE))
		label.add_theme_color_override("font_color", Color.WHITE if active else ArcadeTheme.INK_MUTED)


func _process(delta: float) -> void:
	if _bust_actor != null and is_instance_valid(_bust_actor) and _bust_mount != null and _bust_mount.visible:
		_bust_lip = move_toward(_bust_lip, 0.0, delta * 5.2)
		_bust_actor.call("set_lip_sync", _bust_lip)
	if not _box.visible or not _choices.is_empty():
		return
	_blip_cooldown = maxf(0.0, _blip_cooldown - delta)
	var total := _text.get_total_character_count()
	if total > 0 and _text.visible_ratio < 1.0:
		_text.visible_ratio = minf(1.0, _text.visible_ratio + CHARS_PER_SEC * delta / total)
		var shown := int(floor(_text.visible_ratio * total))
		if shown > _prev_visible_chars:
			_prev_visible_chars = shown
			_bust_lip = clampf(0.42 + 0.48 * absf(sin(float(shown) * 1.4)), 0.0, 0.95)
			if _blip_cooldown <= 0.0 and not auto_advance:
				Game.play_sfx("dialogue_blip", -8.0, randf_range(0.95, 1.07))
				_blip_cooldown = 0.055
	_arrow.visible = _text.visible_ratio >= 1.0
	if _arrow_icon:
		_arrow_icon.visible = _arrow.visible


func _input(event: InputEvent) -> void:
	if not _box.visible or event.is_echo():
		return
	if not _choices.is_empty():
		var key_used := true
		if event.is_action_pressed("move_up"):
			_choice_index = (_choice_index - 1 + _choices.size()) % _choices.size()
			_refresh_choices()
			Game.play_sfx("cursor", -4.0)
		elif event.is_action_pressed("move_down"):
			_choice_index = (_choice_index + 1) % _choices.size()
			_refresh_choices()
			Game.play_sfx("cursor", -4.0)
		elif event.is_action_pressed("interact"):
			Game.play_sfx("confirm", -3.0)
			_chosen.emit(_choice_index)
		elif event.is_action_pressed("cancel"):
			Game.play_sfx("cancel", -3.0)
			_chosen.emit(_choices.size() - 1)
		else:
			key_used = false
		if key_used:
			get_viewport().set_input_as_handled()
		return
	if not event.is_action_pressed("interact"):
		return
	get_viewport().set_input_as_handled()
	if _text.visible_ratio < 1.0:
		_text.visible_ratio = 1.0
	else:
		Game.play_sfx("confirm", -6.0)
		_advanced.emit()


func _active_field() -> Node:
	if Game == null or Game.field == null or not is_instance_valid(Game.field):
		return null
	return Game.field if Game.field.is_inside_tree() else null


func _focus_active_field() -> void:
	var f := _active_field()
	if f == null or not f.has_method("focus_camera") or not ("player" in f) or f.player == null:
		return
	var p: Node2D = f.player
	var focus_pos := p.global_position
	var front_cell: Vector2i = Field.pos_to_cell(p.position) + p.facing
	var target = f.actor_at(front_cell) if f.has_method("actor_at") else null
	if target is Node2D:
		focus_pos = p.global_position.lerp((target as Node2D).global_position, 0.5)
	f.focus_camera(focus_pos, 0.14)


func _release_active_field() -> void:
	var f := _active_field()
	if f != null and f.has_method("clear_camera_focus"):
		f.clear_camera_focus()


func _format_dialogue_text(raw: String) -> String:
	var out := raw
	if out.contains("{keys}"):
		out = out.replace("{keys}", GameState.key_text(GameState.active_4k_key_names()))
	return out.replace("{player}", GameState.player_name()) if out.contains("{player}") else out


## Dialogue Manager 플러그인의 .dialogue 리소스를 게임 전용 픽셀아트 대화창으로 실행한다.
func play_resource(res_path: String, title := "start", extra_game_states: Array = []) -> void:
	var dm := get_node_or_null("/root/DialogueManager")
	if dm == null or not ResourceLoader.exists(res_path):
		push_warning("DialogueManager 플러그인 또는 리소스를 찾을 수 없습니다: %s" % res_path)
		return
	var res := load(res_path)
	if res == null:
		return
	var states := extra_game_states.duplicate()
	if not states.has(GameState):
		states.append(GameState)
	var line = await dm.call("get_next_dialogue_line", res, title, states)
	while line != null:
		var sp_name := String(line.get("character")) if "character" in line else ""
		var sp_id := _speaker_id_from_name(sp_name)
		var sp_col := Cast.color_of(sp_id) if not sp_id.is_empty() else Color.DIM_GRAY
		var text_str := String(line.get("text")) if "text" in line else ""
		var raw_responses: Array = line.get("responses") if "responses" in line else []
		var responses: Array = []
		for r in raw_responses:
			if "is_allowed" in r and not bool(r.get("is_allowed")):
				continue
			responses.append(r)
		if not responses.is_empty():
			var labels: Array = []
			for r in responses:
				labels.append(_format_dialogue_text(String(r.get("text")) if "text" in r else str(r)))
			var pick: int = await choose(sp_name, text_str, labels, sp_col, sp_id)
			var next_id := String(responses[clampi(pick, 0, responses.size() - 1)].get("next_id"))
			line = await dm.call("get_next_dialogue_line", res, next_id, states)
		else:
			if not text_str.is_empty():
				await show_lines(sp_name, [text_str], sp_col, sp_id)
			var next_id := String(line.get("next_id")) if "next_id" in line else ""
			if next_id.is_empty():
				break
			line = await dm.call("get_next_dialogue_line", res, next_id, states)


func _speaker_id_from_name(sp_name: String) -> String:
	if sp_name.is_empty():
		return ""
	if sp_name == "레밀리아":
		return "remilia"
	for id: String in Cast.PEOPLE:
		if String(Cast.PEOPLE[id].get("name", "")) == sp_name:
			return id
	return ""
