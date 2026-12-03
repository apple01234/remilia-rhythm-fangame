extends "res://scenes/field/npc.gd"
## 필드에 보이는 적(심볼 인카운터). 부딪히거나 말을 걸면 리듬 전투가 시작된다.
## lines: 전투 전 대사

@export var defeat_lines: PackedStringArray = []  ## 플레이어가 이겼을 때 적의 대사
@export var chart_path := "res://songs/test_metronome.osz"  ## .osz, .osu, .bms, .bme, .bml, .pms
@export var chart_entry := "metronome [4K Test].osu"  ## osz 안의 .osu 파일 이름 (osz가 아니면 비움)
@export var max_hp := 900  ## 0이면 채보에 맞춰 자동
@export var attack := 8
@export var flag_id := ""  ## 쓰러뜨렸는지 기록하는 GameState.flags 키


func _ready() -> void:
	super()
	if flag_id != "" and GameState.flags.get(flag_id, false):
		queue_free()


func on_bump() -> void:
	interact()


func interact() -> void:
	if Game.busy:
		return
	Game.busy = true
	await Dialogue.show_lines(display_name, Array(lines), color)
	var result := await Game.start_battle({
		"name": display_name,
		"color": color,
		"max_hp": max_hp,
		"attack": attack,
		"chart_path": chart_path,
		"chart_entry": chart_entry,
	})
	if result == "win":
		if flag_id != "":
			GameState.flags[flag_id] = true
		await Dialogue.show_lines(display_name, Array(defeat_lines), color)
		queue_free()
	else:
		await Dialogue.show_lines("사자", ["교통사고 났네... 괜찮아, 다시 해 보자!"], Color.GOLDENROD)


func _draw() -> void:
	super()
	draw_string(ThemeDB.fallback_font, Vector2(-5, -36), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.YELLOW)
