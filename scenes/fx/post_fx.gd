class_name PostFx
extends CanvasLayer
## Lit 플러그인이 없을 때 쓰는 초경량 1패스 통합 화면 효과 (테마 색보정 + 비네트 + 블룸 + 조건부 색수차).

const SHADER := preload("res://scenes/fx/post_fx.gdshader")
const PARAMS := ["bloom", "bloom_threshold", "halation", "aberration", "grain", "vignette"]

var _material := ShaderMaterial.new()


func setup(profile: Dictionary) -> void:
	layer = 6
	_material.shader = SHADER
	for key in PARAMS:
		if profile.has(key):
			set_amount(key, float(profile[key]))
	if profile.has("grade"):
		var g: Dictionary = profile["grade"]
		_material.set_shader_parameter("exposure", float(g.get("exposure", 1.0)))
		_material.set_shader_parameter("contrast", float(g.get("contrast", 1.0)))
		_material.set_shader_parameter("saturation", float(g.get("saturation", 1.0)))
		var t: Color = g.get("tint", Color.WHITE)
		_material.set_shader_parameter("tint", Vector3(t.r, t.g, t.b))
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
