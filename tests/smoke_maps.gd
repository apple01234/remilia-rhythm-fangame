extends Node
## 모든 화면 씬을 불러 보고, 모든 맵을 한 번씩 열어 본다 (문법 오류, 레이아웃, 표시 문자 오류 찾기)
## 실행: godot --headless --path . res://tests/smoke_maps.tscn


func _ready() -> void:
	await get_tree().process_frame
	get_tree().current_scene = null # 맵 이동이 이 노드를 지우지 않도록
	Dialogue.auto_advance = true
	Game.debug_auto_win = true
	var fails := 0
	# 모든 화면 씬을 불러 본다 (스크립트 문법 오류 찾기)
	for dir in DirAccess.get_directories_at("res://scenes"):
		for file in DirAccess.get_files_at("res://scenes/" + dir):
			if file.ends_with(".tscn"):
				var inst: Node = load("res://scenes/%s/%s" % [dir, file]).instantiate()
				var ok: bool = inst.get_script() != null and inst.get_script().can_instantiate()
				inst.free()
				print(("PASS " if ok else "FAIL ") + file)
				if not ok:
					fails += 1
	for file in DirAccess.get_files_at("res://data/maps"):
		if not file.ends_with(".gd"):
			continue
		var id := file.get_basename()
		var script: MapScript = load("res://data/maps/" + file).new()
		var marks := ""
		for row in script.layout():
			for ch in row:
				if Field.MARKS.contains(ch) and not marks.contains(ch):
					marks += ch
		var to: Variant = marks[0] if marks != "" else Vector2i(1, 1)
		Game.busy = true
		await Game.change_map(id, to)
		Game.busy = false
		var f := Game.field
		var ok := f != null and f.map_id == id
		if ok:
			for a in f.actors.get_children():
				if a is Actor and Tiles.is_solid(f.tile_at(a.cell)) and a.kind != "gate":
					print("  %s: %s가 막힌 칸 %s에 있다" % [id, a.kind, a.cell])
					ok = false
		print(("PASS " if ok else "FAIL ") + id)
		if not ok:
			fails += 1
	print("DONE fails=%d" % fails)
	Game.stop_bgm()
	# --fixed-fps에서도 오디오 스레드가 재생 객체를 정리할 실제 시간을 준다.
	OS.delay_msec(150)
	await get_tree().process_frame
	get_tree().quit(1 if fails else 0)
