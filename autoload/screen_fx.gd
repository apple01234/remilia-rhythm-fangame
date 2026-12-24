extends CanvasLayer
## 아케이드 CRT 효과. 타이틀과 메뉴까지 모든 화면을 덮고, 설정을 바꾸면 바로 켜지거나 꺼진다.

const SHADER := preload("res://scenes/fx/crt.gdshader")


func _ready() -> void:
	layer = 110
	var rect := ColorRect.new()
	rect.material = ShaderMaterial.new()
	rect.material.shader = SHADER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(rect)
	GameState.post_fx_changed.connect(_apply)
	_apply()


func _apply() -> void:
	visible = GameState.post_fx_mode == GameState.POST_FX_CRT
