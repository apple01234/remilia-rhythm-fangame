extends CanvasLayer
## 알만툴 스타일 대화창. 사용법:
##   await Dialogue.show_lines("사자", ["안녕!", "반가워."], Color.GOLDENROD)

signal _advanced

const CHARS_PER_SEC := 40.0

var is_open := false

@onready var _box: Control = $Box
@onready var _face: ColorRect = $Box/Face
@onready var _face_label: Label = $Box/Face/Initial
@onready var _name: Label = $Box/Name
@onready var _text: Label = $Box/Text
@onready var _arrow: Label = $Box/Arrow


func _ready() -> void:
	layer = 10
	_box.hide()


func show_lines(speaker: String, lines: Array, face_color: Color = Color.DIM_GRAY) -> void:
	is_open = true
	_name.text = speaker
	_face.color = face_color
	_face_label.text = speaker.left(1)
	_box.show()
	for line in lines:
		_text.text = line
		_text.visible_ratio = 0.0
		await _advanced
	_box.hide()
	# 대화를 닫은 키 입력이 같은 프레임에 다시 조사로 처리되지 않도록 한 프레임 쉰다.
	await get_tree().process_frame
	is_open = false


func _process(delta: float) -> void:
	if not _box.visible:
		return
	var total := _text.get_total_character_count()
	if total > 0 and _text.visible_ratio < 1.0:
		_text.visible_ratio = minf(1.0, _text.visible_ratio + CHARS_PER_SEC * delta / total)
	_arrow.visible = _text.visible_ratio >= 1.0


func _input(event: InputEvent) -> void:
	if not _box.visible or not event.is_action_pressed("interact") or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	if _text.visible_ratio < 1.0:
		_text.visible_ratio = 1.0
	else:
		_advanced.emit()
