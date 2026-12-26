extends CanvasLayer
## Live2D 시네마틱 컷씬 플레이어.
## - 상/하 72px 레터박스 슬라이드
## - 배경 + 그라디언트 비네트 + 파티클 + impact/flash 스피드라인
## - 카메라 줌/셰이크/플래시 큐
## - 챕터 타이틀 배너
## - 멀티 슬롯(left/center/right) Live2DActor 무대, 발화자 스포트라이트, 시선 추적, 실시간 립싱크
## - 사돌이(lion) 오디오 규칙: 명시적 mood == "showtime" 외 기본 "silence"
## - 조작: Z/Enter/클릭 진행, X/ESC 스킵, A 자동재생 토글, L 대화 로그

signal finished(skipped: bool)

const ACTOR_SCENE := preload("res://scenes/live2d/live2d_actor.tscn")
const ARCADE_THEME := preload("res://scenes/ui/arcade_theme.gd")
const CAST_SCRIPT := preload("res://data/cast.gd")

const LETTERBOX_H := 72.0
const VIEW_W := 1280.0
const VIEW_H := 720.0
const CHARS_PER_SEC := 42.0
const AUTO_HOLD_SEC := 1.45

const SLOT_POS := {
	"left": Vector2(290.0, 638.0),
	"center": Vector2(640.0, 638.0),
	"right": Vector2(990.0, 638.0),
}
const SLOT_NORM_X := {
	"left": -0.7,
	"center": 0.0,
	"right": 0.7,
}

var _cutscene_id := ""
var _data: Dictionary = {}
var _steps: Array = []
var _step_idx := 0
var _force_cast_mode := -1
var _accent := Color("#d9384a")
var _playing := false
var _closing := false
var _waiting_advance := false
var _advance_requested := false
var _skip_requested := false
var _auto_mode := false
var _auto_timer := 0.0
var _history_open := false
var _history: Array = []

var _prev_bgm_id := ""
var _bgm_changed := false

# Stage & UI nodes
var _stage_root: Control
var _backdrop: TextureRect
var _overlay: Control
var _particles_layer: Control
var _actor_stage: Node2D
var _flash_rect: ColorRect
var _bar_top: ColorRect
var _bar_bottom: ColorRect
var _banner: Panel
var _banner_chapter: Label
var _banner_title: Label
var _mode_badge: Label
var _progress_lbl: Label
var _btn_auto: Button
var _btn_log: Button
var _btn_skip: Button
var _dialogue_box: Panel
var _name_lbl: Label
var _text_lbl: Label
var _arrow_lbl: Label
var _history_panel: Panel
var _history_list: VBoxContainer
var _history_scroll: ScrollContainer

# Live actors keyed by slot ("left", "center", "right")
var _slots: Dictionary = {}
var _slot_char_ids: Dictionary = {}
var _active_slot := ""

# Camera & FX state
var _cam_zoom := 1.0
var _cam_target_zoom := 1.0
var _cam_shake := 0.0
var _speedline_alpha := 0.0
var _flash_alpha := 0.0
var _flash_color := Color.WHITE
var _fx_time := 0.0
var _blip_cooldown := 0.0
var _prev_visible_chars := 0
var _lip_phase := 0.0
var _motes: Array = []

var _built := false
var _bg_cache: Dictionary = {}


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	_init_motes()
	_build_ui()


func _exit_tree() -> void:
	_clear_all_actors()


func _init_motes() -> void:
	_motes.clear()
	for i in range(28):
		_motes.append({
			"pos": Vector2(randf() * VIEW_W, randf() * VIEW_H),
			"vel": Vector2(randf_range(-16.0, 16.0), randf_range(-34.0, -10.0)),
			"size": randf_range(2.0, 5.5),
			"phase": randf() * TAU,
			"kind": i % 3,
		})


