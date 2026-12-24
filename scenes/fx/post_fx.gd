class_name PostFx
extends CanvasLayer
## Lit 플러그인이 없을 때 쓰는 기본 화면 효과. 필드 분위기(5) 위, 글자가 있는 UI(10) 아래에 놓인다.

const SHADER := preload("res://scenes/fx/post_fx.gdshader")
const PARAMS := ["bloom", "bloom_threshold", "halation", "aberration", "grain"]

var _material := ShaderMaterial.new()


func setup(profile: Dictionary) -> void:
	layer = 6
	_material.shader = SHADER
	for key in PARAMS:
		if profile.has(key):
			set_amount(key, float(profile[key]))
	var rect := ColorRect.new()
	rect.material = _material
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(rect)


func set_amount(key: String, value: float) -> void:
	_material.set_shader_parameter(key, value)


func get_amount(key: String) -> float:
	var value: Variant = _material.get_shader_parameter(key)
	return 0.0 if value == null else float(value)
