class_name Live2DActor
extends Node2D
## Unified Live2D actor wrapper supporting both:
##   1. Native Live2D Cubism 5 (.moc3) via GDCubismUserModel GDExtension
##   2. 2.5D subdivided mesh rig (Live2DMeshRig) for story characters
## Anchor convention: bottom-center at (0, 0), top of character near (0, -target_height).

const PRIORITY_NONE := 0
const PRIORITY_IDLE := 1
const PRIORITY_NORMAL := 2
const PRIORITY_FORCE := 3

const DEFAULT_MOOD_MODULATES := {
	"normal": Color(1.0, 1.0, 1.0),
	"smile": Color(1.04, 1.02, 0.99),
	"smug": Color(1.02, 0.98, 1.05),
	"angry": Color(1.08, 0.88, 0.88),
	"shock": Color(0.95, 1.02, 1.08),
	"sad": Color(0.86, 0.92, 1.06),
	"battle": Color(1.06, 0.94, 0.96),
	"cheer": Color(1.07, 1.04, 0.93),
	"blush": Color(1.06, 0.93, 0.96),
}

var _char_id: String = ""
var _entry: Dictionary = {}
var _target_height: float = 540.0
var _is_native: bool = false

# Native GDCubism children
var _cubism_model: Node2D = null
var _fx_breath: Node = null
var _fx_blink: Node = null
var _fx_target: Node = null
var _fx_hit: Node = null
var _fx_custom: Node = null
var _cubism_params: Dictionary = {} # id -> GDCubismParameter
var _lip_sync_param_ids: Array = ["ParamMouthOpenY", "ParamA"]

const _REGISTRY := preload("res://data/live2d_registry.gd")
const _MESH_RIG := preload("res://scenes/live2d/live2d_mesh_rig.gd")

# 2.5D rig child
var _mesh_rig: Node2D = null

# Shared animation / state
var _base_model_pos: Vector2 = Vector2.ZERO
var _base_model_scale: Vector2 = Vector2.ONE
var _current_expr: String = "normal"
var _lip_sync: float = 0.0
var _look_target: Vector2 = Vector2.ZERO
var _speaking: bool = false
var _beat_pulse: float = 0.0
var _beat_side: float = 1.0
var _hit_flash: float = 0.0
var _hit_color: Color = Color(1.0, 0.95, 0.85)
var _shake_amp: float = 0.0
var _bounce_y: float = 0.0
var _bounce_vel: float = 0.0
var _time: float = 0.0
var _param_overrides: Dictionary = {}
var _last_hit_area_id: String = ""


func _exit_tree() -> void:
	_clear_actor()


func _clear_actor() -> void:
	if _fx_hit != null and is_instance_valid(_fx_hit):
		if _fx_hit.has_signal("hit_area_entered") and _fx_hit.is_connected("hit_area_entered", _on_cubism_hit_area_entered):
			_fx_hit.disconnect("hit_area_entered", _on_cubism_hit_area_entered)
		if _fx_hit.has_signal("hit_area_exited") and _fx_hit.is_connected("hit_area_exited", _on_cubism_hit_area_exited):
			_fx_hit.disconnect("hit_area_exited", _on_cubism_hit_area_exited)
	if _fx_custom != null and is_instance_valid(_fx_custom):
		if _fx_custom.has_signal("cubism_process") and _fx_custom.is_connected("cubism_process", _on_cubism_process):
			_fx_custom.disconnect("cubism_process", _on_cubism_process)

	for child in [_fx_breath, _fx_blink, _fx_target, _fx_hit, _fx_custom]:
		if child != null and is_instance_valid(child):
			child.queue_free()
	_fx_breath = null
	_fx_blink = null
	_fx_target = null
	_fx_hit = null
	_fx_custom = null

	if _cubism_model != null and is_instance_valid(_cubism_model):
		_cubism_model.queue_free()
	_cubism_model = null

	if _mesh_rig != null and is_instance_valid(_mesh_rig):
		_mesh_rig.queue_free()
	_mesh_rig = null

	_cubism_params.clear()
	_is_native = false
	_last_hit_area_id = ""


