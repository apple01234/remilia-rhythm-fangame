class_name Ui
## 화면들이 같이 쓰는 모양 (진홍 테두리 패널, 목록) + 동적 UI 레이어 우선순위 스택

static var _layer_stack: Array[CanvasLayer] = []


## 새로 연 UI CanvasLayer를 항상 현재 열려 있는 모든 UI보다 높은 레이어에 배치한다.
static func push_layer(node: CanvasLayer, min_layer := 20) -> int:
	_prune_layers()
	var next_layer := maxi(min_layer, top_layer() + 2)
	node.layer = next_layer
	_layer_stack.erase(node)
	_layer_stack.append(node)
	if not node.tree_exited.is_connected(_on_layer_exited.bind(node)):
		node.tree_exited.connect(_on_layer_exited.bind(node), CONNECT_ONE_SHOT)
	return next_layer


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
