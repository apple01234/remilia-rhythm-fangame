extends CanvasLayer
## 마을별 스킨 상점 UI: 캐릭터 도트 스킨과 노트/레인 스킨을 포인트(P)로 구매하고 바로 장착한다.

signal closed

var shop_id := "town"
var _items: Array = []
var _list: ItemList
var _detail: Label
var _points_lbl: Label
var _preview: Control
var _ready_done := false


func setup(p_shop_id: String) -> void:
	shop_id = p_shop_id


func _ready() -> void:
	Ui.push_layer(self, 22)
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.03, 0.07, 0.74)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var title: String = Skins.SHOP_TITLES.get(shop_id, "스킨 상점")
	var v := Ui.make_panel(self, Rect2(200, 76, 880, 568), title)

	var top := HBoxContainer.new()
	var sub := Ui.label("이 마을에서만 파는 캐릭터 도트 스킨과 노트 스킨이에요!", 17, ArcadeTheme.INK_MUTED)
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sub)
	var coin_path := "res://assets/third_party/pixel_asset_gen/coin.png"
	if ResourceLoader.exists(coin_path):
		var coin_icon := TextureRect.new()
		coin_icon.texture = load(coin_path) as Texture2D
		coin_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		coin_icon.custom_minimum_size = Vector2(22, 22)
		coin_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		coin_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		top.add_child(coin_icon)
	_points_lbl = Ui.label("", 20, ArcadeTheme.GOLD)
	_points_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	top.add_child(_points_lbl)
	v.add_child(top)

	var mid := HBoxContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 16)
	_list = Ui.item_list([])
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.size_flags_stretch_ratio = 1.6
	mid.add_child(_list)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	_preview = Control.new()
	_preview.custom_minimum_size = Vector2(220, 170)
	_preview.draw.connect(_draw_preview)
	right.add_child(_preview)
	_detail = Ui.label("", 17)
	_detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_detail)
	mid.add_child(right)
	v.add_child(mid)

	v.add_child(Ui.hint_bar([
		[["move_up", "move_down"], "선택", "↑↓"],
		["interact", "구매 / 장착", "Z"],
		["cancel", "나가기", "X"],
	], 15, ArcadeTheme.INK_MUTED))

	_list.item_selected.connect(func(_i):
		if _ready_done:
			Game.play_sfx("cursor", -4.0)
		_update_detail()
	)
	_refresh()
	_list.grab_focus()
	_ready_done = true


func _refresh() -> void:
	var sel := _list.get_selected_items()
	var idx := sel[0] if not sel.is_empty() else 0
	_items = Skins.shop_items(shop_id)
	_points_lbl.text = "보유  %d P" % GameState.points
	_list.clear()
	for entry in _items:
		var id: String = entry["id"]
		var kind: String = entry["kind"]
		var info: Dictionary = entry["info"]
		var tag := "[캐릭터]" if kind == "char" else "[노트]"
		var owned := id in GameState.skins_owned
		var eq := (id == GameState.equipped_char_skin) if kind == "char" else (id == GameState.equipped_note_skin)
		var state := "장착 중" if eq else ("보유" if owned else "%d P" % int(info["price"]))
		_list.add_item("%s %s   —   %s" % [tag, info["name"], state])
	if _list.item_count > 0:
		_list.select(clampi(idx, 0, _list.item_count - 1))
	_update_detail()


func _selected_entry() -> Dictionary:
	var sel := _list.get_selected_items()
	if sel.is_empty() or sel[0] >= _items.size():
		return {}
	return _items[sel[0]]


func _update_detail() -> void:
	var entry := _selected_entry()
	if entry.is_empty():
		_detail.text = "지금은 진열된 스킨이 없어요."
		_preview.queue_redraw()
		return
	var id: String = entry["id"]
	var kind: String = entry["kind"]
	var info: Dictionary = entry["info"]
	var owned := id in GameState.skins_owned
	var eq := (id == GameState.equipped_char_skin) if kind == "char" else (id == GameState.equipped_note_skin)
	var action_txt := "이미 장착 중이에요." if eq else ("[Z] 바로 장착하기" if owned else "[Z] %d P로 구매하고 장착" % int(info["price"]))
	_detail.text = "%s\n\n%s\n\n%s" % [info["name"], info["desc"], action_txt]
	_preview.queue_redraw()