func setup_character(char_id: String, force_cubism_id: String = "", target_height: float = 540.0, cast_mode_override: int = -1) -> bool:
	_clear_actor()
	_char_id = char_id
	_target_height = maxf(64.0, target_height)

	var cast_mode := cast_mode_override
	var custom_map := {}
	var gs: Node = get_node_or_null("/root/GameState") if is_inside_tree() else null
	if gs != null:
		if cast_mode < 0:
			var raw_mode = gs.get("live2d_cast_mode")
			cast_mode = int(raw_mode) if raw_mode != null else 0
		var raw_map = gs.get("live2d_custom_map")
		if typeof(raw_map) == TYPE_DICTIONARY:
			custom_map = raw_map
	if cast_mode < 0:
		cast_mode = 0

	var lookup_id := force_cubism_id if force_cubism_id != "" else char_id
	_entry = _REGISTRY.resolve_entry(lookup_id, cast_mode, custom_map)

	# Preserve story metadata when forcing a specific Cubism model for a story character
	if force_cubism_id != "" and char_id != force_cubism_id and _REGISTRY.STORY_CAST.has(char_id):
		var story_meta: Dictionary = _REGISTRY.STORY_CAST[char_id]
		_entry["story_id"] = char_id
		_entry["name"] = story_meta.get("name", _entry.get("name", char_id))
		_entry["title"] = story_meta.get("title", _entry.get("title", ""))
		_entry["accent_color"] = story_meta.get("accent_color", _entry.get("accent_color", Color.WHITE))
		_entry["reactions"] = story_meta.get("reactions", _entry.get("reactions", {}))

	var ok := false
	if str(_entry.get("mode", "rig")) == "cubism" and ClassDB.class_exists("GDCubismUserModel"):
		ok = _setup_cubism_model(str(_entry.get("model3", "")))
		if not ok:
			# Fallback gracefully to 2.5D rig if a custom/native model fails to initialize
			_clear_actor()
			var fallback_tex := _REGISTRY.resolve_rig_texture(char_id)
			if fallback_tex != "":
				ok = _setup_mesh_rig(fallback_tex)
	else:
		var tex_path := str(_entry.get("rig_texture", ""))
		if tex_path == "":
			tex_path = _REGISTRY.resolve_rig_texture(char_id)
		ok = _setup_mesh_rig(tex_path)
		if not ok and ClassDB.class_exists("GDCubismUserModel"):
			var fb_id := str(_entry.get("cubism_fallback", "mao"))
			var fb_entry: Dictionary = _REGISTRY.CUBISM_MODELS.get(fb_id, _REGISTRY.CUBISM_MODELS["mao"])
			_entry["model3"] = fb_entry.get("model3", "")
			_entry["expression_map"] = fb_entry.get("expression_map", {})
			_entry["motion_map"] = fb_entry.get("motion_map", {})
			ok = _setup_cubism_model(str(_entry["model3"]))

	if ok:
		set_expression("normal")
		play_motion("idle", true)
	return ok


