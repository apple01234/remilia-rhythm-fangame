extends CanvasLayer
## 룰렛 상점: 포인트로 룰렛을 돌려 아직 없는 옵션을 하나 얻는다.

signal closed

const COST := 100

var _wheel: Label
var _info: Label
var _spinning := false


func _ready() -> void:
	var v := Ui.make_panel(self, Rect2(240, 120, 800, 460), "룰렛 상점")
	_wheel = Ui.label("?", 44, Color(1, 0.85, 0.4))
	_wheel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wheel.custom_minimum_size = Vector2(0, 120)
	_wheel.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	v.add_child(_wheel)
	_info = Ui.label("", 20)
	_info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_info)
	v.add_child(Ui.hint_bar([
		["interact", "돌리기 (%d P)" % COST, "Z"],
		["cancel", "나가기", "X"],
	], 16, Color(0.8, 0.8, 0.8)))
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
		closed.emit()
	elif event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_spin()


func _spin() -> void:
	var pool := _unowned()
	if pool.is_empty():
		_refresh("옵션을 모두 모았습니다!")
		return
	if GameState.points < COST:
		_refresh("포인트가 모자랍니다.")
		return
	GameState.points -= COST
	_spinning = true
	var names := Options.ALL.keys()
	for i in 24:
		_wheel.text = Options.name_of(names[i % names.size()])
		await get_tree().create_timer(0.03 + i * 0.006).timeout
	var got: String = pool.pick_random()
	GameState.add_option(got)
	_wheel.text = Options.name_of(got)
	_refresh("[%s] 획득!\n%s\n메뉴(X) → 옵션 장착에서 낄 수 있습니다." % [Options.name_of(got), Options.ALL[got]["desc"]])
	_spinning = false
