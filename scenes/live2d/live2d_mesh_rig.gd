class_name Live2DMeshRig
extends Node2D
## Cubism-parameter-driven 2.5D subdivided mesh rig for story characters.
## Uses a Polygon2D grid mesh with perspective head-turn, breathing chest rise,
## hair spring pendulum physics, periodic blinking, lip-sync micro-stretch,
## mood tint / rim-light / blush / spotlight via live2d_mesh_rig.gdshader,
## and reads real Cubism 5 `.exp3.json` expression files when available.

const SHADER_PATH := "res://scenes/live2d/live2d_mesh_rig.gdshader"
const EXPRESSIONS_DIR := "res://assets/live2d/rigs/expressions"

const GRID_COLS := 12
const GRID_ROWS := 16

const DEFAULT_EXPRESSIONS := {
	"normal": {"ParamEyeLOpen": 1.0, "ParamEyeROpen": 1.0, "ParamEyeLSmile": 0.0, "ParamEyeRSmile": 0.0, "ParamBrowLY": 0.0, "ParamBrowRY": 0.0, "ParamMouthForm": 0.0, "ParamMouthOpenY": 0.0, "ParamCheek": 0.0, "ParamAngleZ": 0.0},
	"smile": {"ParamEyeLOpen": 0.92, "ParamEyeROpen": 0.92, "ParamEyeLSmile": 0.85, "ParamEyeRSmile": 0.85, "ParamBrowLY": 0.25, "ParamBrowRY": 0.25, "ParamMouthForm": 1.0, "ParamMouthOpenY": 0.12, "ParamCheek": 0.35, "ParamAngleZ": 3.5},
	"smug": {"ParamEyeLOpen": 0.72, "ParamEyeROpen": 0.72, "ParamEyeLSmile": 0.4, "ParamEyeRSmile": 0.4, "ParamBrowLY": 0.35, "ParamBrowRY": -0.15, "ParamMouthForm": 0.85, "ParamMouthOpenY": 0.0, "ParamCheek": 0.1, "ParamAngleZ": -5.0},
	"angry": {"ParamEyeLOpen": 0.85, "ParamEyeROpen": 0.85, "ParamEyeLSmile": 0.0, "ParamEyeRSmile": 0.0, "ParamBrowLY": -0.8, "ParamBrowRY": -0.8, "ParamMouthForm": -0.9, "ParamMouthOpenY": 0.2, "ParamCheek": 0.0, "ParamAngleZ": -2.5},
	"shock": {"ParamEyeLOpen": 1.3, "ParamEyeROpen": 1.3, "ParamEyeLSmile": 0.0, "ParamEyeRSmile": 0.0, "ParamBrowLY": 0.9, "ParamBrowRY": 0.9, "ParamMouthForm": -0.3, "ParamMouthOpenY": 0.75, "ParamCheek": 0.15, "ParamAngleZ": 2.0},
	"sad": {"ParamEyeLOpen": 0.65, "ParamEyeROpen": 0.65, "ParamEyeLSmile": 0.0, "ParamEyeRSmile": 0.0, "ParamBrowLY": -0.5, "ParamBrowRY": -0.5, "ParamMouthForm": -0.8, "ParamMouthOpenY": 0.0, "ParamCheek": 0.0, "ParamAngleZ": 6.0},
	"battle": {"ParamEyeLOpen": 0.95, "ParamEyeROpen": 0.95, "ParamEyeLSmile": 0.15, "ParamEyeRSmile": 0.15, "ParamBrowLY": -0.55, "ParamBrowRY": -0.55, "ParamMouthForm": 0.55, "ParamMouthOpenY": 0.28, "ParamCheek": 0.0, "ParamAngleZ": -4.0},
	"cheer": {"ParamEyeLOpen": 1.05, "ParamEyeROpen": 1.05, "ParamEyeLSmile": 1.0, "ParamEyeRSmile": 1.0, "ParamBrowLY": 0.6, "ParamBrowRY": 0.6, "ParamMouthForm": 1.0, "ParamMouthOpenY": 0.45, "ParamCheek": 0.55, "ParamAngleZ": 5.0},
	"blush": {"ParamEyeLOpen": 0.85, "ParamEyeROpen": 0.85, "ParamEyeLSmile": 0.45, "ParamEyeRSmile": 0.45, "ParamBrowLY": 0.15, "ParamBrowRY": 0.15, "ParamMouthForm": 0.2, "ParamMouthOpenY": 0.05, "ParamCheek": 1.0, "ParamAngleZ": 4.0},
}

