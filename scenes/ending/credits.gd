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
	for line in _build_lines():
		var size := int(line[1])
		var col := Color(1.0, 0.84, 0.52) if size >= 30 else (Color(1, 0.8, 0.85) if size >= 26 else Color.WHITE)
		var l := Ui.label(String(line[0]), maxi(size, 12), col)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size = Vector2(1280, 0)
		_box.add_child(l)


func _build_lines() -> Array:
	var out: Array = []
	# 타이틀 헤더 (기존 첫 5줄)
	for i in mini(5, LINES.size()):
		out.append(LINES[i])
	out.append(["", 0])

	# 플레이어 여정 요약 (세이브/플레이 진행이 있을 때)
	var story_ids := ["b02", "b03", "b04", "b05", "b06", "b07", "b08", "b09", "b10", "b11", "b12"]
	var story_clears := 0
	for bid in story_ids:
		if GameState.won(bid):
			story_clears += 1
	var has_journey := GameState.playtime > 0.0 or story_clears > 0 or GameState.flag("cleared")
	if has_journey:
		var opt_done := 0
		if GameState.won("b13"):
			opt_done += 1
		if GameState.flag("luna_won"):
			opt_done += 1
		var extra_parts: Array[String] = []
		if GameState.won("b13"):
			extra_parts.append("가래떡 신전")
		if GameState.flag("luna_won"):
			extra_parts.append("루나 스파링")
		var extra_str := ", ".join(extra_parts) if not extra_parts.is_empty() else "미도전"
		out.append(["- 여정의 기록 -", 26])
		out.append(["도전자  %s   (%s)" % [GameState.player_name(), GameState.tier_name()], 22])
		out.append(["플레이 시간  %s   ·   스토리 클리어  %d / %d" % [GameState.format_time(GameState.playtime), story_clears, story_ids.size()], 20])
		out.append(["돌아온 아기 사자  %d / %d   ·   우편 배달  %d / %d" % [MapScript.cubs_found(), MapScript.CUBS.size(), MapScript.mail_done(), MapScript.MAIL.size()], 20])
		out.append(["엑스트라 도전  %d / 2  (%s)" % [opt_done, extra_str], 20])
		var accidents := GameState.get_var("accidents")
		if accidents > 0:
			out.append(["구릿빛 고속도로 교통사고  %d회" % accidents, 18])
		out.append(["", 0])

	# 출연진 커튼콜
	out.append(["- CAST -", 26])
	out.append(["REMILIA   —   진홍의 왕좌 · Repsilon", 20])
	out.append(["사돌이 & 아기 사자들   —   사돌 마을의 파트너", 20])
	out.append(["루나   —   은빛 라이벌", 20])
	out.append(["광산 수습생 · 광산 반장   —   고철 광산 (Iron)", 20])
	out.append(["렉카 기사   —   구릿빛 고속도로 (Bronze)", 20])
	out.append(["낚시꾼   —   은빛 호수 (Silver)", 20])
	out.append(["상인 조합장   —   황금 시장 (Gold)", 20])
	out.append(["트기장 챔피언   —   일요일 트기장 (Rlpha)", 20])
	out.append(["빙결 DJ   —   백금 설원 (Reta)", 20])
	out.append(["가래떡 장인   —   가래떡 신전 (Reta LN)", 20])
	out.append(["룰렛 마술사   —   다이아 동굴 (Ramma)", 20])
	out.append(["탑 관리자   —   마스터의 탑 (Relta)", 20])
	out.append(["그리고 오늘의 주인공   —   %s" % GameState.player_name(), 22])
	out.append(["", 0])

	# 기존 라이선스·제작진·FMOD 크레딧 전부 보존
	for i in range(5, LINES.size()):
		out.append(LINES[i])
	return out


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