func _setup_cubism_model(model3_path: String) -> bool:
	if model3_path == "" or not (ResourceLoader.exists(model3_path) or FileAccess.file_exists(model3_path)):
		push_warning("[Live2DActor] Missing model3.json: %s" % model3_path)
		return false
	if not ClassDB.class_exists("GDCubismUserModel"):
		return false

	var model := ClassDB.instantiate("GDCubismUserModel") as Node2D
	if model == null:
		return false
	model.name = "CubismModel"
	add_child(model)
	model.set("assets", model3_path)

	var canvas_info = model.call("get_canvas_info")
	if typeof(canvas_info) != TYPE_DICTIONARY or canvas_info.is_empty():
		model.queue_free()
		return false

	_cubism_model = model
	_is_native = true
	_cubism_model.set("physics_evaluate", true)
	_cubism_model.set("pose_update", true)

	var pixel_size: Vector2 = canvas_info.get("size_in_pixels", Vector2(2048, 2048))
	var scale_f := _target_height / maxf(1.0, pixel_size.y)
	_base_model_scale = Vector2.ONE * scale_f
	_base_model_pos = Vector2(0.0, -_target_height * 0.5)
	_cubism_model.scale = _base_model_scale
	_cubism_model.position = _base_model_pos

	# Attach standard GDCubism effects
	if ClassDB.class_exists("GDCubismEffectBreath"):
		_fx_breath = ClassDB.instantiate("GDCubismEffectBreath") as Node
		if _fx_breath != null:
			_fx_breath.name = "EffectBreath"
			_cubism_model.add_child(_fx_breath)
	if ClassDB.class_exists("GDCubismEffectEyeBlink"):
		_fx_blink = ClassDB.instantiate("GDCubismEffectEyeBlink") as Node
		if _fx_blink != null:
			_fx_blink.name = "EffectEyeBlink"
			_cubism_model.add_child(_fx_blink)
	if ClassDB.class_exists("GDCubismEffectTargetPoint"):
		_fx_target = ClassDB.instantiate("GDCubismEffectTargetPoint") as Node
		if _fx_target != null:
			_fx_target.name = "EffectTargetPoint"
			_cubism_model.add_child(_fx_target)
	if ClassDB.class_exists("GDCubismEffectHitArea"):
		_fx_hit = ClassDB.instantiate("GDCubismEffectHitArea") as Node
		if _fx_hit != null:
			_fx_hit.name = "EffectHitArea"
			_fx_hit.set("monitoring", true)
			_cubism_model.add_child(_fx_hit)
			if _fx_hit.has_signal("hit_area_entered"):
				_fx_hit.connect("hit_area_entered", _on_cubism_hit_area_entered)
			if _fx_hit.has_signal("hit_area_exited"):
				_fx_hit.connect("hit_area_exited", _on_cubism_hit_area_exited)
	if ClassDB.class_exists("GDCubismEffectCustom"):
		_fx_custom = ClassDB.instantiate("GDCubismEffectCustom") as Node
		if _fx_custom != null:
			_fx_custom.name = "EffectCustom"
			_cubism_model.add_child(_fx_custom)
			if _fx_custom.has_signal("cubism_process"):
				_fx_custom.connect("cubism_process", _on_cubism_process)

	# Cache parameter handles and discover LipSync group from model3.json
	_cubism_params.clear()
	var params = _cubism_model.call("get_parameters")
	if typeof(params) == TYPE_ARRAY:
		for p in params:
			if p != null:
				var pid := str(p.get("id"))
				if pid != "":
					_cubism_params[pid] = p

	_lip_sync_param_ids = ["ParamMouthOpenY", "ParamA"]
	if FileAccess.file_exists(model3_path):
		var raw := FileAccess.get_file_as_string(model3_path)
		var parsed = JSON.parse_string(raw)
		if typeof(parsed) == TYPE_DICTIONARY and parsed.has("Groups"):
			for g in parsed["Groups"]:
				if typeof(g) == TYPE_DICTIONARY and str(g.get("Name", "")) == "LipSync":
					var ids = g.get("Ids", [])
					if typeof(ids) == TYPE_ARRAY and not ids.is_empty():
						_lip_sync_param_ids = ids
					break

	return true


func _setup_mesh_rig(texture_path: String) -> bool:
	var rig: Node2D = _MESH_RIG.new()
	rig.name = "MeshRig"
	add_child(rig)
	var accent: Color = _entry.get("accent_color", Color(0.95, 0.45, 0.68))
	if not bool(rig.call("setup", texture_path, accent, _target_height)):
		rig.queue_free()
		return false
	_mesh_rig = rig
	_is_native = false
	_base_model_pos = Vector2.ZERO
	_base_model_scale = Vector2.ONE
	return true


