extends MapScript
## 사돌 마을: 거점. 단말기(싱크 보정, V-ARCHIVE), 미니게임, 룰렛 상점, 트기장, 래더 게이트.
## 전투: b02 광산 수습생(튜토리얼), b05 사돌이


func layout() -> Array:
	return [
		"TTTTTTTTTTTTTTTTTTTTTTTTTTTTTT",
		"T.,....T......,.....T......,!T",
		"T.RRRRR..RRRRR....RRRRRRRR...T",
		"T.RRRRR..RRRRR....RRRRRRRR...T",
		"T.WWDWW..WWDWW....WWWWDWWW...T",
		"T...{......}..........(......T",
		"T...=......=..........=......T",
		"T...=......=..........=......T",
		"T..1=..2...=...3..0...=...,..T",
		"T...=......=..........=...TTTT",
		"T===========================9>",
		"T........=.............=...TTT",
		"T....5...=......%......=.....T",
		"T........=......+......=.....T",
		"T..6.....=....,....7...=..8..T",
		"T.~~~~...=.............=.....T",
		"T&~~~~...===============.....T",
		"T.~~~~$.............,........T",
		"T,.......;............._.....T",
		"TTTTTTTTTTTTTTTTTTTTTTTTTTTTTT",
	]


func title() -> String:
	return "사돌 마을 (Beginner)"


func bgm() -> String:
	return "town"


func setup() -> void:
	door(Vector2i(4, 4), "lion_house", ">", Vector2i.UP)
	door(Vector2i(11, 4), "roulette_shop", "@", Vector2i.UP)
	door(Vector2i(22, 4), "arena", "@", Vector2i.UP)
	exit_to(at(">"), Vector2i.RIGHT, "mine_entrance", "<")
	if not GameState.won("b02"):
		person("trainee", at("9"), talk_trainee, Vector2i.LEFT, true)
	person("elder", at("1"), talk_elder)
	talker("kid", at("2"), [
		"트기장은 일요일마다 열려! 골드 티어가 되면 결승에 나갈 수 있대.",
		"나도 크면 REMILIA처럼 4버튼 고수가 될 거야!",
	])
	person("villager", at("3"), talk_villager)
	terminal(at("5"), Color(0.4, 1.0, 0.5), calibration_terminal)
	var tut_actor := terminal(Vector2i(7, 12), Color(0.28, 0.88, 1.0), tutorial_terminal)
	_attach_kiosk_visual(tut_actor, "tutorial", "★ 튜토리얼", Color(0.28, 0.88, 1.0))
	var jb_actor := terminal(Vector2i(20, 12), Color(1.0, 0.35, 0.62), jukebox_terminal)
	_attach_kiosk_visual(jb_actor, "jukebox", "♪ 주크박스", Color(1.0, 0.78, 0.38))
	terminal(at("8"), Color(0.75, 0.45, 1.0), varchive_terminal)
	terminal(Vector2i(26, 12), Color(1.0, 0.72, 0.25), dodge_terminal)
	spawn("sign", Vector2i(6, 15), {"on_interact": town_fishing})
	person("metronome", at("6"), talk_metronome, Vector2i.DOWN)
	person("watcher", at("7"), talk_watcher, Vector2i.DOWN)
	person("luna", Vector2i(13, 12), talk_luna, Vector2i.DOWN, not flag("luna_met"))
	place_gate()
	person("lion", at("_"), talk_lion, Vector2i.DOWN, GameState.won("b04") and not GameState.won("b05"))
	sign_post(at(";"), [
		"사돌 마을",
		"북쪽: 사돌이네 집, 룰렛 상점, 트기장   동쪽: 고철 광산",
		"광장의 주크박스에서 클리어한 곡을 다시 칠 수 있고, 튜토리얼 단말기에서 기본 조작을 연습할 수 있다.",
		"광장의 래더 게이트로 열린 지역에 바로 갈 수 있다.",
	])
	chest(at("!"), "town_chest", {"points": 50})
	pickup(at("$"), "town_pond", {"points": 30})
	person("postman", at("0"), talk_postman, Vector2i.DOWN, not flag("mail_got") or (mail_done() == MAIL.size() and not flag("mail_reward")))
	cub(at("&"), "town", ["연못에 비친 내 얼굴 보다가 길을 잃었어..."])


