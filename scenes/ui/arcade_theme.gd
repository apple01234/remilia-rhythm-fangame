class_name ArcadeTheme
extends RefCounted
## Galmuri11과 함께 쓰는 불투명 캐비닛 패널과 난이도 스탬프.

const BG_SHADOW := Color("#0b0812")
const BASE := Color("#14101c")
const SURFACE := Color("#1e1829")
const SURFACE_ALT := Color("#2a2238")
const INK := Color("#f3eee6")
const INK_MUTED := Color("#b8adc8")
const BORDER := Color("#4a3f5c")
const CRIMSON := Color("#d9384a")
const RED := Color("#ff6370")
const GOLD := Color("#ffcf76")
const MINT := Color("#61e5bd")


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


static func sprite(folder: String, id: String) -> Texture2D:
	if not Cast.PEOPLE.has(id):
		return null
	var path := "res://assets/%s/%s.png" % [folder, id]
	return load(path) if ResourceLoader.exists(path) else null