const MOOD_COLORS := {
	"normal": [Color(1.0, 1.0, 1.0), 0.0],
	"smile": [Color(1.08, 1.02, 0.96), 0.18],
	"smug": [Color(1.04, 0.96, 1.08), 0.20],
	"angry": [Color(1.18, 0.78, 0.76), 0.28],
	"shock": [Color(0.92, 1.02, 1.15), 0.22],
	"sad": [Color(0.76, 0.84, 1.08), 0.30],
	"battle": [Color(1.12, 0.88, 0.92), 0.24],
	"cheer": [Color(1.14, 1.06, 0.88), 0.24],
	"blush": [Color(1.12, 0.92, 0.96), 0.26],
}

var _mesh_node: Polygon2D = null
var _shader_mat: ShaderMaterial = null
var _texture: Texture2D = null
var _base_width: float = 512.0
var _base_height: float = 512.0
var _target_height: float = 540.0
var _accent_color: Color = Color(0.95, 0.45, 0.68)

# Subdivided mesh base vertices (local coordinates with bottom-center at (0, 0))
var _base_verts := PackedVector2Array()
var _base_uvs := PackedVector2Array()
var _deformed_verts := PackedVector2Array()

# Cubism-standard parameter state
var _params := {
	"ParamAngleX": 0.0,
	"ParamAngleY": 0.0,
	"ParamAngleZ": 0.0,
	"ParamBreath": 0.0,
	"ParamEyeLOpen": 1.0,
	"ParamEyeROpen": 1.0,
	"ParamEyeLSmile": 0.0,
	"ParamEyeRSmile": 0.0,
	"ParamBrowLY": 0.0,
	"ParamBrowRY": 0.0,
	"ParamMouthForm": 0.0,
	"ParamMouthOpenY": 0.0,
	"ParamBodyAngleX": 0.0,
	"ParamBodyAngleZ": 0.0,
	"ParamHairFront": 0.0,
	"ParamHairSide": 0.0,
	"ParamCheek": 0.0,
}
var _expr_targets := {}
var _param_overrides := {}

# Animation / physics state
var _time: float = 0.0
var _blink_timer: float = 2.6
var _blink_phase: float = -1.0
var _look_target: Vector2 = Vector2.ZERO
var _look_current: Vector2 = Vector2.ZERO
var _lip_target: float = 0.0
var _speaking: bool = false
var _speaking_blend: float = 0.0
var _current_expr: String = "normal"

# Spring pendulum for hair physics
var _hair_front_pos: float = 0.0
var _hair_front_vel: float = 0.0
var _hair_side_pos: float = 0.0
var _hair_side_vel: float = 0.0
var _prev_look_x: float = 0.0

# Motion / beat / hit impulses
var _motion_name: String = "idle"
var _motion_timer: float = 0.0
var _motion_duration: float = 0.0
var _motion_loop: bool = false
var _beat_pulse: float = 0.0
var _beat_side: float = 1.0
var _hit_flash: float = 0.0
var _hit_color: Color = Color(1.0, 0.94, 0.86)
var _shake_amp: float = 0.0
var _bounce_y: float = 0.0
var _bounce_vel: float = 0.0


func _ready() -> void:
	_ensure_nodes()


func _ensure_nodes() -> void:
	if _mesh_node != null:
		return
	_mesh_node = Polygon2D.new()
	_mesh_node.name = "RigMesh"
	var sh := load(SHADER_PATH) as Shader
	if sh != null:
		_shader_mat = ShaderMaterial.new()
		_shader_mat.shader = sh
		_mesh_node.material = _shader_mat
	add_child(_mesh_node)


func setup(texture_path: String, accent_color: Color, target_height: float = 540.0) -> bool:
	_ensure_nodes()
	_accent_color = accent_color
	_target_height = maxf(64.0, target_height)
	_texture = null
	if texture_path != "" and ResourceLoader.exists(texture_path):
		_texture = load(texture_path) as Texture2D
	if _texture == null and texture_path != "" and FileAccess.file_exists(texture_path):
		var img := Image.load_from_file(texture_path)
		if img != null and not img.is_empty():
			_texture = ImageTexture.create_from_image(img)
	if _texture == null:
		return false

	var sz := _texture.get_size()
	_base_width = maxf(1.0, sz.x)
	_base_height = maxf(1.0, sz.y)
	_mesh_node.texture = _texture
	_build_grid_mesh()
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("rim_color", _accent_color)
	set_expression("normal")
	_apply_deformation()
	return true


