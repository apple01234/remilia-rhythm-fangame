extends "res://scenes/field/npc.gd"
## 싱크 보정 단말기. 조사하면 싱크 보정 화면을 연다.

const CALIBRATION := preload("res://scenes/calibration/calibration.tscn")


func interact() -> void:
	if Game.busy:
		return
	Game.busy = true
	await Dialogue.show_lines(display_name, Array(lines), color)
	var calibration := CALIBRATION.instantiate()
	get_tree().root.add_child(calibration)
	await calibration.closed
	calibration.queue_free()
	Game.busy = false