func _on_cubism_hit_area_entered(_model: Node, id: String) -> void:
	_last_hit_area_id = id


func _on_cubism_hit_area_exited(_model: Node, id: String) -> void:
	if _last_hit_area_id == id:
		_last_hit_area_id = ""


func _on_cubism_process(_model: Node, _delta: float) -> void:
	if not _is_native or _cubism_model == null:
		return
	var target_mouth := _lip_sync
	if _speaking and target_mouth < 0.05:
		target_mouth = 0.25 + 0.35 * absf(sin(_time * 13.5))
	if target_mouth > 0.01:
		for pid in _lip_sync_param_ids:
			var key := str(pid)
			if _cubism_params.has(key):
				var p = _cubism_params[key]
				var mx := float(p.get("maximum_value"))
				p.set("value", clampf(target_mouth * maxf(1.0, mx), float(p.get("minimum_value")), mx))
	for pid in _param_overrides.keys():
		if _cubism_params.has(pid):
			var p = _cubism_params[pid]
			var v := clampf(float(_param_overrides[pid]), float(p.get("minimum_value")), float(p.get("maximum_value")))
			p.set("value", v)


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_time += dt

	if _is_native and _cubism_model != null and is_instance_valid(_cubism_model):
		_bounce_vel += (0.0 - _bounce_y) * 180.0 * dt
		_bounce_vel *= exp(-10.0 * dt)
		_bounce_y += _bounce_vel * dt
		_beat_pulse = move_toward(_beat_pulse, 0.0, dt * 3.8)
		_hit_flash = move_toward(_hit_flash, 0.0, dt * 4.5)
		_shake_amp = move_toward(_shake_amp, 0.0, dt * 38.0)

		var shake_x := sin(_time * 75.0) * _shake_amp
		var beat_scale := 1.0 + _beat_pulse * 0.032
		_cubism_model.scale = _base_model_scale * Vector2(beat_scale, beat_scale)
		_cubism_model.position = _base_model_pos + Vector2(shake_x, _bounce_y)
		_cubism_model.rotation = deg_to_rad(_beat_pulse * 1.4 * _beat_side)

		var mood_col: Color = DEFAULT_MOOD_MODULATES.get(_current_expr, Color.WHITE)
		if _speaking:
			mood_col = mood_col.lerp(Color(1.08, 1.06, 1.04), 0.35)
		_cubism_model.modulate = mood_col.lerp(_hit_color, _hit_flash)

		if _fx_target != null and is_instance_valid(_fx_target):
			var gaze := _look_target
			if gaze.length() < 0.04:
				gaze = Vector2(sin(_time * 0.72) * 0.22, sin(_time * 0.53 + 0.8) * 0.10)
			_fx_target.call("set_target", Vector2(gaze.x, -gaze.y))


func is_cubism_native() -> bool:
	return _is_native


func get_model_info() -> Dictionary:
	var info := {
		"id": _char_id,
		"resolved_id": str(_entry.get("id", _char_id)),
		"name": str(_entry.get("name", _char_id)),
		"title": str(_entry.get("title", "")),
		"mode": "cubism" if _is_native else "rig",
		"is_cubism_native": _is_native,
		"is_layered_rig": false,
		"part_count": 0,
		"is_custom": bool(_entry.get("is_custom", false)),
		"model3": str(_entry.get("model3", "")),
		"rig_texture": str(_entry.get("rig_texture", "")),
		"accent_color": _entry.get("accent_color", Color.WHITE),
		"target_height": _target_height,
		"csm_version": {},
		"csm_version_string": "",
		"parameter_count": 0,
	}
	if _is_native and _cubism_model != null:
		var cv = _cubism_model.call("csm_get_version")
		if typeof(cv) == TYPE_DICTIONARY:
			info["csm_version"] = cv
			info["csm_version_string"] = "%d.%d.%d" % [int(cv.get("major", 0)), int(cv.get("minor", 0)), int(cv.get("patch", 0))]
		else:
			info["csm_version"] = {"version": int(cv)}
			info["csm_version_string"] = str(cv)
		info["parameter_count"] = _cubism_params.size()
		if _cubism_model.has_method("get_part_opacities"):
			var parts_arr = _cubism_model.call("get_part_opacities")
			if typeof(parts_arr) == TYPE_ARRAY:
				info["part_count"] = parts_arr.size()
		info["expressions"] = get_expressions_list()
		info["motions"] = get_motions_list()
	elif _mesh_rig != null:
		info["is_layered_rig"] = bool(_mesh_rig.call("is_layered_rig")) if _mesh_rig.has_method("is_layered_rig") else false
		info["part_count"] = int(_mesh_rig.call("get_part_count")) if _mesh_rig.has_method("get_part_count") else 1
		info["parameter_count"] = _mesh_rig.get_parameters_snapshot().size()
		info["expressions"] = get_expressions_list()
		info["motions"] = get_motions_list()
	return info


