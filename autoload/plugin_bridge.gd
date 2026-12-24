extends Node
## 설치된 Godot 4.8 플러그인(Lit, Dialogue Manager, Controller Icons, Liquid2D, ScalableVectorShape2D, Phantom Camera)을
## 런타임에 안전하게 탐지·연동하는 통합 브리지.
## 플러그인이 비활성화되었거나 없는 환경에서도 파싱 오류나 크래시 없이 기본 엔진 기능으로 폴백한다.

const LIT_RECEIVER_SHADER := "res://addons/lit/shaders/receiver/lit_receiver_fast.gdshader"

var _class_paths: Dictionary = {}
var _scanned := false
var _lit_receiver_mat: ShaderMaterial = null


func _ready() -> void:
	refresh_cache()


func refresh_cache() -> void:
	_class_paths.clear()
	for entry in ProjectSettings.get_global_class_list():
		var cname := String(entry.get("class", ""))
		var path := String(entry.get("path", ""))
		if not cname.is_empty() and not path.is_empty():
			_class_paths[cname] = path
	_scanned = true


func has_plugin_class(cname: String) -> bool:
	if not _scanned:
		refresh_cache()
	if _class_paths.has(cname) and ResourceLoader.exists(String(_class_paths[cname])):
		return true
	return ClassDB.class_exists(cname)


func instantiate_class(cname: String) -> Object:
	if not _scanned:
		refresh_cache()
	if _class_paths.has(cname):
		var path := String(_class_paths[cname])
		if ResourceLoader.exists(path):
			var script_res := load(path)
			if script_res is Script and script_res.can_instantiate():
				return script_res.new()
	if ClassDB.class_exists(cname) and ClassDB.can_instantiate(cname):
		return ClassDB.instantiate(cname)
	return null


func set_prop(obj: Object, prop: String, value: Variant) -> bool:
	if obj == null:
		return false
	if prop in obj:
		obj.set(prop, value)
		return true
	return false


func call_if(obj: Object, method: String, args: Array = []) -> Variant:
	if obj == null or not obj.has_method(method):
		return null
	return obj.callv(method, args)


func has_phantom_camera() -> bool:
	return has_plugin_class("PhantomCamera2D") and has_plugin_class("PhantomCameraHost")


func has_lit() -> bool:
	return has_plugin_class("LitPostProcess")


func has_lit_lighting() -> bool:
	return get_node_or_null("/root/LitManager") != null \
			and has_plugin_class("LitPointLight2D") \
			and has_plugin_class("LitCanvasModulate") \
			and ResourceLoader.exists(LIT_RECEIVER_SHADER)


func has_dialogue_manager() -> bool:
	return get_node_or_null("/root/DialogueManager") != null


func has_controller_icons() -> bool:
	return get_node_or_null("/root/ControllerIcons") != null and has_plugin_class("ControllerIconTexture")


func has_liquid() -> bool:
	return has_plugin_class("Liquid2D")


func has_vector_shapes() -> bool:
	return has_plugin_class("ScalableVectorShape2D")


func active_plugin_summary() -> String:
	var active: PackedStringArray = []
	if has_lit():
		active.append("Lit")
	if has_dialogue_manager():
		active.append("DialogueManager")
	if has_controller_icons():
		active.append("ControllerIcons")
	if has_liquid():
		active.append("Liquid2D")
	if has_vector_shapes():
		active.append("VectorShapes2D")
	if has_phantom_camera():
		active.append("PhantomCamera")
	if active.is_empty():
		return "기본 엔진 모드 (플러그인 미활성화)"
	return ", ".join(active)


## Lit 2D 조명 수신용 공용 머티리얼 (셀프 섀도우를 뺀 빠른 경로, 도트 아트용 무광 설정).
func get_lit_receiver_material() -> ShaderMaterial:
	if not has_lit_lighting():
		return null
	if _lit_receiver_mat == null:
		var shader := load(LIT_RECEIVER_SHADER) as Shader
		if shader == null:
			return null
		_lit_receiver_mat = ShaderMaterial.new()
		_lit_receiver_mat.shader = shader
		_lit_receiver_mat.set_shader_parameter("emissive_strength", 0.0)
		_lit_receiver_mat.set_shader_parameter("receiver_mask", 1)
		_lit_receiver_mat.set_shader_parameter("specular_strength", 0.0)
	return _lit_receiver_mat


func apply_lit_receiver(node: CanvasItem) -> bool:
	if node == null:
		return false
	var mat := get_lit_receiver_material()
	if mat == null:
		return false
	node.material = mat
	return true