func _build_grid_mesh() -> void:
	var scale_f := _target_height / _base_height
	var draw_w := _base_width * scale_f
	var draw_h := _base_height * scale_f

	_base_verts.clear()
	_base_uvs.clear()
	var polys: Array = []

	for r in range(GRID_ROWS + 1):
		var v := float(r) / float(GRID_ROWS)
		var y := -draw_h * (1.0 - v) # bottom at y=0, top at y=-draw_h
		for c in range(GRID_COLS + 1):
			var u := float(c) / float(GRID_COLS)
			var x := (u - 0.5) * draw_w
			_base_verts.append(Vector2(x, y))
			_base_uvs.append(Vector2(u * _base_width, v * _base_height))

	var stride := GRID_COLS + 1
	for r in range(GRID_ROWS):
		for c in range(GRID_COLS):
			var i0 := r * stride + c
			var i1 := i0 + 1
			var i2 := i0 + stride + 1
			var i3 := i0 + stride
			polys.append(PackedInt32Array([i0, i1, i2]))
			polys.append(PackedInt32Array([i0, i2, i3]))

	_deformed_verts = _base_verts.duplicate()
	_mesh_node.polygon = _deformed_verts
	_mesh_node.uv = _base_uvs
	_mesh_node.polygons = polys


func set_expression(expr: String) -> void:
	var key := expr.to_lower().strip_edges()
	if key == "":
		key = "normal"
	_current_expr = key
	_expr_targets = _load_expression_params(key)
	if _shader_mat != null:
		var m: Array = MOOD_COLORS.get(key, MOOD_COLORS["normal"])
		_shader_mat.set_shader_parameter("mood_tint", m[0])
		_shader_mat.set_shader_parameter("mood_strength", float(m[1]))


func _load_expression_params(expr: String) -> Dictionary:
	var result: Dictionary = DEFAULT_EXPRESSIONS.get("normal", {}).duplicate()
	var exp_path := "%s/%s.exp3.json" % [EXPRESSIONS_DIR, expr]
	if FileAccess.file_exists(exp_path):
		var raw := FileAccess.get_file_as_string(exp_path)
		var parsed = JSON.parse_string(raw)
		if typeof(parsed) == TYPE_DICTIONARY and parsed.has("Parameters"):
			for item in parsed["Parameters"]:
				if typeof(item) != TYPE_DICTIONARY:
					continue
				var pid := str(item.get("Id", ""))
				var val := float(item.get("Value", 0.0))
				var blend := str(item.get("Blend", "Override"))
				if pid == "":
					continue
				if blend == "Add":
					result[pid] = float(result.get(pid, 0.0)) + val
				elif blend == "Multiply":
					result[pid] = float(result.get(pid, 1.0)) * val
				else:
					result[pid] = val
			return result
	var fb: Dictionary = DEFAULT_EXPRESSIONS.get(expr, DEFAULT_EXPRESSIONS["normal"])
	for k in fb.keys():
		result[k] = fb[k]
	return result


func play_motion(motion_key: String, loop: bool = false) -> void:
	_motion_name = motion_key.to_lower().strip_edges()
	_motion_loop = loop
	_motion_timer = 0.0
	match _motion_name:
		"idle":
			_motion_duration = 0.0
		"greet":
			_motion_duration = 0.9
			_bounce_vel = -180.0
		"attack":
			_motion_duration = 0.55
			_bounce_vel = -210.0
		"cheer":
			_motion_duration = 1.1
			_bounce_vel = -260.0
		"shock":
			_motion_duration = 0.65
			_shake_amp = 10.0
			_bounce_vel = -150.0
		_:
			_motion_duration = 0.55
			_bounce_vel = -140.0


func set_lip_sync(openness: float) -> void:
	_lip_target = clampf(openness, 0.0, 1.0)


func set_look_target(norm_pos: Vector2) -> void:
	_look_target = Vector2(clampf(norm_pos.x, -1.0, 1.0), clampf(norm_pos.y, -1.0, 1.0))


func set_speaking(active: bool) -> void:
	_speaking = active