func _draw_preview() -> void:
	var sz := _preview.size
	_preview.draw_rect(Rect2(Vector2.ZERO, sz), ArcadeTheme.BG_SHADOW)
	_preview.draw_rect(Rect2(Vector2.ZERO, sz), ArcadeTheme.BORDER, false, 2)
	var entry := _selected_entry()
	if entry.is_empty():
		return
	var id: String = entry["id"]
	var kind: String = entry["kind"]
	var info: Dictionary = entry["info"]
	if kind == "char":
		var tex := Skins.get_player_frame("down_0", id)
		if tex != null:
			var s := 112.0
			_preview.draw_texture_rect(tex, Rect2((sz.x - s) * 0.5, (sz.y - s) * 0.5, s, s), false)
		var lcol: Color = info.get("light", Color.WHITE)
		_preview.draw_rect(Rect2(12, sz.y - 16, sz.x - 24, 6), lcol)
	else:
		# 4K 노트 미니 미리보기 (써클/바형 자동 구분)
		var outer: Color = info["outer"]
		var inner: Color = info["inner"]
		var is_circle := int(info.get("shape", 0)) == 1
		var cols := [outer, inner, inner, outer]
		var lw := 36.0
		var x0 := (sz.x - lw * 4.0) * 0.5
		for lane in 4:
			var lx := x0 + lane * lw
			_preview.draw_rect(Rect2(lx, 18, lw - 2, sz.y - 36) if is_circle else Rect2(lx, 18, lw, sz.y - 36), Color(0.12, 0.08, 0.14) if is_circle else Color.BLACK)
			var ny := 46.0 + lane * 22.0
			var c: Color = cols[lane]
			if is_circle:
				var cx := lx + (lw - 2) * 0.5
				_preview.draw_circle(Vector2(cx, ny), 12.5, Color(0.06, 0.04, 0.09))
				_preview.draw_circle(Vector2(cx, ny), 11.0, c)
				_preview.draw_circle(Vector2(cx, ny), 6.5, c.lightened(0.45))
				_preview.draw_arc(Vector2(cx, sz.y - 32.0), 11.0, 0.0, TAU, 24, c, 2.0)
			else:
				Skins.draw_bar_note(_preview, lx, ny + 14.0, lw, c, 0.0, lw / 100.0)
		if not is_circle:
			Skins.draw_bar_judge_line(_preview, x0, sz.y - 34, lw * 4.0, Skins.bar_judge_glow(int(info["index"])))


func _input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed("cancel"):
		get_viewport().set_input_as_handled()
		Game.play_sfx("cancel", -3.0)
		closed.emit()
	elif event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_buy_or_equip()


func _buy_or_equip() -> void:
	var entry := _selected_entry()
	if entry.is_empty():
		return
	var id: String = entry["id"]
	var is_note: bool = entry["kind"] == "note"
	var info: Dictionary = entry["info"]
	if id in GameState.skins_owned:
		GameState.equip_skin(id, is_note)
		Game.play_sfx("confirm", -3.0)
		Dialogue.toast("[%s] 장착 완료!" % info["name"])
		_refresh()
		return
	var price := int(info["price"])
	if GameState.points < price:
		Game.play_sfx("cancel", -3.0)
		Dialogue.toast("포인트가 %d P 부족해요." % (price - GameState.points))
		return
	GameState.points -= price
	GameState.add_skin(id)
	GameState.equip_skin(id, is_note)
	Game.play_sfx("chest", -2.0)
	Dialogue.toast("[%s] 구매·장착 완료!" % info["name"])
	_refresh()
