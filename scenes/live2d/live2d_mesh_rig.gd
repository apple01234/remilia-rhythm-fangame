class_name Live2DMeshRig
extends Node2D
## Cubism-parameter-driven 2.5D Live2D rig for story characters.
##
## Supports two modes:
##   1. Layered Multi-Part Rig (default for decomposed rigs such as `luna` and
##      `remilia`, loaded from `<rig_basename>/rig.userdata3.json`):
##      - True hierarchical deformer tree (BodyRoot -> Wings, HeadBackGroup
##        [BackHair/Twintails, Ribbons, Ears], Arms, Torso, HeadFrontGroup
##        [HeadBase, CheekBlush, Clipped Eye Assemblies (Sclera + Gliding Iris
##        + Eyelid Cover + Upper Lash), Animated Mouth, Side Hair Locks,
##        Front Bangs, Eyebrows, Headset/Accessories]).
##      - All child nodes keep `z_index = 0` (strictly ordered in scene tree)
##        so layer ordering never leaks past parent UI/dialogue z-indices.
##      - Independent spring pendulum physics for twintails/back hair, ribbons,
##        side hair locks, front bangs, animal ears, and bat wings.
##      - Real eye saccades + look-at tracking, physical eyelid blinking, eyebrow
##        articulation, animated lip-sync mouth, and 2.5D head-turn parallax.
##   2. Single-Sheet Grid Mesh Fallback (for legacy/pixel sprites without part
##      decomposition manifests).

const SHADER_PATH := "res://scenes/live2d/live2d_mesh_rig.gdshader"
const EXPRESSIONS_DIR := "res://assets/live2d/rigs/expressions"

const GRID_COLS := 12
const GRID_ROWS := 16

const DEFAULT_EXPRESSIONS := {
	"normal": {
		"ParamEyeLOpen": 1.0, "ParamEyeROpen": 1.0,
		"ParamEyeLSmile": 0.0, "ParamEyeRSmile": 0.0,
		"ParamBrowLY": 0.0, "ParamBrowRY": 0.0,
		"ParamBrowLAngle": 0.0, "ParamBrowRAngle": 0.0,
		"ParamMouthForm": 0.0, "ParamMouthOpenY": 0.0,
		"ParamCheek": 0.0, "ParamAngleZ": 0.0,
	},
	"smile": {
		"ParamEyeLOpen": 0.90, "ParamEyeROpen": 0.90,
		"ParamEyeLSmile": 0.85, "ParamEyeRSmile": 0.85,
		"ParamBrowLY": 0.30, "ParamBrowRY": 0.30,
		"ParamBrowLAngle": 0.25, "ParamBrowRAngle": 0.25,
		"ParamMouthForm": 1.0, "ParamMouthOpenY": 0.14,
		"ParamCheek": 0.38, "ParamAngleZ": 3.5,
	},
	"smug": {
		"ParamEyeLOpen": 0.72, "ParamEyeROpen": 0.78,
		"ParamEyeLSmile": 0.40, "ParamEyeRSmile": 0.25,
		"ParamBrowLY": 0.45, "ParamBrowRY": -0.25,
		"ParamBrowLAngle": 0.30, "ParamBrowRAngle": -0.35,
		"ParamMouthForm": 0.85, "ParamMouthOpenY": 0.0,
		"ParamCheek": 0.12, "ParamAngleZ": -5.0,
	},
	"angry": {
		"ParamEyeLOpen": 0.82, "ParamEyeROpen": 0.82,
		"ParamEyeLSmile": 0.0, "ParamEyeRSmile": 0.0,
		"ParamBrowLY": -0.82, "ParamBrowRY": -0.82,
		"ParamBrowLAngle": -0.85, "ParamBrowRAngle": -0.85,
		"ParamMouthForm": -0.90, "ParamMouthOpenY": 0.26,
		"ParamCheek": 0.0, "ParamAngleZ": -3.0,
	},
	"shock": {
		"ParamEyeLOpen": 1.25, "ParamEyeROpen": 1.25,
		"ParamEyeLSmile": 0.0, "ParamEyeRSmile": 0.0,
		"ParamBrowLY": 0.95, "ParamBrowRY": 0.95,
		"ParamBrowLAngle": 0.45, "ParamBrowRAngle": 0.45,
		"ParamMouthForm": -0.35, "ParamMouthOpenY": 0.82,
		"ParamCheek": 0.15, "ParamAngleZ": 2.5,
	},
	"sad": {
		"ParamEyeLOpen": 0.62, "ParamEyeROpen": 0.62,
		"ParamEyeLSmile": 0.0, "ParamEyeRSmile": 0.0,
		"ParamBrowLY": -0.45, "ParamBrowRY": -0.45,
		"ParamBrowLAngle": 0.72, "ParamBrowRAngle": 0.72,
		"ParamMouthForm": -0.80, "ParamMouthOpenY": 0.0,
		"ParamCheek": 0.0, "ParamAngleZ": 6.0,
	},
	"battle": {
		"ParamEyeLOpen": 0.92, "ParamEyeROpen": 0.92,
		"ParamEyeLSmile": 0.12, "ParamEyeRSmile": 0.12,
		"ParamBrowLY": -0.58, "ParamBrowRY": -0.58,
		"ParamBrowLAngle": -0.68, "ParamBrowRAngle": -0.68,
		"ParamMouthForm": 0.55, "ParamMouthOpenY": 0.34,
		"ParamCheek": 0.0, "ParamAngleZ": -4.0,
	},
	"cheer": {
		"ParamEyeLOpen": 0.96, "ParamEyeROpen": 0.96,
		"ParamEyeLSmile": 1.0, "ParamEyeRSmile": 1.0,
		"ParamBrowLY": 0.65, "ParamBrowRY": 0.65,
		"ParamBrowLAngle": 0.40, "ParamBrowRAngle": 0.40,
		"ParamMouthForm": 1.0, "ParamMouthOpenY": 0.56,
		"ParamCheek": 0.55, "ParamAngleZ": 5.5,
	},
	"blush": {
		"ParamEyeLOpen": 0.82, "ParamEyeROpen": 0.82,
		"ParamEyeLSmile": 0.48, "ParamEyeRSmile": 0.48,
		"ParamBrowLY": 0.18, "ParamBrowRY": 0.18,
		"ParamBrowLAngle": 0.45, "ParamBrowRAngle": 0.45,
		"ParamMouthForm": 0.22, "ParamMouthOpenY": 0.08,
		"ParamCheek": 1.0, "ParamAngleZ": 4.5,
	},
}

const MOOD_COLORS := {
	"normal": [Color(1.0, 1.0, 1.0), 0.0],
	"smile": [Color(1.06, 1.02, 0.97), 0.14],
	"smug": [Color(1.03, 0.97, 1.06), 0.16],
	"angry": [Color(1.14, 0.84, 0.82), 0.24],
	"shock": [Color(0.94, 1.02, 1.12), 0.18],
	"sad": [Color(0.82, 0.88, 1.08), 0.24],
	"battle": [Color(1.10, 0.90, 0.94), 0.20],
	"cheer": [Color(1.10, 1.04, 0.90), 0.18],
	"blush": [Color(1.09, 0.94, 0.97), 0.20],
}


## Soft rosy anime cheek blush overlay (drawn cleanly on head_base).
class CheekBlushNode extends Node2D:
	var left_pos: Vector2 = Vector2(-40.0, 0.0)
	var right_pos: Vector2 = Vector2(40.0, 0.0)
	var radius: Vector2 = Vector2(18.0, 10.0)
	var amount: float = 0.0

	func set_blush(v: float) -> void:
		var nv := clampf(v, 0.0, 1.0)
		if absf(nv - amount) > 0.004:
			amount = nv
			visible = amount > 0.02
			queue_redraw()

	func _draw() -> void:
		if amount <= 0.02:
			return
		for center: Vector2 in [left_pos, right_pos]:
			# Soft layered radial rosy glow
			for ring: float in [1.0, 0.72, 0.45]:
				var rx: float = radius.x * ring
				var ry: float = radius.y * ring
				var pts := PackedVector2Array()
				for i in range(20):
					var ang := float(i) / 20.0 * TAU
					pts.append(center + Vector2(cos(ang) * rx, sin(ang) * ry))
				var alpha := amount * (0.14 if ring > 0.9 else (0.18 if ring > 0.6 else 0.16))
				draw_colored_polygon(pts, Color(1.0, 0.42, 0.50, alpha))
			# Subtle anime blush hatch lines when strongly blushing
			if amount > 0.42:
				var line_a := (amount - 0.42) * 0.65
				var col := Color(0.92, 0.30, 0.40, line_a)
				for s: int in [-1, 0, 1]:
					var p0: Vector2 = center + Vector2(float(s) * radius.x * 0.34 - 2.0, -radius.y * 0.32)
					var p1: Vector2 = center + Vector2(float(s) * radius.x * 0.34 + 2.0, radius.y * 0.36)
					draw_line(p0, p1, col, 1.3, true)