func _build_ui() -> void:
	if _built:
		return
	_built = true

	# Camera-transformable root
	_stage_root = Control.new()
	_stage_root.name = "StageRoot"
	_stage_root.position = Vector2.ZERO
	_stage_root.size = Vector2(VIEW_W, VIEW_H)
	_stage_root.pivot_offset = Vector2(VIEW_W * 0.5, VIEW_H * 0.5)
	_stage_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_stage_root)

	# Dark base behind backdrop
	var bg_base := ColorRect.new()
	bg_base.color = Color(0.03, 0.02, 0.06, 1.0)
	bg_base.position = Vector2(-40, -40)
	bg_base.size = Vector2(VIEW_W + 80, VIEW_H + 80)
	bg_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_root.add_child(bg_base)

	# Backdrop texture
	_backdrop = TextureRect.new()
	_backdrop.name = "Backdrop"
	_backdrop.position = Vector2(-24, -24)
	_backdrop.size = Vector2(VIEW_W + 48, VIEW_H + 48)
	_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_backdrop.modulate = Color(0.76, 0.72, 0.84, 1.0)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_root.add_child(_backdrop)

	# Gradient & cinematic vignette overlay
	_overlay = Control.new()
	_overlay.name = "BackdropOverlay"
	_overlay.position = Vector2.ZERO
	_overlay.size = Vector2(VIEW_W, VIEW_H)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	_stage_root.add_child(_overlay)

	# Multi-slot Live2D actor stage
	_actor_stage = Node2D.new()
	_actor_stage.name = "ActorStage"
	_actor_stage.z_index = 5
	_stage_root.add_child(_actor_stage)

	# Floating embers/stars & impact speedlines
	_particles_layer = Control.new()
	_particles_layer.name = "ParticlesLayer"
	_particles_layer.position = Vector2.ZERO
	_particles_layer.size = Vector2(VIEW_W, VIEW_H)
	_particles_layer.z_index = 18
	_particles_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_particles_layer.draw.connect(_draw_particles)
	_stage_root.add_child(_particles_layer)

	# Flash layer
	_flash_rect = ColorRect.new()
	_flash_rect.name = "FlashRect"
	_flash_rect.position = Vector2.ZERO
	_flash_rect.size = Vector2(VIEW_W, VIEW_H)
	_flash_rect.z_index = 35
	_flash_rect.color = Color(1, 1, 1, 0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash_rect)

	# Letterbox bars (animated sliding in/out)
	_bar_top = ColorRect.new()
	_bar_top.name = "LetterboxTop"
	_bar_top.position = Vector2(0, -LETTERBOX_H)
	_bar_top.size = Vector2(VIEW_W, LETTERBOX_H)
	_bar_top.z_index = 40
	_bar_top.color = Color(0.03, 0.02, 0.05, 0.98)
	_bar_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bar_top)

	var top_rule := ColorRect.new()
	top_rule.position = Vector2(0, LETTERBOX_H - 2)
	top_rule.size = Vector2(VIEW_W, 2)
	top_rule.color = Color(0.85, 0.22, 0.29, 0.65)
	top_rule.name = "TopAccent"
	top_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_top.add_child(top_rule)

	_bar_bottom = ColorRect.new()
	_bar_bottom.name = "LetterboxBottom"
	_bar_bottom.position = Vector2(0, VIEW_H)
	_bar_bottom.size = Vector2(VIEW_W, LETTERBOX_H)
	_bar_bottom.z_index = 40
	_bar_bottom.color = Color(0.03, 0.02, 0.05, 0.98)
	_bar_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bar_bottom)

	var bot_rule := ColorRect.new()
	bot_rule.position = Vector2(0, 0)
	bot_rule.size = Vector2(VIEW_W, 2)
	bot_rule.color = Color(0.85, 0.22, 0.29, 0.45)
	bot_rule.name = "BotAccent"
	bot_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_bottom.add_child(bot_rule)

	# Top bar HUD (lives inside _bar_top so it slides smoothly with the letterbox)
	_mode_badge = Label.new()
	_mode_badge.position = Vector2(24, 20)
	_mode_badge.size = Vector2(180, 32)
	_mode_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mode_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_mode_badge.add_theme_font_size_override("font_size", 15)
	_mode_badge.add_theme_color_override("font_color", Color.WHITE)
	_mode_badge.add_theme_stylebox_override("normal", ARCADE_THEME.make_stamp(ARCADE_THEME.SURFACE_ALT))
	_mode_badge.text = "Live2D Rig"
	_bar_top.add_child(_mode_badge)

	_progress_lbl = Label.new()
	_progress_lbl.position = Vector2(218, 20)
	_progress_lbl.size = Vector2(140, 32)
	_progress_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_progress_lbl.add_theme_font_size_override("font_size", 16)
	_progress_lbl.add_theme_color_override("font_color", ARCADE_THEME.INK_MUTED)
	_progress_lbl.text = "1 / 1"
	_bar_top.add_child(_progress_lbl)

	_btn_auto = _make_hud_button("[A] 자동 OFF", Vector2(852, 18), Vector2(138, 36))
	_btn_auto.pressed.connect(_toggle_auto)
	_bar_top.add_child(_btn_auto)

	_btn_log = _make_hud_button("[L] 로그", Vector2(1000, 18), Vector2(114, 36))
	_btn_log.pressed.connect(_toggle_history)
	_bar_top.add_child(_btn_log)

	_btn_skip = _make_hud_button("[X] 스킵", Vector2(1124, 18), Vector2(132, 36))
	_btn_skip.pressed.connect(_request_skip)
	_bar_top.add_child(_btn_skip)

	# Title banner card
	_banner = Panel.new()
	_banner.name = "ChapterBanner"
	_banner.position = Vector2(360, 118)
	_banner.size = Vector2(560, 108)
	_banner.z_index = 45
	_banner.modulate.a = 0.0
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.add_theme_stylebox_override("panel", ARCADE_THEME.make_pixel_box(Color(0.06, 0.04, 0.10, 0.90), _accent, 2))
	add_child(_banner)

	_banner_chapter = Label.new()
	_banner_chapter.position = Vector2(20, 14)
	_banner_chapter.size = Vector2(520, 28)
	_banner_chapter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_chapter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_chapter.add_theme_font_size_override("font_size", 16)
	_banner_chapter.add_theme_color_override("font_color", ARCADE_THEME.GOLD)
	_banner.add_child(_banner_chapter)

	_banner_title = Label.new()
	_banner_title.position = Vector2(20, 46)
	_banner_title.size = Vector2(520, 46)
	_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_title.add_theme_font_size_override("font_size", 32)
	_banner_title.add_theme_color_override("font_color", ARCADE_THEME.INK)
	_banner.add_child(_banner_title)

	# Dialogue box (matching ArcadeTheme, sits cleanly above 72px bottom letterbox)
	_dialogue_box = Panel.new()
	_dialogue_box.name = "DialogueBox"
	_dialogue_box.position = Vector2(96, 482)
	_dialogue_box.size = Vector2(1088, 160)
	_dialogue_box.z_index = 50
	_dialogue_box.modulate.a = 0.0
	_dialogue_box.mouse_filter = Control.MOUSE_FILTER_STOP
	_dialogue_box.add_theme_stylebox_override("panel", ARCADE_THEME.make_pixel_box(Color(0.08, 0.06, 0.13, 0.95), ARCADE_THEME.BORDER, 3))
	add_child(_dialogue_box)

	_name_lbl = Label.new()
	_name_lbl.name = "Nameplate"
	_name_lbl.position = Vector2(24, -22)
	_name_lbl.size = Vector2(180, 38)
	_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name_lbl.add_theme_font_size_override("font_size", 21)
	_name_lbl.add_theme_color_override("font_color", Color.WHITE)
	_name_lbl.add_theme_stylebox_override("normal", ARCADE_THEME.make_stamp(_accent))
	_dialogue_box.add_child(_name_lbl)

	_text_lbl = Label.new()
	_text_lbl.name = "DialogueText"
	_text_lbl.position = Vector2(36, 28)
	_text_lbl.size = Vector2(1016, 98)
	_text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_text_lbl.add_theme_font_size_override("font_size", 24)
	_text_lbl.add_theme_constant_override("line_spacing", 8)
	_text_lbl.add_theme_color_override("font_color", ARCADE_THEME.INK)
	_dialogue_box.add_child(_text_lbl)

	_arrow_lbl = Label.new()
	_arrow_lbl.name = "ContinueArrow"
	_arrow_lbl.position = Vector2(920, 122)
	_arrow_lbl.size = Vector2(142, 30)
	_arrow_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_arrow_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_arrow_lbl.add_theme_font_size_override("font_size", 18)
	_arrow_lbl.add_theme_color_override("font_color", ARCADE_THEME.GOLD)
	_arrow_lbl.text = "다음  ▼"
	_arrow_lbl.visible = false
	_dialogue_box.add_child(_arrow_lbl)

	# Bottom bar subtle control legend
	var hint := Label.new()
	hint.position = Vector2(28, 22)
	hint.size = Vector2(1224, 28)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color(0.76, 0.72, 0.84, 0.82))
	hint.text = "Z / Enter / 클릭: 진행    A: 자동재생    L: 로그    X / ESC: 스킵"
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_bottom.add_child(hint)

	# History overlay
	_history_panel = Panel.new()
	_history_panel.name = "HistoryOverlay"
	_history_panel.position = Vector2(160, 88)
	_history_panel.size = Vector2(960, 540)
	_history_panel.z_index = 80
	_history_panel.visible = false
	_history_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_history_panel.add_theme_stylebox_override("panel", ARCADE_THEME.make_pixel_box(Color(0.06, 0.04, 0.10, 0.96), ARCADE_THEME.GOLD, 2))
	add_child(_history_panel)

	var h_title := Label.new()
	h_title.position = Vector2(28, 16)
	h_title.size = Vector2(600, 36)
	h_title.add_theme_font_size_override("font_size", 24)
	h_title.add_theme_color_override("font_color", ARCADE_THEME.GOLD)
	h_title.text = "대화 로그"
	_history_panel.add_child(h_title)

	var h_close := _make_hud_button("닫기 [L/X]", Vector2(800, 14), Vector2(136, 36))
	h_close.pressed.connect(_toggle_history)
	_history_panel.add_child(h_close)

	_history_scroll = ScrollContainer.new()
	_history_scroll.position = Vector2(28, 66)
	_history_scroll.size = Vector2(904, 446)
	_history_panel.add_child(_history_scroll)

	_history_list = VBoxContainer.new()
	_history_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_history_list.add_theme_constant_override("separation", 10)
	_history_scroll.add_child(_history_list)


