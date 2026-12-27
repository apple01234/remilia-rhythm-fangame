class_name Field
extends Node2D
## 맵 하나. data/maps/<map_id>.gd(MapScript)의 레이아웃으로 바닥 타일을 깔고,
## 오브젝트(나무·기둥·테이블 등)는 별도 스프라이트 레이어에 투명 배경으로 얹는다.
## 또한 지역·상황별 카메라 줌/연출/분위기 효과를 적용한다.

const TILE := 48
## 레이아웃 속 위치 표시 문자. 그 칸은 MapScript.base_tile()로 깔리고, at("1")로 좌표를 얻는다
const MARKS := "0123456789@$%&!?+<>{}()[]/;_"
## 바닥 타일 위에 별도 투명 스프라이트 레이어로 올리는 오브젝트 문자 -> objects 아틀라스 키
const OBJECT_TILES := {
	"T": "T",
	"D": "D",
	"-": "dash",
	"^": "pine",
	"*": "crystal",
	"K": "K",
	"P": "P",
	"n": "n",
	"|": "guard",
	"L": "L",
}
## 출구, 도착 칸, 문 표시. 사람이나 물건이 서지 않는 칸이라 길을 이어 그린다
const EXIT_MARKS := "<>{}()[]?"
const FLOOR_CANDIDATES := [".", ",", "S", "c", "G", "t", "F", "A", "I", "=", "C", "B", "r"]

var map_id := ""
## 들어올 칸. Vector2i 또는 표시 문자(String)
var spawn: Variant = Vector2i.ZERO
var spawn_cell := Vector2i.ZERO
var spawn_facing := Vector2i.DOWN
var script_obj: MapScript
var rows: Array = []
var marks: Dictionary = {} # 표시 문자 -> [Vector2i, ...]

static var _objective_hud_hidden := false

var _cam_profile: Dictionary = {}
var _cam_base_zoom := 1.7
var _look_ahead_px := 10.0
var _look_offset := Vector2.ZERO
var _shake_amp := 0.0
var _shake_time := 0.0
var _shake_duration := 0.0
var _rumble_timer := 0.0
var _fx_layer: CanvasLayer
var _fx_overlay: Control
var _obj_layer: CanvasLayer = null
var _obj_panel: PanelContainer = null
var _obj_badge: Label = null
var _obj_label: Label = null
var _last_objective := ""
var _pcam_host: Node = null
var _pcam_main: Node2D = null
var _pcam_focus: Node2D = null
var _post_fx: Dictionary = {}
var _native_modulate: CanvasModulate = null
var _lit_root: Node2D = null
var _lit_player_light: Node2D = null
var _lit_dynamic_lights: Array = [] # [[light, actor_or_null, base_energy, phase, kind]]
var _water_layer: Node2D = null
var _water_strips: Array = [] # [[liquid_node, world_rect]]
var _fx_clock := 0.0
var _lit_tick_acc := 0.0

@onready var ground: TileMapLayer = $Ground
@onready var objects_layer: Node2D = $Objects
@onready var actors: Node2D = $Actors
@onready var player: Node2D = $Actors/Player
@onready var camera: Camera2D = $Actors/Player/Camera2D


func _ready() -> void:
	script_obj = load("res://data/maps/%s.gd" % map_id).new()
	script_obj.field = self
	var base := script_obj.base_tile()
	for raw: String in script_obj.layout():
		var y := rows.size()
		var row := ""
		for x in raw.length():
			if MARKS.contains(raw[x]):
				if not marks.has(raw[x]):
					marks[raw[x]] = []
				marks[raw[x]].append(Vector2i(x, y))
				row += base
			else:
				row += raw[x]
		rows.append(row)
	spawn_cell = spawn if spawn is Vector2i else marks[spawn][0]
	_paint_ground()
	_setup_camera_and_fx()
	script_obj.setup()
	_refresh_world_visuals()
	player.position = cell_to_pos(spawn_cell)
	player.facing = spawn_facing
	camera.reset_smoothing()
	_play_entry_camera()


## 전투를 마치고 돌아온 필드: _exit_tree()에서 걷어 낸 조명과 설정 연결을 되살린다
func _enter_tree() -> void:
	if is_node_ready():
		_connect_settings()
		_refresh_world_visuals.call_deferred()


func _exit_tree() -> void:
	_clear_lit_lighting()
	if GameState.post_fx_changed.is_connected(_apply_post_fx):
		GameState.post_fx_changed.disconnect(_apply_post_fx)
	if GameState.skin_changed.is_connected(_sync_player_skin_light):
		GameState.skin_changed.disconnect(_sync_player_skin_light)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.is_echo():
		var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		if code == KEY_TAB and map_id != "prologue" and not Dialogue.is_open and not Cutscene.is_playing and not Game.busy:
			_objective_hud_hidden = not _objective_hud_hidden
			_update_objective_hud()
			Game.play_sfx("cursor", -6.0)
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_fx_clock += delta
	_tick_lit_lights(delta)
	_update_objective_hud()
	# 플레이어 시선 방향으로 부드럽게 선행 카메라 오프셋 이동
	var target_look := Vector2(player.facing) * _look_ahead_px
	if Dialogue.is_open:
		target_look *= 0.25
	_look_offset = _look_offset.lerp(target_look, 1.0 - exp(-7.5 * delta))

	# 카메라 흔들림(사고, 광산 진동 등)
	var shake_vec := Vector2.ZERO
	if _shake_time > 0.0:
		_shake_time = maxf(0.0, _shake_time - delta)
		var decay := _shake_time / maxf(0.01, _shake_duration)
		var amp := _shake_amp * decay
		shake_vec = Vector2(randf_range(-amp, amp), randf_range(-amp, amp))
	elif not Dialogue.is_open and not Game.busy and float(_cam_profile.get("rumble", 0.0)) > 0.0:
		_rumble_timer -= delta
		if _rumble_timer <= 0.0:
			_rumble_timer = randf_range(5.5, 11.0)
			shake(float(_cam_profile["rumble"]) * 2.4, 0.35)

	if _pcam_main != null:
		PluginBridge.call_if(_pcam_main, "set_follow_target_offset", [_look_offset])
		camera.offset = shake_vec
	else:
		camera.offset = _look_offset + shake_vec