func set_expression(expr: String) -> void:
	var key := expr.to_lower().strip_edges()
	if key == "":
		key = "normal"
	_current_expr = key
	if _is_native and _cubism_model != null:
		var exp_list: Array = _cubism_model.call("get_expressions")
		var exp_map: Dictionary = _entry.get("expression_map", {})
		var target_id := ""
		if exp_list.has(expr):
			target_id = expr
		elif exp_map.has(key) and exp_list.has(str(exp_map[key])):
			target_id = str(exp_map[key])
		elif key == "normal":
			_cubism_model.call("stop_expression")
			return
		if target_id != "":
			_cubism_model.call("start_expression", target_id)
		else:
			_cubism_model.call("stop_expression")
	elif _mesh_rig != null:
		_mesh_rig.set_expression(key)


func play_motion(motion_key: String, loop: bool = false) -> void:
	if _is_native and _cubism_model != null:
		var motions: Dictionary = _cubism_model.call("get_motions")
		if motions.is_empty():
			return
		var group := ""
		var no := 0
		# Support raw "Group:Index" or exact group name
		if motion_key.contains(":"):
			var parts := motion_key.split(":")
			if motions.has(parts[0]):
				group = parts[0]
				no = int(parts[1])
		elif motions.has(motion_key):
			group = motion_key
			no = 0
		else:
			var mmap: Dictionary = _entry.get("motion_map", {})
			var key := motion_key.to_lower().strip_edges()
			if mmap.has(key):
				var pair = mmap[key]
				if typeof(pair) == TYPE_ARRAY and pair.size() >= 2 and motions.has(str(pair[0])):
					group = str(pair[0])
					no = int(pair[1])
		if group == "":
			if motions.has("Idle"):
				group = "Idle"
				no = 0
			else:
				group = str(motions.keys()[0])
				no = 0
		var count := int(motions.get(group, 1))
		no = clampi(no, 0, maxi(0, count - 1))
		var prio := PRIORITY_IDLE if (loop and group == "Idle") else PRIORITY_FORCE
		if loop:
			_cubism_model.call("start_motion_loop", group, no, prio, true, true)
		else:
			_cubism_model.call("start_motion", group, no, prio)
	elif _mesh_rig != null:
		_mesh_rig.play_motion(motion_key, loop)


func set_lip_sync(openness: float) -> void:
	_lip_sync = clampf(openness, 0.0, 1.0)
	if _mesh_rig != null:
		_mesh_rig.set_lip_sync(_lip_sync)


func set_look_target(norm_pos: Vector2) -> void:
	_look_target = Vector2(clampf(norm_pos.x, -1.0, 1.0), clampf(norm_pos.y, -1.0, 1.0))
	if _is_native and _fx_target != null and is_instance_valid(_fx_target):
		_fx_target.call("set_target", Vector2(_look_target.x, -_look_target.y))
	elif _mesh_rig != null:
		_mesh_rig.set_look_target(_look_target)


