extends CanvasLayer
## 스크롤 크레딧. 타이틀과 엔딩에서 쓴다. Z를 누르면 빨라지고, X나 끝까지 가면 닫힌다.

signal closed

const SPEED := 60.0
const LINES := [
	["Show to the Remilia", 44],
	["REMILIA 비공식 팬게임", 24],
	["", 0],
	["이 게임은 팬이 만든 비상업 작품입니다.", 20],
	["REMILIA 및 관련 방송과 공식적인 관계가 없습니다.", 20],
	["", 0],
	["- 기획 / 원작 -", 26],
	["리듬게임 스트리머 REMILIA와 시청자 여러분", 20],
	["", 0],
	["- 게임 엔진 -", 26],
	["Godot Engine (MIT License)", 20],
	["godot-cpp GDExtension", 20],
	["", 0],
	["- 오디오 -", 26],
	["FMOD Core API by Firelight Technologies Pty Ltd.", 20],
	["", 0],
	["- 글꼴 -", 26],
	["Galmuri (SIL Open Font License 1.1) by Minseo Lee", 20],
	["", 0],
	["- 음악 -", 26],
	["Over Me  —  SSOMbo     Showtime  —  Ruby Tuesday", 20],
	["RE; OVER ME  —  SSOMbo 원곡 · Show to the Remilia 편곡", 20],
	["그 외 전투곡과 필드 음악  —  Gemini", 20],
	["", 0],
	["- 연동 -", 26],
	["V-ARCHIVE (v-archive.net) 공개 API", 20],
	["", 0],
	["- 그래픽 -", 26],
	["배경 및 캐릭터 픽셀 아트  —  Gemini 및 프로젝트 원본", 20],
	["", 0],
	["- 무료 외부 에셋 (CC0 / MIT) -", 26],
	["Ninja Adventure Asset Pack  —  Pixel-boy & AAA (itch.io, CC0 1.0)", 20],
	["pixel-asset-gen  —  MozeeB (GitHub, MIT License)", 20],
	["", 0],
	["- 플러그인 -", 26],
	["Lit · Dialogue Manager · Controller Icons · Liquid2D · ScalableVectorShape2D", 18],
	["Live2D Cubism 5 SDK (Live2D Inc.)", 20],
	["GDCubism v0.10.0 (MizunagiKB, MIT License)", 20],
	["", 0],
	["", 0],
	["플레이해 주셔서 감사합니다!", 30],
	["빡겜 말고 즐겜!", 30],
]

@onready var _box := VBoxContainer.new()
var _fast := false


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.0, 0.02)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var art_path := "res://assets/ui/credits_bg.png"
	if ResourceLoader.exists(art_path):
		var art := TextureRect.new()
		art.texture = load(art_path) as Texture2D
		art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.modulate = Color(0.55, 0.45, 0.55, 0.65)
		art.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(art)
		var dim := ColorRect.new()
		dim.color = Color(0.04, 0.01, 0.04, 0.55)
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(dim)
	_box.position = Vector2(0, 720)
	_box.size = Vector2(1280, 0)
	_box.add_theme_constant_override("separation", 12)
	add_child(_box)
	for line in LINES:
		var l := Ui.label(line[0], maxi(line[1], 12), Color(1, 0.8, 0.85) if line[1] >= 26 else Color.WHITE)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size = Vector2(1280, 0)
		_box.add_child(l)


func _process(delta: float) -> void:
	_box.position.y -= delta * SPEED * (5.0 if _fast else 1.0)
	if _box.position.y + _box.size.y < 0:
		set_process(false)
		closed.emit()


func _input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed("cancel"):
		get_viewport().set_input_as_handled()
		set_process(false)
		closed.emit()
	elif event.is_action("interact"):
		get_viewport().set_input_as_handled()
		_fast = event.is_pressed()