func on_enter() -> void:
	if Game.debug_auto_win or Dialogue.auto_advance:
		return
	if flag("met_lion") and not flag("tutorial_offered") and not GameState.won("b02"):
		set_flag("tutorial_offered")
		var pick := await Dialogue.choose(
			Cast.name_of("lion"),
			"광산 수습생이랑 붙기 전에 4키 조작이랑 롱노트 튜토리얼 한 번 해 볼래?",
			["좋아, 튜토리얼 해보자! (추천)", "괜찮아, 바로 돌아다닐게"],
			Cast.color_of("lion"), "lion", "silence"
		)
		if pick == 0:
			await open_screen("res://scenes/tutorial/tutorial.tscn")
		else:
			await Dialogue.show_lines(
				Cast.name_of("lion"),
				["오케이! 필요하면 광장 왼쪽 튜토리얼 단말기나 메뉴(X)에서 언제든 다시 해 볼 수 있어."],
				Cast.color_of("lion"), "lion", "silence"
			)


func _attach_kiosk_visual(actor: Actor, style: String, label_text: String, accent: Color) -> void:
	var vis := TownKioskVisual.new()
	vis.style = style
	vis.label_text = label_text
	vis.accent = accent
	vis.z_index = 2
	actor.add_child(vis)



func talk_postman() -> void:
	if flag("mail_reward"):
		await say("postman", ["덕분에 편지가 다 제자리를 찾았어. 사돌 마을 우체국은 언제나 열려 있다네!"])
		return
	if not flag("mail_got"):
		await say("postman", [
			"래더가 막힌 뒤로 편지가 이렇게나 쌓였어.",
			"자네, 래더를 올라간다고? 그럼 가는 길에 이 편지 좀 전해 주겠나?",
			"받는 사람은 고철 광산의 광부 동생, 구릿빛 톨게이트 직원, 얼음 동굴 은둔자, 그리고... 스칼렛 성의 서고지기 메이드.",
			"마지막 건 좀 멀지? 하하. 서두를 필요는 없어. 다 전하면 다시 들러 주게.",
		])
		set_flag("mail_got")
		unmark("postman")
		give_item("letters")
		return
	var left := MAIL.size() - mail_done()
	if left > 0:
		await say("postman", ["아직 %d통 남았네. 받는 사람 머리 위에 !가 떠 있을 거야." % left])
		return
	await say("postman", ["전부 전했다고? 스칼렛 성까지! 대단하군.", "이건 우체국에서 주는 감사의 표시야."])
	set_flag("mail_reward")
	unmark("postman")
	take_item("letters")
	await _give_reward({"points": 200, "item": "mail_thanks"})


func calibration_terminal() -> void:
	var pick := await ask("system", "조율 단말기. 무엇을 실행할까?", [
		"플레이테스트 자동 설정 (추천)",
		"메트로놈 싱크 보정",
		"닫기",
	])
	if pick == 0:
		await open_screen("res://scenes/playtest/playtest.tscn")
	elif pick == 1:
		await open_screen("res://scenes/calibration/calibration.tscn")


func varchive_terminal() -> void:
	await open_screen("res://scenes/varchive/varchive.tscn")


func dodge_terminal() -> void:
	await narrate(["별똥별 코인 대시! 방향키로 피하고 Shift/Z로 대시하면서 코인을 모아 보자."])
	await open_screen("res://scenes/minigame/dodge_dash.tscn")


func town_fishing() -> void:
	await open_screen("res://scenes/minigame/fishing.tscn")


