extends CanvasLayer
## 룰렛 상점: 포인트로 룰렛을 돌려 아직 없는 옵션을 하나 얻는다.

signal closed

const COST := 100

var _wheel: Label
var _info: Label
var _spinning := false


func _ready() -> void:
	Ui.push_layer(self, 20)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.06, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var v := Ui.make_panel(self, Rect2(240, 120, 800, 460), "룰렛 상점")
	_wheel = Ui.label("?", 44, ArcadeTheme.GOLD)
	_wheel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wheel.custom_minimum_size = Vector2(0, 120)
	_wheel.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_wheel.add_theme_stylebox_override("normal", ArcadeTheme.make_pixel_box(ArcadeTheme.BASE, ArcadeTheme.CRIMSON, 2))
	v.add_child(_wheel)
	_info = Ui.label("", 20, ArcadeTheme.INK)
	_info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_info)
	v.add_child(Ui.hint_bar([
		["interact", "돌리기 (%d P)" % COST, "Z"],
		["cancel", "나가기", "X"],
	], 16, ArcadeTheme.INK_MUTED))
	_refresh("")


func _unowned() -> Array:
	var list := []
	for id in Options.ALL:
		if not id in GameState.options_owned:
			list.append(id)
	return list


func _refresh(result: String) -> void:
	_info.text = "%s\n보유 %d P   모은 옵션 %d / %d" % [result, GameState.points, GameState.options_owned.size(), Options.ALL.size()]


func _input(event: InputEvent) -> void:
	if _spinning or event.is_echo():
		return
	if event.is_action_pressed("cancel"):
		get_viewport().set_input_as_handled()
		Game.play_sfx("cancel", -3.0)
		closed.emit()
	elif event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_spin()


func _spin() -> void:
	var pool := _unowned()
	if pool.is_empty():
		Game.play_sfx("cancel", -4.0)
		_refresh("옵션을 모두 모았습니다!")
		return
	if GameState.points < COST:
		Game.play_sfx("cancel", -4.0)
		_refresh("포인트가 모자랍니다.")
		return
	GameState.points -= COST
	Game.play_sfx("confirm", -3.0)
	_spinning = true
	_wheel.add_theme_color_override("font_color", ArcadeTheme.GOLD)
	var names := Options.ALL.keys()
	for i in 24:
		_wheel.text = Options.name_of(names[i % names.size()])
		Game.play_sfx("cursor", -7.0, 0.90 + float(i) * 0.012)
		await get_tree().create_timer(0.03 + i * 0.006).timeout
		if not is_inside_tree():
			return
	var got: String = pool.pick_random()
	GameState.add_option(got)
	_wheel.text = Options.name_of(got)
	_wheel.add_theme_color_override("font_color", ArcadeTheme.MINT)
	Game.play_sfx("puzzle_ok", -2.0)
	_refresh("[%s] 획득!\n%s\n메뉴(X) → 옵션 장착에서 낄 수 있습니다." % [Options.name_of(got), Options.ALL[got]["desc"]])
	_spinning = false