## Crisp anime open-mouth renderer (smoothly morphs height, smile/frown curve, tongue, teeth & optional fang).
class AnimatedMouthNode extends Node2D:
	var base_width: float = 20.0
	var max_height: float = 15.0
	var open_y: float = 0.0
	var form: float = 0.0
	var has_fang: bool = false
	var line_color: Color = Color(0.36, 0.20, 0.22)
	var cavity_color: Color = Color(0.46, 0.14, 0.20)
	var tongue_color: Color = Color(0.92, 0.48, 0.54)

	func set_state(new_open: float, new_form: float) -> void:
		var o := clampf(new_open, 0.0, 1.0)
		var f := clampf(new_form, -1.0, 1.0)
		if absf(o - open_y) > 0.004 or absf(f - form) > 0.008:
			open_y = o
			form = f
			visible = open_y > 0.04
			queue_redraw()

	func _draw() -> void:
		if open_y <= 0.04:
			return
		var alpha := clampf((open_y - 0.04) / 0.10, 0.0, 1.0)
		# Width narrows slightly for surprised 'O' (negative form + large open) and widens on happy smile
		var w_scale := 0.78 + 0.30 * form - (0.16 * open_y if form < -0.1 else 0.0)
		var hw := base_width * 0.5 * clampf(w_scale, 0.55, 1.18)
		var hh := maxf(1.4, max_height * (0.14 + 0.86 * pow(open_y, 0.85)))
		var corner_y := -form * hh * 0.34
		var top_mid_y := -hh * (0.32 - form * 0.08)
		var bot_mid_y := hh * (0.76 + form * 0.10)

		var segs := 14
		var upper_pts := PackedVector2Array()
		var lower_pts := PackedVector2Array()
		for i in range(segs + 1):
			var t := float(i) / float(segs)
			var x := lerpf(-hw, hw, t)
			var u := (t - 0.5) * 2.0 # -1..1
			var arch := 1.0 - u * u
			var uy := lerpf(corner_y, top_mid_y, arch)
			var ly := lerpf(corner_y, bot_mid_y, pow(maxf(0.0, arch), 0.72))
			upper_pts.append(Vector2(x, uy))
			lower_pts.append(Vector2(x, ly))

		# Closed outline polygon (upper left->right, lower right->left)
		var poly := PackedVector2Array()
		for pt in upper_pts:
			poly.append(pt)
		for i in range(lower_pts.size() - 2, 0, -1):
			poly.append(lower_pts[i])

		var cav := Color(cavity_color.r, cavity_color.g, cavity_color.b, alpha)
		draw_colored_polygon(poly, cav)

		# Soft curved pink tongue sitting strictly inside lower half of open cavity (guaranteed simple polygon!)
		if open_y > 0.18 and (bot_mid_y - top_mid_y) > 3.5:
			var t_poly := PackedVector2Array()
			var t_segs := 10
			var t_hw := hw * 0.72
			var t_top_pts := PackedVector2Array()
			var t_bot_pts := PackedVector2Array()
			for i in range(t_segs + 1):
				var t := float(i) / float(t_segs)
				var x := lerpf(-t_hw, t_hw, t)
				var u_full := clampf(x / maxf(hw, 0.5), -0.99, 0.99)
				var arch_full := maxf(0.0, 1.0 - u_full * u_full)
				var lip_bot := lerpf(corner_y, bot_mid_y, pow(arch_full, 0.72)) - 0.6
				var lip_top := lerpf(corner_y, top_mid_y, arch_full) + 0.6
				var u_t := (t - 0.5) * 2.0
				var arch_t := maxf(0.0, 1.0 - u_t * u_t)
				var tongue_h := maxf(0.0, (lip_bot - lip_top) * 0.48 * arch_t)
				var ty_top := lip_bot - tongue_h
				t_top_pts.append(Vector2(x, ty_top))
				t_bot_pts.append(Vector2(x, lip_bot))
			for pt in t_top_pts:
				t_poly.append(pt)
			for i in range(t_bot_pts.size() - 2, 0, -1):
				t_poly.append(t_bot_pts[i])
			if t_poly.size() >= 3:
				var tcol := Color(tongue_color.r, tongue_color.g, tongue_color.b, alpha * 0.92)
				draw_colored_polygon(t_poly, tcol)

		# Crisp ivory upper teeth strip (plus Remilia's cute vampire fang!)
		if open_y > 0.16 and form > -0.65:
			var teeth_h := minf(hh * 0.28, 3.2)
			var teeth := PackedVector2Array()
			for i in range(2, segs - 1):
				teeth.append(upper_pts[i])
			for i in range(segs - 2, 1, -1):
				var p := upper_pts[i]
				teeth.append(Vector2(p.x, p.y + teeth_h))
			if teeth.size() >= 3:
				draw_colored_polygon(teeth, Color(1.0, 0.98, 0.97, alpha * 0.95))
			if has_fang:
				var fx := hw * 0.42
				var fy := upper_pts[int(segs * 0.72)].y
				var fang_tri := PackedVector2Array([
					Vector2(fx - 2.0, fy + teeth_h * 0.6),
					Vector2(fx + 2.0, fy + teeth_h * 0.6),
					Vector2(fx + 0.4, fy + teeth_h + minf(3.6, hh * 0.36)),
				])
				draw_colored_polygon(fang_tri, Color(1.0, 0.99, 0.98, alpha))

		# Clean anti-aliased anime lip outline
		var lcol := Color(line_color.r, line_color.g, line_color.b, alpha)
		draw_polyline(upper_pts, lcol, 1.65, true)
		draw_polyline(lower_pts, Color(line_color.r, line_color.g, line_color.b, alpha * 0.78), 1.2, true)


## Crisp tapered closed-eyelid lash curve (renders clean neutral blink or happy `⌒` smile-wink!).
class ClosedEyeLineNode extends Node2D:
	var eye_w: float = 30.0
	var eye_h: float = 17.0
	var is_left: bool = true
	var closed_amount: float = 0.0
	var smile_amount: float = 0.0
	var lash_color: Color = Color(0.24, 0.11, 0.13)

	func set_state(closed_t: float, smile_v: float) -> void:
		var c := clampf(closed_t, 0.0, 1.0)
		var s := clampf(smile_v, 0.0, 1.0)
		if absf(c - closed_amount) > 0.005 or absf(s - smile_amount) > 0.008:
			closed_amount = c
			smile_amount = s
			visible = closed_amount > 0.62
			queue_redraw()

	func _draw() -> void:
		if closed_amount <= 0.62:
			return
		var alpha := clampf((closed_amount - 0.62) / 0.25, 0.0, 1.0)
		var hw := eye_w * 0.56
		# Neutral blink curves slightly downward; smile blink arches gracefully upward (`⌒`)
		var curve_h := lerpf(eye_h * 0.14, -eye_h * 0.34, smile_amount)
		var y_base := lerpf(eye_h * 0.18, eye_h * 0.06, smile_amount)
		var outer_lift := -eye_h * 0.10
		var segs := 14
		var pts := PackedVector2Array()
		for i in range(segs + 1):
			var t := float(i) / float(segs)
			var x := lerpf(-hw, hw, t)
			var u := (t - 0.5) * 2.0
			var arch := 1.0 - u * u
			var wing := outer_lift * maxf(0.0, -u if is_left else u)
			var y := y_base + curve_h * arch + wing
			pts.append(Vector2(x, y))

		# Soft dark-crimson outer shadow stroke + crisp dark inner lash stroke
		draw_polyline(pts, Color(lash_color.r * 1.15, lash_color.g * 0.85, lash_color.b * 0.90, alpha * 0.55), 3.6, true)
		draw_polyline(pts, Color(lash_color.r, lash_color.g, lash_color.b, alpha), 2.3, true)
		# Cute subtle anime outer eyelash flick
		var tip := pts[0] if is_left else pts[segs]
		var dir := -1.0 if is_left else 1.0
		draw_line(tip, tip + Vector2(dir * 3.2, -1.8), Color(lash_color.r, lash_color.g, lash_color.b, alpha * 0.85), 1.8, true)


# Shared state
var _shader_mat: ShaderMaterial = null
var _accent_color: Color = Color(0.95, 0.45, 0.68)
var _target_height: float = 540.0
var _is_layered: bool = false
var _part_count: int = 1

# Legacy single-sheet fallback nodes
var _mesh_node: Polygon2D = null
var _texture: Texture2D = null
var _base_width: float = 512.0
var _base_height: float = 512.0
var _base_verts := PackedVector2Array()
var _base_uvs := PackedVector2Array()
var _deformed_verts := PackedVector2Array()

# Layered rig hierarchy
var _canvas_w: float = 512.0
var _canvas_h: float = 512.0
var _rig_scale: float = 1.0
var _neck_pivot_local: Vector2 = Vector2(0.0, -300.0)
var _body_root: Node2D = null
var _head_back_group: Node2D = null
var _head_front_group: Node2D = null
var _cheek_blush: CheekBlushNode = null
var _mouth_root: Node2D = null
var _mouth_closed: Sprite2D = null
var _mouth_open_node: AnimatedMouthNode = null
var _mouth_base_pos: Vector2 = Vector2.ZERO
var _mouth_parallax: Vector2 = Vector2(0.88, 0.80)
var _mouth_closed_base_offset: Vector2 = Vector2.ZERO

# Dynamic part registries for layered mode
var _mesh_parts: Array = [] # Array of dicts: {node, role, base_pos, pivot_local, parallax, base_verts, deformed_verts, uv_norm}
var _sprite_parts: Dictionary = {} # id -> {node, role, base_pos, parallax}
var _eyes: Dictionary = {} # "l"/"r" -> {root, base_pos, parallax, sclera, iris, iris_base_pos, upper_cover, lower_cover, lash, lash_base_pos, eye_w, eye_h}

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
	"ParamEyeBallX": 0.0,
	"ParamEyeBallY": 0.0,
	"ParamBrowLY": 0.0,
	"ParamBrowRY": 0.0,
	"ParamBrowLAngle": 0.0,
	"ParamBrowRAngle": 0.0,
	"ParamMouthForm": 0.0,
	"ParamMouthOpenY": 0.0,
	"ParamBodyAngleX": 0.0,
	"ParamBodyAngleZ": 0.0,
	"ParamHairFront": 0.0,
	"ParamHairSide": 0.0,
	"ParamCheek": 0.0,
	"ParamEarL": 0.0,
	"ParamEarR": 0.0,
	"ParamWing": 0.0,
}
var _expr_targets := {}
var _param_overrides := {}