func talk_trainee() -> void:
	await say("trainee", ["어, 신입이세요? 저도 출근 전에 손 좀 풀고 있었어요.", "저한테 이기면 광산 길 열어 드릴게요."])
	if await ask("trainee", "가볍게 한 판 해 볼래요?", ["좋아, 하자!", "조금 이따가"]) != 0:
		return
	if not flag("tutorial_heard"):
		set_flag("tutorial_heard")
		await Dialogue.show_lines(Cast.name_of("lion"), [
			"노트 치는 키는 %s! 판정선에 닿을 때 맞춰 눌러." % GameState.key_text(GameState.active_4k_key_names()),
			"곡이 끝날 때 목표 정확도 이상 나오면 이기는 거야. 상대 체력(%)은 목표까지 남은 거리라고 보면 돼.",
			"대신 계속 놓쳐서 네 체력이 0이 되면 바로 폭사니까 조심해.",
		], Cast.color_of("lion"), "lion", "silence")
	if not await battle("b02"):
		return
	await say("trainee", ["와, 손 진짜 빠르시네요.", "약속대로 길 열어 둘게요. 반장님도 만만치 않으니 조심하세요!"])
	await return_after_win("town")
	Dialogue.toast("고철 광산으로 가는 길이 열렸다!")


func talk_elder() -> void:
	if GameState.won("b12"):
		await say("elder", ["허허, {player}! 스칼렛 성까지 뚫고 올 줄이야.", "사돌 마을이 이렇게 들뜬 건 정말 오랜만일세."])
		return
	if GameState.won("b08"):
		await say("elder", ["트기장 새 챔피언이 우리 마을에 있다니, 이거 어깨가 으쓱하구먼!", "다음 목적지는 백금 설원이야. 따뜻하게 입고 가."])
		return
	await say("elder", ["허허, 사돌 마을에 온 걸 환영하네.", "요즘 도전자가 통 안 보여서 심심하던 참이었지."])
	if not flag("elder_gift"):
		set_flag("elder_gift")
		await say("elder", ["눈빛이 괜찮구먼. 얼마 안 되지만 챙겨 두게."])
		give_points(100)
		await say("elder", ["룰렛 상점에서 100 P로 옵션 하나 뽑고 가면 훨씬 수월할 거야."])
	else:
		await say("elder", [World.objective()])


func talk_villager() -> void:
	if GameState.won("b08"):
		await say("villager", ["어, {player}! 트기장 우승 영상 벌써 다 돌았어.", "요즘 동네 애들이 죄다 {player} 흉내 내면서 4키 두드리더라."])
		return
	await say("villager", [
		"룰렛 옵션 써 봤어? 메뉴(X)에서 두 개까지 낄 수 있어.",
		"미러나 랜덤 같은 건 빡센 대신 이기면 포인트를 더 얹어 줘.",
		"상자 털거나 심부름 좀 해 주면 포인트 금방 모여.",
	])


func talk_metronome() -> void:
	await say("metronome", ["박자 감각 테스트 한 판 어때? 소리 없이 화면 BPM대로 17번만 눌러 봐.", "오차 2% 안이면 대성공, 5% 안이면 성공이야."])
	if await ask("metronome", "도전하겠나?", ["도전!", "다음에"]) != 0:
		return
	var r: Dictionary = await open_screen("res://scenes/minigame/metronome.tscn")
	if r.is_empty():
		return
	if r["error"] <= 0.02 and not flag("metro_perfect"):
		set_flag("metro_perfect")
		await say("metronome", ["이야... 머릿속에 시계를 박아 뒀나? 이거 가져가게."])
		await _give_reward({"option": "lenient"})
	elif r["error"] <= 0.05 and GameState.get_var("metro_wins") < 5:
		GameState.add_var("metro_wins", 1)
		await say("metronome", ["박자 꽤 정확하네."])
		give_points(30)
	else:
		await say("metronome", ["흠, 조금씩 밀렸군. 언제든 다시 와."])