func pulse_beat(strength: float, beat_idx: int) -> void:
	var s := clampf(strength, 0.0, 1.5)
	_beat_pulse = maxf(_beat_pulse, s)
	_beat_side = 1.0 if (beat_idx % 2 == 0) else -1.0
	_bounce_vel -= 120.0 * s
	if _mesh_rig != null:
		_mesh_rig.pulse_beat(s, beat_idx)


func react_hit(is_damage: bool) -> void:
	if is_damage:
		_hit_flash = 0.72
		_hit_color = Color(1.0, 0.28, 0.34)
		_shake_amp = 14.0
		if _is_native:
			play_motion("shock", false)
	else:
		_hit_flash = 0.45
		_hit_color = Color(1.0, 0.96, 0.78)
		_bounce_vel = -190.0
		_beat_pulse = maxf(_beat_pulse, 0.85)
	if _mesh_rig != null:
		_mesh_rig.react_hit(is_damage)


func trigger_tap(local_pos: Vector2) -> Dictionary:
	var zone := "body"
	if _is_native and _cubism_model != null and _fx_hit != null and is_instance_valid(_fx_hit):
		var model_local := _cubism_model.to_local(to_global(local_pos))
		_fx_hit.call("set_target", model_local)
		if _last_hit_area_id.to_lower().contains("head"):
			zone = "head"
		elif local_pos.y < -_target_height * 0.56:
			zone = "head"
	else:
		if local_pos.y < -_target_height * 0.56:
			zone = "head"

	if zone == "head":
		set_expression("blush" if randf() < 0.35 else "smile")
		play_motion("cheer", false)
	else:
		set_expression("smile" if randf() < 0.5 else "cheer")
		play_motion("tap", false)
	_bounce_vel = -190.0
	_beat_pulse = maxf(_beat_pulse, 0.65)

	var reactions: Dictionary = _entry.get("reactions", {})
	var pool: Array = reactions.get(zone, reactions.get("body", ["반가워!"]))
	var line := "반가워!"
	if not pool.is_empty():
		line = str(pool[randi() % pool.size()])
	var xp := 8 if zone == "head" else 5
	return {"zone": zone, "line": line, "xp": xp}


func set_speaking(active: bool) -> void:
	_speaking = active
	if _mesh_rig != null:
		_mesh_rig.set_speaking(active)


func get_expressions_list() -> Array:
	if _is_native and _cubism_model != null:
		return _cubism_model.call("get_expressions")
	if _mesh_rig != null:
		return _mesh_rig.get_expressions_list()
	return []


func get_motions_list() -> Array:
	if _is_native and _cubism_model != null:
		var mdict: Dictionary = _cubism_model.call("get_motions")
		var out: Array = []
		for grp in mdict.keys():
			var cnt := int(mdict[grp])
			for i in range(cnt):
				out.append("%s:%d" % [str(grp), i])
		return out
	if _mesh_rig != null:
		return _mesh_rig.get_motions_list()
	return []


func get_parameters_snapshot() -> Dictionary:
	if _is_native and _cubism_model != null:
		var snap := {}
		for pid in _cubism_params.keys():
			var p = _cubism_params[pid]
			snap[pid] = float(p.get("value"))
		return snap
	if _mesh_rig != null:
		return _mesh_rig.get_parameters_snapshot()
	return {}


func set_parameter_override(param_id: String, value: float) -> void:
	_param_overrides[param_id] = value
	if _is_native and _cubism_params.has(param_id):
		var p = _cubism_params[param_id]
		var v := clampf(value, float(p.get("minimum_value")), float(p.get("maximum_value")))
		p.set("hold", true)
		p.set("value", v)
	elif _mesh_rig != null:
		_mesh_rig.set_parameter_override(param_id, value)


func clear_parameter_overrides() -> void:
	if _is_native:
		for pid in _param_overrides.keys():
			if _cubism_params.has(pid):
				_cubism_params[pid].set("hold", false)
				_cubism_params[pid].call("reset")
	_param_overrides.clear()
	if _mesh_rig != null:
		_mesh_rig.clear_parameter_overrides()
