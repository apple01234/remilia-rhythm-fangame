extends Node
## 룰렛 옵션이 전투에 반영되는지, 승리 포인트 배율이 맞는지 본다.
## 실행: godot --headless --path . res://tests/battle_options.tscn

const BATTLE := preload("res://scenes/battle/battle.tscn")

var fails := 0


func check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1


func make(id: String, equipped: Array) -> Node:
	GameState.options_equipped = equipped
	var b := BATTLE.instantiate()
	b.setup(Battles.get_def(id))
	add_child(b)
	return b


func _ready() -> void:
	await get_tree().process_frame
	GameState.reset()
	GameState.scroll_speed = 1.0

	var b := make("b02", ["lenient", "tough"])
	check(is_equal_approx(b.playfield.judge_scale, 1.25), "느긋한 판정: 판정 범위 1.25배")
	check(b.player_max_hp == 150.0 and b.player_hp == 150.0, "강철 체력: HP 150")
	check(b.option_label.text.contains("느긋한 판정"), "옵션 표시")
	b.queue_free()

	b = make("b02", ["mirror", "fade"])
	check(b.playfield.lane_map == PackedInt32Array([3, 2, 1, 0]), "미러: 레인 뒤집기")
	check(is_equal_approx(b.playfield.fade_in, 0.45), "페이드 인")
	b.queue_free()

	b = make("b02", ["fast", "combo"])
	check(is_equal_approx(b.playfield.scroll_speed, 1.5), "고속: 1.5배")
	check(b._combo_mult == 1.5, "콤보 부스터")
	b.queue_free()

	b = make("b02", ["heal", "onelife"])
	b.player_hp = 50.0
	b._on_judged("PERFECT", 1.0, 0)
	check(b.player_hp == 51.0, "회복 리듬: PERFECT마다 HP 1")
	b._on_judged("MISS", 0.0, 0)
	check(b.player_hp == 0.0 and b._ended, "원라이프: MISS 한 번에 패배")
	b.queue_free()

	b = make("b10", [])
	var sorted := Array(b.playfield.lane_map)
	sorted.sort()
	check(b.options.has("random") and sorted == [0, 1, 2, 3], "룰렛 마술사: 랜덤 강제")
	b.queue_free()

	b = make("b01", [])
	check(b.enemy_max_hp > b._perfect_damage(b.playfield.get_max_judgments()), "프롤로그: 만점이어도 이길 수 없다")
	b.queue_free()

	# 자유곡에는 장착 옵션이 붙지 않는다
	GameState.options_equipped = ["mirror"]
	b = BATTLE.instantiate()
	b.setup({"name": "연습", "chart_path": "res://songs/story/b02.osz", "attack": 0, "hp_ratio": 0.7})
	add_child(b)
	check(b.options.is_empty() and b.playfield.lane_map.is_empty(), "자유곡: 옵션 없음")
	b.queue_free()

	# 포인트 배율: 랜덤(1.2) x 원라이프(1.5), 다시 이기면 0.3배
	GameState.points = 0
	GameState.options_equipped = ["random", "onelife"]
	var first := Game.record_win(Battles.get_def("b03"), 90.0)
	var again := Game.record_win(Battles.get_def("b03"), 95.0)
	check(first == 216 and again == 65 and GameState.records["b03"] == 95.0, "승리 포인트 %d, 재승리 %d" % [first, again])

	await get_tree().process_frame
	print("DONE fails=%d" % fails)
	get_tree().quit(1 if fails else 0)