func talk_watcher() -> void:
	await say("watcher", ["판정 보는 눈 좀 테스트해 볼래?", "6명 플레이를 보고 진짜 고수 2명만 골라 봐. 판정 색이 힌트야."])
	if await ask("watcher", "해 볼래?", ["해 보자", "다음에"]) != 0:
		return
	var ok: bool = await open_screen("res://scenes/minigame/watch.tscn")
	if not ok:
		await say("watcher", ["아깝네! 고수는 GREAT보다 100%가 압도적으로 많아."])
	elif not flag("watch_first"):
		set_flag("watch_first")
		await say("watcher", ["눈썰미 좋은데? 이거 줄게."])
		await _give_reward({"option": "combo"})
	elif GameState.get_var("watch_wins") < 5:
		GameState.add_var("watch_wins", 1)
		await say("watcher", ["역시 잘 보네."])
		give_points(30)
	else:
		await say("watcher", ["이제 내가 너한테 배워야겠는데?"])


func talk_lion() -> void:
	if GameState.won("b04") and not GameState.won("b05"):
		await lion_battle()
		return
	if GameState.won("b12"):
		await Dialogue.show_lines(Cast.name_of("lion"), ["우리 진짜 끝까지 뚫었네! 크하하, 사돌단 최고!"], Cast.color_of("lion"), "lion", "showtime")
		return
	await Dialogue.show_lines(Cast.name_of("lion"), [World.objective()], Cast.color_of("lion"), "lion", "silence")


## 전투 5: 사돌이. 렉카 기사를 이긴 뒤
func lion_battle() -> void:
	await Dialogue.show_lines(Cast.name_of("lion"), [
		"잠깐, 나 빼고 판 깔면 섭하지! 오늘은 내가 무대 찢는다.",
		"블랙박스 속 REMILIA, 웃고 있었지? ...너 기다리는 것 같더라.",
	], Cast.color_of("lion"), "lion", "silence")
	await Dialogue.show_lines(Cast.name_of("lion"), [
		"아, 분위기 너무 무겁네! 스칼렛 성 가기 전에 나랑 먼저 한 판! 곡은 Showtime!",
	], Cast.color_of("lion"), "lion", "showtime")
	if await Dialogue.choose(Cast.name_of("lion"), "나랑 한 판!", ["좋아, 덤벼!", "준비하고 올게"], Cast.color_of("lion"), "lion", "showtime") != 0:
		await Dialogue.show_lines(Cast.name_of("lion"), ["언제든 기다릴게."], Cast.color_of("lion"), "lion", "silence")
		return
	if not await battle("b05"):
		return
	await Dialogue.show_lines(Cast.name_of("lion"), [
		"크, 손맛 제대로네! 몸 좀 풀렸지?",
		"게이트에 은빛 호수 열렸어. 어서 가자!",
	], Cast.color_of("lion"), "lion", "showtime")
	await return_after_win("town")
	Dialogue.toast("래더 게이트에 은빛 호수가 열렸다!")


func talk_luna() -> void:
	if not flag("luna_met"):
		set_flag("luna_met")
		unmark("luna")
		await say("luna", [
			"어, 새로 온 도전자 맞지? 반가워! 난 루나야.",
			"귀가 좀 예민해서 박자 어긋나는 소리까지 다 들리거든. 이거, 첫 만남 선물!",
		])
		give_points(80)
	else:
		await say("luna", ["꼬리 털 다듬으면서 구경 중이었어. 오늘 손 컨디션 어때?"])
	var pick := await ask("luna", "나랑 뭐 하고 놀래?", ["가볍게 한 판 붙기", "동네 소식 듣기", "다음에 할게"])
	if pick == 1:
		await play_dialogue("res://data/dialogues/luna_backstage.dialogue", "start")
		return
	if pick != 0:
		await say("luna", ["알겠어! 손 풀고 싶으면 언제든 말 걸어."])
		return
	if not flag("luna_cutscene_seen"):
		set_flag("luna_cutscene_seen")
		if field != null:
			var cs: Node = field.get_node_or_null("/root/Cutscene")
			if cs != null and cs.has_method("play"):
				await cs.call("play", "luna_rival", -1)
	var spar := {
		"enemy": "luna",
		"bg": "arena",
		"tier": "SPARRING",
		"color": "#ff6499",
		"chart_path": "res://songs/story/luna_spar.osz",
		"clear_acc": 75.0,
		"attack": 6,
		"hp_ratio": 0.65,
	}
	var result := await Game.start_battle(spar)
	if result == "win":
		await say("luna", ["으악, 집중했는데 졌네! 손 진짜 빠르다, {player}."])
	else:
		await say("luna", ["후훗, 여우 귀는 못 속이지! 다음엔 꼭 이겨 봐."])