func _make_hud_button(label: String, pos: Vector2, sz: Vector2) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.position = pos
	btn.size = sz
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 15)
	btn.add_theme_color_override("font_color", ARCADE_THEME.INK)
	btn.add_theme_color_override("font_hover_color", ARCADE_THEME.GOLD)
	btn.add_theme_stylebox_override("normal", ARCADE_THEME.make_pixel_box(ARCADE_THEME.SURFACE, ARCADE_THEME.BORDER, 1))
	btn.add_theme_stylebox_override("hover", ARCADE_THEME.make_pixel_box(ARCADE_THEME.SURFACE_ALT, ARCADE_THEME.GOLD, 1))
	btn.add_theme_stylebox_override("pressed", ARCADE_THEME.make_pixel_box(ARCADE_THEME.CRIMSON, ARCADE_THEME.GOLD, 1))
	return btn


func play_data(data: Dictionary, force_cast_mode := -1) -> void:
	if not _built:
		_build_ui()
	_data = data
	_cutscene_id = String(data.get("id", ""))
	_steps = data.get("steps", [])
	_step_idx = 0
	_force_cast_mode = force_cast_mode
	_accent = Color(String(data.get("accent", "#d9384a")))
	_playing = true
	_closing = false
	_skip_requested = false
	_history_open = false
	_history.clear()
	_clear_history_ui()
	_cam_zoom = 1.0
	_cam_target_zoom = 1.0
	_cam_shake = 0.0
	_speedline_alpha = 0.0
	_flash_alpha = 0.0

	# Update accent colors on letterbox rules and banner
	var top_rule := _bar_top.get_node_or_null("TopAccent") as ColorRect
	if top_rule:
		top_rule.color = Color(_accent.r, _accent.g, _accent.b, 0.85)
	var bot_rule := _bar_bottom.get_node_or_null("BotAccent") as ColorRect
	if bot_rule:
		bot_rule.color = Color(_accent.r, _accent.g, _accent.b, 0.65)
	_banner.add_theme_stylebox_override("panel", ARCADE_THEME.make_pixel_box(Color(0.06, 0.04, 0.10, 0.90), _accent, 2))
	_banner_chapter.text = String(data.get("chapter", "SCENE"))
	_banner_title.text = String(data.get("title", ""))

	# Load backdrop
	_set_backdrop(String(data.get("bg", "")))

	# Capture & switch BGM if cutscene specifies one
	var game_node := _get_game()
	_prev_bgm_id = ""
	_bgm_changed = false
	if game_node != null:
		var cur_id = game_node.get("_bgm_id")
		_prev_bgm_id = String(cur_id) if cur_id != null else ""
		var target_bgm := String(data.get("bgm", ""))
		if not target_bgm.is_empty() and target_bgm != _prev_bgm_id:
			game_node.call("play_bgm", target_bgm)
			_bgm_changed = true

	_update_cast_mode_badge()
	_update_auto_button()

	# Slide in letterboxes + fade in dialogue box
	var intro_tw := create_tween().set_parallel(true)
	intro_tw.tween_property(_bar_top, "position:y", 0.0, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	intro_tw.tween_property(_bar_bottom, "position:y", VIEW_H - LETTERBOX_H, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	intro_tw.tween_property(_dialogue_box, "modulate:a", 1.0, 0.28).set_delay(0.12)

	# Show chapter title banner briefly
	_show_title_banner()

	if _steps.is_empty():
		await get_tree().process_frame
		await _finish(false)
		return

	for i in range(_steps.size()):
		if _skip_requested or not is_inside_tree():
			break
		_step_idx = i
		_progress_lbl.text = "%d / %d" % [i + 1, _steps.size()]
		await _run_step(_steps[i])

	await _finish(_skip_requested)


func _show_title_banner() -> void:
	if _banner_title.text.is_empty() and _banner_chapter.text.is_empty():
		return
	_banner.modulate.a = 0.0
	_banner.position.y = 98.0
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_banner, "modulate:a", 1.0, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_banner, "position:y", 118.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(1.65)
	tw.chain().tween_property(_banner, "modulate:a", 0.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _run_step(step: Dictionary) -> void:
	var speaker_id := String(step.get("speaker", ""))
	var slot := String(step.get("slot", ""))
	var text := _format_text(String(step.get("text", "")))
	var expr := String(step.get("expr", "normal"))
	var motion := String(step.get("motion", ""))
	var fx := String(step.get("fx", ""))
	var sfx := String(step.get("sfx", ""))
	var bgm := String(step.get("bgm", ""))
	var mood := String(step.get("mood", ""))
	var hide_slots: Array = step.get("hide_slots", [])

	# Hide requested slots
	for hs in hide_slots:
		_hide_slot(String(hs))

	# Optional per-step BGM override
	var game_node := _get_game()
	if game_node != null and not bgm.is_empty():
		game_node.call("play_bgm", bgm)
		_bgm_changed = true

	# Sadol audio rule: when speaker == "lion", default "silence" unless mood == "showtime"
	if game_node != null:
		if speaker_id == "lion":
			var lion_mood := "showtime" if mood == "showtime" else "silence"
			game_node.call("set_dialogue_audio", lion_mood)
		else:
			game_node.call("set_dialogue_audio", "normal")

	# Optional SFX cue
	if game_node != null and not sfx.is_empty():
		game_node.call("play_sfx", sfx, -3.0)

	# Ensure actor is placed & animated if speaker has a slot and isn't system/narration
	var has_actor_speaker := speaker_id != "" and speaker_id != "system" and SLOT_POS.has(slot)
	if has_actor_speaker:
		_ensure_actor(slot, speaker_id)
		_active_slot = slot
		var actor: Node2D = _slots.get(slot)
		if actor != null and is_instance_valid(actor):
			if expr != "":
				actor.call("set_expression", expr)
			if motion != "" and motion != "idle":
				actor.call("play_motion", motion, false)
			elif motion == "idle":
				actor.call("play_motion", "idle", true)
			if fx == "impact":
				actor.call("react_hit", false)
			elif fx == "shake":
				actor.call("react_hit", true)
		_update_cast_mode_badge()
	else:
		_active_slot = ""

	# Update spotlight, dimming, and mutual gaze
	_update_actor_focus()

	# Apply camera / screen FX cues
	_trigger_fx(fx)

	# Update dialogue box nameplate & text
	var sp_name := ""
	var sp_color := _accent
	if speaker_id != "" and speaker_id != "system":
		sp_name = CAST_SCRIPT.name_of(speaker_id)
		sp_color = CAST_SCRIPT.color_of(speaker_id)
	_name_lbl.visible = sp_name != ""
	if sp_name != "":
		_name_lbl.text = sp_name
		_name_lbl.size.x = maxf(148.0, _name_lbl.get_minimum_size().x + 28.0)
		_name_lbl.add_theme_stylebox_override("normal", ARCADE_THEME.make_stamp(sp_color))
	_dialogue_box.add_theme_stylebox_override(
		"panel",
		ARCADE_THEME.make_pixel_box(Color(0.08, 0.06, 0.13, 0.95), sp_color if sp_name != "" else ARCADE_THEME.BORDER, 3)
	)

	_text_lbl.text = text
	_text_lbl.visible_ratio = 0.0
	_prev_visible_chars = 0
	_blip_cooldown = 0.0
	_arrow_lbl.visible = false
	_auto_timer = AUTO_HOLD_SEC
	_waiting_advance = true
	_advance_requested = false

	# Record in history overlay
	_append_history(sp_name if sp_name != "" else "내레이션", text, sp_color if sp_name != "" else ARCADE_THEME.INK_MUTED)

	# Start speaking / lip-sync on active speaker
	_set_active_speaking(has_actor_speaker)

	# Wait until user advances or skips
	while _waiting_advance and not _advance_requested and not _skip_requested and is_inside_tree():
		await get_tree().process_frame

	_waiting_advance = false
	_set_active_speaking(false)


func _set_active_speaking(active: bool) -> void:
	for s_key in _slots.keys():
		var actor: Node2D = _slots[s_key]
		if actor == null or not is_instance_valid(actor):
			continue
		var is_speaker: bool = active and String(s_key) == _active_slot
		actor.call("set_speaking", is_speaker)
		if not is_speaker:
			actor.call("set_lip_sync", 0.0)


func _ensure_actor(slot: String, char_id: String) -> void:
	if not SLOT_POS.has(slot):
		return
	var existing_id := String(_slot_char_ids.get(slot, ""))
	var existing: Node2D = _slots.get(slot)
	if existing != null and is_instance_valid(existing) and existing_id == char_id:
		if not existing.visible:
			existing.visible = true
			_animate_actor_enter(existing, slot)
		return
	if existing != null and is_instance_valid(existing):
		existing.queue_free()
	var actor := ACTOR_SCENE.instantiate() as Node2D
	if actor == null:
		return
	_actor_stage.add_child(actor)
	actor.call("setup_character", char_id, "", 540.0, _force_cast_mode)
	_slots[slot] = actor
	_slot_char_ids[slot] = char_id
	_animate_actor_enter(actor, slot)


func _animate_actor_enter(actor: Node2D, slot: String) -> void:
	var target: Vector2 = SLOT_POS[slot]
	var offset := Vector2(0.0, 42.0)
	if slot == "left":
		offset = Vector2(-110.0, 0.0)
	elif slot == "right":
		offset = Vector2(110.0, 0.0)
	actor.position = target + offset
	actor.modulate.a = 0.0
	actor.scale = Vector2(0.95, 0.95)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(actor, "position", target, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(actor, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _hide_slot(slot: String) -> void:
	var actor: Node2D = _slots.get(slot)
	if actor == null or not is_instance_valid(actor):
		return
	_slots.erase(slot)
	_slot_char_ids.erase(slot)
	if _active_slot == slot:
		_active_slot = ""
	var out_offset := Vector2(0.0, 36.0)
	if slot == "left":
		out_offset = Vector2(-90.0, 0.0)
	elif slot == "right":
		out_offset = Vector2(90.0, 0.0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(actor, "position", actor.position + out_offset, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(actor, "modulate:a", 0.0, 0.24)
	tw.chain().tween_callback(actor.queue_free)


func _update_actor_focus() -> void:
	var target_x: float = float(SLOT_NORM_X.get(_active_slot, 0.0))
	for s_key in _slots.keys():
		var actor: Node2D = _slots[s_key]
		if actor == null or not is_instance_valid(actor):
			continue
		var key_str := String(s_key)
		var is_speaker: bool = (_active_slot == "" or key_str == _active_slot)
		var target_scale := Vector2(1.04, 1.04) if (key_str == _active_slot) else Vector2(0.94, 0.94)
		var target_col := Color(1.0, 1.0, 1.0, 1.0) if is_speaker else Color(0.56, 0.54, 0.64, 0.94)
		actor.z_index = 2 if key_str == _active_slot else 1
		var tw := create_tween().set_parallel(true)
		tw.tween_property(actor, "scale", target_scale, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(actor, "modulate", target_col, 0.22)
		# Automatic gaze toward the active speaker
		if s_key == _active_slot:
			actor.call("set_look_target", Vector2(0.0, 0.05))
		else:
			var my_x: float = float(SLOT_NORM_X.get(s_key, 0.0))
			var dir_x := clampf((target_x - my_x) * 0.72, -0.85, 0.85)
			actor.call("set_look_target", Vector2(dir_x, 0.02))


func _trigger_fx(fx: String) -> void:
	match fx:
		"zoom":
			_cam_target_zoom = 1.075
		"reset_cam":
			_cam_target_zoom = 1.0
		"shake":
			_cam_shake = 14.0
		"flash":
			_flash_color = Color(1.0, 0.97, 0.92)
			_flash_alpha = 0.72
			_speedline_alpha = maxf(_speedline_alpha, 0.78)
		"impact":
			_cam_target_zoom = 1.10
			_cam_shake = 18.0
			_flash_color = _accent.lerp(Color.WHITE, 0.55)
			_flash_alpha = 0.65
			_speedline_alpha = 1.0


func _update_cast_mode_badge() -> void:
	var any_cubism := false
	var any_layered := false
	for s_key in _slots.keys():
		var actor: Node2D = _slots[s_key]
		if actor != null and is_instance_valid(actor):
			if bool(actor.call("is_cubism_native")):
				any_cubism = true
				break
			var info: Dictionary = actor.call("get_model_info")
			if bool(info.get("is_layered_rig", false)):
				any_layered = true
	if any_cubism:
		_mode_badge.text = "Custom Live2D"
		_mode_badge.add_theme_stylebox_override("normal", ARCADE_THEME.make_stamp(Color("#2a6f97")))
	elif any_layered:
		_mode_badge.text = "Live2D"
		_mode_badge.add_theme_stylebox_override("normal", ARCADE_THEME.make_stamp(_accent.darkened(0.18)))
	else:
		_mode_badge.text = "Story Stage"
		_mode_badge.add_theme_stylebox_override("normal", ARCADE_THEME.make_stamp(_accent.darkened(0.28)))


func _set_backdrop(path: String) -> void:
	if path.is_empty():
		_backdrop.texture = null
		return
	if _bg_cache.has(path):
		_backdrop.texture = _bg_cache[path]
		return
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path)
	elif FileAccess.file_exists(path):
		var img := Image.load_from_file(path)
		if img != null and not img.is_empty():
			tex = ImageTexture.create_from_image(img)
	_bg_cache[path] = tex
	_backdrop.texture = tex


func _finish(skipped: bool) -> void:
	if _closing:
		return
	_closing = true
	_playing = false
	_waiting_advance = false
	_set_active_speaking(false)

	# Mark cutscene seen safely on GameState
	var gs := _get_game_state()
	if gs != null and not _cutscene_id.is_empty() and gs.has_method("mark_cutscene_seen"):
		gs.call("mark_cutscene_seen", _cutscene_id)

	# Restore audio mode and previous BGM cleanly
	var game_node := _get_game()
	if game_node != null:
		game_node.call("set_dialogue_audio", "normal")
		if _bgm_changed:
			if not _prev_bgm_id.is_empty():
				game_node.call("play_bgm", _prev_bgm_id)
			else:
				game_node.call("stop_bgm")

	# Slide out letterboxes and fade UI cleanly
	if is_inside_tree():
		var out_tw := create_tween().set_parallel(true)
		out_tw.tween_property(_bar_top, "position:y", -LETTERBOX_H, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		out_tw.tween_property(_bar_bottom, "position:y", VIEW_H, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		out_tw.tween_property(_dialogue_box, "modulate:a", 0.0, 0.20)
		out_tw.tween_property(_banner, "modulate:a", 0.0, 0.16)
		out_tw.tween_property(_stage_root, "modulate:a", 0.0, 0.24)
		await out_tw.finished

	_clear_all_actors()
	finished.emit(skipped)


func _clear_all_actors() -> void:
	for s_key in _slots.keys():
		var actor = _slots[s_key]
		if actor != null and is_instance_valid(actor):
			actor.queue_free()
	_slots.clear()
	_slot_char_ids.clear()
	_active_slot = ""


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_fx_time += dt

	# Smooth camera zoom + shake
	_cam_zoom = lerpf(_cam_zoom, _cam_target_zoom, 1.0 - exp(-5.0 * dt))
	_cam_shake = maxf(0.0, _cam_shake - 34.0 * dt)
	var shake_vec := Vector2.ZERO
	if _cam_shake > 0.1:
		shake_vec = Vector2(sin(_fx_time * 72.0), cos(_fx_time * 59.0)) * _cam_shake
	_stage_root.scale = Vector2(_cam_zoom, _cam_zoom)
	_stage_root.position = shake_vec

	# Flash & speedlines decay
	if _flash_alpha > 0.005:
		_flash_alpha = maxf(0.0, _flash_alpha - dt * 2.8)
		_flash_rect.color = Color(_flash_color.r, _flash_color.g, _flash_color.b, _flash_alpha)
	else:
		_flash_rect.color = Color(1, 1, 1, 0)
	_speedline_alpha = maxf(0.0, _speedline_alpha - dt * 1.45)

	# Animate drifting particles
	for m in _motes:
		var p: Vector2 = m["pos"] + m["vel"] * dt
		p.x += sin(_fx_time * 0.9 + float(m["phase"])) * 10.0 * dt
		if p.y < -12.0:
			p.y = VIEW_H + 12.0
			p.x = randf() * VIEW_W
		if p.x < -12.0:
			p.x = VIEW_W + 12.0
		elif p.x > VIEW_W + 12.0:
			p.x = -12.0
		m["pos"] = p
	_particles_layer.queue_redraw()

	if not _waiting_advance or _history_open:
		return

	# Typewriter text reveal + live lip-sync + blip SFX
	_blip_cooldown = maxf(0.0, _blip_cooldown - dt)
	var total := _text_lbl.get_total_character_count()
	var done_typing := (total == 0 or _text_lbl.visible_ratio >= 1.0)
	if not done_typing:
		_text_lbl.visible_ratio = minf(1.0, _text_lbl.visible_ratio + CHARS_PER_SEC * dt / float(total))
		var shown := int(floor(_text_lbl.visible_ratio * float(total)))
		if shown > _prev_visible_chars:
			_prev_visible_chars = shown
			if _blip_cooldown <= 0.0:
				var game_node := _get_game()
				if game_node != null:
					game_node.call("play_sfx", "dialogue_blip", -9.0, randf_range(0.94, 1.08))
				_blip_cooldown = 0.055
		# Drive mouth lip-sync aligned with syllable cadence
		if _active_slot != "" and _slots.has(_active_slot):
			var actor: Node2D = _slots[_active_slot]
			if actor != null and is_instance_valid(actor):
				_lip_phase += dt * 16.5
				var ch_idx := clampi(shown - 1, 0, maxi(0, _text_lbl.text.length() - 1))
				var ch := _text_lbl.text.substr(ch_idx, 1) if _text_lbl.text.length() > 0 else " "
				var is_pause := ch in [" ", ".", ",", "…", "!", "?", "—"]
				var openness := 0.08 if is_pause else (0.28 + 0.62 * absf(sin(_lip_phase)))
				actor.call("set_lip_sync", openness)
	else:
		_arrow_lbl.visible = true
		_arrow_lbl.position.y = 126.0 + sin(_fx_time * 6.0) * 3.0
		if _active_slot != "" and _slots.has(_active_slot):
			var actor: Node2D = _slots[_active_slot]
			if actor != null and is_instance_valid(actor):
				actor.call("set_lip_sync", 0.0)
				actor.call("set_speaking", false)
		if _auto_mode:
			_auto_timer -= dt
			if _auto_timer <= 0.0:
				_advance_requested = true


func _draw_overlay() -> void:
	# Subtle top & bottom gradient scrim for dramatic framing and text readability
	var top_steps := 10
	for i in range(top_steps):
		var a := (1.0 - float(i) / float(top_steps)) * 0.42
		_overlay.draw_rect(Rect2(0, i * 18.0, VIEW_W, 18.0), Color(0.03, 0.02, 0.06, a))
	var bot_steps := 14
	for i in range(bot_steps):
		var t := float(i) / float(bot_steps)
		var a := t * t * 0.72
		_overlay.draw_rect(Rect2(0, VIEW_H - (bot_steps - i) * 26.0, VIEW_W, 26.0), Color(0.03, 0.02, 0.06, a))
	# Side vignette bars
	for i in range(6):
		var a := (1.0 - float(i) / 6.0) * 0.28
		_overlay.draw_rect(Rect2(i * 22.0, 0, 22.0, VIEW_H), Color(0.02, 0.01, 0.05, a))
		_overlay.draw_rect(Rect2(VIEW_W - (i + 1) * 22.0, 0, 22.0, VIEW_H), Color(0.02, 0.01, 0.05, a))


func _draw_particles() -> void:
	# Soft drifting ember/star motes
	for m in _motes:
		var pos: Vector2 = m["pos"]
		var sz: float = float(m["size"])
		var pulse := 0.35 + 0.35 * sin(_fx_time * 2.2 + float(m["phase"]))
		var col := _accent.lerp(Color.WHITE, 0.55)
		col.a = pulse * 0.55
		var k := int(m["kind"])
		if k == 0:
			_particles_layer.draw_circle(pos, sz * 0.65, col)
		elif k == 1:
			var pts := PackedVector2Array([
				pos + Vector2(0, -sz),
				pos + Vector2(sz * 0.8, 0),
				pos + Vector2(0, sz),
				pos + Vector2(-sz * 0.8, 0),
			])
			_particles_layer.draw_colored_polygon(pts, col)
		else:
			_particles_layer.draw_rect(Rect2(pos - Vector2(sz * 0.4, sz * 0.4), Vector2(sz * 0.8, sz * 0.8)), col)

	# Dramatic radial & diagonal speedlines on "impact" / "flash" cues
	if _speedline_alpha > 0.02:
		var center := Vector2(VIEW_W * 0.5, VIEW_H * 0.44)
		var count := 28
		for i in range(count):
			var ang := (TAU / float(count)) * float(i) + sin(_fx_time * 24.0 + i) * 0.03
			var inner := 190.0 + float((i * 37) % 120)
			var outer := 860.0
			var dir := Vector2(cos(ang), sin(ang))
			var col := Color(1.0, 0.96, 0.90, _speedline_alpha * (0.35 + 0.35 * float((i * 13) % 10) / 10.0))
			if i % 3 == 0:
				col = Color(_accent.r, _accent.g, _accent.b, _speedline_alpha * 0.65)
			_particles_layer.draw_line(center + dir * inner, center + dir * outer, col, 3.0 if i % 2 == 0 else 1.8)


func _input(event: InputEvent) -> void:
	if not _playing or _closing:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kc: int = event.keycode
		if kc == KEY_L:
			get_viewport().set_input_as_handled()
			_toggle_history()
			return
		if kc == KEY_A and not _history_open:
			get_viewport().set_input_as_handled()
			_toggle_auto()
			return
		if event.is_action_pressed("cancel") or kc == KEY_ESCAPE or kc == KEY_X:
			get_viewport().set_input_as_handled()
			if _history_open:
				_toggle_history()
			else:
				_request_skip()
			return
		if event.is_action_pressed("interact") or kc == KEY_Z or kc == KEY_ENTER or kc == KEY_KP_ENTER or kc == KEY_SPACE:
			if not _history_open:
				get_viewport().set_input_as_handled()
				_handle_advance_input()
			return
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _history_open:
			return
		# Let top-bar HUD buttons handle their own clicks
		if event.position.y <= LETTERBOX_H and event.position.x >= 840.0:
			return
		get_viewport().set_input_as_handled()
		_handle_advance_input()


func _handle_advance_input() -> void:
	if not _waiting_advance:
		return
	if _text_lbl.visible_ratio < 1.0:
		_text_lbl.visible_ratio = 1.0
		_arrow_lbl.visible = true
		if _active_slot != "" and _slots.has(_active_slot):
			var actor: Node2D = _slots[_active_slot]
			if actor != null and is_instance_valid(actor):
				actor.call("set_lip_sync", 0.0)
				actor.call("set_speaking", false)
	else:
		var game_node := _get_game()
		if game_node != null:
			game_node.call("play_sfx", "confirm", -6.0)
		_advance_requested = true


func _toggle_auto() -> void:
	_auto_mode = not _auto_mode
	_auto_timer = AUTO_HOLD_SEC
	_update_auto_button()


func _update_auto_button() -> void:
	_btn_auto.text = "[A] 자동 ON" if _auto_mode else "[A] 자동 OFF"
	if _auto_mode:
		_btn_auto.add_theme_stylebox_override("normal", ARCADE_THEME.make_pixel_box(ARCADE_THEME.CRIMSON, ARCADE_THEME.GOLD, 1))
	else:
		_btn_auto.add_theme_stylebox_override("normal", ARCADE_THEME.make_pixel_box(ARCADE_THEME.SURFACE, ARCADE_THEME.BORDER, 1))


func _toggle_history() -> void:
	_history_open = not _history_open
	_history_panel.visible = _history_open
	if _history_open:
		call_deferred("_scroll_history_bottom")


func _scroll_history_bottom() -> void:
	if _history_scroll != null:
		_history_scroll.scroll_vertical = int(_history_scroll.get_v_scroll_bar().max_value)


func _clear_history_ui() -> void:
	if _history_list == null:
		return
	for c in _history_list.get_children():
		_history_list.remove_child(c)
		c.queue_free()


func _append_history(speaker_name: String, text: String, col: Color) -> void:
	_history.append({"name": speaker_name, "text": text, "color": col})
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	var name_l := Label.new()
	name_l.text = speaker_name
	name_l.add_theme_font_size_override("font_size", 16)
	name_l.add_theme_color_override("font_color", col.lightened(0.22))
	row.add_child(name_l)
	var body_l := Label.new()
	body_l.text = text
	body_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_l.add_theme_font_size_override("font_size", 19)
	body_l.add_theme_color_override("font_color", ARCADE_THEME.INK)
	row.add_child(body_l)
	_history_list.add_child(row)


func _request_skip() -> void:
	if _skip_requested:
		return
	var game_node := _get_game()
	if game_node != null:
		game_node.call("play_sfx", "cancel", -4.0)
	_skip_requested = true
	_advance_requested = true


func _format_text(raw: String) -> String:
	var gs := _get_game_state()
	if gs == null:
		return raw
	var out := raw.replace("{player}", String(gs.call("player_name")))
	if out.contains("{keys}"):
		out = out.replace("{keys}", String(gs.call("key_text", gs.call("active_4k_key_names"))))
	return out


func _get_game() -> Node:
	return get_node_or_null("/root/Game") if is_inside_tree() else null


func _get_game_state() -> Node:
	return get_node_or_null("/root/GameState") if is_inside_tree() else null
