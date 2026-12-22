class_name Ui
## 화면들이 같이 쓰는 모양 (진홍 테두리 패널, 목록)

static func panel_style() -> StyleBoxFlat:
	var s := ArcadeTheme.make_pixel_box()
	s.set_content_margin_all(20)
	return s


## 화면 가운데 패널과 그 안의 세로 상자를 만들어 parent에 붙인다
static func make_panel(parent: Node, rect: Rect2, title: String) -> VBoxContainer:
	var p := PanelContainer.new()
	p.position = rect.position
	p.size = rect.size
	p.add_theme_stylebox_override("panel", panel_style())
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	if title != "":
		var t := label(title, 30, ArcadeTheme.GOLD)
		v.add_child(t)
	return v


static func label(text: String, size := 20, color := ArcadeTheme.INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func item_list(items: Array) -> ItemList:
	var list := ItemList.new()
	list.add_theme_stylebox_override("panel", ArcadeTheme.make_pixel_box(ArcadeTheme.BASE))
	list.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for state in ["selected", "selected_focus", "hovered_selected", "hovered_selected_focus"]:
		list.add_theme_stylebox_override(state, ArcadeTheme.make_stamp(ArcadeTheme.CRIMSON))
	list.add_theme_font_size_override("font_size", 20)
	list.add_theme_constant_override("v_separation", 6)
	list.add_theme_color_override("font_color", ArcadeTheme.INK)
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for i in items:
		list.add_item(str(i))
	if not items.is_empty():
		list.select(0)
	return list
