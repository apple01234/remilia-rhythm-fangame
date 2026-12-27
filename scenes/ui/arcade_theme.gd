class_name ArcadeTheme
extends RefCounted
## Galmuri11과 함께 쓰는 불투명 캐비닛 패널과 난이도 스탬프.

const BG_SHADOW := Color("#070714")
const BASE := Color("#0d0d1c")
const SURFACE := Color("#191728")
const SURFACE_ALT := Color("#312339")
const INK := Color("#fff4db")
const INK_MUTED := Color("#cbc0d4")
const BORDER := Color("#714055")
const CRIMSON := Color("#b41d40")
const RED := Color("#ff5464")
const GOLD := Color("#ffd695")
const MINT := Color("#61e5bd")
const CYAN := Color("#42e5ff")

const MEDAL_NONE := 0
const MEDAL_AUTO := 1
const MEDAL_CLEAR := 2
const MEDAL_S := 3
const MEDAL_FC := 4
const MEDAL_PP := 5


static func rank_of(rate: float) -> String:
	for r in [[99.0, "S+"], [97.0, "S"], [93.0, "A"], [85.0, "B"], [75.0, "C"]]:
		if rate >= r[0]:
			return r[1]
	return "D"


static func medal_meta(medal: int) -> Dictionary:
	match medal:
		MEDAL_AUTO:
			return {"short": "AUTO", "name": "AUTO 클리어", "color": INK_MUTED, "bg": SURFACE_ALT}
		MEDAL_CLEAR:
			return {"short": "CLR", "name": "클리어", "color": MINT, "bg": Color("#13332c")}
		MEDAL_S:
			return {"short": "S", "name": "S 랭크", "color": GOLD, "bg": Color("#382b12")}
		MEDAL_FC:
			return {"short": "FC", "name": "FULL COMBO", "color": CYAN, "bg": Color("#0f2e3b")}
		MEDAL_PP:
			return {"short": "PP", "name": "PERFECT PLAY", "color": GOLD, "bg": CRIMSON}
		_:
			return {"short": "-", "name": "미클리어", "color": INK_MUTED, "bg": BASE}


const QUILL := [
	"          rr", "        rrrr", "      rrwrrr", "     rrwrrr",
	"     rwr", "    rwrrrr", "    wrrrr", "   wrrr",
	"  gw", "  g", " g", "g",
]


## 레밀리아 초상화의 붉은 깃펜. 좌표는 펜촉 기준.
static func draw_quill(canvas: CanvasItem, tip: Vector2, pixel := 2) -> void:
	for y in QUILL.size():
		for x in QUILL[y].length():
			var c: String = QUILL[y][x]
			if c != " ":
				var col := GOLD if c == "g" else (INK if c == "w" else RED)
				canvas.draw_rect(Rect2(tip + Vector2(x, y - 11) * pixel, Vector2.ONE * pixel), col)


static func make_pixel_box(bg := SURFACE, border := BORDER, border_px := 2) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(border_px)
	box.anti_aliasing = false
	box.set_content_margin_all(10)
	# Godot는 shadow_size가 0이면 그림자도 그리지 않는다.
	box.shadow_color = BG_SHADOW
	box.shadow_size = 1
	box.shadow_offset = Vector2(2, 2)
	return box


static func make_stamp(bg: Color) -> StyleBoxFlat:
	var box := make_pixel_box(bg, bg, 0)
	box.shadow_size = 0
	box.content_margin_top = 4
	box.content_margin_bottom = 4
	return box


static func text(parent: Node, value: String, rect: Rect2, size := 22, ink := INK, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.position = rect.position
	label.size = rect.size
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", ink)
	label.add_theme_font_size_override("font_size", size)
	label.text = value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


const ATLAS_MANIFEST_PATH := "res://assets/atlases/manifest.json"
static var _atlas_manifest: Dictionary = {}
static var _atlas_loaded := false
static var _atlas_textures: Dictionary = {}
static var _sprite_cache: Dictionary = {}


static func _ensure_atlas_manifest() -> void:
	if _atlas_loaded:
		return
	_atlas_loaded = true
	if not FileAccess.file_exists(ATLAS_MANIFEST_PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(ATLAS_MANIFEST_PATH))
	if typeof(parsed) == TYPE_DICTIONARY:
		_atlas_manifest = parsed


static func sprite(folder: String, id: String) -> Texture2D:
	if id == "":
		return null
	var key := folder + "/" + id
	if _sprite_cache.has(key):
		return _sprite_cache[key]
	_ensure_atlas_manifest()
	var resolved_folder := folder
	if folder == "portraits" and _atlas_manifest.get("portraits_hd", {}).get("regions", {}).has(id):
		resolved_folder = "portraits_hd"
	var entry: Dictionary = _atlas_manifest.get(resolved_folder, {})
	if not Cast.PEOPLE.has(id) and not entry.get("regions", {}).has(id):
		return null
	var regions: Dictionary = entry.get("regions", {})
	if regions.has(id):
		var tex_path: String = entry.get("texture", "")
		if tex_path != "" and ResourceLoader.exists(tex_path):
			if not _atlas_textures.has(tex_path):
				_atlas_textures[tex_path] = load(tex_path)
			var base_tex: Texture2D = _atlas_textures[tex_path]
			if base_tex != null:
				var r: Array = regions[id]
				var atlas := AtlasTexture.new()
				atlas.atlas = base_tex
				atlas.region = Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
				atlas.filter_clip = true
				_sprite_cache[key] = atlas
				return atlas
	var path := "res://assets/%s/%s.png" % [folder, id]
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_sprite_cache[key] = tex
	return tex


static func draw_pixel_shadow(ci: CanvasItem, center := Vector2(0, 18)) -> void:
	var col := Color(0, 0, 0, 0.28)
	ci.draw_rect(Rect2(center + Vector2(-12, -1), Vector2(24, 2)), col)
	ci.draw_rect(Rect2(center + Vector2(-10, -3), Vector2(20, 6)), col)
	ci.draw_rect(Rect2(center + Vector2(-6, -4), Vector2(12, 8)), col)


static func draw_field_sprite(ci: CanvasItem, id: String, facing: Vector2i, bob := 0.0) -> bool:
	var tex := sprite("sprites", id)
	if tex == null:
		return false
	draw_pixel_shadow(ci)
	var flip := facing == Vector2i.LEFT
	var rect := Rect2(-26, -32 - bob, 52, 52)
	if flip:
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1.0, 1.0))
		ci.draw_texture_rect(tex, rect, false)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		ci.draw_texture_rect(tex, rect, false)
	return true