func clear_lit_receiver(node: CanvasItem) -> void:
	if node != null and node.material == _lit_receiver_mat:
		node.material = null


func setup_lit_ambient(parent: Node, color: Color, energy := 1.0) -> Node:
	if parent == null or not has_lit_lighting():
		return null
	var mod := instantiate_class("LitCanvasModulate") as Node
	if mod == null:
		return null
	mod.name = "LitCanvasModulateAuto"
	set_prop(mod, "color", color)
	set_prop(mod, "ambient_energy", energy)
	parent.add_child(mod)
	return mod


func reset_lit_ambient() -> void:
	if not has_lit_lighting():
		return
	RenderingServer.global_shader_parameter_set("lit_ambient_color", Color.WHITE)
	RenderingServer.global_shader_parameter_set("lit_ambient_energy", 1.0)


func spawn_point_light(parent: Node, pos: Vector2, color: Color, energy := 1.0, radius := 180.0, falloff := 1.2) -> Node2D:
	if parent == null or not has_lit_lighting():
		return null
	var light := instantiate_class("LitPointLight2D") as Node2D
	if light == null:
		return null
	light.position = pos
	set_prop(light, "color", color)
	set_prop(light, "energy", energy)
	set_prop(light, "range", radius)
	set_prop(light, "falloff", falloff)
	set_prop(light, "height", 28.0)
	set_prop(light, "shadow_enabled", false)
	parent.add_child(light)
	return light


## 화면 효과를 붙이고 조절용 핸들을 돌려준다. Lit가 있으면 Lit로, 없으면 기본 효과(PostFx)로 그린다.
## 아케이드 CRT는 모든 화면을 덮어야 해서 ScreenFx가 따로 맡는다.
func setup_post_process(parent: Node, profile: Dictionary, mode: int = 0) -> Dictionary:
	if mode == GameState.POST_FX_OFF or parent == null:
		return {}
	if has_lit():
		return _setup_lit_post_process(parent, profile)
	var fx := PostFx.new()
	fx.name = "PostFx"
	fx.setup(profile)
	parent.add_child(fx)
	return {"root": fx}


## 효과 하나의 세기를 바꾼다. Lit 반응형 패스는 0이면 visible=false로 내려 GPU 비용을 0으로 유지한다.
func set_fx(handles: Dictionary, effect: String, amount: float) -> void:
	if handles.get("root") is PostFx:
		handles["root"].set_amount(effect, amount)
	elif handles.has(effect):
		var target: Object = handles[effect]
		if target is CanvasItem:
			target.visible = amount > 0.001
		if "intensity" in target:
			target.set("intensity", amount)
		elif "amount" in target:
			target.set("amount", amount)
		elif "strength" in target:
			target.set("strength", amount)