func pulse_beat(strength: float, beat_idx: int) -> void:
	var s := clampf(strength, 0.0, 1.5)
	_beat_pulse = maxf(_beat_pulse, s)
	_beat_side = 1.0 if (beat_idx % 2 == 0) else -1.0
	_bounce_vel -= 120.0 * s
	_hair_side_vel += 95.0 * s * _beat_side


func react_hit(is_damage: bool) -> void:
	if is_damage:
		_hit_flash = 0.72
		_hit_color = Color(1.0, 0.28, 0.34)
		_shake_amp = 14.0
		_hair_front_vel += 180.0
		_hair_side_vel -= 160.0
		play_motion("shock", false)
	else:
		_hit_flash = 0.45
		_hit_color = Color(1.0, 0.96, 0.78)
		_bounce_vel = -190.0
		_beat_pulse = maxf(_beat_pulse, 0.85)


func get_parameters_snapshot() -> Dictionary:
	return _params.duplicate()


func set_parameter_override(param_id: String, value: float) -> void:
	_param_overrides[param_id] = value


func clear_parameter_overrides() -> void:
	_param_overrides.clear()


func get_expressions_list() -> Array:
	var names: Array = []
	var dir := DirAccess.open(EXPRESSIONS_DIR)
	if dir != null:
		dir.list_dir_begin()
		var f := dir.get_next()
		while f != "":
			if f.ends_with(".exp3.json"):
				names.append(f.trim_suffix(".exp3.json"))
			f = dir.get_next()
		dir.list_dir_end()
		names.sort()
	if names.is_empty():
		return DEFAULT_EXPRESSIONS.keys()
	return names


func get_motions_list() -> Array:
	return ["idle", "tap", "greet", "attack", "cheer", "shock"]


