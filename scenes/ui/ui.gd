class_name Ui
## 화면들이 같이 쓰는 모양 (진홍 테두리 패널, 목록) + 동적 UI 레이어 우선순위 스택

static var _layer_stack: Array[CanvasLayer] = []


## 새로 연 UI CanvasLayer를 항상 현재 열려 있는 모든 UI보다 높은 레이어에 배치한다.
## 이미 더 높은 layer가 지정된 화면(Settings 24, Calibration/Audience 26, ChannelLogin 28, Pause 30 등)은 낮추지 않는다.
static func push_layer(node: CanvasLayer, min_layer := 20) -> int:
	_prune_layers()
	_layer_stack.erase(node)
	var target := maxi(node.layer, maxi(min_layer, top_layer() + 2))
	if node.layer < 35 and min_layer < 35:
		target = mini(target, 34)
	node.layer = target
	_layer_stack.append(node)
	if not node.tree_exited.is_connected(_on_layer_exited.bind(node)):
		node.tree_exited.connect(_on_layer_exited.bind(node), CONNECT_ONE_SHOT)
	return target


static func top_layer() -> int:
	_prune_layers()
	var highest := 18
	for n in _layer_stack:
		if is_instance_valid(n) and n.visible:
			highest = maxi(highest, n.layer)
	return highest


static func _prune_layers() -> void:
	var kept: Array[CanvasLayer] = []
	for n in _layer_stack:
		if is_instance_valid(n) and n.is_inside_tree():
			kept.append(n)
	_layer_stack = kept


static func _on_layer_exited(node: CanvasLayer) -> void:
	_layer_stack.erase(node)


static func panel_style() -> StyleBoxFlat:
	var s := ArcadeTheme.make_pixel_box()
	s.set_content_margin_all(20)
	return s


## 화면 가운데 패널과 그 안의 세로 상자를 만들어 parent에 붙인다
static func make_panel(parent: Node, rect: Rect2, title: String) -> VBoxContainer:
	if parent is CanvasLayer:
		_prune_layers()
		if not _layer_stack.has(parent):
			push_layer(parent)
	var p := PanelContainer.new()
	p.position = rect.position
	p.size = rect.size
	p.add_theme_stylebox_override("panel", panel_style())
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	if title != "":
		var heading := HBoxContainer.new()
		heading.add_theme_constant_override("separation", 12)
		v.add_child(heading)
		var pen := Control.new()
		pen.custom_minimum_size = Vector2(24, 30)
		pen.draw.connect(ArcadeTheme.draw_quill.bind(pen, Vector2(0, 30)))
		heading.add_child(pen)
		var t := label(title, 28, ArcadeTheme.INK)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		heading.add_child(t)
	return v


static func label(text: String, size := 20, color := ArcadeTheme.INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## ControllerIcons 키/패드 아이콘이 붙은 안내 바를 만든다.
## items: [[icon_path_or_array, caption, fallback_key_text], ...]
static func hint_bar(items: Array, size := 16, color := ArcadeTheme.INK_MUTED, align := BoxContainer.ALIGNMENT_BEGIN) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = align
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	var icon_sz := maxi(18, size + 6)
	var use_icons := PluginBridge.has_controller_icons()
	for idx in items.size():
		var item: Array = items[idx]
		var paths: Array = item[0] if item[0] is Array else [item[0]]
		var caption := String(item[1])
		var fallback := String(item[2]) if item.size() > 2 else ""
		if idx > 0:
			var sep := Control.new()
			sep.custom_minimum_size = Vector2(10, 1)
			sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(sep)
		var added_icon := false
		if use_icons:
			for p in paths:
				var tex := PluginBridge.make_input_icon_texture(String(p))
				if tex != null:
					var rect := TextureRect.new()
					rect.texture = tex
					rect.custom_minimum_size = Vector2(icon_sz, icon_sz)
					rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
					rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
					rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
					row.add_child(rect)
					added_icon = true
		var text := caption if added_icon or fallback.is_empty() else "[%s] %s" % [fallback, caption]
		var lbl := Label.new()
		lbl.text = text
		lbl.add_theme_font_size_override("font_size", size)
		lbl.add_theme_color_override("font_color", color)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(lbl)
	return row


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
