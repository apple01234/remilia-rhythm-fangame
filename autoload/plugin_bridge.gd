extends Node
## 설치된 Godot 4 플러그인(Phantom Camera, Lit, Dialogue Manager 등)을 런타임에 안전하게 탐지·연동하는 브리지.
## 플러그인이 비활성화되었거나 없는 환경에서도 파싱 오류나 크래시 없이 기본 엔진 기능으로 폴백한다.

var _class_paths: Dictionary = {}
var _scanned := false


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


func has_dialogue_manager() -> bool:
	return get_node_or_null("/root/DialogueManager") != null


func active_plugin_summary() -> String:
	var active: PackedStringArray = []
	if has_phantom_camera():
		active.append("PhantomCamera")
	if has_lit():
		active.append("Lit")
	if has_dialogue_manager():
		active.append("DialogueManager")
	if has_plugin_class("Liquid2D"):
		active.append("Liquid2D")
	if active.is_empty():
		return "기본 엔진 모드 (플러그인 미활성화)"
	return ", ".join(active)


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


## 효과 하나의 세기를 바꾼다. 화면 효과가 꺼져 있으면 아무 일도 하지 않는다
func set_fx(handles: Dictionary, effect: String, amount: float) -> void:
	if handles.get("root") is PostFx:
		handles["root"].set_amount(effect, amount)
	elif handles.has(effect):
		set_prop(handles[effect], "intensity", amount)
		set_prop(handles[effect], "amount", amount)


func _setup_lit_post_process(parent: Node, profile: Dictionary) -> Dictionary:
	var handles: Dictionary = {}
	var post: Node = instantiate_class("LitPostProcess") as Node
	if post == null:
		return handles
	post.name = "LitPostProcessAuto"
	parent.add_child(post)
	handles["root"] = post

	# 1. Bloom (은은한 발광 / 콤보 피버 연동)
	var bloom_intensity := float(profile.get("bloom", 0.22))
	if bloom_intensity > 0.0 and has_plugin_class("LitPostBloom"):
		var bloom: Node = instantiate_class("LitPostBloom") as Node
		if bloom:
			bloom.name = "Bloom"
			set_prop(bloom, "intensity", bloom_intensity)
			set_prop(bloom, "threshold", float(profile.get("bloom_threshold", 0.82)))
			set_prop(bloom, "soft_knee", 0.5)
			set_prop(bloom, "radius", float(profile.get("bloom_radius", 1.2)))
			post.add_child(bloom)
			handles["bloom"] = bloom

	# 2. Halation (보스방/고딕 성 붉은 아우라)
	var halation_amt := float(profile.get("halation", 0.0))
	if halation_amt > 0.0 and has_plugin_class("LitPostHalation"):
		var hal: Node = instantiate_class("LitPostHalation") as Node
		if hal:
			hal.name = "Halation"
			set_prop(hal, "intensity", halation_amt)
			set_prop(hal, "threshold", 0.78)
			post.add_child(hal)
			handles["halation"] = hal

	# 3. Vignette (지역별 몰입감)
	var vig_amt := float(profile.get("vignette", 0.0))
	if vig_amt > 0.0 and has_plugin_class("LitPostVignette"):
		var vig: Node = instantiate_class("LitPostVignette") as Node
		if vig:
			vig.name = "Vignette"
			set_prop(vig, "intensity", vig_amt)
			set_prop(vig, "softness", 0.55)
			post.add_child(vig)
			handles["vignette"] = vig

	# 4. Chromatic Aberration (고속도로 속도감 / 배틀 미스 피격 펄스)
	var ab_amt := float(profile.get("aberration", 0.0))
	if (ab_amt > 0.0 or bool(profile.get("reactive_aberration", false))) and has_plugin_class("LitPostAberration"):
		var ab: Node = instantiate_class("LitPostAberration") as Node
		if ab:
			ab.name = "Aberration"
			set_prop(ab, "intensity", ab_amt)
			set_prop(ab, "amount", ab_amt)
			post.add_child(ab)
			handles["aberration"] = ab

	# 5. Glitch (배틀 저체력 미스 임팩트용, 기본 0)
	if bool(profile.get("reactive_glitch", false)) and has_plugin_class("LitPostGlitch"):
		var gl: Node = instantiate_class("LitPostGlitch") as Node
		if gl:
			gl.name = "Glitch"
			set_prop(gl, "intensity", 0.0)
			set_prop(gl, "amount", 0.0)
			post.add_child(gl)
			handles["glitch"] = gl

	# 6. Film Grain (광산·동굴 질감)
	var grain_amt := float(profile.get("grain", 0.0))
	if grain_amt > 0.0 and has_plugin_class("LitPostFilmGrain"):
		var gr: Node = instantiate_class("LitPostFilmGrain") as Node
		if gr:
			gr.name = "FilmGrain"
			set_prop(gr, "intensity", grain_amt)
			post.add_child(gr)
			handles["grain"] = gr

	return handles