func get_visual_height() -> float:
	return _target_height


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_time += dt

	# Smooth look tracking
	_look_current = _look_current.lerp(_look_target, minf(1.0, dt * 8.0))
	var look_dx := (_look_current.x - _prev_look_x) / maxf(dt, 0.001)
	_prev_look_x = _look_current.x

	# Periodic eye blink
	_blink_timer -= dt
	var blink_val := 0.0
	if _blink_phase >= 0.0:
		_blink_phase += dt * 7.5
		if _blink_phase >= 1.0:
			_blink_phase = -1.0
			_blink_timer = randf_range(2.6, 5.2)
		else:
			blink_val = sin(_blink_phase * PI)
	elif _blink_timer <= 0.0:
		_blink_phase = 0.0

	# Breath cycle
	var breath := 0.5 + 0.5 * sin(_time * 1.95)
	_params["ParamBreath"] = lerpf(_params["ParamBreath"], breath, minf(1.0, dt * 6.0))

	# Smooth expression parameters
	for k in DEFAULT_EXPRESSIONS["normal"].keys():
		var target := float(_expr_targets.get(k, DEFAULT_EXPRESSIONS["normal"][k]))
		_params[k] = lerpf(float(_params.get(k, target)), target, minf(1.0, dt * 8.0))

	# Head & body angles from look + subtle idle drift
	var idle_sway_x := sin(_time * 1.15) * 4.5
	var idle_sway_y := cos(_time * 0.85) * 2.5
	var target_ax := _look_current.x * 22.0 + idle_sway_x
	var target_ay := -_look_current.y * 16.0 + idle_sway_y
	var target_az := float(_expr_targets.get("ParamAngleZ", 0.0)) + _look_current.x * 6.0 + sin(_time * 1.3) * 2.2 + _beat_pulse * 4.0 * _beat_side
	var target_bx := _look_current.x * 8.0 + sin(_time * 0.95) * 2.0
	var target_bz := _look_current.x * 3.0 + _beat_pulse * 2.6 * _beat_side

	# Motion impulse overlays
	if _motion_duration > 0.0 and _motion_name != "idle":
		_motion_timer += dt
		var p := clampf(_motion_timer / _motion_duration, 0.0, 1.0)
		var env := sin(p * PI)
		match _motion_name:
			"greet":
				target_az += sin(p * TAU) * 8.0 * (1.0 - p)
				target_ay -= env * 10.0
			"attack":
				target_ax += env * 14.0
				target_az -= env * 9.0
			"cheer":
				target_az += sin(p * TAU * 2.0) * 10.0 * (1.0 - p * 0.5)
				target_ay += absf(sin(p * TAU)) * 8.0
			"shock":
				target_ay += env * 9.0
				target_az += sin(p * TAU * 3.0) * 7.0 * (1.0 - p)
			_:
				target_ay += env * 6.0
		if _motion_timer >= _motion_duration:
			if _motion_loop:
				_motion_timer = 0.0
			else:
				_motion_name = "idle"
				_motion_duration = 0.0

	_params["ParamAngleX"] = lerpf(_params["ParamAngleX"], target_ax, minf(1.0, dt * 8.0))
	_params["ParamAngleY"] = lerpf(_params["ParamAngleY"], target_ay, minf(1.0, dt * 8.0))
	_params["ParamAngleZ"] = lerpf(_params["ParamAngleZ"], target_az, minf(1.0, dt * 7.0))
	_params["ParamBodyAngleX"] = lerpf(_params["ParamBodyAngleX"], target_bx, minf(1.0, dt * 5.0))
	_params["ParamBodyAngleZ"] = lerpf(_params["ParamBodyAngleZ"], target_bz, minf(1.0, dt * 5.0))

	# Blink + lip sync
	var expr_eye_l := float(_params["ParamEyeLOpen"])
	var expr_eye_r := float(_params["ParamEyeROpen"])
	_params["ParamEyeLOpen"] = maxf(0.0, expr_eye_l * (1.0 - blink_val))
	_params["ParamEyeROpen"] = maxf(0.0, expr_eye_r * (1.0 - blink_val))

	var target_mouth := _lip_target
	if _speaking and target_mouth < 0.05:
		target_mouth = 0.25 + 0.35 * absf(sin(_time * 13.5))
	_params["ParamMouthOpenY"] = lerpf(_params["ParamMouthOpenY"], maxf(target_mouth, float(_expr_targets.get("ParamMouthOpenY", 0.0)) * 0.5), minf(1.0, dt * 16.0))
	_speaking_blend = lerpf(_speaking_blend, 1.0 if _speaking else 0.0, minf(1.0, dt * 8.0))

	# Spring pendulum physics for front/side hair
	var f_target := clampf(-_params["ParamAngleX"] * 0.025 + sin(_time * 2.1) * 0.14 - look_dx * 0.008, -1.2, 1.2)
	var s_target := clampf(-_params["ParamAngleZ"] * 0.045 + cos(_time * 1.7) * 0.18 - look_dx * 0.01, -1.2, 1.2)
	_hair_front_vel += ((f_target - _hair_front_pos) * 52.0 - _hair_front_vel * 6.5) * dt
	_hair_front_pos += _hair_front_vel * dt
	_hair_side_vel += ((s_target - _hair_side_pos) * 44.0 - _hair_side_vel * 5.8) * dt
	_hair_side_pos += _hair_side_vel * dt
	_params["ParamHairFront"] = clampf(_hair_front_pos, -1.5, 1.5)
	_params["ParamHairSide"] = clampf(_hair_side_pos, -1.5, 1.5)

	# Apply explicit manual overrides last
	for k in _param_overrides.keys():
		_params[k] = float(_param_overrides[k])

	# Bounce / beat / hit decay
	_bounce_vel += (0.0 - _bounce_y) * 180.0 * dt
	_bounce_vel *= exp(-10.0 * dt)
	_bounce_y += _bounce_vel * dt
	_beat_pulse = move_toward(_beat_pulse, 0.0, dt * 3.8)
	_hit_flash = move_toward(_hit_flash, 0.0, dt * 4.5)
	_shake_amp = move_toward(_shake_amp, 0.0, dt * 38.0)

	_apply_deformation()
	_update_shader(blink_val)