func _setup_lit_post_process(parent: Node, profile: Dictionary) -> Dictionary:
	var handles: Dictionary = {}
	var post: Node = instantiate_class("LitPostProcess") as Node
	if post == null:
		return handles
	post.name = "LitPostProcessAuto"
	# CanvasLayer 우선순위: Atmosphere(5) < PostFX(6) < Battle UI(10)
	if post is CanvasLayer:
		post.layer = 6
	parent.add_child(post)
	handles["root"] = post

	# 1. Color Grade (지역별 은은한 색감 보정)
	if profile.has("grade") and has_plugin_class("LitPostColorGrade"):
		var grade_cfg: Dictionary = profile["grade"]
		var grade: Node = instantiate_class("LitPostColorGrade") as Node
		if grade:
			grade.name = "ColorGrade"
			set_prop(grade, "exposure", float(grade_cfg.get("exposure", 1.0)))
			set_prop(grade, "contrast", float(grade_cfg.get("contrast", 1.0)))
			set_prop(grade, "saturation", float(grade_cfg.get("saturation", 1.0)))
			set_prop(grade, "tint", grade_cfg.get("tint", Color.WHITE))
			post.add_child(grade)
			handles["grade"] = grade

	# 2. Bloom (은은한 발광 / 콤보 피버 연동)
	var bloom_intensity := float(profile.get("bloom", 0.22))
	if bloom_intensity > 0.0 and has_plugin_class("LitPostBloom"):
		var bloom: Node = instantiate_class("LitPostBloom") as Node
		if bloom:
			bloom.name = "Bloom"
			set_prop(bloom, "intensity", bloom_intensity)
			set_prop(bloom, "threshold", float(profile.get("bloom_threshold", 0.82)))
			set_prop(bloom, "radius", float(profile.get("bloom_radius", 2.4)))
			post.add_child(bloom)
			handles["bloom"] = bloom

	# 3. Halation (보스방/고딕 성 붉은 아우라)
	var halation_amt := float(profile.get("halation", 0.0))
	if halation_amt > 0.0 and has_plugin_class("LitPostHalation"):
		var hal: Node = instantiate_class("LitPostHalation") as Node
		if hal:
			hal.name = "Halation"
			set_prop(hal, "intensity", halation_amt)
			set_prop(hal, "threshold", float(profile.get("halation_threshold", 0.78)))
			set_prop(hal, "radius", float(profile.get("halation_radius", 3.2)))
			post.add_child(hal)
			handles["halation"] = hal

	# 4. Vignette (Lit 1.1.9는 strength 속성 사용)
	var vig_amt := float(profile.get("vignette", 0.0))
	if vig_amt > 0.0 and has_plugin_class("LitPostVignette"):
		var vig: Node = instantiate_class("LitPostVignette") as Node
		if vig:
			vig.name = "Vignette"
			set_prop(vig, "strength", vig_amt)
			set_prop(vig, "softness", float(profile.get("vignette_softness", 0.55)))
			post.add_child(vig)
			handles["vignette"] = vig

	# 3. Chromatic Aberration (반응형: 0이면 visible=false로 CanvasLayer 미생성 → 유휴 GPU 비용 0)
	var ab_amt := float(profile.get("aberration", 0.0))
	if (ab_amt > 0.0 or bool(profile.get("reactive_aberration", false))) and has_plugin_class("LitPostAberration"):
		var ab: Node = instantiate_class("LitPostAberration") as Node
		if ab:
			ab.name = "Aberration"
			set_prop(ab, "amount", ab_amt)
			set_prop(ab, "edge_falloff", 1.8)
			if ab is CanvasItem:
				ab.visible = ab_amt > 0.001
			post.add_child(ab)
			handles["aberration"] = ab

	# 4. Glitch (배틀 저체력 미스 임팩트용, 평상시 visible=false → GPU 비용 0)
	if bool(profile.get("reactive_glitch", false)) and has_plugin_class("LitPostGlitch"):
		var gl: Node = instantiate_class("LitPostGlitch") as Node
		if gl:
			gl.name = "Glitch"
			set_prop(gl, "intensity", 0.0)
			set_prop(gl, "block_size", 16.0)
			set_prop(gl, "rgb_shift", 3.0)
			if gl is CanvasItem:
				gl.visible = false
			post.add_child(gl)
			handles["glitch"] = gl

	# 7. Film Grain (광산·동굴 질감)
	var grain_amt := float(profile.get("grain", 0.0))
	if grain_amt > 0.0 and has_plugin_class("LitPostFilmGrain"):
		var gr: Node = instantiate_class("LitPostFilmGrain") as Node
		if gr:
			gr.name = "FilmGrain"
			set_prop(gr, "intensity", grain_amt)
			set_prop(gr, "size", 1.5)
			post.add_child(gr)
			handles["grain"] = gr

	# 8. Light Leaks (보스전/트기장 가장자리 빛 번짐)
	var leaks_amt := float(profile.get("light_leaks", 0.0))
	if leaks_amt > 0.0 and has_plugin_class("LitPostLightLeaks"):
		var ll: Node = instantiate_class("LitPostLightLeaks") as Node
		if ll:
			ll.name = "LightLeaks"
			set_prop(ll, "intensity", leaks_amt)
			set_prop(ll, "speed", 0.55)
			set_prop(ll, "color1", profile.get("leak_color1", Color(1.0, 0.35, 0.38, 1.0)))
			set_prop(ll, "color2", profile.get("leak_color2", Color(1.0, 0.78, 0.32, 1.0)))
			post.add_child(ll)
			handles["light_leaks"] = ll

	return handles


## Liquid2D: 충돌 없는 2D 물리 수면/게이지 파동 노드 생성 (width >= 36 보장)
func spawn_liquid(parent: Node, rect: Rect2, color: Color, wave_amp := 0.04, wave_speed := 1.8, wave_freq := 0.35) -> Node2D:
	if parent == null or not has_liquid():
		return null
	var liq := instantiate_class("Liquid2D") as Area2D
	if liq == null:
		return null
	liq.position = rect.position
	liq.monitoring = false
	liq.monitorable = false
	set_prop(liq, "width", maxf(36.0, rect.size.x))
	set_prop(liq, "height", maxf(12.0, rect.size.y))
	set_prop(liq, "color", color)
	set_prop(liq, "pass_waves", true)
	set_prop(liq, "wave_amplitude", wave_amp)
	set_prop(liq, "wave_speed", wave_speed)
	set_prop(liq, "wave_frequency", wave_freq)
	set_prop(liq, "stiffness", 0.012)
	set_prop(liq, "damping", 0.05)
	set_prop(liq, "spread", 0.005)
	parent.add_child(liq)
	return liq