# Animation / physics state
var _time: float = 0.0
var _blink_timer: float = 2.2
var _blink_phase: float = -1.0
var _double_blink_queued: bool = false
var _saccade_timer: float = 1.6
var _saccade_target: Vector2 = Vector2.ZERO
var _saccade_current: Vector2 = Vector2.ZERO
var _look_target: Vector2 = Vector2.ZERO
var _look_current: Vector2 = Vector2.ZERO
var _lip_target: float = 0.0
var _speaking: bool = false
var _speaking_blend: float = 0.0
var _current_expr: String = "normal"

# Independent spring pendulums for hair, ribbons, ears, wings
var _hair_front_pos: float = 0.0
var _hair_front_vel: float = 0.0
var _hair_l_pos: float = 0.0
var _hair_l_vel: float = 0.0
var _hair_r_pos: float = 0.0
var _hair_r_vel: float = 0.0
var _ribbon_l_pos: float = 0.0
var _ribbon_l_vel: float = 0.0
var _ribbon_r_pos: float = 0.0
var _ribbon_r_vel: float = 0.0
var _ear_l_pos: float = 0.0
var _ear_l_vel: float = 0.0
var _ear_r_pos: float = 0.0
var _ear_r_vel: float = 0.0
var _ear_twitch_timer: float = 2.4
var _wing_pos: float = 0.0
var _wing_vel: float = 0.0
var _prev_ax: float = 0.0
var _prev_az: float = 0.0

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
	_ensure_shader()


func _ensure_shader() -> void:
	if _shader_mat != null:
		return
	var sh := load(SHADER_PATH) as Shader
	if sh != null:
		_shader_mat = ShaderMaterial.new()
		_shader_mat.shader = sh


func _clear_rig_nodes() -> void:
	for c in get_children():
		c.queue_free()
	_mesh_node = null
	_body_root = null
	_head_back_group = null
	_head_front_group = null
	_cheek_blush = null
	_mouth_root = null
	_mouth_closed = null
	_mouth_open_node = null
	_mesh_parts.clear()
	_sprite_parts.clear()
	_eyes.clear()
	_is_layered = false
	_part_count = 1


