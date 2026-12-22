extends CanvasLayer
## 설정: 싱크 보정, 노트 속도, 볼륨. 타이틀과 메뉴에서 연다.

signal closed

const CALIBRATION := preload("res://scenes/calibration/calibration.tscn")

var _list: ItemList
var _busy := false


func _ready() -> void:
	var v := Ui.make_panel(self, Rect2(300, 140, 680, 440), "설정")
	_list = Ui.item_list([])
	v.add_child(_list)
	v.add_child(Ui.label("[↑↓] 선택  [←→] 값 바꾸기  [Z] 실행  [X] 닫기", 16, Color(0.8, 0.8, 0.8)))
	_refresh()
	_list.grab_focus()


func _refresh() -> void:
	var sel := _list.get_selected_items()
	_list.clear()
	_list.add_item("싱크 보정 (지금 %+d ms)" % roundi(GameState.audio_offset_ms))
	_list.add_item("노트 속도  ◀ %.1f ▶" % (GameState.scroll_speed / 0.9 * 5.0))
	_list.add_item("볼륨  ◀ %d%% ▶" % roundi(GameState.volume * 100))
	_list.add_item("시청자 참여")
	_list.add_item("닫기")
	_list.select(sel[0] if not sel.is_empty() else 0)


func _input(event: InputEvent) -> void:
	if _busy or event.is_echo() and not (event.is_action("move_left") or event.is_action("move_right")):
		return
	var i: int = _list.get_selected_items()[0]
	if event.is_action_pressed("move_left") or event.is_action_pressed("move_right"):
		var d := 1.0 if event.is_action_pressed("move_right") else -1.0
		if i == 1:
			GameState.scroll_speed = clampf(GameState.scroll_speed + d * 0.09, 0.36, 2.7)
		elif i == 2:
			GameState.volume = clampf(GameState.volume + d * 0.1, 0.0, 1.0)
		GameState.save_settings()
		_refresh()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		if i == 0 or i == 3:
			_busy = true
			var screen := CALIBRATION if i == 0 else preload("res://scenes/audience/audience.tscn")
			var c := screen.instantiate()
			add_child(c)
			await c.closed
			c.queue_free()
			_busy = false
			_refresh()
			_list.grab_focus()
		elif i == 4:
			closed.emit()
	elif event.is_action_pressed("cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()
