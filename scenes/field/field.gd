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
const FLOOR_CANDIDATES := [".", ",", "S", "c", "G", "t", "F", "A", "I", "=", "C", "B", "r", "-"]

var map_id := ""
## 들어올 칸. Vector2i 또는 표시 문자(String)
var spawn: Variant = Vector2i.ZERO
var spawn_cell := Vector2i.ZERO
var spawn_facing := Vector2i.DOWN
var script_obj: MapScript
var rows: Array = []
var marks: Dictionary = {} # 표시 문자 -> [Vector2i, ...]

var _cam_profile: Dictionary = {}
var _cam_base_zoom := 1.7
var _look_ahead_px := 18.0
var _look_offset := Vector2.ZERO
var _shake_amp := 0.0
var _shake_time := 0.0
var _shake_duration := 0.0
var _rumble_timer := 0.0
var _fx_layer: CanvasLayer
var _fx_overlay: Control
var _pcam_host: Node = null
var _pcam_main: Node2D = null
var _pcam_focus: Node2D = null
var _post_fx: Dictionary = {}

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
	player.position = cell_to_pos(spawn_cell)
	player.facing = spawn_facing
	camera.reset_smoothing()
	_play_entry_camera()


func _process(delta: float) -> void:
	# 플레이어 시선 방향으로 부드럽게 선행 카메라 오프셋 이동
	var target_look := Vector2(player.facing) * _look_ahead_px
	if Dialogue.is_open:
		target_look *= 0.25
	_look_offset = _look_offset.lerp(target_look, minf(1.0, delta * 5.5))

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
func spawn_vfx(fx_name: String, world_pos: Vector2, scale_from := 0.75, scale_to := 1.25, duration := 0.32) -> void:
	var tex := ArcadeTheme.sprite("vfx", fx_name)
	if tex == null:
		return
	var sp := Sprite2D.new()
	sp.texture = tex
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.centered = true
	sp.position = world_pos
	sp.z_index = 3
	sp.scale = Vector2.ONE * scale_from
	add_child(sp)
	var tw := sp.create_tween()
	tw.set_parallel(true)
	tw.tween_property(sp, "scale", Vector2.ONE * scale_to, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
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
	# 가드레일은 도로 끝에 줄지어 서므로, 한 칸이라도 아스팔트와 닿으면 모두 아스팔트 위에 세운다
	if _read_tile(tile_rows, cell) == "|":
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
		if n in ["=", "C", "B", "r", "-"] and _read_tile(tile_rows, cell - d) != n:
			continue
		if n in FLOOR_CANDIDATES:
			counts[n] = int(counts.get(n, 0)) + (2 if d.x == 0 or d.y == 0 else 1)
	var best := script_obj.base_tile()
	var best_score := -1
	for k in counts:
		if int(counts[k]) > best_score:
			best_score = int(counts[k])
			best = k
	return best


func _place_object_sprite(cell: Vector2i, obj_key: String) -> void:
	var tex := ArcadeTheme.sprite("objects", obj_key)
	if tex == null:
		return
	var sp := Sprite2D.new()
	sp.texture = tex
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.centered = true
	sp.position = cell_to_pos(cell)
	objects_layer.add_child(sp)


func _map_camera_profile(id: String) -> Dictionary:
	# 실내 공간: 아늑한 근접 줌 + 따뜻한 조명
	if id in ["lion_house", "roulette_shop", "market_hall", "market_warehouse"]:
		return {
			"zoom": 1.95, "smooth": 7.5, "look_ahead": 14.0,
			"tint": Color(1.03, 0.99, 0.94), "vignette": 0.24, "fx": "dust",
			"entry_zoom": 0.0, "rumble": 0.0,
		}
	# 보스전·결전 홀 (프롤로그, 레밀리아 옥좌)
	if id in ["prologue", "throne"]:
		return {
			"zoom": 1.82, "smooth": 6.0, "look_ahead": 16.0,
			"tint": Color(1.02, 0.87, 0.92), "vignette": 0.44, "fx": "embers",
			"entry_zoom": 0.24, "rumble": 0.0,
		}
	# 성 내부 복도/서고/갤러리
	if id.begins_with("castle_"):
		return {
			"zoom": 1.75, "smooth": 6.5, "look_ahead": 18.0,
			"tint": Color(1.00, 0.90, 0.95), "vignette": 0.36, "fx": "embers",
			"entry_zoom": 0.0, "rumble": 0.0,
		}
	# 광산 보스
	if id == "mine_boss":
		return {
			"zoom": 1.90, "smooth": 6.5, "look_ahead": 16.0,
			"tint": Color(0.92, 0.85, 0.80), "vignette": 0.40, "fx": "embers",
			"entry_zoom": 0.22, "rumble": 1.1,
		}
	# 광산 일반 구역
	if id.begins_with("mine"):
		return {
			"zoom": 1.85, "smooth": 7.0, "look_ahead": 18.0,
			"tint": Color(0.93, 0.89, 0.84), "vignette": 0.34, "fx": "dust",
			"entry_zoom": 0.0, "rumble": 0.7,
		}
	# 고속도로: 차선 시야 확보를 위해 살짝 넓히고 진행 방향 선행 시야 강화
	if id.begins_with("highway"):
		return {
			"zoom": 1.58, "smooth": 9.0, "look_ahead": 34.0,
			"tint": Color(1.04, 0.95, 0.88), "vignette": 0.18, "fx": "wind",
			"entry_zoom": 0.0, "rumble": 0.0,
		}
	# 호수 구역: 잔잔한 팔로우 + 반딧불이
	if id.begins_with("lake"):
		return {
			"zoom": 1.68, "smooth": 6.0, "look_ahead": 20.0,
			"tint": Color(0.95, 1.00, 1.05), "vignette": 0.16, "fx": "fireflies",
			"entry_zoom": 0.0, "rumble": 0.0,
		}
	# 시장
	if id == "market":
		return {
			"zoom": 1.70, "smooth": 7.5, "look_ahead": 20.0,
			"tint": Color(1.05, 0.98, 0.90), "vignette": 0.16, "fx": "dust",
			"entry_zoom": 0.0, "rumble": 0.0,
		}
	# 투기장
	if id == "arena":
		return {
			"zoom": 1.78, "smooth": 7.0, "look_ahead": 18.0,
			"tint": Color(1.02, 0.96, 1.04), "vignette": 0.32, "fx": "spotlight",
			"entry_zoom": 0.20, "rumble": 0.0,
		}
	# 설원 & 빙결 무대
	if id == "ice_stage":
		return {
			"zoom": 1.82, "smooth": 6.5, "look_ahead": 18.0,
			"tint": Color(0.88, 0.96, 1.08), "vignette": 0.30, "fx": "snow",
			"entry_zoom": 0.20, "rumble": 0.0,
		}
	if id.begins_with("snow"):
		return {
			"zoom": 1.70, "smooth": 6.5, "look_ahead": 22.0,
			"tint": Color(0.92, 0.97, 1.06), "vignette": 0.22, "fx": "snow",
			"entry_zoom": 0.0, "rumble": 0.0,
		}
	# 수정 동굴
	if id == "cave_boss":
		return {
			"zoom": 1.88, "smooth": 6.5, "look_ahead": 16.0,
			"tint": Color(0.86, 0.90, 1.08), "vignette": 0.40, "fx": "crystal",
			"entry_zoom": 0.22, "rumble": 0.0,
		}
	if id.begins_with("cave"):
		return {
			"zoom": 1.82, "smooth": 6.5, "look_ahead": 18.0,
			"tint": Color(0.88, 0.93, 1.06), "vignette": 0.34, "fx": "crystal",
			"entry_zoom": 0.0, "rumble": 0.0,
		}
	# 탑
	if id == "tower_top":
		return {
			"zoom": 1.82, "smooth": 6.5, "look_ahead": 16.0,
			"tint": Color(0.95, 0.92, 1.04), "vignette": 0.36, "fx": "embers",
			"entry_zoom": 0.24, "rumble": 0.0,
		}
	if id.begins_with("tower"):
		return {
			"zoom": 1.76, "smooth": 7.0, "look_ahead": 18.0,
			"tint": Color(0.96, 0.94, 1.02), "vignette": 0.26, "fx": "dust",
			"entry_zoom": 0.0, "rumble": 0.0,
		}
	# 사돌 마을 및 기본 야외
	return {
		"zoom": 1.65, "smooth": 7.5, "look_ahead": 22.0,
		"tint": Color(1.02, 1.01, 0.97), "vignette": 0.14, "fx": "leaves",
		"entry_zoom": 0.0, "rumble": 0.0,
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

	# 지역 색보정 (CanvasModulate)
	var tint: Color = _cam_profile.get("tint", Color.WHITE)
	if tint != Color.WHITE:
		var cm := CanvasModulate.new()
		cm.color = tint
		add_child(cm)

	# Phantom Camera 2D 플러그인 자동 연동 (설치·활성화 시 시네마틱 댐핑/포커스 카메라 활성화)
	_setup_phantom_camera(camera.limit_left, camera.limit_top, camera.limit_right, camera.limit_bottom)

	# 지역별 분위기 오버레이(비네트 + 눈/불티/반딧불이/수정빛)
	_fx_layer = CanvasLayer.new()
	_fx_layer.layer = 5
	add_child(_fx_layer)
	_fx_overlay = _FieldAtmosphere.new()
	_fx_overlay.setup(String(_cam_profile.get("fx", "")), float(_cam_profile.get("vignette", 0.15)))
	_fx_layer.add_child(_fx_overlay)

	_apply_post_fx()
	GameState.post_fx_changed.connect(_apply_post_fx)


## 지역별 화면 효과. 메뉴에서 설정을 바꾸면 다시 불려 바로 적용된다
func _apply_post_fx() -> void:
	if _post_fx.has("root"):
		_post_fx["root"].queue_free()
	_post_fx = PluginBridge.setup_post_process(self, _post_fx_profile(map_id), GameState.post_fx_mode)
	# Lit가 비네트를 그리면 겹쳐서 너무 어두워지지 않게 기본 비네트를 줄인다
	var vignette := float(_cam_profile.get("vignette", 0.15))
	_fx_overlay.set_vignette(vignette * 0.25 if _post_fx.has("vignette") else vignette)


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
	if id in ["prologue", "throne"]:
		return {"bloom": 0.34, "bloom_threshold": 0.75, "halation": 0.24, "vignette": 0.38}
	if id.begins_with("castle_"):
		return {"bloom": 0.28, "bloom_threshold": 0.78, "halation": 0.16, "vignette": 0.30}
	if id.begins_with("mine"):
		return {"bloom": 0.22, "bloom_threshold": 0.80, "grain": 0.10, "vignette": 0.34}
	if id.begins_with("cave"):
		return {"bloom": 0.32, "bloom_threshold": 0.74, "grain": 0.06, "vignette": 0.30}
	if id.begins_with("highway"):
		return {"bloom": 0.26, "aberration": 0.08, "vignette": 0.16}
	if id.begins_with("snowfield"):
		return {"bloom": 0.10, "bloom_threshold": 0.85, "vignette": 0.14}
	if id in ["arena", "ice_stage", "tower_top"]:
		return {"bloom": 0.32, "bloom_threshold": 0.76, "halation": 0.14, "vignette": 0.26}
	return {"bloom": 0.18, "bloom_threshold": 0.85, "vignette": 0.14}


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

	func setup(fx: String, vignette: float) -> void:
		_fx = fx
		_vignette = vignette
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(1280, 720)
		var count := 0
		match _fx:
			"snow": count = 48
			"embers": count = 32
			"fireflies": count = 24
			"crystal": count = 22
			"wind": count = 18
			"leaves": count = 14
			"dust": count = 20
			"spotlight": count = 16
		for i in count:
			_particles.append({
				"x": randf_range(0.0, 1280.0),
				"y": randf_range(0.0, 720.0),
				"s": randf_range(2.0, 5.0),
				"v": randf_range(18.0, 62.0),
				"p": randf_range(0.0, TAU),
			})

	func set_vignette(vignette: float) -> void:
		_vignette = vignette
		queue_redraw()

	func _process(delta: float) -> void:
		_time += delta
		for p in _particles:
			match _fx:
				"snow":
					p["x"] = fposmod(float(p["x"]) - float(p["v"]) * 0.35 * delta, 1280.0)
					p["y"] = fposmod(float(p["y"]) + float(p["v"]) * 1.15 * delta, 720.0)
				"embers":
					p["x"] = fposmod(float(p["x"]) + sin(_time * 2.0 + float(p["p"])) * 18.0 * delta, 1280.0)
					p["y"] = fposmod(float(p["y"]) - float(p["v"]) * 0.85 * delta, 720.0)
				"fireflies", "crystal":
					p["x"] = fposmod(float(p["x"]) + cos(_time * 1.1 + float(p["p"])) * 14.0 * delta, 1280.0)
					p["y"] = fposmod(float(p["y"]) + sin(_time * 1.3 + float(p["p"])) * 12.0 * delta, 720.0)
				"wind":
					p["x"] = fposmod(float(p["x"]) - float(p["v"]) * 5.2 * delta, 1280.0)
				"leaves":
					p["x"] = fposmod(float(p["x"]) + float(p["v"]) * 0.45 * delta, 1280.0)
					p["y"] = fposmod(float(p["y"]) + float(p["v"]) * 0.35 * delta, 720.0)
				_:
					p["y"] = fposmod(float(p["y"]) - float(p["v"]) * 0.25 * delta, 720.0)
		queue_redraw()

	func _draw() -> void:
		# 가장자리 비네트 (상·하·좌·우 계단형 프레임)
		if _vignette > 0.01:
			var steps := 4
			for i in steps:
				var frac := float(steps - i) / float(steps)
				var alpha := _vignette * frac * 0.42
				var col := Color(0.04, 0.02, 0.08, alpha)
				var t := 22.0 * (i + 1)
				draw_rect(Rect2(0, 0, 1280, t * 0.45), col)
				draw_rect(Rect2(0, 720 - t * 0.45, 1280, t * 0.45), col)
				draw_rect(Rect2(0, 0, t * 0.55, 720), col)
				draw_rect(Rect2(1280 - t * 0.55, 0, t * 0.55, 720), col)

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