func _load_texture(path: String) -> Texture2D:
	if path == "":
		return null
	if ResourceLoader.exists(path):
		var res := load(path) as Texture2D
		if res != null:
			return res
	if FileAccess.file_exists(path):
		var img := Image.load_from_file(path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func _px_to_rig(px: float, py: float) -> Vector2:
	return Vector2((px - _canvas_w * 0.5) * _rig_scale, (py - _canvas_h) * _rig_scale)


func setup(texture_path: String, accent_color: Color, target_height: float = 540.0) -> bool:
	_clear_rig_nodes()
	_ensure_shader()
	_accent_color = accent_color
	_target_height = maxf(64.0, target_height)

	# 1. Check for a decomposed multi-part Live2D rig manifest next to texture_path
	var manifest_dir := texture_path.get_basename()
	var manifest_path := manifest_dir.path_join("rig.userdata3.json")
	if texture_path != "" and (FileAccess.file_exists(manifest_path) or ResourceLoader.exists(manifest_path)):
		if _setup_layered_rig(manifest_dir, manifest_path):
			if _shader_mat != null:
				_shader_mat.set_shader_parameter("rim_color", _accent_color)
				_shader_mat.set_shader_parameter("layered_mode", 1.0)
			set_expression("normal")
			_apply_layered_pose()
			return true

	# 2. Legacy single-sheet fallback (for 128x128 pixel sprites without part decomposition)
	_texture = _load_texture(texture_path)
	if _texture == null:
		return false

	_mesh_node = Polygon2D.new()
	_mesh_node.name = "RigMesh"
	_mesh_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if _shader_mat != null:
		_shader_mat.set_shader_parameter("rim_color", _accent_color)
		_shader_mat.set_shader_parameter("layered_mode", 0.0)
		_mesh_node.material = _shader_mat
	add_child(_mesh_node)

	var sz := _texture.get_size()
	_base_width = maxf(1.0, sz.x)
	_base_height = maxf(1.0, sz.y)
	_mesh_node.texture = _texture
	_build_grid_mesh()
	set_expression("normal")
	_apply_legacy_deformation()
	return true


func is_layered_rig() -> bool:
	return _is_layered


func get_part_count() -> int:
	return _part_count


# ---------------------------------------------------------------------------
# Layered Multi-Part Rig Builder
# ---------------------------------------------------------------------------

func _setup_layered_rig(base_dir: String, manifest_path: String) -> bool:
	var raw := ""
	if FileAccess.file_exists(manifest_path):
		raw = FileAccess.get_file_as_string(manifest_path)
	elif ResourceLoader.exists(manifest_path):
		var jres = load(manifest_path)
		if jres != null and jres.has_method("get_data"):
			raw = JSON.stringify(jres.get_data())
	if raw == "":
		return false
	var parsed = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("parts"):
		return false

	var csize: Array = parsed.get("canvas_size", [512, 512])
	_canvas_w = maxf(1.0, float(csize[0]))
	_canvas_h = maxf(1.0, float(csize[1]))
	_rig_scale = _target_height / _canvas_h

	var neck_arr: Array = parsed.get("neck_pivot", [_canvas_w * 0.5, _canvas_h * 0.40])
	_neck_pivot_local = _px_to_rig(float(neck_arr[0]), float(neck_arr[1]))

	var parts_by_id: Dictionary = {}
	var parts_list: Array = parsed.get("parts", [])
	for p in parts_list:
		if typeof(p) == TYPE_DICTIONARY and p.has("id"):
			parts_by_id[str(p["id"])] = p

	# Build strict back-to-front hierarchy (all z_index == 0 so nothing leaks past parent UI)
	_body_root = Node2D.new()
	_body_root.name = "BodyRoot"
	add_child(_body_root)

	# 1. Back wings (behind hair & torso)
	for pid in ["wing_l", "wing_r"]:
		if parts_by_id.has(pid):
			_create_mesh_part(_body_root, base_dir, parts_by_id[pid], Vector2.ZERO)

	# 2. HeadBackGroup (twintails, back hair, ribbons, animal ears — synced to HeadFrontGroup!)
	_head_back_group = Node2D.new()
	_head_back_group.name = "HeadBackGroup"
	_head_back_group.position = _neck_pivot_local
	_body_root.add_child(_head_back_group)
	for pid in ["back_hair_l", "back_hair_r", "ribbon_l", "ribbon_r", "ear_l", "ear_r"]:
		if parts_by_id.has(pid):
			_create_mesh_part(_head_back_group, base_dir, parts_by_id[pid], _neck_pivot_local)

	# 3. Torso & Arms (ordered cleanly per character anatomy)
	var arms_behind := bool(parsed.get("arms_behind_torso", false))
	var body_order := ["arm_l", "arm_r", "torso"] if arms_behind else ["torso", "arm_l", "arm_r"]
	for pid in body_order:
		if parts_by_id.has(pid):
			_create_mesh_part(_body_root, base_dir, parts_by_id[pid], Vector2.ZERO)

	# 4. HeadFrontGroup (head_base, cheeks, clipped eyes, animated mouth, side hair, front hair, brows, headset)
	_head_front_group = Node2D.new()
	_head_front_group.name = "HeadFrontGroup"
	_head_front_group.position = _neck_pivot_local
	_body_root.add_child(_head_front_group)

	if parts_by_id.has("head_base"):
		_create_mesh_part(_head_front_group, base_dir, parts_by_id["head_base"], _neck_pivot_local)

	# Cheek blush overlay on head_base
	var cheeks_meta: Dictionary = parsed.get("cheeks", {})
	if not cheeks_meta.is_empty():
		_cheek_blush = CheekBlushNode.new()
		_cheek_blush.name = "CheekBlush"
		var cl: Array = cheeks_meta.get("l", [216.0, 180.0])
		var cr: Array = cheeks_meta.get("r", [296.0, 180.0])
		var rad: Array = cheeks_meta.get("radius", [18.0, 10.0])
		_cheek_blush.left_pos = _px_to_rig(float(cl[0]), float(cl[1])) - _neck_pivot_local
		_cheek_blush.right_pos = _px_to_rig(float(cr[0]), float(cr[1])) - _neck_pivot_local
		_cheek_blush.radius = Vector2(float(rad[0]), float(rad[1])) * _rig_scale
		_cheek_blush.visible = false
		_head_front_group.add_child(_cheek_blush)

	# Clipped Eye Assemblies (Left & Right)
	var eyes_meta: Dictionary = parsed.get("eyes", {})
	for side in ["l", "r"]:
		if eyes_meta.has(side):
			_create_eye_assembly(_head_front_group, base_dir, side, eyes_meta[side], parts_by_id)

	# Animated Mouth Assembly
	var mouth_meta: Dictionary = parsed.get("mouth", {})
	if not mouth_meta.is_empty():
		_create_mouth_assembly(_head_front_group, base_dir, mouth_meta, parts_by_id.get("mouth_closed", {}), bool(parsed.get("has_fang", false)))

	# Side hair locks (draping in front of shoulders/chest)
	for pid in ["side_hair_l", "side_hair_r"]:
		if parts_by_id.has(pid):
			_create_mesh_part(_head_front_group, base_dir, parts_by_id[pid], _neck_pivot_local)

	# Front bangs
	if parts_by_id.has("front_hair"):
		_create_mesh_part(_head_front_group, base_dir, parts_by_id["front_hair"], _neck_pivot_local)

	# Eyebrows (rendered over bangs in anime style)
	for pid in ["brow_l", "brow_r"]:
		if parts_by_id.has(pid):
			_create_sprite_part(_head_front_group, base_dir, parts_by_id[pid], _neck_pivot_local)

	# Foreground accessory (e.g. Luna's streaming headset + boom mic)
	if parts_by_id.has("headset"):
		_create_sprite_part(_head_front_group, base_dir, parts_by_id["headset"], _neck_pivot_local)

	_is_layered = true
	_part_count = parts_list.size()
	return true


func _create_mesh_part(parent: Node2D, base_dir: String, meta: Dictionary, parent_origin_rig: Vector2) -> void:
	var tex := _load_texture(base_dir.path_join(str(meta.get("file", ""))))
	if tex == null:
		return
	var bbox: Array = meta.get("bbox", [0, 0, 16, 16])
	var piv: Array = meta.get("pivot", [float(bbox[0]) + float(bbox[2]) * 0.5, float(bbox[1])])
	var grid: Array = meta.get("grid", [4, 6])
	var cols := maxi(2, int(grid[0]))
	var rows := maxi(2, int(grid[1]))
	var px0 := float(bbox[0])
	var py0 := float(bbox[1])
	var pw := float(bbox[2])
	var ph := float(bbox[3])
	var piv_rig := _px_to_rig(float(piv[0]), float(piv[1]))
	var base_pos := piv_rig - parent_origin_rig

	var poly := Polygon2D.new()
	poly.name = str(meta.get("id", "Part"))
	poly.position = base_pos
	poly.texture = tex
	poly.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if _shader_mat != null:
		poly.material = _shader_mat
	parent.add_child(poly)

	var tex_sz := tex.get_size()
	var base_verts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var uv_norm := PackedVector2Array()
	var polys: Array = []

	for r in range(rows + 1):
		var v := float(r) / float(rows)
		var py := py0 + v * ph
		for c in range(cols + 1):
			var u := float(c) / float(cols)
			var px := px0 + u * pw
			var v_rig := _px_to_rig(px, py) - piv_rig
			base_verts.append(v_rig)
			uvs.append(Vector2(u * tex_sz.x, v * tex_sz.y))
			uv_norm.append(Vector2(u, v))

	var stride := cols + 1
	for r in range(rows):
		for c in range(cols):
			var i0 := r * stride + c
			var i1 := i0 + 1
			var i2 := i0 + stride + 1
			var i3 := i0 + stride
			polys.append(PackedInt32Array([i0, i1, i2]))
			polys.append(PackedInt32Array([i0, i2, i3]))

	var deformed := base_verts.duplicate()
	poly.polygon = deformed
	poly.uv = uvs
	poly.polygons = polys

	var para: Array = meta.get("parallax", [0.0, 0.0])
	_mesh_parts.append({
		"id": str(meta.get("id", "")),
		"role": str(meta.get("role", "")),
		"node": poly,
		"base_pos": base_pos,
		"parallax": Vector2(float(para[0]), float(para[1])),
		"base_verts": base_verts,
		"deformed_verts": deformed,
		"uv_norm": uv_norm,
		"width_rig": pw * _rig_scale,
		"height_rig": ph * _rig_scale,
	})


func _create_sprite_part(parent: Node2D, base_dir: String, meta: Dictionary, parent_origin_rig: Vector2) -> void:
	var tex := _load_texture(base_dir.path_join(str(meta.get("file", ""))))
	if tex == null:
		return
	var bbox: Array = meta.get("bbox", [0, 0, 16, 16])
	var piv: Array = meta.get("pivot", [float(bbox[0]) + float(bbox[2]) * 0.5, float(bbox[1]) + float(bbox[3]) * 0.5])
	var piv_rig := _px_to_rig(float(piv[0]), float(piv[1]))
	var base_pos := piv_rig - parent_origin_rig
	var center_px := Vector2(float(bbox[0]) + float(bbox[2]) * 0.5, float(bbox[1]) + float(bbox[3]) * 0.5)
	var offset_px := center_px - Vector2(float(piv[0]), float(piv[1]))

	var sp := Sprite2D.new()
	sp.name = str(meta.get("id", "SpritePart"))
	sp.texture = tex
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sp.position = base_pos
	sp.scale = Vector2.ONE * _rig_scale
	sp.offset = offset_px
	if _shader_mat != null:
		sp.material = _shader_mat
	parent.add_child(sp)

	var para: Array = meta.get("parallax", [0.0, 0.0])
	_sprite_parts[str(meta.get("id", ""))] = {
		"id": str(meta.get("id", "")),
		"role": str(meta.get("role", "")),
		"node": sp,
		"base_pos": base_pos,
		"parallax": Vector2(float(para[0]), float(para[1])),
	}


func _create_eye_assembly(parent: Node2D, base_dir: String, side: String, eye_meta: Dictionary, parts_by_id: Dictionary) -> void:
	var center_arr: Array = eye_meta.get("center", [227.0, 180.0])
	var size_arr: Array = eye_meta.get("size", [30.0, 17.0])
	var lid_arr: Array = eye_meta.get("lid_color", [0.98, 0.90, 0.85])
	var para_arr: Array = eye_meta.get("parallax", [0.85, 0.78])

	var eye_center_rig := _px_to_rig(float(center_arr[0]), float(center_arr[1]))
	var base_pos := eye_center_rig - _neck_pivot_local
	var eye_w := float(size_arr[0]) * _rig_scale
	var eye_h := float(size_arr[1]) * _rig_scale
	var lid_col := Color(float(lid_arr[0]), float(lid_arr[1]), float(lid_arr[2]), 1.0)

	var root := Node2D.new()
	root.name = "Eye_%s" % side.to_upper()
	root.position = base_pos
	parent.add_child(root)

	# 1. Sclera with CLIP_CHILDREN_AND_DRAW (clips iris + eyelid covers strictly inside eye opening!)
	var scl_meta: Dictionary = parts_by_id.get("eye_%s_sclera" % side, {})
	var scl_tex := _load_texture(base_dir.path_join(str(scl_meta.get("file", ""))))
	var sclera := Sprite2D.new()
	sclera.name = "Sclera"
	sclera.texture = scl_tex
	sclera.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sclera.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	sclera.scale = Vector2.ONE * _rig_scale
	if not scl_meta.is_empty():
		var sb: Array = scl_meta["bbox"]
		var sc := Vector2(float(sb[0]) + float(sb[2]) * 0.5, float(sb[1]) + float(sb[3]) * 0.5)
		sclera.position = (sc - Vector2(float(center_arr[0]), float(center_arr[1]))) * _rig_scale
	root.add_child(sclera)

	# 2. Iris (child of Sclera -> clipped cleanly!)
	var iris_meta: Dictionary = parts_by_id.get("eye_%s_iris" % side, {})
	var iris_tex := _load_texture(base_dir.path_join(str(iris_meta.get("file", ""))))
	var iris := Sprite2D.new()
	iris.name = "Iris"
	iris.texture = iris_tex
	iris.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if _shader_mat != null:
		iris.material = _shader_mat
	var iris_base_pos := Vector2.ZERO
	if not iris_meta.is_empty() and not scl_meta.is_empty():
		var ib: Array = iris_meta["bbox"]
		var sb: Array = scl_meta["bbox"]
		var ic := Vector2(float(ib[0]) + float(ib[2]) * 0.5, float(ib[1]) + float(ib[3]) * 0.5)
		var sc := Vector2(float(sb[0]) + float(sb[2]) * 0.5, float(sb[1]) + float(sb[3]) * 0.5)
		iris_base_pos = ic - sc # local pixels inside Sclera (which is already scaled by _rig_scale!)
	iris.position = iris_base_pos
	sclera.add_child(iris)

	# 3. Skin-matched Upper & Lower Eyelid Covers (children of Sclera -> clipped cleanly!)
	var half_cov_w := maxf(24.0, float(size_arr[0]) * 0.85)
	var cov_h := maxf(26.0, float(size_arr[1]) * 1.65)
	var upper_cover := Polygon2D.new()
	upper_cover.name = "UpperLidCover"
	upper_cover.color = lid_col
	upper_cover.polygon = PackedVector2Array([
		Vector2(-half_cov_w, -cov_h),
		Vector2(half_cov_w, -cov_h),
		Vector2(half_cov_w, 0.0),
		Vector2(-half_cov_w, 0.0),
	])
	upper_cover.position = Vector2(0.0, -float(size_arr[1]) * 0.65)
	sclera.add_child(upper_cover)

	var lower_cover := Polygon2D.new()
	lower_cover.name = "LowerLidCover"
	lower_cover.color = lid_col.lerp(Color(1.0, 0.90, 0.88), 0.15)
	lower_cover.polygon = PackedVector2Array([
		Vector2(-half_cov_w, 0.0),
		Vector2(half_cov_w, 0.0),
		Vector2(half_cov_w, cov_h),
		Vector2(-half_cov_w, cov_h),
	])
	lower_cover.position = Vector2(0.0, float(size_arr[1]) * 0.62)
	sclera.add_child(lower_cover)

	# 4. Upper Eyelash (sibling ABOVE Sclera, descends cleanly along upper lid edge!)
	var lash_meta: Dictionary = parts_by_id.get("eye_%s_lash" % side, {})
	var lash_tex := _load_texture(base_dir.path_join(str(lash_meta.get("file", ""))))
	var lash := Sprite2D.new()
	lash.name = "UpperLash"
	lash.texture = lash_tex
	lash.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	lash.scale = Vector2.ONE * _rig_scale
	if _shader_mat != null:
		lash.material = _shader_mat
	var lash_base_pos := Vector2.ZERO
	if not lash_meta.is_empty():
		var lb: Array = lash_meta["bbox"]
		var lc := Vector2(float(lb[0]) + float(lb[2]) * 0.5, float(lb[1]) + float(lb[3]) * 0.5)
		lash_base_pos = (lc - Vector2(float(center_arr[0]), float(center_arr[1]))) * _rig_scale
	lash.position = lash_base_pos
	root.add_child(lash)

	# 5. Crisp closed-eyelid arc (renders seamlessly when eye closes or smile-winks)
	var closed_line := ClosedEyeLineNode.new()
	closed_line.name = "ClosedEyeLine"
	closed_line.eye_w = eye_w
	closed_line.eye_h = eye_h
	closed_line.is_left = (side == "l")
	closed_line.visible = false
	root.add_child(closed_line)

	_eyes[side] = {
		"root": root,
		"base_pos": base_pos,
		"parallax": Vector2(float(para_arr[0]), float(para_arr[1])),
		"sclera": sclera,
		"iris": iris,
		"iris_base_pos": iris_base_pos,
		"upper_cover": upper_cover,
		"lower_cover": lower_cover,
		"lash": lash,
		"lash_base_pos": lash_base_pos,
		"closed_line": closed_line,
		"eye_w": eye_w,
		"eye_h": eye_h,
		"eye_h_px": float(size_arr[1]),
	}


func _create_mouth_assembly(parent: Node2D, base_dir: String, mouth_meta: Dictionary, closed_meta: Dictionary, has_fang: bool) -> void:
	var c_arr: Array = mouth_meta.get("center", [256.0, 210.0])
	var para_arr: Array = mouth_meta.get("parallax", [0.88, 0.80])
	var center_rig := _px_to_rig(float(c_arr[0]), float(c_arr[1]))
	_mouth_base_pos = center_rig - _neck_pivot_local
	_mouth_parallax = Vector2(float(para_arr[0]), float(para_arr[1]))

	_mouth_root = Node2D.new()
	_mouth_root.name = "MouthRoot"
	_mouth_root.position = _mouth_base_pos
	parent.add_child(_mouth_root)

	# Closed original smile/fang sprite
	var closed_tex := _load_texture(base_dir.path_join(str(closed_meta.get("file", ""))))
	_mouth_closed = Sprite2D.new()
	_mouth_closed.name = "MouthClosed"
	_mouth_closed.texture = closed_tex
	_mouth_closed.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_mouth_closed.scale = Vector2.ONE * _rig_scale
	if _shader_mat != null:
		_mouth_closed.material = _shader_mat
	if not closed_meta.is_empty():
		var mb: Array = closed_meta["bbox"]
		var mc := Vector2(float(mb[0]) + float(mb[2]) * 0.5, float(mb[1]) + float(mb[3]) * 0.5)
		_mouth_closed_base_offset = (mc - Vector2(float(c_arr[0]), float(c_arr[1]))) * _rig_scale
		_mouth_closed.position = _mouth_closed_base_offset
	_mouth_root.add_child(_mouth_closed)

	# Animated open-mouth vector node
	_mouth_open_node = AnimatedMouthNode.new()
	_mouth_open_node.name = "MouthOpen"
	_mouth_open_node.base_width = float(mouth_meta.get("width", 20.0)) * _rig_scale
	_mouth_open_node.max_height = float(mouth_meta.get("max_height", 15.0)) * _rig_scale
	_mouth_open_node.has_fang = has_fang
	var lc: Array = mouth_meta.get("line_color", [0.36, 0.20, 0.22])
	var cc: Array = mouth_meta.get("cavity_color", [0.46, 0.14, 0.20])
	var tc: Array = mouth_meta.get("tongue_color", [0.92, 0.48, 0.54])
	_mouth_open_node.line_color = Color(float(lc[0]), float(lc[1]), float(lc[2]))
	_mouth_open_node.cavity_color = Color(float(cc[0]), float(cc[1]), float(cc[2]))
	_mouth_open_node.tongue_color = Color(float(tc[0]), float(tc[1]), float(tc[2]))
	_mouth_open_node.visible = false
	_mouth_root.add_child(_mouth_open_node)


# ---------------------------------------------------------------------------
# Legacy Single-Sheet Grid Mesh Builder
# ---------------------------------------------------------------------------

func _build_grid_mesh() -> void:
	var scale_f := _target_height / _base_height
	var draw_w := _base_width * scale_f
	var draw_h := _base_height * scale_f

	_base_verts.clear()
	_base_uvs.clear()
	var polys: Array = []

	for r in range(GRID_ROWS + 1):
		var v := float(r) / float(GRID_ROWS)
		var y := -draw_h * (1.0 - v)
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


# ---------------------------------------------------------------------------
# Public API (100% compatible with Live2DActor)
# ---------------------------------------------------------------------------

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
	# Expressive ear/wing impulse on expression switch
	match key:
		"cheer", "shock":
			_ear_l_vel += 9.0
			_ear_r_vel += 9.0
			_wing_vel += 8.5
		"angry", "battle":
			_ear_l_vel -= 7.0
			_ear_r_vel -= 7.0
			_wing_vel += 10.0
		"sad", "blush":
			_ear_l_vel -= 5.0
			_ear_r_vel -= 5.5
			_wing_vel -= 5.5


func _load_expression_params(expr: String) -> Dictionary:
	var result: Dictionary = DEFAULT_EXPRESSIONS.get("normal", {}).duplicate()
	# Seed expression-specific brow angles & defaults first
	var preset: Dictionary = DEFAULT_EXPRESSIONS.get(expr, {})
	for k in preset.keys():
		result[k] = preset[k]

	var exp_path := "%s/%s.exp3.json" % [EXPRESSIONS_DIR, expr]
	if FileAccess.file_exists(exp_path):
		var raw := FileAccess.get_file_as_string(exp_path)
		var parsed = JSON.parse_string(raw)
		if typeof(parsed) == TYPE_DICTIONARY and parsed.has("Parameters"):
			var base_vals: Dictionary = DEFAULT_EXPRESSIONS.get("normal", {})
			for item in parsed["Parameters"]:
				if typeof(item) != TYPE_DICTIONARY:
					continue
				var pid := str(item.get("Id", ""))
				var val := float(item.get("Value", 0.0))
				var blend := str(item.get("Blend", "Override"))
				if pid == "":
					continue
				if blend == "Add":
					result[pid] = float(base_vals.get(pid, 0.0)) + val
				elif blend == "Multiply":
					result[pid] = float(base_vals.get(pid, 1.0)) * val
				else:
					result[pid] = val
			return result
	return result


func play_motion(motion_key: String, loop: bool = false) -> void:
	_motion_name = motion_key.to_lower().strip_edges()
	_motion_loop = loop
	_motion_timer = 0.0
	match _motion_name:
		"idle":
			_motion_duration = 0.0
		"greet":
			_motion_duration = 0.95
			_bounce_vel = -180.0
			_ear_l_vel += 11.0
			_ear_r_vel += 10.0
			_wing_vel += 9.0
		"attack":
			_motion_duration = 0.55
			_bounce_vel = -210.0
			_wing_vel += 14.0
			_hair_l_vel -= 12.0
			_hair_r_vel += 12.0
		"cheer":
			_motion_duration = 1.15
			_bounce_vel = -260.0
			_ear_l_vel += 14.0
			_ear_r_vel += 14.0
			_wing_vel += 12.0
		"shock":
			_motion_duration = 0.68
			_shake_amp = 10.0
			_bounce_vel = -150.0
			_ear_l_vel += 15.0
			_ear_r_vel += 15.0
			_wing_vel += 13.0
		_:
			_motion_duration = 0.58
			_bounce_vel = -140.0
			_ear_l_vel += 9.0
			_ear_r_vel -= 7.0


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
	_hair_l_vel += 9.5 * s * _beat_side
	_hair_r_vel += 8.8 * s * _beat_side
	_ribbon_l_vel += 12.0 * s * _beat_side
	_ribbon_r_vel += 12.0 * s * _beat_side
	_ear_l_vel += 7.0 * s * _beat_side
	_ear_r_vel -= 7.0 * s * _beat_side
	_wing_vel += 8.5 * s


func react_hit(is_damage: bool) -> void:
	if is_damage:
		_hit_flash = 0.72
		_hit_color = Color(1.0, 0.28, 0.34)
		_shake_amp = 14.0
		_hair_front_vel += 12.0
		_hair_l_vel -= 14.0
		_hair_r_vel += 14.0
		_wing_vel += 14.0
		play_motion("shock", false)
	else:
		_hit_flash = 0.45
		_hit_color = Color(1.0, 0.96, 0.78)
		_bounce_vel = -190.0
		_beat_pulse = maxf(_beat_pulse, 0.85)
		_ear_l_vel += 10.0
		_ear_r_vel += 10.0
		_wing_vel += 9.0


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


# ---------------------------------------------------------------------------
# Frame Simulation & Independent Part Physics
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_time += dt

	# Smooth look tracking + organic idle eye saccades
	_look_current = _look_current.lerp(_look_target, minf(1.0, dt * 8.5))
	_saccade_timer -= dt
	if _saccade_timer <= 0.0:
		if _look_target.length() < 0.08:
			# Gentle natural gaze micro-glances (mostly toward camera, occasional glance aside)
			if randf() < 0.45:
				_saccade_target = Vector2(randf_range(-0.14, 0.14), randf_range(-0.08, 0.08))
			else:
				_saccade_target = Vector2(randf_range(-0.55, 0.55), randf_range(-0.24, 0.22))
		else:
			_saccade_target = Vector2(randf_range(-0.08, 0.08), randf_range(-0.05, 0.05))
		_saccade_timer = randf_range(1.4, 3.6)
	_saccade_current = _saccade_current.lerp(_saccade_target, minf(1.0, dt * 11.0))

	# Periodic eye blink (with occasional cute double blink)
	_blink_timer -= dt
	var blink_val := 0.0
	if _blink_phase >= 0.0:
		_blink_phase += dt * 7.8
		if _blink_phase >= 1.0:
			if _double_blink_queued:
				_double_blink_queued = false
				_blink_phase = 0.0
			else:
				_blink_phase = -1.0
				_blink_timer = randf_range(2.4, 4.8)
		else:
			# Crisp anime blink curve (quick close, slightly softer open)
			blink_val = pow(sin(_blink_phase * PI), 0.72)
	elif _blink_timer <= 0.0:
		_blink_phase = 0.0
		_double_blink_queued = randf() < 0.22

	# Periodic cute animal-ear twitch impulse
	_ear_twitch_timer -= dt
	if _ear_twitch_timer <= 0.0:
		_ear_twitch_timer = randf_range(2.6, 5.4)
		var pick := randf()
		if pick < 0.42:
			_ear_l_vel += randf_range(7.5, 12.5) * (1.0 if randf() < 0.5 else -1.0)
		elif pick < 0.84:
			_ear_r_vel += randf_range(7.5, 12.5) * (1.0 if randf() < 0.5 else -1.0)
		else:
			_ear_l_vel += 9.5
			_ear_r_vel += 9.5

	# Breath cycle
	var breath := 0.5 + 0.5 * sin(_time * 1.95)
	_params["ParamBreath"] = lerpf(_params["ParamBreath"], breath, minf(1.0, dt * 6.5))

	# Smooth expression parameters
	for k in DEFAULT_EXPRESSIONS["normal"].keys():
		var target := float(_expr_targets.get(k, DEFAULT_EXPRESSIONS["normal"][k]))
		_params[k] = lerpf(float(_params.get(k, target)), target, minf(1.0, dt * 9.0))

	# Head & body angles — distinctly phased so head & body articulate independently!
	var idle_head_x := sin(_time * 1.05) * 7.5 + sin(_time * 0.47) * 3.5
	var idle_head_y := cos(_time * 0.82) * 4.5 + sin(_time * 1.95 - 0.5) * 2.2
	var idle_head_z := sin(_time * 1.28 + 0.6) * 4.2
	var idle_body_x := sin(_time * 0.85 - 0.8) * 3.0
	var idle_body_z := sin(_time * 0.92 - 0.5) * 2.1

	var target_ax := _look_current.x * 24.0 + idle_head_x
	var target_ay := -_look_current.y * 18.0 + idle_head_y
	var target_az := float(_expr_targets.get("ParamAngleZ", 0.0)) + _look_current.x * 7.0 + idle_head_z + _beat_pulse * 5.2 * _beat_side
	var target_bx := _look_current.x * 7.5 + idle_body_x
	var target_bz := _look_current.x * 3.0 + idle_body_z + _beat_pulse * 3.0 * _beat_side

	# Motion impulse overlays
	if _motion_duration > 0.0 and _motion_name != "idle":
		_motion_timer += dt
		var p := clampf(_motion_timer / _motion_duration, 0.0, 1.0)
		var env := sin(p * PI)
		match _motion_name:
			"greet":
				target_az += sin(p * TAU) * 10.0 * (1.0 - p * 0.4)
				target_ay -= env * 12.0
				target_bz += sin(p * TAU) * 3.5
			"attack":
				target_ax += env * 16.0
				target_az -= env * 10.0
				target_bx += env * 5.0
			"cheer":
				target_az += sin(p * TAU * 2.0) * 12.0 * (1.0 - p * 0.35)
				target_ay += absf(sin(p * TAU)) * 9.0
				target_bz += sin(p * TAU * 2.0) * 4.0
			"shock":
				target_ay += env * 11.0
				target_az += sin(p * TAU * 3.0) * 8.5 * (1.0 - p)
			_:
				target_ay += env * 7.5
				target_az += sin(p * TAU) * 6.0
		if _motion_timer >= _motion_duration:
			if _motion_loop:
				_motion_timer = 0.0
			else:
				_motion_name = "idle"
				_motion_duration = 0.0

	_params["ParamAngleX"] = lerpf(_params["ParamAngleX"], target_ax, minf(1.0, dt * 8.0))
	_params["ParamAngleY"] = lerpf(_params["ParamAngleY"], target_ay, minf(1.0, dt * 8.0))
	_params["ParamAngleZ"] = lerpf(_params["ParamAngleZ"], target_az, minf(1.0, dt * 7.5))
	_params["ParamBodyAngleX"] = lerpf(_params["ParamBodyAngleX"], target_bx, minf(1.0, dt * 5.0))
	_params["ParamBodyAngleZ"] = lerpf(_params["ParamBodyAngleZ"], target_bz, minf(1.0, dt * 5.0))

	# Eye gaze (responds faster than head turn, just like real human eyes!)
	var target_ex := clampf(_look_current.x * 0.85 + _saccade_current.x, -1.0, 1.0)
	var target_ey := clampf(_look_current.y * 0.78 + _saccade_current.y, -1.0, 1.0)
	_params["ParamEyeBallX"] = lerpf(_params["ParamEyeBallX"], target_ex, minf(1.0, dt * 14.0))
	_params["ParamEyeBallY"] = lerpf(_params["ParamEyeBallY"], target_ey, minf(1.0, dt * 14.0))

	# Blink + lip sync
	var expr_eye_l := float(_params["ParamEyeLOpen"])
	var expr_eye_r := float(_params["ParamEyeROpen"])
	_params["ParamEyeLOpen"] = maxf(0.0, expr_eye_l * (1.0 - blink_val))
	_params["ParamEyeROpen"] = maxf(0.0, expr_eye_r * (1.0 - blink_val))

	var target_mouth := _lip_target
	if _speaking and target_mouth < 0.05:
		# Natural syllable-like lip cadence while dialogue text is speaking
		var syl := absf(sin(_time * 13.5)) * 0.65 + absf(sin(_time * 21.3 + 0.7)) * 0.35
		target_mouth = clampf(0.18 + syl * 0.68, 0.0, 0.95)
	var expr_mouth := float(_expr_targets.get("ParamMouthOpenY", 0.0))
	_params["ParamMouthOpenY"] = lerpf(_params["ParamMouthOpenY"], maxf(target_mouth, expr_mouth), minf(1.0, dt * 18.0))
	_speaking_blend = lerpf(_speaking_blend, 1.0 if _speaking else 0.0, minf(1.0, dt * 8.0))

	# Head angular velocity drives secondary hair/ribbon/ear inertia!
	var cur_ax: float = float(_params["ParamAngleX"])
	var cur_az: float = float(_params["ParamAngleZ"])
	var dax: float = (cur_ax - _prev_ax) / maxf(dt, 0.001)
	var daz: float = (cur_az - _prev_az) / maxf(dt, 0.001)
	_prev_ax = cur_ax
	_prev_az = cur_az

	# Front bangs spring
	var f_target: float = clampf(-cur_ax * 0.028 - cur_az * 0.032 + sin(_time * 2.15) * 0.16 - dax * 0.005, -1.3, 1.3)
	_hair_front_vel += ((f_target - _hair_front_pos) * 58.0 - _hair_front_vel * 6.4) * dt
	_hair_front_pos += _hair_front_vel * dt

	# Left & Right twintails / back hair (distinct natural frequencies for lively asymmetry!)
	var hl_target: float = clampf(-cur_az * 0.068 - cur_ax * 0.018 + sin(_time * 1.65) * 0.22 - daz * 0.009, -1.45, 1.45)
	var hr_target: float = clampf(-cur_az * 0.068 - cur_ax * 0.018 + sin(_time * 1.52 + 0.75) * 0.22 - daz * 0.009, -1.45, 1.45)
	_hair_l_vel += ((hl_target - _hair_l_pos) * 34.0 - _hair_l_vel * 4.2) * dt
	_hair_l_pos += _hair_l_vel * dt
	_hair_r_vel += ((hr_target - _hair_r_pos) * 30.0 - _hair_r_vel * 4.0) * dt
	_hair_r_pos += _hair_r_vel * dt

	# Ribbons (lighter, faster flutter than heavy hair)
	var rl_target: float = hl_target * 0.85 + sin(_time * 2.9) * 0.16
	var rr_target: float = hr_target * 0.85 + cos(_time * 2.7) * 0.16
	_ribbon_l_vel += ((rl_target - _ribbon_l_pos) * 72.0 - _ribbon_l_vel * 6.8) * dt
	_ribbon_l_pos += _ribbon_l_vel * dt
	_ribbon_r_vel += ((rr_target - _ribbon_r_pos) * 68.0 - _ribbon_r_vel * 6.5) * dt
	_ribbon_r_pos += _ribbon_r_vel * dt

	# Animal ears (mood posture + breathing micro-wiggle + spring twitch!)
	var ear_mood := 0.0
	match _current_expr:
		"cheer", "shock":
			ear_mood = 0.42
		"smile":
			ear_mood = 0.18
		"angry", "battle":
			ear_mood = -0.35
		"sad", "blush":
			ear_mood = -0.45
	var el_target: float = ear_mood + sin(_time * 1.95 + 0.4) * 0.10 - daz * 0.004
	var er_target: float = ear_mood + sin(_time * 1.95 + 0.9) * 0.10 + daz * 0.004
	_ear_l_vel += ((el_target - _ear_l_pos) * 86.0 - _ear_l_vel * 6.2) * dt
	_ear_l_pos += _ear_l_vel * dt
	_ear_r_vel += ((er_target - _ear_r_pos) * 82.0 - _ear_r_vel * 6.0) * dt
	_ear_r_pos += _ear_r_vel * dt

	# Bat wings (gentle rhythmic breath flap + emotion flare!)
	var wing_mood := 0.0
	match _current_expr:
		"battle", "angry", "shock":
			wing_mood = 0.48
		"cheer", "smug":
			wing_mood = 0.28
		"sad":
			wing_mood = -0.36
	var w_target := wing_mood + sin(_time * 2.05) * 0.24 + _beat_pulse * 0.35
	_wing_vel += ((w_target - _wing_pos) * 40.0 - _wing_vel * 4.8) * dt
	_wing_pos += _wing_vel * dt

	_params["ParamHairFront"] = clampf(_hair_front_pos, -1.5, 1.5)
	_params["ParamHairSide"] = clampf((_hair_l_pos + _hair_r_pos) * 0.5, -1.5, 1.5)
	_params["ParamEarL"] = clampf(_ear_l_pos, -1.2, 1.2)
	_params["ParamEarR"] = clampf(_ear_r_pos, -1.2, 1.2)
	_params["ParamWing"] = clampf(_wing_pos, -1.2, 1.2)

	# Apply explicit manual overrides last (from Studio sliders or tests)
	for k in _param_overrides.keys():
		_params[k] = float(_param_overrides[k])

	# Bounce / beat / hit decay
	_bounce_vel += (0.0 - _bounce_y) * 180.0 * dt
	_bounce_vel *= exp(-10.0 * dt)
	_bounce_y += _bounce_vel * dt
	_beat_pulse = move_toward(_beat_pulse, 0.0, dt * 3.8)
	_hit_flash = move_toward(_hit_flash, 0.0, dt * 4.5)
	_shake_amp = move_toward(_shake_amp, 0.0, dt * 38.0)

	if _is_layered:
		_apply_layered_pose()
	else:
		_apply_legacy_deformation()
	_update_shader(blink_val)


# ---------------------------------------------------------------------------
# Layered Multi-Part Transform & Mesh Deformation
# ---------------------------------------------------------------------------

func _apply_layered_pose() -> void:
	if _body_root == null:
		return

	var ax := clampf(float(_params["ParamAngleX"]) / 30.0, -1.2, 1.2)
	var ay := clampf(float(_params["ParamAngleY"]) / 30.0, -1.2, 1.2)
	var az := deg_to_rad(float(_params["ParamAngleZ"]))
	var bx := clampf(float(_params["ParamBodyAngleX"]) / 10.0, -1.3, 1.3)
	var bz := deg_to_rad(float(_params["ParamBodyAngleZ"]))
	var breath := float(_params["ParamBreath"])
	var hair_f := float(_params["ParamHairFront"])
	var hair_l := clampf(_hair_l_pos, -1.5, 1.5)
	var hair_r := clampf(_hair_r_pos, -1.5, 1.5)
	if _param_overrides.has("ParamHairSide"):
		hair_l = float(_params["ParamHairSide"])
		hair_r = float(_params["ParamHairSide"])
	var ear_l := float(_params["ParamEarL"])
	var ear_r := float(_params["ParamEarR"])
	var wing := float(_params["ParamWing"])

	var shake_x := sin(_time * 75.0) * _shake_amp
	var beat_scale := 1.0 + _beat_pulse * 0.028

	# 1. BodyRoot transform (anchored at bottom-center waist)
	_body_root.position = Vector2(bx * 6.5 * _rig_scale + shake_x, _bounce_y)
	_body_root.rotation = bz * 0.65
	_body_root.scale = Vector2(beat_scale, beat_scale)

	# 2. HeadBackGroup & HeadFrontGroup (locked to neck pivot, independent of torso!)
	var head_lift := -breath * 4.6 * _rig_scale
	var head_shift := Vector2(ax * 4.5 * _rig_scale, -ay * 3.8 * _rig_scale + head_lift)
	var head_pos := _neck_pivot_local + head_shift
	var head_rot := az * 0.92
	if _head_back_group != null:
		_head_back_group.position = head_pos
		_head_back_group.rotation = head_rot
	if _head_front_group != null:
		_head_front_group.position = head_pos
		_head_front_group.rotation = head_rot

	# 2.5D head-turn parallax unit vector (in rig pixels)
	var px_turn := ax * 12.5 * _rig_scale
	var py_turn := -ay * 9.5 * _rig_scale

	# 3. Deform every subdivided mesh part independently according to its anatomical role
	for p in _mesh_parts:
		var node: Polygon2D = p["node"]
		var role: String = p["role"]
		var base_pos: Vector2 = p["base_pos"]
		var para: Vector2 = p["parallax"]
		var base_verts: PackedVector2Array = p["base_verts"]
		var def_verts: PackedVector2Array = p["deformed_verts"]
		var uv_norm: PackedVector2Array = p["uv_norm"]
		var h_rig: float = p["height_rig"]
		var w_rig: float = p["width_rig"]
		var count := base_verts.size()

		# Reset node transform to base + role-specific rigid articulation
		node.position = base_pos + Vector2(px_turn * para.x, py_turn * para.y)
		node.rotation = 0.0
		node.scale = Vector2.ONE

		match role:
			"torso":
				for i in range(count):
					var bv := base_verts[i]
					var uv := uv_norm[i]
					var h_inv := 1.0 - uv.y # 0=bottom, 1=top
					var chest_w := exp(-pow((uv.y - 0.36) / 0.28, 2.0))
					var x := bv.x * (1.0 + breath * 0.022 * chest_w) + bx * 4.0 * _rig_scale * h_inv
					var y := bv.y - breath * 4.8 * _rig_scale * (chest_w * 0.95 + h_inv * 0.35)
					def_verts[i] = Vector2(x, y)

			"arm_l", "arm_r":
				var side_sign := -1.0 if role == "arm_l" else 1.0
				node.position = base_pos + Vector2(side_sign * breath * 1.8 * _rig_scale, -breath * 3.8 * _rig_scale)
				node.rotation = side_sign * (breath * 0.018 + _beat_pulse * 0.028) + bz * 0.25
				for i in range(count):
					var bv := base_verts[i]
					var uv := uv_norm[i]
					var t := uv.y * uv.y
					var sway := sin(_time * 1.95 + (0.0 if side_sign < 0.0 else 0.5)) * 1.8 * _rig_scale * t
					def_verts[i] = Vector2(bv.x + sway * side_sign, bv.y)

			"wing_l", "wing_r":
				var is_l := (role == "wing_l")
				var side_sign := -1.0 if is_l else 1.0
				node.position = base_pos + Vector2(0.0, -breath * 3.8 * _rig_scale)
				# Flap smoothly around shoulder root!
				var flap_ang := side_sign * (-wing * 0.17 - breath * 0.05)
				node.rotation = flap_ang
				for i in range(count):
					var bv := base_verts[i]
					var uv := uv_norm[i]
					# t = 0 at inner shoulder root, 1 at outer wingtip
					var t := (1.0 - uv.x) if is_l else uv.x
					var bend := pow(t, 1.55)
					var tip_dy := (-wing * 13.0 - sin(_time * 2.8 - t * 1.6) * 3.2) * _rig_scale * bend
					var tip_dx := side_sign * (wing * 4.0 * _rig_scale * bend)
					def_verts[i] = Vector2(bv.x + tip_dx, bv.y + tip_dy)

			"twintail_l", "twintail_r", "back_hair_l", "back_hair_r":
				var is_l := (role == "twintail_l" or role == "back_hair_l")
				var is_twintail := role.begins_with("twintail")
				var raw_sway := hair_l if is_l else hair_r
				var sway_val := clampf(raw_sway, -1.25, 1.25) if is_twintail else clampf(raw_sway, -0.75, 0.75)
				var amp := (26.0 if is_twintail else 12.0) * _rig_scale
				var phase_off := 0.0 if is_l else 0.85
				# Gentle root rotation + quadratic pendulum curve down to tips!
				node.rotation = sway_val * (0.062 if is_twintail else 0.022)
				for i in range(count):
					var bv := base_verts[i]
					var uv := uv_norm[i]
					var t := uv.y
					var t2 := t * t
					var ripple := sin(_time * 2.85 - t * 2.6 + phase_off) * (3.0 if is_twintail else 1.8) * _rig_scale * t
					var dx := sway_val * amp * t2 + ripple
					var dy := -absf(sway_val) * amp * 0.14 * t2 + breath * 1.6 * _rig_scale * t
					def_verts[i] = Vector2(bv.x + dx, bv.y + dy)

			"ribbon_l", "ribbon_r":
				var is_l := (role == "ribbon_l")
				var r_val := _ribbon_l_pos if is_l else _ribbon_r_pos
				node.rotation = r_val * 0.11
				for i in range(count):
					var bv := base_verts[i]
					var t := uv_norm[i].y
					var dx := r_val * 9.0 * _rig_scale * (t * t)
					def_verts[i] = Vector2(bv.x + dx, bv.y)

			"ear_l", "ear_r":
				var is_l := (role == "ear_l")
				var side_sign := -1.0 if is_l else 1.0
				var ev := ear_l if is_l else ear_r
				# Ear pivots cleanly around base on crown!
				node.rotation = side_sign * (-ev * 0.16)
				for i in range(count):
					var bv := base_verts[i]
					var tip_w := pow(1.0 - uv_norm[i].y, 1.5) # 1 at ear tip, 0 at base
					var dx := side_sign * (-ev * 6.5 * _rig_scale * tip_w)
					var dy := -ev * 4.5 * _rig_scale * tip_w
					def_verts[i] = Vector2(bv.x + dx, bv.y + dy)

			"side_hair_l", "side_hair_r":
				var is_l := (role == "side_hair_l")
				var sway_val := (hair_l if is_l else hair_r) * 0.72 + hair_f * 0.35
				node.rotation = sway_val * 0.055
				for i in range(count):
					var bv := base_verts[i]
					var t := uv_norm[i].y
					var dx := sway_val * 14.0 * _rig_scale * (t * t)
					var dy := -absf(sway_val) * 2.2 * _rig_scale * t
					def_verts[i] = Vector2(bv.x + dx, bv.y + dy)

			"front_hair":
				for i in range(count):
					var bv := base_verts[i]
					var uv := uv_norm[i]
					var t := uv.y
					var edge := absf(uv.x - 0.5) * 2.0
					var dx := hair_f * 9.5 * _rig_scale * (t * t) + ax * (uv.x - 0.5) * -4.0 * _rig_scale
					var dy := absf(hair_f) * 1.4 * _rig_scale * t + ay * (0.5 - t) * 3.0 * _rig_scale * edge
					def_verts[i] = Vector2(bv.x + dx, bv.y + dy)

			"head_base":
				# 2.5D head-turn cheek foreshortening (near cheek subtly widens, far cheek narrows)
				for i in range(count):
					var bv := base_verts[i]
					var uv := uv_norm[i]
					var cx := (uv.x - 0.5) * 2.0 # -1..1
					var depth := cos(cx * PI * 0.45)
					var dx := ax * (depth * 4.5 - absf(cx) * 3.2 * signf(cx) * signf(ax)) * _rig_scale
					var dy := -ay * (depth * 3.5) * _rig_scale
					def_verts[i] = Vector2(bv.x + dx, bv.y + dy)

			_:
				for i in range(count):
					def_verts[i] = base_verts[i]

		node.polygon = def_verts

	# 4. Update Cheek Blush overlay
	if _cheek_blush != null:
		_cheek_blush.position = Vector2(px_turn * 0.56, py_turn * 0.46)
		_cheek_blush.set_blush(float(_params["ParamCheek"]))

	# 5. Update Clipped Eye Assemblies (Gliding Iris + Physical Blink Eyelids + Smile Squint!)
	var eye_ball_x := clampf(float(_params["ParamEyeBallX"]), -1.0, 1.0)
	var eye_ball_y := clampf(float(_params["ParamEyeBallY"]), -1.0, 1.0)
	for side: String in ["l", "r"]:
		if not _eyes.has(side):
			continue
		var e: Dictionary = _eyes[side]
		var is_l: bool = (side == "l")
		var open_v := clampf(float(_params["ParamEyeLOpen" if is_l else "ParamEyeROpen"]), 0.0, 1.35)
		var smile_v := clampf(float(_params["ParamEyeLSmile" if is_l else "ParamEyeRSmile"]), 0.0, 1.0)

		var root: Node2D = e["root"]
		var para: Vector2 = e["parallax"]
		root.position = e["base_pos"] + Vector2(px_turn * para.x, py_turn * para.y)
		# Subtle 2.5D perspective narrowing of the far eye when turning head left/right
		var eye_persp_x := 1.0 - maxf(0.0, (-ax if is_l else ax)) * 0.10
		root.scale = Vector2(eye_persp_x, 1.0)

		var sclera: Sprite2D = e["sclera"]
		var iris: Sprite2D = e["iris"]
		var upper_cover: Polygon2D = e["upper_cover"]
		var lower_cover: Polygon2D = e["lower_cover"]
		var lash: Sprite2D = e["lash"]
		var closed_line: ClosedEyeLineNode = e["closed_line"]
		var eye_h_px: float = e["eye_h_px"]
		var eye_h: float = e["eye_h"]

		# Wide-eyed shock scaling (> 1.0)
		var wide_boost := maxf(0.0, open_v - 1.0)
		sclera.scale = Vector2(_rig_scale, _rig_scale * (1.0 + wide_boost * 0.36))

		# Clipped iris glides freely inside sclera!
		var iris_dx := eye_ball_x * 6.0
		var iris_dy := eye_ball_y * 3.8
		iris.position = e["iris_base_pos"] + Vector2(iris_dx, iris_dy)
		var iris_sc := 1.0 - wide_boost * 0.30 # pupil/iris shrinks slightly on shock!
		iris.scale = Vector2(iris_sc, iris_sc)

		# Eyelid cover sweeps cleanly from top of sclera as open_v drops 1.0 -> 0.0
		var closed_t := clampf(1.0 - open_v, 0.0, 1.0)
		var smile_lift := smile_v * 0.24
		var upper_y := lerpf(-eye_h_px * 0.62, eye_h_px * (0.50 - smile_lift * 0.45), closed_t)
		upper_cover.position = Vector2(0.0, upper_y)
		var lower_y := lerpf(eye_h_px * 0.62, eye_h_px * 0.24, maxf(smile_v * 0.68, closed_t * 0.35))
		lower_cover.position = Vector2(0.0, lower_y)

		# Fade Sclera cleanly to 0 at full close so seamless head_base skin shows underneath (zero oval patch!)
		var sclera_a := 1.0 - clampf((closed_t - 0.72) / 0.22, 0.0, 1.0)
		sclera.visible = sclera_a > 0.02
		sclera.modulate.a = sclera_a

		# Upper eyelash descends smoothly, then hands off cleanly to crisp ClosedEyeLineNode!
		var lash_dy := closed_t * eye_h * (0.58 - smile_lift * 0.32) - wide_boost * eye_h * 0.24
		lash.position = e["lash_base_pos"] + Vector2(0.0, lash_dy)
		var lash_sy := lerpf(1.0, 0.62, closed_t)
		lash.scale = Vector2(_rig_scale, _rig_scale * lash_sy)
		var lash_a := 1.0 - clampf((closed_t - 0.64) / 0.24, 0.0, 1.0)
		lash.visible = lash_a > 0.02
		lash.modulate.a = lash_a

		if closed_line != null:
			closed_line.set_state(closed_t, smile_v)

	# 6. Update Animated Mouth (Closed Original <-> Open Talking/Singing/Surprised!)
	if _mouth_root != null:
		var m_open := clampf(float(_params["ParamMouthOpenY"]), 0.0, 1.0)
		var m_form := clampf(float(_params["ParamMouthForm"]), -1.0, 1.0)
		_mouth_root.position = _mouth_base_pos + Vector2(px_turn * _mouth_parallax.x, py_turn * _mouth_parallax.y)
		if _mouth_closed != null:
			var closed_a := 1.0 - clampf((m_open - 0.05) / 0.12, 0.0, 1.0)
			_mouth_closed.visible = closed_a > 0.02
			_mouth_closed.modulate.a = closed_a
			_mouth_closed.scale = Vector2(_rig_scale * (1.0 + m_form * 0.09), _rig_scale * (1.0 - m_form * 0.10))
			_mouth_closed.position = _mouth_closed_base_offset + Vector2(0.0, -m_form * 1.2 * _rig_scale)
		if _mouth_open_node != null:
			_mouth_open_node.set_state(m_open, m_form)

	# 7. Update Eyebrows & Foreground Accessories (Headset)
	for pid in _sprite_parts.keys():
		var sp_info: Dictionary = _sprite_parts[pid]
		var sp: Sprite2D = sp_info["node"]
		var role: String = sp_info["role"]
		var base_pos: Vector2 = sp_info["base_pos"]
		var para: Vector2 = sp_info["parallax"]
		var p_off := Vector2(px_turn * para.x, py_turn * para.y)
		if role == "brow_l" or role == "brow_r":
			var is_l := (role == "brow_l")
			var by_v := clampf(float(_params["ParamBrowLY" if is_l else "ParamBrowRY"]), -1.2, 1.2)
			var ba_v := clampf(float(_params["ParamBrowLAngle" if is_l else "ParamBrowRAngle"]), -1.0, 1.0)
			var side_sign := -1.0 if is_l else 1.0
			sp.position = base_pos + p_off + Vector2(0.0, -by_v * 7.2 * _rig_scale)
			# Negative angle = angry inward furrow (\ /); positive = worried/soft (/ \)
			sp.rotation = side_sign * (-ba_v * 0.24)
		else:
			# Foreground accessory (headset + mic boom) with extra 2.5D depth parallax
			sp.position = base_pos + p_off


# ---------------------------------------------------------------------------
# Legacy Single-Sheet Fallback Deformation
# ---------------------------------------------------------------------------

func _apply_legacy_deformation() -> void:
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
		var u := (bp.x / draw_w) + 0.5
		var v := 1.0 + (bp.y / draw_h)
		var h := clampf(1.0 - v, 0.0, 1.0)

		var head_w := smoothstep(0.58, 0.22, v)
		var chest_w := exp(-pow((v - 0.62) / 0.24, 2.0))
		var edge_x := absf(u - 0.5) * 2.0
		var hair_w := clampf(smoothstep(0.75, 0.25, v) * (0.35 + edge_x * 0.85), 0.0, 1.0)
		var mouth_w := exp(-pow((u - 0.5) / 0.14, 2.0) - pow((v - 0.37) / 0.08, 2.0))

		var x := bp.x * beat_scale
		var y := bp.y * beat_scale

		x *= 1.0 + breath * 0.012 * chest_w
		y -= breath * 5.5 * (chest_w * 0.8 + head_w * 0.65)

		x += bx * 7.5 * h
		var body_rot := bz * h * 0.6
		if absf(body_rot) > 0.0001:
			var cb := cos(body_rot)
			var sb := sin(body_rot)
			var rx := x * cb - y * sb
			var ry := x * sb + y * cb
			x = rx
			y = ry

		var depth := cos((u - 0.5) * PI * 0.9)
		var turn_dx := ax * (11.0 + 9.0 * depth) * head_w
		var turn_dy := -ay * (8.5 + 4.0 * depth) * head_w
		x += turn_dx + ax * (u - 0.5) * -9.0 * head_w * signf(u - 0.5)
		y += turn_dy + ay * (u - 0.5) * (u - 0.5) * 7.0 * head_w

		if head_w > 0.01 and absf(az) > 0.0001:
			var pivot_y := -draw_h * 0.56
			var lx := x
			var ly := y - pivot_y
			var ch := cos(az * head_w)
			var sh := sin(az * head_w)
			x = lx * ch - ly * sh
			y = pivot_y + lx * sh + ly * ch

		x += (hair_s * 12.0 + hair_f * 5.5) * hair_w
		y += absf(hair_s) * 2.5 * hair_w
		y += mouth * 5.5 * mouth_w
		y -= eye_smile * 3.0 * head_w * edge_x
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
	_shader_mat.set_shader_parameter("layered_mode", 1.0 if _is_layered else 0.0)
	_shader_mat.set_shader_parameter("blush_amount", blush)
	_shader_mat.set_shader_parameter("eye_blink", maxf(blink_val, eye_closed * 0.65))
	_shader_mat.set_shader_parameter("mouth_open", mouth)
	_shader_mat.set_shader_parameter("hit_flash", _hit_flash)
	_shader_mat.set_shader_parameter("hit_color", _hit_color)
	_shader_mat.set_shader_parameter("speaking_glow", _speaking_blend)
	_shader_mat.set_shader_parameter("spotlight", _speaking_blend * 0.85)
	_shader_mat.set_shader_parameter("time_sec", _time)
	_shader_mat.set_shader_parameter("uv_offset_x", offset_x)