func splash_liquid(liq: Node, norm_x: float, force: float) -> void:
	if liq == null or not is_instance_valid(liq) or not liq.has_method("splash"):
		return
	var count := int(liq.get("spring_count")) if "spring_count" in liq else 0
	if count <= 1:
		return
	var idx := clampi(roundi(clampf(norm_x, 0.0, 1.0) * float(count - 1)), 0, count - 1)
	liq.call("splash", idx, force)


## ScalableVectorShape2D: 깔끔한 벡터 링/타원 생성
func spawn_vector_ellipse(parent: Node, pos: Vector2, size: Vector2, fill: Color, stroke: Color, stroke_width := 3.0) -> Node2D:
	if parent == null or not has_vector_shapes():
		return null
	var svs := instantiate_class("ScalableVectorShape2D") as Node2D
	if svs == null:
		return null
	svs.position = pos
	set_prop(svs, "update_curve_at_runtime", true)
	set_prop(svs, "shape_type", 2) # ELLIPSE
	set_prop(svs, "size", size)
	if fill.a > 0.001:
		var poly := Polygon2D.new()
		poly.color = fill
		svs.add_child(poly)
		set_prop(svs, "polygon", poly)
		set_prop(svs, "fill_color", fill)
	if stroke.a > 0.001:
		var line := Line2D.new()
		line.default_color = stroke
		line.width = stroke_width
		line.closed = true
		line.antialiased = false
		svs.add_child(line)
		set_prop(svs, "line", line)
		set_prop(svs, "stroke_color", stroke)
		set_prop(svs, "stroke_width", stroke_width)
	parent.add_child(svs)
	call_if(svs, "curve_changed")
	return svs


## ScalableVectorShape2D: 베지어 곡선 리본/프레임 생성
func spawn_vector_curve(parent: Node, points: PackedVector2Array, stroke: Color, stroke_width := 3.0, fill := Color(0, 0, 0, 0), closed := false) -> Node2D:
	if parent == null or not has_vector_shapes() or points.size() < 2:
		return null
	var svs := instantiate_class("ScalableVectorShape2D") as Node2D
	if svs == null:
		return null
	var curve := Curve2D.new()
	for i in points.size():
		var prev := points[maxi(0, i - 1)]
		var cur := points[i]
		var next := points[mini(points.size() - 1, i + 1)]
		var tangent := (next - prev) * 0.18
		curve.add_point(cur, -tangent if i > 0 else Vector2.ZERO, tangent if i < points.size() - 1 else Vector2.ZERO)
	set_prop(svs, "update_curve_at_runtime", true)
	set_prop(svs, "shape_type", 0) # PATH
	set_prop(svs, "curve", curve)
	if fill.a > 0.001:
		var poly := Polygon2D.new()
		poly.color = fill
		svs.add_child(poly)
		set_prop(svs, "polygon", poly)
		set_prop(svs, "fill_color", fill)
	if stroke.a > 0.001:
		var line := Line2D.new()
		line.default_color = stroke
		line.width = stroke_width
		line.closed = closed
		line.antialiased = false
		svs.add_child(line)
		set_prop(svs, "line", line)
		set_prop(svs, "stroke_color", stroke)
		set_prop(svs, "stroke_width", stroke_width)
	parent.add_child(svs)
	call_if(svs, "curve_changed")
	return svs


## ControllerIcons: 입력 액션("interact", "cancel" 등) 또는 키 경로("key/esc")에 연동되는 자동 아이콘 텍스처
func make_input_icon_texture(path: String) -> Texture2D:
	if not has_controller_icons() or path.is_empty():
		return null
	var tex := instantiate_class("ControllerIconTexture") as Texture2D
	if tex == null:
		return null
	set_prop(tex, "path", path)
	return tex


## Godot Key 코드를 ControllerIcons 키 아이콘 경로("key/d", "key/semicolon" 등)로 변환
func key_icon_path(keycode: int) -> String:
	var ci := get_node_or_null("/root/ControllerIcons")
	if ci != null and ci.has_method("_convert_key_to_path"):
		var mapped := String(ci.call("_convert_key_to_path", keycode))
		if not mapped.is_empty():
			return mapped
	return ""