## 외부 이벤트(고속도로 사고, 보스 연출 등)에서 카메라 흔들림 호출
## 필드 전용 픽셀아트 VFX 스프라이트 재생 (먼지, 얼음 반짝임, 상호작용, 상자, 워프, 피격)
## dir이 주어지면(예: step_dust) 이동 반대 방향으로 회전·반전 및 잔류 이동을 적용한다.
func spawn_vfx(fx_name: String, world_pos: Vector2, scale_from := 0.75, scale_to := 1.25, duration := 0.32, dir := Vector2i.ZERO) -> void:
	var tex := ArcadeTheme.sprite("vfx", fx_name)
	if tex == null:
		return
	var sp := Sprite2D.new()
	sp.texture = tex
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.centered = true
	var drift := Vector2.ZERO
	if dir != Vector2i.ZERO:
		if dir == Vector2i.RIGHT:
			sp.flip_h = true
			drift = Vector2(-10.0, 0.0)
		elif dir == Vector2i.LEFT:
			drift = Vector2(10.0, 0.0)
		elif dir == Vector2i.UP:
			sp.rotation = PI * 0.5
			drift = Vector2(0.0, 11.0)
		elif dir == Vector2i.DOWN:
			sp.rotation = -PI * 0.5
			drift = Vector2(0.0, -10.0)
	sp.position = world_pos
	sp.z_index = 3
	sp.scale = Vector2.ONE * scale_from
	add_child(sp)
	var tw := sp.create_tween()
	tw.set_parallel(true)
	tw.tween_property(sp, "scale", Vector2.ONE * scale_to, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if drift != Vector2.ZERO:
		tw.tween_property(sp, "position", world_pos + drift, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(sp, "modulate:a", 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(sp.queue_free)


func shake(intensity := 8.0, duration := 0.28) -> void:
	_shake_amp = maxf(_shake_amp, intensity)
	_shake_duration = maxf(duration, 0.05)
	_shake_time = _shake_duration
	if _pcam_main != null and _pcam_main.has_method("emit_noise"):
		var jitter := Transform2D(randf_range(-0.015, 0.015), Vector2(randf_range(-intensity, intensity), randf_range(-intensity, intensity)))
		_pcam_main.call("emit_noise", jitter)


## PhantomCamera2D 대화·보스 연출용 포커스 전환 (플러그인 미설치 시 Camera2D 줌 폴백)
func focus_camera(world_pos: Vector2, zoom_boost := 0.16) -> void:
	var target_zoom := Vector2.ONE * clampf(_cam_base_zoom + zoom_boost, 1.3, 2.35)
	if _pcam_focus != null:
		_pcam_focus.global_position = world_pos
		PluginBridge.call_if(_pcam_focus, "set_zoom", [target_zoom])
		PluginBridge.set_prop(_pcam_focus, "zoom", target_zoom)
		PluginBridge.set_prop(_pcam_focus, "priority", 20)
	else:
		var tw := create_tween()
		tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(camera, "zoom", target_zoom, 0.35)


func clear_camera_focus() -> void:
	if _pcam_focus != null:
		PluginBridge.set_prop(_pcam_focus, "priority", 0)
	else:
		var tw := create_tween()
		tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(camera, "zoom", Vector2.ONE * _cam_base_zoom, 0.35)


func teleport_camera() -> void:
	if _pcam_main != null:
		PluginBridge.call_if(_pcam_main, "teleport_position", [])
	camera.reset_smoothing()


func _paint_ground() -> void:
	# NPC와 상자 표시가 길, 선로, 부두 한가운데 놓여도 그림은 연결한다.
	# 충돌, 이동, 미끄럼 판정에는 기존 rows를 사용한다.
	var visual_rows := rows.duplicate()
	for cells in marks.values():
		for cell: Vector2i in cells:
			for direction in [Vector2i.RIGHT, Vector2i.DOWN]:
				var before := tile_at(cell - direction)
				var after := tile_at(cell + direction)
				var surface := ""
				if before in ["=", "C", "B", "r", "-"] and before == after:
					surface = before
				elif (before == "=" and after == "D") or (before == "D" and after == "="):
					surface = "="
				elif before == "D" and after == "r":
					surface = "r"
				if not surface.is_empty():
					_set_tile(visual_rows, cell, surface)
					break
	_extend_paths_to_exits(visual_rows)
	_match_floor_around_marks(visual_rows)

	# 오브젝트 레이어 초기화
	for child in objects_layer.get_children():
		child.queue_free()

	ground.tile_set = Tiles.tile_set()
	for y in visual_rows.size():
		for x in visual_rows[y].length():
			var cell := Vector2i(x, y)
			var tile: String = visual_rows[y][x]
			assert(Tiles.CHARS.contains(tile), "%s: 알 수 없는 타일 '%s' (%d, %d)" % [map_id, tile, x, y])

			if OBJECT_TILES.has(tile):
				# 1단계: 바닥 타일맵에는 배경(바닥)만 끊김 없이 깐다
				var under := _floor_under(visual_rows, cell)
				var u_neighbors := 0
				if Tiles.CONNECTED.contains(under):
					for side in Tiles.NEIGHBORS.size():
						var adjacent: Vector2i = cell + Tiles.NEIGHBORS[side]
						if Tiles.joins(under, _read_tile(visual_rows, adjacent)):
							u_neighbors |= 1 << side
				ground.set_cell(cell, 0, Tiles.terrain_atlas(under, u_neighbors))
				# 2단계: 투명 오브젝트 스프라이트를 위 레이어에 배치
				_place_object_sprite(cell, OBJECT_TILES[tile])
			else:
				var neighbors := 0
				if Tiles.CONNECTED.contains(tile):
					for side in Tiles.NEIGHBORS.size():
						var adjacent: Vector2i = cell + Tiles.NEIGHBORS[side]
						if Tiles.joins(tile, _read_tile(visual_rows, adjacent)):
							neighbors |= 1 << side
				ground.set_cell(cell, 0, Tiles.terrain_atlas(tile, neighbors))
	_fill_path_corners(visual_rows)


static func _set_tile(tile_rows: Array, cell: Vector2i, tile: String) -> void:
	var row: String = tile_rows[cell.y]
	tile_rows[cell.y] = row.substr(0, cell.x) + tile + row.substr(cell.x + 1)


## 그 칸에 놓인 표시 문자. 없으면 빈 문자열
func _mark_at(cell: Vector2i) -> String:
	for mark: String in marks:
		if cell in marks[mark]:
			return mark
	return ""


## 출구와 문 표시가 줄지어 있어도 흙길과 카펫이 문이나 맵 끝까지 이어지게 그린다
func _extend_paths_to_exits(visual_rows: Array) -> void:
	for step in 3:
		for mark: String in marks:
			for cell: Vector2i in marks[mark]:
				for direction in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var ahead: Vector2i = cell + direction
					var next := _mark_at(ahead)
					var leads_out := next in ["<", ">"] or (next == "" and _read_tile(visual_rows, ahead) in ["D", "L"])
					if EXIT_MARKS.contains(mark) and not leads_out:
						leads_out = next != "" or _read_tile(visual_rows, ahead) == "O"
					var surface := _read_tile(visual_rows, cell - direction)
					if leads_out and surface in ["=", "C"]:
						_set_tile(visual_rows, cell, surface)
						break


## 사람, 상자, 표지판 밑은 맵의 기본 바닥 대신 주변 바닥과 같게 그린다.
## 얼음은 미끄러지는 칸으로 오해할 수 있어서 따라 그리지 않는다.
func _match_floor_around_marks(visual_rows: Array) -> void:
	var base := script_obj.base_tile()
	for mark: String in marks:
		if EXIT_MARKS.contains(mark):
			continue
		for cell: Vector2i in marks[mark]:
			if tile_at(cell) != _read_tile(visual_rows, cell):
				continue
			var counts: Dictionary = {}
			for direction in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				var near: Vector2i = cell + direction
				var tile := tile_at(near)
				if tile == ",":
					tile = "."
				if _mark_at(near) == "" and (tile == base or ".SctGFAs:".contains(tile)):
					counts[tile] = int(counts.get(tile, 0)) + 1
			var best := base
			for tile: String in counts:
				if int(counts[tile]) > int(counts.get(best, 0)):
					best = tile
			_set_tile(visual_rows, cell, best)


## 두 칸 이상 넓은 흙길은 타일 네 장이 만나는 곳에 풀 모서리가 구멍처럼 남는다. 그 자리를 흙으로 메운다
func _fill_path_corners(visual_rows: Array) -> void:
	var old := ground.get_node_or_null("PathCorners")
	if old != null:
		old.free()
	var corners := Node2D.new()
	corners.name = "PathCorners"
	ground.add_child(corners)
	var tile_origin := Vector2(Tiles.terrain_atlas("=", 15) * Tiles.SIZE)
	var source: TileSetAtlasSource = ground.tile_set.get_source(0)
	for y in visual_rows.size():
		for x in visual_rows[y].length():
			if visual_rows[y][x] != "=":
				continue
			var cell := Vector2i(x, y)
			for side in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
				if not (Tiles.joins("=", _read_tile(visual_rows, cell + Vector2i(side.x, 0)))
						and Tiles.joins("=", _read_tile(visual_rows, cell + Vector2i(0, side.y)))
						and Tiles.joins("=", _read_tile(visual_rows, cell + side))):
					continue
				var patch := Sprite2D.new()
				patch.texture = source.texture
				patch.region_enabled = true
				patch.region_rect = Rect2(tile_origin + Vector2(20, 20), Vector2(8, 8))
				patch.position = cell_to_pos(cell) + Vector2(side) * 20.0
				corners.add_child(patch)


func _floor_under(tile_rows: Array, cell: Vector2i) -> String:
	var tile := _read_tile(tile_rows, cell)
	if tile == "-":
		return "A"
	if tile == "T":
		return "."
	if tile == "D":
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var adj := _read_tile(tile_rows, cell + d)
			if adj in ["W", "w", "X", "#"]:
				return adj
		return "W"
	# 가드레일은 도로 끝에 줄지어 서므로, 한 칸이라도 아스팔트와 닿으면 모두 아스팔트 위에 세운다
	if tile == "|":
		for d in [Vector2i.UP, Vector2i.DOWN]:
			if _read_tile(tile_rows, cell + d) == "A":
				return "A"
	var counts: Dictionary = {}
	for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT,
			Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
		var n := _read_tile(tile_rows, cell + d)
		if n == ",":
			n = "."
		# 길, 카펫, 선로는 물건 양옆으로 이어질 때만 깐다. 한쪽만 닿으면 물건 밑에 끊긴 조각이 보인다
		if n in ["=", "C", "B", "r"] and _read_tile(tile_rows, cell - d) != n:
			continue
		if n in FLOOR_CANDIDATES:
			counts[n] = int(counts.get(n, 0)) + (2 if d.x == 0 or d.y == 0 else 1)
	var best := script_obj.base_tile()
	var best_score := -1
	for k in counts:
		if int(counts[k]) > best_score:
			best_score = int(counts[k])
			best = k
	if best_score < 0 and tile == "^":
		return "S"
	return best


func _place_object_sprite(cell: Vector2i, obj_key: String) -> void:
	var tex := ArcadeTheme.sprite("objects", obj_key)
	if tex == null:
		return
	var sp := Sprite2D.new()
	sp.texture = tex
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.use_parent_material = true
	sp.centered = true
	sp.position = cell_to_pos(cell)
	objects_layer.add_child(sp)


func _map_camera_profile(id: String) -> Dictionary:
	# 가래떡 신전: 따뜻한 황금빛 신전 조명 + 향연/등불 먼지
	if id == "noodle_temple":
		return {
			"zoom": 1.88, "smooth": 6.5, "look_ahead": 16.0,
			"tint": Color(1.06, 0.96, 0.82), "ambient": Color(0.68, 0.58, 0.44), "player_light": 0.68,
			"vignette": 0.34, "fx": "incense", "entry_zoom": 0.22, "rumble": 0.0,
		}
	# 실내 공간: 아늑한 근접 줌 + 따뜻한 조명
	if id in ["lion_house", "roulette_shop", "market_hall", "market_warehouse"]:
		return {
			"zoom": 1.95, "smooth": 7.5, "look_ahead": 14.0,
			"tint": Color(1.03, 0.99, 0.94), "ambient": Color(0.76, 0.72, 0.68), "player_light": 0.55,
			"vignette": 0.24, "fx": "dust", "entry_zoom": 0.0, "rumble": 0.0,
		}
	# 보스전·결전 홀 (프롤로그, 레밀리아 옥좌)
	if id in ["prologue", "throne"]:
		return {
			"zoom": 1.82, "smooth": 6.0, "look_ahead": 16.0,
			"tint": Color(1.02, 0.87, 0.92), "ambient": Color(0.56, 0.44, 0.54), "player_light": 0.75,
			"vignette": 0.40, "fx": "embers", "entry_zoom": 0.24, "rumble": 0.0,
		}
	# 성 내부 복도/서고/갤러리
	if id.begins_with("castle_"):
		return {
			"zoom": 1.75, "smooth": 6.5, "look_ahead": 18.0,
			"tint": Color(1.00, 0.90, 0.95), "ambient": Color(0.60, 0.50, 0.60), "player_light": 0.72,
			"vignette": 0.34, "fx": "embers", "entry_zoom": 0.0, "rumble": 0.0,
		}
	# 광산 보스
	if id == "mine_boss":
		return {
			"zoom": 1.90, "smooth": 6.5, "look_ahead": 16.0,
			"tint": Color(0.92, 0.85, 0.80), "ambient": Color(0.54, 0.48, 0.46), "player_light": 0.82,
			"vignette": 0.36, "fx": "embers", "entry_zoom": 0.22, "rumble": 1.1,
		}
	# 광산 일반 구역
	if id.begins_with("mine"):
		return {
			"zoom": 1.85, "smooth": 7.0, "look_ahead": 18.0,
			"tint": Color(0.93, 0.89, 0.84), "ambient": Color(0.60, 0.55, 0.52), "player_light": 0.78,
			"vignette": 0.32, "fx": "dust", "entry_zoom": 0.0, "rumble": 0.7,
		}
	# 고속도로: 차선 시야 확보를 위해 살짝 넓히고 진행 방향 선행 시야 강화
	if id.begins_with("highway"):
		return {
			"zoom": 1.58, "smooth": 9.0, "look_ahead": 34.0,
			"tint": Color(1.04, 0.95, 0.88), "ambient": Color(0.84, 0.77, 0.72), "player_light": 0.35,
			"vignette": 0.18, "fx": "wind", "entry_zoom": 0.0, "rumble": 0.0,
		}
	# 호수 구역: 잔잔한 팔로우 + 반딧불이 + Liquid2D 수면
	if id.begins_with("lake"):
		return {
			"zoom": 1.68, "smooth": 6.0, "look_ahead": 20.0,
			"tint": Color(0.95, 1.00, 1.05), "ambient": Color(0.82, 0.87, 0.92), "player_light": 0.35,
			"vignette": 0.16, "fx": "fireflies", "entry_zoom": 0.0, "rumble": 0.0,
		}
	# 시장
	if id == "market":
		return {
			"zoom": 1.70, "smooth": 7.5, "look_ahead": 20.0,
			"tint": Color(1.05, 0.98, 0.90), "ambient": Color(0.90, 0.85, 0.78), "player_light": 0.25,
			"vignette": 0.16, "fx": "dust", "entry_zoom": 0.0, "rumble": 0.0,
		}
	# 트기장
	if id == "arena":
		return {
			"zoom": 1.78, "smooth": 7.0, "look_ahead": 18.0,
			"tint": Color(1.02, 0.96, 1.04), "ambient": Color(0.68, 0.62, 0.74), "player_light": 0.45,
			"vignette": 0.30, "fx": "spotlight", "entry_zoom": 0.20, "rumble": 0.0,
		}
	# 얼음 동굴: 야외 눈발이 아닌 어둡고 차가운 빙결 동굴 + 수정 반짝임
	if id == "snow_cave":
		return {
			"zoom": 1.82, "smooth": 6.5, "look_ahead": 18.0,
			"tint": Color(0.84, 0.92, 1.06), "ambient": Color(0.56, 0.66, 0.80), "player_light": 0.74,
			"vignette": 0.34, "fx": "crystal", "entry_zoom": 0.0, "rumble": 0.0,
		}
	# 설원 & 빙결 무대
	if id == "ice_stage":
		return {
			"zoom": 1.82, "smooth": 6.5, "look_ahead": 18.0,
			"tint": Color(0.88, 0.96, 1.08), "ambient": Color(0.70, 0.80, 0.92), "player_light": 0.45,
			"vignette": 0.28, "fx": "snow", "entry_zoom": 0.20, "rumble": 0.0,
		}
	if id.begins_with("snow"):
		return {
			"zoom": 1.70, "smooth": 6.5, "look_ahead": 22.0,
			"tint": Color(0.92, 0.97, 1.06), "ambient": Color(0.86, 0.91, 0.98), "player_light": 0.28,
			"vignette": 0.20, "fx": "snow", "entry_zoom": 0.0, "rumble": 0.0,
		}
	# 수정 동굴
	if id == "cave_boss":
		return {
			"zoom": 1.88, "smooth": 6.5, "look_ahead": 16.0,
			"tint": Color(0.86, 0.90, 1.08), "ambient": Color(0.50, 0.54, 0.70), "player_light": 0.78,
			"vignette": 0.36, "fx": "crystal", "entry_zoom": 0.22, "rumble": 0.0,
		}
	if id.begins_with("cave"):
		return {
			"zoom": 1.82, "smooth": 6.5, "look_ahead": 18.0,
			"tint": Color(0.88, 0.93, 1.06), "ambient": Color(0.56, 0.60, 0.74), "player_light": 0.74,
			"vignette": 0.32, "fx": "crystal", "entry_zoom": 0.0, "rumble": 0.0,
		}
	# 탑
	if id == "tower_top":
		return {
			"zoom": 1.82, "smooth": 6.5, "look_ahead": 16.0,
			"tint": Color(0.95, 0.92, 1.04), "ambient": Color(0.62, 0.58, 0.72), "player_light": 0.65,
			"vignette": 0.34, "fx": "embers", "entry_zoom": 0.24, "rumble": 0.0,
		}
	if id.begins_with("tower"):
		var floor_num := clampi(int(id.trim_prefix("tower_")), 1, 5)
		var t := float(floor_num - 1) / 4.0
		return {
			"zoom": 1.76, "smooth": 7.0, "look_ahead": 18.0,
			"tint": Color(lerpf(0.95, 0.99, t), lerpf(0.96, 0.90, t), lerpf(1.03, 1.07, t)),
			"ambient": Color(lerpf(0.70, 0.62, t), lerpf(0.68, 0.56, t), lerpf(0.78, 0.76, t)),
			"player_light": lerpf(0.56, 0.66, t),
			"vignette": lerpf(0.24, 0.32, t), "fx": "dust", "entry_zoom": 0.0, "rumble": 0.0,
		}
	# 사돌 마을 및 기본 야외
	return {
		"zoom": 1.65, "smooth": 7.5, "look_ahead": 22.0,
		"tint": Color(1.02, 1.01, 0.97), "ambient": Color(0.90, 0.89, 0.86), "player_light": 0.22,
		"vignette": 0.14, "fx": "leaves", "entry_zoom": 0.0, "rumble": 0.0,
	}


func _setup_camera_and_fx() -> void:
	_cam_profile = _map_camera_profile(map_id)
	_cam_base_zoom = float(_cam_profile.get("zoom", 1.7))
	_look_ahead_px = float(_cam_profile.get("look_ahead", 18.0))
	_rumble_timer = randf_range(3.5, 7.0)

	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = float(_cam_profile.get("smooth", 7.5))
	camera.zoom = Vector2.ONE * _cam_base_zoom

	var bounds := Vector2(map_size() * TILE)
	var canvas := Vector2(1280, 720)
	var visible_area := canvas / camera.zoom
	var extra := (visible_area - bounds).max(Vector2.ZERO) / 2.0
	camera.limit_left = floori(-extra.x)
	camera.limit_top = floori(-extra.y)
	camera.limit_right = ceili(bounds.x + extra.x)
	camera.limit_bottom = ceili(bounds.y + extra.y)

	# Phantom Camera 2D 플러그인 자동 연동 (설치·활성화 시 시네마틱 댐핑/포커스 카메라 활성화)
	_setup_phantom_camera(camera.limit_left, camera.limit_top, camera.limit_right, camera.limit_bottom)

	# 지역별 분위기 오버레이(비네트 + 눈/불티/반딧불이/수정빛)
	_fx_layer = CanvasLayer.new()
	_fx_layer.layer = 5
	add_child(_fx_layer)
	_fx_overlay = _FieldAtmosphere.new()
	_fx_overlay.setup(String(_cam_profile.get("fx", "")), float(_cam_profile.get("vignette", 0.15)))
	_fx_layer.add_child(_fx_overlay)

	_setup_objective_hud()
	_connect_settings()


func _setup_objective_hud() -> void:
	_obj_layer = CanvasLayer.new()
	_obj_layer.name = "FieldObjectiveHud"
	_obj_layer.layer = 12
	add_child(_obj_layer)

	_obj_panel = PanelContainer.new()
	_obj_panel.position = Vector2(14, 14)
	_obj_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := ArcadeTheme.make_pixel_box(Color(ArcadeTheme.BASE, 0.86), ArcadeTheme.BORDER, 2)
	box.content_margin_left = 10
	box.content_margin_right = 12
	box.content_margin_top = 5
	box.content_margin_bottom = 5
	_obj_panel.add_theme_stylebox_override("panel", box)
	_obj_layer.add_child(_obj_panel)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	_obj_panel.add_child(row)

	_obj_badge = Label.new()
	_obj_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_obj_badge.add_theme_font_size_override("font_size", 13)
	_obj_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_obj_badge)

	_obj_label = Label.new()
	_obj_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_obj_label.add_theme_font_size_override("font_size", 14)
	_obj_label.add_theme_color_override("font_color", ArcadeTheme.INK)
	_obj_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_obj_label.clip_text = true
	_obj_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(_obj_label)

	_update_objective_hud()


func _update_objective_hud() -> void:
	if _obj_panel == null:
		return
	var show_pill: bool = not _objective_hud_hidden and map_id != "prologue" and not Dialogue.is_open and not Cutscene.is_playing and not Game.busy
	_obj_panel.visible = show_pill
	if not show_pill:
		return
	var obj_text := World.objective()
	if obj_text == _last_objective:
		return
	_last_objective = obj_text
	var has_main := not World.next_objective().is_empty()
	_obj_badge.text = "목표" if has_main else "완료"
	var stamp := ArcadeTheme.make_stamp(ArcadeTheme.CRIMSON if has_main else ArcadeTheme.MINT)
	stamp.content_margin_left = 6
	stamp.content_margin_right = 6
	stamp.content_margin_top = 2
	stamp.content_margin_bottom = 2
	_obj_badge.add_theme_stylebox_override("normal", stamp)
	_obj_badge.add_theme_color_override("font_color", ArcadeTheme.GOLD if has_main else ArcadeTheme.BASE)
	_obj_label.text = obj_text
	var font: Font = _obj_label.get_theme_font("font")
	var text_w := font.get_string_size(obj_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x if font != null else float(obj_text.length() * 14)
	_obj_label.custom_minimum_size = Vector2(clampf(ceilf(text_w) + 6.0, 96.0, 410.0), 20.0)
	_obj_panel.reset_size()


func _connect_settings() -> void:
	GameState.post_fx_changed.connect(_apply_post_fx)
	GameState.skin_changed.connect(_sync_player_skin_light)


## 액터 배치 완료 후 Lit 2D 조명·포스트 이펙트·Liquid2D 수면을 한 번에 구성한다
func _refresh_world_visuals() -> void:
	_apply_post_fx()


func _drop(node: Node) -> void:
	if not is_instance_valid(node):
		return
	node.queue_free()
	if node.get_parent() != null and not is_queued_for_deletion():
		node.get_parent().remove_child(node)


## 지역별 화면 효과와 2D 동적 조명. 메뉴에서 설정을 바꾸면 다시 불려 바로 적용된다
func _apply_post_fx() -> void:
	if _post_fx.has("root"):
		_drop(_post_fx["root"])
	_post_fx = PluginBridge.setup_post_process(self, _post_fx_profile(map_id), GameState.post_fx_mode)
	# Lit가 비네트를 그리면 겹쳐서 너무 어두워지지 않게 기본 비네트를 줄인다
	var vignette := float(_cam_profile.get("vignette", 0.15))
	_fx_overlay.set_vignette(vignette * 0.25 if _post_fx.has("vignette") else vignette)
	_rebuild_lit_lighting()
	_rebuild_liquid_water()
	for child in actors.get_children():
		if child is Actor and not child.is_queued_for_deletion():
			child.sync_animation_state()


func _clear_lit_lighting() -> void:
	_lit_dynamic_lights.clear()
	_drop(_lit_player_light)
	_lit_player_light = null
	_drop(_lit_root)
	_lit_root = null
	_drop(_native_modulate)
	_native_modulate = null
	PluginBridge.clear_lit_receiver(ground)
	PluginBridge.clear_lit_receiver(objects_layer)
	PluginBridge.clear_lit_receiver(actors)
	PluginBridge.reset_lit_ambient()


func _rebuild_lit_lighting() -> void:
	_clear_lit_lighting()
	var fx_on := GameState.post_fx_mode != GameState.POST_FX_OFF
	if not fx_on:
		return
	if not PluginBridge.has_lit_lighting():
		var tint: Color = _cam_profile.get("tint", Color.WHITE)
		if tint != Color.WHITE:
			_native_modulate = CanvasModulate.new()
			_native_modulate.color = tint
			add_child(_native_modulate)
		return

	# Lit 2D 동적 조명: 바닥($Ground)·오브젝트($Objects)·액터($Actors)가 실시간 광원을 받는다
	PluginBridge.apply_lit_receiver(ground)
	PluginBridge.apply_lit_receiver(objects_layer)
	PluginBridge.apply_lit_receiver(actors)
	_lit_root = Node2D.new()
	_lit_root.name = "LitLighting"
	add_child(_lit_root)
	var ambient: Color = _cam_profile.get("ambient", Color(0.86, 0.86, 0.88))
	PluginBridge.setup_lit_ambient(_lit_root, ambient, 1.0)

	# 플레이어 주변 은은한 가시광 (장착한 스킨에 따라 광원 색조가 바뀐다)
	var p_energy := minf(0.50, float(_cam_profile.get("player_light", 0.3)))
	if p_energy > 0.01 and is_instance_valid(player):
		var skin_col: Color = Skins.char_info(GameState.equipped_char_skin).get("light", Color(1.0, 0.94, 0.84))
		_lit_player_light = PluginBridge.spawn_point_light(
			player, Vector2(0, -6), skin_col, p_energy, 270.0, 1.65)
		PluginBridge.set_prop(_lit_player_light, "height", 44.0)

	# 맵 타일 광원 (가로등 L, 동굴/광산 수정 *, 가래떡 신전 등불 *)
	var light_budget := 0
	for y in rows.size():
		for x in rows[y].length():
			if light_budget >= 24:
				break
			var ch: String = rows[y][x]
			if ch == "L":
				var l := PluginBridge.spawn_point_light(
					_lit_root, cell_to_pos(Vector2i(x, y)) + Vector2(0, -10),
					Color(1.0, 0.84, 0.56), 0.95, 220.0, 1.15)
				if l:
					_lit_dynamic_lights.append([l, null, 0.95, float(x * 7 + y * 13), "lamp"])
					light_budget += 1
			elif ch == "*" and map_id == "noodle_temple":
				var nl := PluginBridge.spawn_point_light(
					_lit_root, cell_to_pos(Vector2i(x, y)),
					Color(1.0, 0.78, 0.38), 0.86, 195.0, 1.2)
				if nl:
					_lit_dynamic_lights.append([nl, null, 0.86, float(x * 5 + y * 11), "lamp"])
					light_budget += 1
			elif ch == "*" and (map_id.begins_with("cave") or map_id.begins_with("mine") or map_id in ["ice_stage", "snow_cave"]):
				var c := PluginBridge.spawn_point_light(
					_lit_root, cell_to_pos(Vector2i(x, y)),
					Color(0.42, 0.82, 1.0), 0.72, 170.0, 1.3)
				if c:
					_lit_dynamic_lights.append([c, null, 0.72, float(x * 5 + y * 11), "crystal_tile"])
					light_budget += 1

	# 액터별 동적 광원 (래더 게이트, 수정 스위치, 단말기, 차량 전조등, 반짝임)
	for child in actors.get_children():
		if _lit_dynamic_lights.size() >= 14:
			break
		if not (child is Actor) or child.is_queued_for_deletion():
			continue
		var a := child as Actor
		match a.kind:
			"portal":
				add_portal_light(a)
			"crystal":
				var toggle_col := Color(1.0, 0.28, 0.34) if GameState.get_var("toggle") == 0 else Color(0.32, 0.58, 1.0)
				var cl := PluginBridge.spawn_point_light(_lit_root, a.position, toggle_col, 1.0, 185.0, 1.2)
				if cl:
					_lit_dynamic_lights.append([cl, a, 1.0, float(a.cell.x), "crystal"])
			"terminal":
				var tcol: Color = a.look.get("body", Color(0.35, 0.9, 1.0))
				var tl := PluginBridge.spawn_point_light(_lit_root, a.position + Vector2(0, -6), tcol, 0.82, 165.0, 1.3)
				if tl:
					_lit_dynamic_lights.append([tl, a, 0.82, float(a.cell.x), "terminal"])
			"car":
				var hl := PluginBridge.spawn_point_light(_lit_root, a.position, Color(1.0, 0.93, 0.68), 0.9, 175.0, 1.15)
				if hl:
					_lit_dynamic_lights.append([hl, a, 0.9, 0.0, "car"])
			"sparkle":
				var sl := PluginBridge.spawn_point_light(_lit_root, a.position, Color(1.0, 0.92, 0.55), 0.65, 115.0, 1.4)
				if sl:
					_lit_dynamic_lights.append([sl, a, 0.65, float(a.cell.x + a.cell.y), "sparkle"])

	# 보스/결전 무대 스포트라이트
	if map_id in ["prologue", "throne", "arena", "ice_stage", "mine_boss", "cave_boss", "tower_top", "highway_3", "highway_4", "lake_dock", "market_hall", "noodle_temple"]:
		var spot_mark := "?" if (map_id == "highway_4" and marks.has("?")) else "1"
		if marks.has(spot_mark):
			var boss_pos := cell_to_pos(marks[spot_mark][0])
			var spot_col := Color(1.0, 0.35, 0.45) if map_id in ["prologue", "throne"] else (
				Color(0.55, 0.88, 1.0) if map_id in ["ice_stage", "cave_boss", "lake_dock"] else (
					Color(1.0, 0.80, 0.40) if map_id == "noodle_temple" else Color(1.0, 0.86, 0.52)))
			var bl := PluginBridge.spawn_point_light(_lit_root, boss_pos + Vector2(0, -12), spot_col, 1.2, 300.0, 1.05)
			if bl:
				_lit_dynamic_lights.append([bl, null, 1.2, 1.7, "boss"])


## 래더 게이트 조명. 보스를 이긴 뒤 새로 열린 게이트에도 붙인다
func add_portal_light(portal: Actor) -> void:
	if _lit_root == null:
		return
	var light := PluginBridge.spawn_point_light(_lit_root, portal.position, Color(1.0, 0.22, 0.38), 1.15, 230.0, 1.1)
	if light:
		_lit_dynamic_lights.append([light, portal, 1.15, 0.0, "portal"])


func _sync_player_skin_light() -> void:
	if is_instance_valid(_lit_player_light):
		var skin_col: Color = Skins.char_info(GameState.equipped_char_skin).get("light", Color(1.0, 0.94, 0.84))
		PluginBridge.set_prop(_lit_player_light, "color", skin_col)


func _tick_lit_lights(delta := 0.016) -> void:
	if _lit_dynamic_lights.is_empty():
		return
	_lit_tick_acc += delta
	var pulse_due := _lit_tick_acc >= 0.05
	if pulse_due:
		_lit_tick_acc = 0.0
	var toggle_col := Color(1.0, 0.28, 0.34) if GameState.get_var("toggle") == 0 else Color(0.32, 0.58, 1.0)
	for entry in _lit_dynamic_lights:
		var light: Node2D = entry[0]
		if not is_instance_valid(light):
			continue
		var actor = entry[1]
		var kind: String = entry[4]
		if actor != null:
			if not is_instance_valid(actor):
				light.queue_free()
				continue
			if kind == "car":
				var d: Vector2i = actor.data.get("dir", Vector2i.RIGHT)
				light.position = actor.position + Vector2(d) * 34.0
				continue
			light.position = actor.position
		if not pulse_due:
			continue
		var base_energy: float = entry[2]
		var phase: float = entry[3]
		match kind:
			"portal":
				PluginBridge.set_prop(light, "energy", base_energy * (0.88 + 0.22 * sin(_fx_clock * 3.4)))
			"lamp":
				PluginBridge.set_prop(light, "energy", base_energy * (0.94 + 0.08 * sin(_fx_clock * 5.2 + phase)))
			"crystal":
				PluginBridge.set_prop(light, "color", toggle_col)
				PluginBridge.set_prop(light, "energy", base_energy * (0.9 + 0.15 * sin(_fx_clock * 4.0 + phase)))
			"crystal_tile", "sparkle":
				PluginBridge.set_prop(light, "energy", base_energy * (0.85 + 0.22 * sin(_fx_clock * 4.2 + phase)))
			"boss":
				PluginBridge.set_prop(light, "energy", base_energy * (0.92 + 0.14 * sin(_fx_clock * 2.2)))


## Liquid2D: 물(~) 타일 띠 위에 부드럽게 출렁이는 2D 물리 수면 오버레이 배치 (충돌 없음)
func _rebuild_liquid_water() -> void:
	_water_strips.clear()
	_drop(_water_layer)
	_water_layer = null
	if GameState.post_fx_mode == GameState.POST_FX_OFF or not PluginBridge.has_liquid():
		return
	var runs: Array = []
	for y in rows.size():
		var row: String = rows[y]
		var x := 0
		while x < row.length():
			if row[x] == "~":
				var start_x := x
				while x < row.length() and row[x] == "~":
					x += 1
				if x - start_x >= 2:
					runs.append([start_x, x - start_x, y])
			else:
				x += 1
	if runs.is_empty():
		return
	_water_layer = Node2D.new()
	_water_layer.name = "LiquidWaterLayer"
	_water_layer.z_index = 0
	add_child(_water_layer)
	move_child(_water_layer, ground.get_index() + 1)
	var water_col := Color(0.68, 0.90, 1.0, 0.17) if map_id.begins_with("snow") else Color(0.55, 0.86, 1.0, 0.19)
	var placed := 0
	for run in runs:
		if placed >= 18:
			break
		var sx: int = run[0]
		var span: int = run[1]
		var ry: int = run[2]
		# 물가 상단 경계(윗 타일이 물이 아닌 곳)에만 출렁이는 수면 파동 띠를 배치해 호수 줄무늬를 방지한다
		var top_is_water: bool = ry > 0 and sx < String(rows[ry - 1]).length() and String(rows[ry - 1])[sx] == "~"
		if top_is_water:
			continue
		var rect := Rect2(sx * TILE, ry * TILE + 5.0, span * TILE, TILE * 0.52)
		var liq := PluginBridge.spawn_liquid(_water_layer, rect, water_col, 0.045, 2.2, 0.45)
		if liq:
			_water_strips.append([liq, rect])
			placed += 1


## 플레이어가 물가나 다리를 걸을 때 가까운 Liquid2D 수면에 잔물결을 일으킨다
func ripple_nearby_water(world_pos: Vector2) -> void:
	if _water_strips.is_empty():
		return
	for pair in _water_strips:
		var liq: Node = pair[0]
		var rect: Rect2 = pair[1]
		var expanded := rect.grow(TILE * 1.4)
		if expanded.has_point(world_pos):
			var norm_x := clampf((world_pos.x - rect.position.x) / maxf(1.0, rect.size.x), 0.0, 1.0)
			PluginBridge.splash_liquid(liq, norm_x, 1.8)


func _setup_phantom_camera(lim_l: int, lim_t: int, lim_r: int, lim_b: int) -> void:
	if not PluginBridge.has_phantom_camera():
		return
	_pcam_host = PluginBridge.instantiate_class("PhantomCameraHost") as Node
	if _pcam_host == null:
		return
	_pcam_host.name = "PhantomCameraHostAuto"
	camera.add_child(_pcam_host)

	_pcam_main = PluginBridge.instantiate_class("PhantomCamera2D") as Node2D
	if _pcam_main != null:
		_pcam_main.name = "PhantomCameraMain"
		add_child(_pcam_main)
		PluginBridge.set_prop(_pcam_main, "follow_mode", 2)
		PluginBridge.call_if(_pcam_main, "set_follow_target", [player])
		PluginBridge.set_prop(_pcam_main, "follow_target", player)
		PluginBridge.set_prop(_pcam_main, "follow_damping", true)
		var damp := clampf(1.2 / maxf(2.0, float(_cam_profile.get("smooth", 7.5))), 0.08, 0.35)
		PluginBridge.set_prop(_pcam_main, "follow_damping_value", Vector2(damp, damp))
		PluginBridge.call_if(_pcam_main, "set_zoom", [Vector2.ONE * _cam_base_zoom])
		PluginBridge.set_prop(_pcam_main, "zoom", Vector2.ONE * _cam_base_zoom)
		PluginBridge.call_if(_pcam_main, "set_snap_to_pixel", [true])
		PluginBridge.call_if(_pcam_main, "set_tween_on_load", [false])
		PluginBridge.call_if(_pcam_main, "set_limit_left", [lim_l])
		PluginBridge.call_if(_pcam_main, "set_limit_top", [lim_t])
		PluginBridge.call_if(_pcam_main, "set_limit_right", [lim_r])
		PluginBridge.call_if(_pcam_main, "set_limit_bottom", [lim_b])
		PluginBridge.set_prop(_pcam_main, "priority", 10)

	_pcam_focus = PluginBridge.instantiate_class("PhantomCamera2D") as Node2D
	if _pcam_focus != null:
		_pcam_focus.name = "PhantomCameraFocus"
		add_child(_pcam_focus)
		PluginBridge.call_if(_pcam_focus, "set_snap_to_pixel", [true])
		PluginBridge.call_if(_pcam_focus, "set_tween_duration", [0.42])
		PluginBridge.call_if(_pcam_focus, "set_limit_left", [lim_l])
		PluginBridge.call_if(_pcam_focus, "set_limit_top", [lim_t])
		PluginBridge.call_if(_pcam_focus, "set_limit_right", [lim_r])
		PluginBridge.call_if(_pcam_focus, "set_limit_bottom", [lim_b])
		PluginBridge.set_prop(_pcam_focus, "priority", 0)


func _post_fx_profile(id: String) -> Dictionary:
	# 필드 스크롤 최적화: 지역당 최대 2패스(ColorGrade + Bloom)로 압축 (비네트는 _FieldAtmosphere 담당)
	if id == "noodle_temple":
		return {
			"bloom": 0.22, "bloom_threshold": 0.82,
			"grade": {"exposure": 1.03, "contrast": 1.07, "saturation": 1.08, "tint": Color(1.08, 0.97, 0.84)},
		}
	if id == "snow_cave":
		return {
			"bloom": 0.20, "bloom_threshold": 0.84,
			"grade": {"exposure": 1.01, "contrast": 1.08, "saturation": 1.06, "tint": Color(0.88, 0.96, 1.09)},
		}
	if id in ["lion_house", "roulette_shop", "market_hall", "market_warehouse"]:
		var warm := Color(1.06, 1.00, 0.92) if id in ["lion_house", "market_hall"] else Color(1.02, 0.97, 0.94)
		return {
			"bloom": 0.16 if id in ["roulette_shop", "market_hall"] else 0.12,
			"bloom_threshold": 0.86,
			"grade": {"exposure": 1.03, "contrast": 1.05, "saturation": 1.04, "tint": warm},
		}
	if id in ["prologue", "throne"]:
		return {
			"bloom": 0.24, "bloom_threshold": 0.82,
			"grade": {"exposure": 1.02, "contrast": 1.08, "saturation": 1.08, "tint": Color(1.05, 0.94, 0.97)},
		}
	if id.begins_with("castle_"):
		return {
			"bloom": 0.20, "bloom_threshold": 0.84,
			"grade": {"exposure": 1.02, "contrast": 1.06, "saturation": 1.05, "tint": Color(1.04, 0.95, 0.99)},
		}
	if id.begins_with("mine"):
		return {
			"bloom": 0.16, "bloom_threshold": 0.83,
			"grade": {"exposure": 1.03, "contrast": 1.07, "saturation": 0.98, "tint": Color(1.05, 0.99, 0.92)},
		}
	if id.begins_with("cave") or id.begins_with("lake"):
		return {
			"bloom": 0.18, "bloom_threshold": 0.86,
			"grade": {"exposure": 1.03, "contrast": 1.05, "saturation": 1.07, "tint": Color(0.93, 1.00, 1.07)},
		}
	if id.begins_with("highway"):
		return {
			"bloom": 0.18, "bloom_threshold": 0.84,
			"grade": {"exposure": 1.02, "contrast": 1.06, "saturation": 1.05, "tint": Color(1.05, 0.98, 0.92)},
		}
	if id.begins_with("snowfield"):
		return {
			"bloom": 0.10, "bloom_threshold": 0.90,
			"grade": {"exposure": 1.01, "contrast": 1.04, "saturation": 1.04, "tint": Color(0.95, 0.99, 1.05)},
		}
	if id.begins_with("tower_") and id != "tower_top":
		var floor_num := clampi(int(id.trim_prefix("tower_")), 1, 5)
		var t := float(floor_num - 1) / 4.0
		return {
			"bloom": lerpf(0.15, 0.21, t),
			"bloom_threshold": lerpf(0.87, 0.83, t),
			"grade": {
				"exposure": lerpf(1.02, 1.00, t),
				"contrast": lerpf(1.04, 1.08, t),
				"saturation": lerpf(1.03, 1.08, t),
				"tint": Color(lerpf(0.95, 1.01, t), lerpf(0.97, 0.91, t), lerpf(1.05, 1.10, t)),
			},
		}
	if id in ["arena", "ice_stage", "tower_top"]:
		return {
			"bloom": 0.22, "bloom_threshold": 0.84,
			"grade": {"exposure": 1.02, "contrast": 1.07, "saturation": 1.05, "tint": Color(1.04, 0.98, 0.95)},
		}
	return {
		"bloom": 0.14, "bloom_threshold": 0.88,
		"grade": {"exposure": 1.02, "contrast": 1.04, "saturation": 1.03, "tint": Color(1.01, 0.99, 1.02)},
	}


func _play_entry_camera() -> void:
	var entry_delta := float(_cam_profile.get("entry_zoom", 0.0))
	if entry_delta <= 0.0:
		return
	var start_zoom := maxf(1.25, _cam_base_zoom - entry_delta)
	if _pcam_main != null:
		PluginBridge.call_if(_pcam_main, "set_zoom", [Vector2.ONE * start_zoom])
		var tw := create_tween()
		tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_method(func(z: float) -> void:
			PluginBridge.call_if(_pcam_main, "set_zoom", [Vector2.ONE * z])
		, start_zoom, _cam_base_zoom, 0.85)
		return
	camera.zoom = Vector2.ONE * start_zoom
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(camera, "zoom", Vector2.ONE * _cam_base_zoom, 0.85)


func map_size() -> Vector2i:
	var w := 0
	for r in rows:
		w = maxi(w, r.length())
	return Vector2i(w, rows.size())


static func cell_to_pos(cell: Vector2i) -> Vector2:
	return Vector2(cell * TILE) + Vector2(TILE, TILE) / 2.0


static func pos_to_cell(pos: Vector2) -> Vector2i:
	return Vector2i((pos / TILE).floor())


func tile_at(cell: Vector2i) -> String:
	return _read_tile(rows, cell)


static func _read_tile(tile_rows: Array, cell: Vector2i) -> String:
	if cell.y < 0 or cell.y >= tile_rows.size() or cell.x < 0 or cell.x >= tile_rows[cell.y].length():
		return "O"
	return tile_rows[cell.y][cell.x]


func actors_at(cell: Vector2i) -> Array:
	var found := []
	for a in actors.get_children():
		if a is Actor and not a.is_queued_for_deletion() and a.cell == cell:
			found.append(a)
	return found


## 막고 있는 물체 또는 조사할 수 있는 물체. 없으면 null.
func actor_at(cell: Vector2i) -> Actor:
	var fallback: Actor = null
	for a in actors_at(cell):
		if a.is_blocking():
			return a
		if a.on_interact.is_valid():
			fallback = a
	return fallback


## 사람이나 바위가 이 칸에 들어갈 수 없으면 true
func is_blocked(cell: Vector2i) -> bool:
	if Tiles.is_solid(tile_at(cell)):
		return true
	for a in actors_at(cell):
		if a.is_blocking():
			return true
	return false


func is_ice(cell: Vector2i) -> bool:
	return tile_at(cell) == "I"


## 지역별 경량 분위기 오버레이 (비네트 + 픽셀 파티클)
class _FieldAtmosphere extends Control:
	var _fx := ""
	var _vignette := 0.15
	var _particles: Array = []
	var _time := 0.0
	var _redraw_acc := 0.0

	func setup(fx: String, vignette: float) -> void:
		_fx = fx
		_vignette = vignette
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(1280, 720)
		var count := 0
		if GameState.post_fx_mode != GameState.POST_FX_OFF:
			match _fx:
				"snow": count = 28
				"embers": count = 18
				"fireflies": count = 16
				"crystal": count = 14
				"incense": count = 14
				"wind": count = 12
				"leaves": count = 10
				"dust": count = 12
				"spotlight": count = 10
		for i in count:
			_particles.append({
				"x": randf_range(0.0, 1280.0),
				"y": randf_range(0.0, 720.0),
				"s": randf_range(2.0, 5.0),
				"v": randf_range(18.0, 62.0),
				"p": randf_range(0.0, TAU),
			})
		if _particles.is_empty() and (_fx != "spotlight" or GameState.post_fx_mode == GameState.POST_FX_OFF):
			set_process(false)
			queue_redraw()

	func set_vignette(vignette: float) -> void:
		_vignette = vignette
		queue_redraw()

	func _process(delta: float) -> void:
		_time += delta
		_redraw_acc += delta
		if _redraw_acc < 0.05:
			return
		var dt := _redraw_acc
		_redraw_acc = 0.0
		for p in _particles:
			match _fx:
				"snow":
					p["x"] = fposmod(float(p["x"]) - float(p["v"]) * 0.35 * dt, 1280.0)
					p["y"] = fposmod(float(p["y"]) + float(p["v"]) * 1.15 * dt, 720.0)
				"embers":
					p["x"] = fposmod(float(p["x"]) + sin(_time * 2.0 + float(p["p"])) * 18.0 * dt, 1280.0)
					p["y"] = fposmod(float(p["y"]) - float(p["v"]) * 0.85 * dt, 720.0)
				"incense":
					p["x"] = fposmod(float(p["x"]) + sin(_time * 1.4 + float(p["p"])) * 12.0 * dt, 1280.0)
					p["y"] = fposmod(float(p["y"]) - float(p["v"]) * 0.42 * dt, 720.0)
				"fireflies", "crystal":
					p["x"] = fposmod(float(p["x"]) + cos(_time * 1.1 + float(p["p"])) * 14.0 * dt, 1280.0)
					p["y"] = fposmod(float(p["y"]) + sin(_time * 1.3 + float(p["p"])) * 12.0 * dt, 720.0)
				"wind":
					p["x"] = fposmod(float(p["x"]) - float(p["v"]) * 5.2 * dt, 1280.0)
				"leaves":
					p["x"] = fposmod(float(p["x"]) + float(p["v"]) * 0.45 * dt, 1280.0)
					p["y"] = fposmod(float(p["y"]) + float(p["v"]) * 0.35 * dt, 720.0)
				_:
					p["y"] = fposmod(float(p["y"]) - float(p["v"]) * 0.25 * dt, 720.0)
		queue_redraw()

	func _draw() -> void:
		# 가장자리 비네트 (계단형 사각형 대신 부드러운 선형 그라디언트로 처리해 캐릭터 이마 위 줄무늬 방지)
		if _vignette > 0.01:
			var edge_a := clampf(_vignette * 0.34, 0.0, 0.35)
			var c_edge := Color(0.04, 0.02, 0.08, edge_a)
			var c_zero := Color(0.04, 0.02, 0.08, 0.0)
			var vy := 36.0
			var vx := 44.0
			draw_polygon(
				PackedVector2Array([Vector2(0, 0), Vector2(1280, 0), Vector2(1280, vy), Vector2(0, vy)]),
				PackedColorArray([c_edge, c_edge, c_zero, c_zero])
			)
			draw_polygon(
				PackedVector2Array([Vector2(0, 720 - vy), Vector2(1280, 720 - vy), Vector2(1280, 720), Vector2(0, 720)]),
				PackedColorArray([c_zero, c_zero, c_edge, c_edge])
			)
			draw_polygon(
				PackedVector2Array([Vector2(0, 0), Vector2(vx, 0), Vector2(vx, 720), Vector2(0, 720)]),
				PackedColorArray([c_edge, c_zero, c_zero, c_edge])
			)
			draw_polygon(
				PackedVector2Array([Vector2(1280 - vx, 0), Vector2(1280, 0), Vector2(1280, 720), Vector2(1280 - vx, 720)]),
				PackedColorArray([c_zero, c_edge, c_edge, c_zero])
			)

		if _fx == "spotlight":
			var pulse := 0.045 + 0.025 * sin(_time * 2.2)
			draw_circle(Vector2(640, 320), 260, Color(1.0, 0.92, 0.72, pulse))

		for p in _particles:
			var pos := Vector2(float(p["x"]), float(p["y"]))
			var sz := float(p["s"])
			var blink := 0.5 + 0.5 * sin(_time * 3.0 + float(p["p"]))
			match _fx:
				"snow":
					draw_rect(Rect2(pos, Vector2(sz, sz)), Color(0.94, 0.97, 1.0, 0.72))
				"embers":
					draw_rect(Rect2(pos, Vector2(sz, sz)), Color(1.0, 0.32 + 0.35 * blink, 0.28, 0.45 + 0.4 * blink))
				"incense":
					draw_rect(Rect2(pos, Vector2(sz, sz)), Color(1.0, 0.82, 0.44, 0.20 + 0.36 * blink))
				"fireflies":
					draw_rect(Rect2(pos, Vector2(sz, sz)), Color(0.75, 1.0, 0.65, 0.25 + 0.55 * blink))
				"crystal":
					draw_rect(Rect2(pos, Vector2(sz, sz)), Color(0.55, 0.85, 1.0, 0.22 + 0.55 * blink))
				"wind":
					draw_rect(Rect2(pos, Vector2(sz * 8.0, 1.5)), Color(1.0, 0.96, 0.88, 0.16))
				"leaves":
					draw_rect(Rect2(pos, Vector2(sz + 1.0, sz * 0.7)), Color(0.62, 0.86, 0.44, 0.55))
				_:
					draw_rect(Rect2(pos, Vector2(sz * 0.8, sz * 0.8)), Color(1.0, 0.95, 0.85, 0.18 + 0.18 * blink))