func _apply_deformation() -> void:
	if _mesh_node == null or _base_verts.is_empty():
		return
	var ax := float(_params["ParamAngleX"]) / 30.0
	var ay := float(_params["ParamAngleY"]) / 30.0
	var az := deg_to_rad(float(_params["ParamAngleZ"]))
	var bx := float(_params["ParamBodyAngleX"]) / 10.0
	var bz := deg_to_rad(float(_params["ParamBodyAngleZ"]))
	var breath := float(_params["ParamBreath"])
	var hair_f := float(_params["ParamHairFront"])
	var hair_s := float(_params["ParamHairSide"])
	var mouth := float(_params["ParamMouthOpenY"])
	var eye_smile := (float(_params["ParamEyeLSmile"]) + float(_params["ParamEyeRSmile"])) * 0.5

	var draw_w := _base_width * (_target_height / _base_height)
	var draw_h := _target_height
	var shake_x := sin(_time * 75.0) * _shake_amp
	var beat_scale := 1.0 + _beat_pulse * 0.032

	var count := _base_verts.size()
	if _deformed_verts.size() != count:
		_deformed_verts.resize(count)

	for i in range(count):
		var bp := _base_verts[i]
		var u := (bp.x / draw_w) + 0.5      # 0..1 left->right
		var v := 1.0 + (bp.y / draw_h)      # 0=top, 1=bottom
		var h := clampf(1.0 - v, 0.0, 1.0)  # 0=bottom, 1=top

		# Smooth region weights
		var head_w := smoothstep(0.58, 0.22, v)
		var chest_w := exp(-pow((v - 0.62) / 0.24, 2.0))
		var edge_x := absf(u - 0.5) * 2.0   # 0 center, 1 outer edges
		var hair_w := clampf(smoothstep(0.75, 0.25, v) * (0.35 + edge_x * 0.85), 0.0, 1.0)
		var mouth_w := exp(-pow((u - 0.5) / 0.14, 2.0) - pow((v - 0.37) / 0.08, 2.0))

		var x := bp.x * beat_scale
		var y := bp.y * beat_scale

		# 1. Breathing chest rise & subtle shoulder expansion
		x *= 1.0 + breath * 0.012 * chest_w
		y -= breath * 5.5 * (chest_w * 0.8 + head_w * 0.65)

		# 2. Body sway & tilt
		x += bx * 7.5 * h
		var body_rot := bz * h * 0.6
		if absf(body_rot) > 0.0001:
			var cb := cos(body_rot)
			var sb := sin(body_rot)
			var rx := x * cb - y * sb
			var ry := x * sb + y * cb
			x = rx
			y = ry

		# 3. 2.5D head-turn perspective parallax (center shifts more than edges, outer side compresses)
		var depth := cos((u - 0.5) * PI * 0.9)
		var turn_dx := ax * (11.0 + 9.0 * depth) * head_w
		var turn_dy := -ay * (8.5 + 4.0 * depth) * head_w
		# Foreshorten near/far cheek slightly
		x += turn_dx + ax * (u - 0.5) * -9.0 * head_w * signf(u - 0.5)
		y += turn_dy + ay * (u - 0.5) * (u - 0.5) * 7.0 * head_w

		# 4. Head roll around neck pivot
		if head_w > 0.01 and absf(az) > 0.0001:
			var pivot_y := -draw_h * 0.56
			var lx := x
			var ly := y - pivot_y
			var ch := cos(az * head_w)
			var sh := sin(az * head_w)
			x = lx * ch - ly * sh
			y = pivot_y + lx * sh + ly * ch

		# 5. Hair / wing pendulum sway
		x += (hair_s * 12.0 + hair_f * 5.5) * hair_w
		y += absf(hair_s) * 2.5 * hair_w

		# 6. Lip-sync micro-stretch & smile lift
		y += mouth * 5.5 * mouth_w
		y -= eye_smile * 3.0 * head_w * edge_x

		# 7. Beat bounce + damage shake
		x += shake_x
		y += _bounce_y * (0.45 + 0.55 * h)

		_deformed_verts[i] = Vector2(x, y)

	_mesh_node.polygon = _deformed_verts


func _update_shader(blink_val: float) -> void:
	if _shader_mat == null:
		return
	var blush := clampf(float(_params["ParamCheek"]), 0.0, 1.0)
	var mouth := clampf(float(_params["ParamMouthOpenY"]), 0.0, 1.0)
	var eye_closed := clampf(1.0 - minf(float(_params["ParamEyeLOpen"]), float(_params["ParamEyeROpen"])), 0.0, 1.0)
	var offset_x := clampf(float(_params["ParamAngleX"]) / 30.0 * 0.032, -0.05, 0.05)
	_shader_mat.set_shader_parameter("blush_amount", blush)
	_shader_mat.set_shader_parameter("eye_blink", maxf(blink_val, eye_closed * 0.65))
	_shader_mat.set_shader_parameter("mouth_open", mouth)
	_shader_mat.set_shader_parameter("hit_flash", _hit_flash)
	_shader_mat.set_shader_parameter("hit_color", _hit_color)
	_shader_mat.set_shader_parameter("speaking_glow", _speaking_blend)
	_shader_mat.set_shader_parameter("spotlight", _speaking_blend * 0.85)
	_shader_mat.set_shader_parameter("time_sec", _time)
	_shader_mat.set_shader_parameter("uv_offset_x", offset_x)
