extends "res://scenes/field/npc.gd"
## 자유곡 단말기. 조사하면 곡 선택 화면을 열고, 고른 채보로 연습 전투를 한다.

const SONG_SELECT := preload("res://scenes/song_select/song_select.tscn")


func interact() -> void:
	if Game.busy:
		return
	Game.busy = true
	await Dialogue.show_lines(display_name, Array(lines), color)
	var select := SONG_SELECT.instantiate()
	get_tree().root.add_child(select)
	var pick: Dictionary = await select.closed
	select.queue_free()
	if pick.is_empty():
		Game.busy = false
		return
	await Game.start_battle({
		"name": "연습 상대",
		"color": Color.SLATE_GRAY,
		"max_hp": 0,  # 채보에 맞춰 자동
		"attack": 0,  # 연습이므로 MISS로 지지 않는다
		"chart_path": pick["path"],
		"chart_entry": pick["entry"],
	})