func jukebox_terminal() -> void:
	var pick = await open_screen("res://scenes/jukebox/jukebox.tscn")
	if typeof(pick) != TYPE_DICTIONARY or pick.is_empty():
		return
	var replay_def: Dictionary = pick.get("battle_def", {})
	if replay_def.is_empty():
		return
	var id: String = pick["id"]
	var previous: float = GameState.records[id]
	await Game.start_battle(replay_def)
	if GameState.records[id] > previous:
		Game.autosave()


func tutorial_terminal() -> void:
	await open_screen("res://scenes/tutorial/tutorial.tscn")


class TownKioskVisual extends Node2D:
	var style := "jukebox"
	var label_text := ""
	var accent := Color(1.0, 0.78, 0.38)
	var _t := 0.0
	var _acc := 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _process(delta: float) -> void:
		_t += delta
		_acc += delta
		if _acc >= 0.05:
			_acc = 0.0
			queue_redraw()

	func _draw() -> void:
		if style == "jukebox":
			# 픽셀 레트로 아케이드 주크박스 캐비닛
			draw_rect(Rect2(-18, -26, 36, 44), Color(0.11, 0.06, 0.16))
			draw_rect(Rect2(-14, -30, 28, 8), Color(0.85, 0.22, 0.48))
			draw_rect(Rect2(-16, -24, 32, 38), Color(0.24, 0.12, 0.28))
			draw_rect(Rect2(-16, -24, 32, 38), accent, false, 2.0)
			# 상단 네온 이퀄라이저 스크린
			draw_rect(Rect2(-12, -20, 24, 16), Color(0.08, 0.04, 0.12))
			for i in 4:
				var h := 4.0 + 9.0 * (0.5 + 0.5 * sin(_t * 6.0 + i * 1.4))
				var c := Color(1.0, 0.38, 0.65) if i % 2 == 0 else accent
				draw_rect(Rect2(-10 + i * 5, -5.0 - h, 4, h), c)
			# 하단 스피커 그릴
			for row in 3:
				draw_rect(Rect2(-10, 0 + row * 4, 20, 2), Color(0.95, 0.78, 0.42, 0.8))
		else:
			# 픽셀 4K 튜토리얼 단말기
			draw_rect(Rect2(-18, -26, 36, 44), Color(0.08, 0.10, 0.18))
			draw_rect(Rect2(-16, -24, 32, 38), Color(0.14, 0.20, 0.32))
			draw_rect(Rect2(-16, -24, 32, 38), accent, false, 2.0)
			# 미니 4K 레인 + 내려오는 노트 애니메이션
			draw_rect(Rect2(-12, -20, 24, 20), Color(0.05, 0.06, 0.12))
			for lane in 4:
				var lx := -10.0 + lane * 5.0
				var ny := -18.0 + fmod(_t * 22.0 + lane * 4.5, 14.0)
				draw_rect(Rect2(lx, ny, 4, 3), accent if lane in [0, 3] else Color(1.0, 0.85, 0.4))
			draw_rect(Rect2(-12, -3, 24, 2), Color(0.95, 0.28, 0.40))
			draw_rect(Rect2(-10, 4, 20, 4), Color(0.45, 0.52, 0.68))

		# 머리 위 선명한 플로팅 픽셀 라벨
		if not label_text.is_empty():
			var font := ThemeDB.fallback_font
			var bw := 82.0
			var bh := 20.0
			var bob := roundf(sin(_t * 3.0) * 1.5)
			var rect := Rect2(-bw * 0.5, -52.0 + bob, bw, bh)
			draw_rect(rect, Color(0.07, 0.04, 0.12, 0.92))
			draw_rect(rect, accent, false, 1.5)
			draw_string(font, Vector2(rect.position.x, rect.position.y + 15.0), label_text, HORIZONTAL_ALIGNMENT_CENTER, bw, 13, Color.WHITE)

