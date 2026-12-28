extends MapScript
## 사돌 마을: 거점. 단말기(싱크 보정, V-ARCHIVE), 미니게임, 룰렛 상점, 트기장, 래더 게이트.
## 전투: b02 광산 수습생(튜토리얼), b05 사돌이


const Requests := preload("res://data/song_requests.gd")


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
	else:
		person("trainee", Vector2i(25, 8), talk_trainee_after, Vector2i.DOWN)
	person("elder", at("1"), talk_elder)
	person("kid", at("2"), talk_kid)
	person("villager", at("3"), talk_villager)
	terminal(at("5"), Color(0.4, 1.0, 0.5), calibration_terminal)
	var tut_actor := terminal(Vector2i(7, 12), Color(0.28, 0.88, 1.0), tutorial_terminal)
	_attach_kiosk_visual(tut_actor, "tutorial", "★ 튜토리얼", Color(0.28, 0.88, 1.0))
	var jb_actor := terminal(Vector2i(20, 12), Color(1.0, 0.35, 0.62), jukebox_terminal)
	_attach_kiosk_visual(jb_actor, "jukebox", "♪ 주크박스", Color(1.0, 0.78, 0.38))
	terminal(at("8"), Color(0.75, 0.45, 1.0), varchive_terminal)
	terminal(Vector2i(26, 12), Color(1.0, 0.72, 0.25), dodge_terminal)
	spawn("sign", Vector2i(6, 15), {"on_interact": town_fishing})
	var metro_actor := person("metronome", at("6"), talk_metronome, Vector2i.DOWN)
	if not flag("metro_perfect"):
		metro_actor.data["mark"] = "★"
	var watch_actor := person("watcher", at("7"), talk_watcher, Vector2i.DOWN)
	if not flag("watch_first"):
		watch_actor.data["mark"] = "★"
	var luna_actor := person("luna", Vector2i(13, 12), talk_luna, Vector2i.DOWN)
	if not flag("luna_won"):
		luna_actor.data["mark"] = "★"
	place_gate()
	person("lion", at("_"), talk_lion, Vector2i.DOWN, GameState.won("b04") and not GameState.won("b05"))
	var board := spawn("sign", at(";"), {"on_interact": broadcast_board})
	_attach_kiosk_visual(board, "board", "방송 게시판", ArcadeTheme.GOLD)
	chest(at("!"), "town_chest", {"points": 50})
	pickup(at("$"), "town_pond", {"points": 30})
	var post_actor := person("postman", at("0"), talk_postman, Vector2i.DOWN)
	if not flag("mail_got") or (mail_done() == MAIL.size() and not flag("mail_reward")):
		post_actor.data["mark"] = "★"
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


func broadcast_board() -> void:
	var best := GameState.get_var("onelife_best")
	var pick := await ask("system", "사돌 마을 방송 게시판  ·  REMILIA\n방종 전 원라이프 최고 기록   %d곡" % best, [
		"글쓰면 방장이 읽어줌", "원라이프 챌린지", "사돌단 신청곡  %d/12" % Requests.cleared(), "마을 안내", "닫기",
	])
	match pick:
		0:
			await read_post()
		1:
			await onelife_show()
		2:
			await request_show()
		3:
			await narrate([
				"북쪽에 사돌이네 집, 룰렛 상점, 트기장이 있어요. 동쪽 길은 고철 광산으로 이어져요.",
				"광장 튜토리얼에서 기본 조작을 익히고, 주크박스에서 클리어한 곡을 다시 칠 수 있어요.",
				"빨간 깃펜은 래더 게이트예요. 열린 지역으로 바로 갈 수 있어요.",
			])


func request_show() -> void:
	while true:
		var id: String = await open_screen("res://scenes/jukebox/requests.tscn")
		if id.is_empty():
			return
		var summary := {}
		if await Game.start_battle(Requests.battle_def(id), summary) != "win":
			continue
		var first := Requests.stars(id) == 0
		if Requests.reward(id, summary) == 0:
			continue
		if first and id == "b01":
			give_item("encore_tape")
		Game.autosave()
		if first:
			await say("remilia", [Requests.SONGS[id].reply])
			if id != "b01" and Requests.cleared() == Requests.ENCORE_COUNT and GameState.won("b12"):
				await say("remilia", ["여섯 곡 다 들었으니까 이번엔 제 차례죠? 맨 밑에 Over Me 넣어 놨어요."])
			if id != "b01" and Requests.cleared() == 12:
				await say("lion", ["방장아, 신청곡 열두 곡 다 나갔어. 이제 내 거 한 번 더…"])
				await say("remilia", ["사돌아, 네가 닉네임 바꿔 가면서 올린 Showtime 열한 개는 다 지웠어."])


func read_post() -> void:
	var posts := {
		"첫 래더에서 방장 만난 썰": [
			"래더 처음 돌렸는데 상대가 REMILIA였습니다. 다음 판에 덜 떨려면 뭘 해야 하나요?",
			"어, {player} 님이다. 저 그때 채팅창에 물음표 올라오는 거 보고 제가 잘못 들어온 줄 알았어요.",
			"첫 마디만 책상에 쳐 봐요. …어? 이불에 이미 해 보셨다고요?",
		],
		"방장님, 냉각수 비율 좀": [
			"얼음물에 커피를 얼마나 넣어야 냉각수가 되나요? 레시피 공유 부탁드립니다.",
			"일단 컵에 얼음을 넣고, 물을 붓고… 잠깐만요. 저 오늘 커피 넣었나요?",
			"아까부터 그냥 물 마시고 있었네.",
		],
	}
	if GameState.won("b05"):
		posts["그 사자 잡는 법"] = [
			"사돌이가 올려 달래요. Showtime 클리어 인증합니다.",
			"잠깐, 썸네일이 왜 제 옛날 결과창이에요? 저거 400만 콤보 날아간 날이잖아요.",
			"올린 분은 {player} 님인데… 사돌아. 너 뒤에 보이거든?",
		]
	if GameState.won("b09"):
		posts["빙결 무대 분실물"] = [
			"빙결 DJ가 REMILIA라고 적힌 컵을 맡아 뒀대요. 얼어서 안 빠진대요.",
			"그래서 제가 Cold Brew 틀어 달라고 했는데. 우퍼 위에 올려놓으면 빠진다니까요?",
			"…컵째로 날아갔다고요?",
		]
	if flag("mail_reward"):
		posts["네 통 다 전했습니다"] = [
			"광산부터 성까지 편지를 돌렸더니 기념 우표를 받았어요. 마지막 한 통은 여기 보냅니다.",
			"어, 우표에 사자 아홉 마리. 맨 끝에 한 마리만 선글라스 썼네.",
			"{player} 님, 이거 방송 끝나고도 볼 수 있게 책상 앞에 붙여 둘게요.",
		]
	if GameState.won("b12"):
		posts["방장님도 곡 끝나고 치시던데"] = [
			"첫판이랑 마지막 판 영상 나란히 놓고 봤어요. 이번엔 방장님 손이 안 멈추던데요?",
			"그거 박자 놓친 거 아니고요. 곡 끝나고 키음 좀 더 친 거예요.",
			"채팅창에 레믹스라고 쓰지 마세요. …아, 제목 벌써 바뀌었네.",
		]
	var titles := posts.keys()
	titles.append("닫기")
	var pick := await ask("system", "글쓰면 방장이 읽어줌  ·  게임 속 사돌단 게시판\n방장이 읽을 글을 골라 주세요.", titles)
	if pick < 0 or pick >= posts.size():
		return
	var post: Array = posts[titles[pick]]
	await say("player", [post[0]])
	await say("remilia", post.slice(1))


func onelife_show() -> void:
	var pool := []
	for id in Battles.ALL:
		if GameState.won(id) and not Battles.ALL[id].get("forced_loss", false):
			pool.append(id)
	if pool.is_empty():
		await say("remilia", ["아직 룰렛에 넣을 곡이 없네요. 동쪽 길 수습생이랑 한 판 하고 오실래요?"])
		return
	if GameState.auto_play:
		await say("remilia", ["원라이프는 직접 칠 때만 기록을 받아요. 설정에서 AUTO를 끄고 와 주세요."])
		return
	await say("remilia", [
		"방종 전에 원라이프 갈게요. 오늘은 {player} 님이 치고 제가 룰렛 돌립니다.",
		"클리어한 곡을 한 번씩 뽑아요. 장착 옵션은 쉬고, 방어막 없이 MISS가 나거나 목표 정확도에 못 미치면 끝!",
	])
	if await ask("remilia", "총 %d곡. 중간에 다시 시작은 없어요. 돌릴까요?" % pool.size(), ["룰렛 돌리기", "다음에"]) != 0:
		return
	pool.shuffle()
	var wins := 0
	for id in pool:
		var replay := Battles.get_def(id)
		replay.erase("id")
		replay["replay_id"] = id
		replay["forced_options"] = ["onelife"]
		replay["broadcast"] = true
		replay["boss_rush_label"] = "원라이프  %d / %d" % [wins + 1, pool.size()]
		var intro := {
			"b05": "사돌아, 너 룰렛에 뭐 했지?",
			"b08": "트기장 결승을 또 하네요.",
			"b09": "잠깐만요. 냉각수 한 모금만.",
			"b12": "이거 밴 버튼 어디 갔어요?",
		}.get(id, "") as String
		await say("remilia", ["%d번째 곡, %s!  목표 %d%%. %s" % [wins + 1, replay.song, replay.clear_acc, intro]])
		var result := await _play_replay(id, replay)
		if result != "win":
			var line := "여기서 마칠게요." if result == "quit" else "히히못깨 올라오는 속도 봐. 다들 이거 미리 쳐 놨죠?"
			await say("remilia", [line, "오늘은 %d곡 통과. 마지막 곡은 %s였습니다." % [wins, replay.song]])
			return
		wins += 1
		if wins > GameState.get_var("onelife_best"):
			GameState.set_var("onelife_best", wins)
			Game.autosave()
	await say("remilia", ["ㄷㄷㄴㄲ! %d곡 다 쳤어요. 이제 진짜 방종할게요." % wins])
	await say("lion", ["그럼 마지막으로 신청곡 하나만…"])
	await say("remilia", ["방송이 종료되었습니다."])


func talk_postman() -> void:
	if flag("mail_reward"):
		if GameState.won("b12"):
			await say("postman", ["래더도 다시 열리고 편지도 다 제자리를 찾았으니, 이제 우체국도 매일 잔치 분위기라네!"])
		else:
			await say("postman", ["덕분에 편지가 다 제자리를 찾았어. 사돌 마을 우체국은 언제나 열려 있다네!"])
		return
	if not flag("mail_got"):
		var opening := "래더가 다시 열리니까 밀린 편지들이 한꺼번에 쏟아졌어!" if GameState.won("b12") else "래더가 막힌 뒤로 편지가 이렇게나 쌓였어."
		await say("postman", [
			opening,
			"자네, 래더 각지를 돌아다닌다고? 가는 길에 이 편지 네 통 좀 전해 주겠나?",
			"받는 사람은 고철 광산의 광부 동생, 구릿빛 톨게이트 직원, 얼음 동굴 은둔자, 그리고... 스칼렛 성의 서고지기 메이드.",
			"마지막 건 좀 멀지? 하하. 서두를 필요는 없어. 다 전하면 다시 들러 주게.",
		])
		set_flag("mail_got")
		unmark("postman")
		give_item("letters")
		return
	var left := MAIL.size() - mail_done()
	if left > 0:
		await say("postman", ["아직 %d통 남았네. 받는 사람 머리 위에 ★ 표시가 떠 있을 거야." % left])
		return
	await say("postman", ["전부 전했다고? 스칼렛 성까지! 대단하군.", "우표는 자네 거야. 방장한테도 한 통 써 볼 텐가? 연못 오른쪽 방송 게시판에 올리면 돼."])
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
	await say("trainee", [
		"어, 신입이세요? 저도 출근 전에 손 좀 풀고 있었어요.",
		"광산 계단 밟듯 왼쪽부터 %s 차례로 내려오는 계단 패턴이에요. '워밍업 스퍼트' 땐 RUSH도 확 차오르니까 리듬 타고 밀어붙여 보세요!" % GameState.key_text(GameState.active_4k_key_names()),
		"저한테 이기면 광산 길 열어 드릴게요.",
	])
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
	Dialogue.toast("고철 광산 개방!  연못 옆 방송 게시판에 첫 신청곡이 도착했다.", 3.5)


func talk_trainee_after() -> void:
	if GameState.won("b12"):
		await say("trainee", [
			"{player}님, 진짜 스칼렛 성까지 뚫어 버리셨잖아요!",
			"저랑 처음 새벽 연습실 쳤던 게 엊그제 같은데... 저도 이제 STEP 2 도전 중이에요. 다음엔 꼭 한 번 더 봐 주세요!",
		])
	elif GameState.won("b08"):
		await say("trainee", [
			"우와, 트기장 결승 직관했어요, {player}님!",
			"저한테 계단 패턴 배우던 신입이 Rlpha 챔피언이 되다니... 저도 손목 안 풀고는 못 배기겠네요!",
		])
	elif GameState.won("b05"):
		await say("trainee", [
			"광장에서 사돌이 형님이랑 Showtime 치는 거 구경했어요!",
			"이제 은빛 호수 쪽으로 가신다면서요? 롱노트도 잘 다루실 테니 금방 뚫으실 거예요!",
		])
	elif GameState.won("b03"):
		await say("trainee", [
			"반장님까지 꺾으셨다면서요?! 광산 애들 다 {player}님 얘기만 해요.",
			"구릿빛 고속도로는 차도 빠르고 렉카 기사도 만만치 않대요. 화이팅이에요!",
		])
	else:
		await say("trainee", [
			"아까 그 계단 리듬 아직도 기억나요! 저도 더 연습해서 반장님 따라잡을래요.",
			"동쪽 고철 광산 안쪽에 반장님이 계세요. 묵직한 동시치기 조심하세요!",
		])


func talk_elder() -> void:
	if GameState.won("b12"):
		await say("elder", [
			"허허, {player}! 스칼렛 성까지 뚫고 올 줄이야.",
			"사돌 마을이 이렇게 들뜬 건 정말 오랜만일세. 이제 래더에 다시 웃음꽃이 피겠어!",
		])
		return
	if GameState.won("b08"):
		await say("elder", ["트기장 새 챔피언이 우리 마을에 있다니, 이거 어깨가 으쓱하구먼!", "다음 목적지는 백금 설원이야. Reta부터는 순수 실력 승부라니 따뜻하게 입고 손 잘 풀고 가."])
		return
	await say("elder", ["허허, 사돌 마을에 온 걸 환영하네.", "요즘 도전자가 통 안 보여서 심심하던 참이었지."])
	if not flag("elder_gift"):
		set_flag("elder_gift")
		await say("elder", ["눈빛이 괜찮구먼. 얼마 안 되지만 챙겨 두게."])
		give_points(100)
		await say("elder", [
			"룰렛 상점에서 100 P로 옵션 하나 뽑고 가면 훨씬 수월할 거야.",
			"참, 광장 ★ 표시가 뜬 우체부 영감님 심부름이랑 메트로놈 장인·관전 고수 시험도 들러 보게. 거기서만 주는 특별 옵션이 있거든!",
		])
	elif GameState.won("b05"):
		await say("elder", ["사돌이랑 한 판 신나게 붙었다며? 이제 은빛 호수부터 본격적인 승부가 시작될 걸세.", World.objective()])
	else:
		var lines := [World.objective()]
		if not flag("mail_got") or not flag("metro_perfect") or not flag("watch_first"):
			lines.append("여유가 되면 광장 ★ 표시 NPC들(우체부·메트로놈 장인·관전 고수)도 찾아가 보게. 든든한 보상이 기다리고 있어.")
		await say("elder", lines)


func talk_kid() -> void:
	if GameState.won("b12"):
		await say("kid", [
			"{player}! 레밀리아 이겼을 때 채팅 봤어?",
			"거기서 ‘그 사자 어디 감’ 쓴 거 나야. 사돌이 아저씨가 시켰어.",
		])
	elif GameState.won("b08"):
		await say("kid", [
			"트기장 우승 봤어!! {player} 콤보 이어질 때 관중석에서 나도 소리 질렀단 말이야!",
			"이제 백금 설원 가는 거지? 거기 빙결 DJ도 꼭 이겨 줘!",
		])
	elif GameState.won("b05"):
		await say("kid", [
			"사돌이 아저씨랑 Showtime 치는 거 완전 멋있었어!",
			"조금만 더 올라가면 일요일 트기장 결승에도 나갈 수 있겠네!",
		])
	else:
		await say("kid", [
			"트기장은 일요일마다 열려! 골드 티어가 되면 결승에 나갈 수 있대.",
			"나도 크면 REMILIA처럼 4버튼 고수가 될 거야!",
		])


func talk_villager() -> void:
	if GameState.won("b12"):
		await say("villager", [
			"세상에, {player}! 래더 문이 다시 열리니까 옛날 단골들이 줄줄이 돌아오고 있어!",
			"다들 예전처럼 싸우지 않고 ‘한 판 더!’ 하면서 치는 거 보니까 속이 다 시원해.",
		])
		return
	if GameState.won("b08"):
		await say("villager", ["어, {player}! 트기장 우승 영상 벌써 다 돌았어.", "요즘 동네 애들이 죄다 {player} 흉내 내면서 4키 두드리더라."])
		return
	await say("villager", [
		"룰렛 옵션 써 봤어? 메뉴(X)에서 두 개까지 낄 수 있어.",
		"미러나 랜덤 같은 건 빡센 대신 이기면 포인트를 더 얹어 줘.",
		"상자 털거나 심부름 좀 해 주면 포인트 금방 모여.",
	])


func talk_metronome() -> void:
	if GameState.won("b12") and flag("metro_perfect"):
		await say("metronome", ["그랜드 마스터가 돼서도 박자 감각 다듬으러 왔나? 언제든 다시 재 보자고!"])
	elif flag("metro_perfect"):
		await say("metronome", ["[느긋한 판정] 옵션은 잘 쓰고 있나? 몸풀기로 박자 테스트 한 번 더 해 볼 텐가?"])
	else:
		await say("metronome", ["박자 감각 테스트 한 판 어때? 소리 없이 화면 BPM대로 17번만 눌러 봐.", "오차 2% 안이면 대성공으로 특별 옵션을 주고, 5% 안이면 성공이야."])
	if await ask("metronome", "도전하겠나?", ["도전!", "다음에"]) != 0:
		return
	var r: Dictionary = await open_screen("res://scenes/minigame/metronome.tscn")
	if r.is_empty():
		return
	if r["error"] <= 0.02 and not flag("metro_perfect"):
		set_flag("metro_perfect")
		unmark("metronome")
		await say("metronome", ["이야... 머릿속에 시계를 박아 뒀나? 이거 가져가게."])
		await _give_reward({"option": "lenient"})
	elif r["error"] <= 0.05 and GameState.get_var("metro_wins") < 5:
		GameState.add_var("metro_wins", 1)
		await say("metronome", ["박자 꽤 정확하네."])
		give_points(30)
	else:
		await say("metronome", ["흠, 조금씩 밀렸군. 언제든 다시 와."])


func talk_watcher() -> void:
	if GameState.won("b12") and flag("watch_first"):
		await say("watcher", ["이제 네가 진짜 전설의 고수네, {player}. 그래도 눈썰미 연습은 계속할 거지?"])
	elif flag("watch_first"):
		await say("watcher", ["[콤보 부스터] 옵션 덕분에 RUSH 쭉쭉 차오르지? 고수 찾기 한 판 더 할래?"])
	else:
		await say("watcher", ["판정 보는 눈 좀 테스트해 볼래?", "6명 플레이를 보고 진짜 고수 2명만 골라 봐. 첫 성공엔 특별 옵션을 줄게!"])
	if await ask("watcher", "해 볼래?", ["해 보자", "다음에"]) != 0:
		return
	var ok: bool = await open_screen("res://scenes/minigame/watch.tscn")
	if not ok:
		await say("watcher", ["아깝네! 고수는 GREAT보다 100%가 압도적으로 많아."])
	elif not flag("watch_first"):
		set_flag("watch_first")
		unmark("watcher")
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
	var found := cubs_found()
	if GameState.won("b12"):
		var lines := ["우리 진짜 끝까지 뚫었네! 크하하, 사돌단 최고!"]
		if found == CUBS.size():
			lines.append("아기 사자 아홉 마리도 전부 집에 돌아왔고, REMILIA도 웃고... 더 바랄 게 없다!")
		else:
			lines.append("참, 아직 래더 어딘가에서 길 잃은 아기 사자(%d/%d)가 남아 있어. 느긋하게 찾아 주자!" % [found, CUBS.size()])
		await Dialogue.show_lines(Cast.name_of("lion"), lines, Cast.color_of("lion"), "lion", "showtime")
		return
	if GameState.won("b11"):
		await Dialogue.show_lines(Cast.name_of("lion"), [
			"드디어 스칼렛 성 문 앞까지 왔구나, {player}!",
			"고속도로에서 맞췄던 그 블랙박스, 꼭 챙겨서 올라가. REMILIA한테 네 실력 제대로 보여 주고 와!",
		], Cast.color_of("lion"), "lion", "silence")
		return
	if GameState.won("b08"):
		var lines := [
			"일요일 트기장 챔피언 {player}! 야, 결승 무대 보면서 내 갈기가 다 쭈뼛 섰다니까!",
			World.objective(),
		]
		if found > 0 and found < CUBS.size():
			lines.append("집에 돌아온 아기 사자들도 네 응원하고 있어 (%d/%d). 우리 집 들르면 답례도 챙겨 줄 거야!" % [found, CUBS.size()])
		await Dialogue.show_lines(Cast.name_of("lion"), lines, Cast.color_of("lion"), "lion", "showtime")
		return
	if GameState.won("b05"):
		var lines := [
			"아까 Showtime 한 판 치고 나니까 속이 뻥 뚫리네! 너랑 붙어 보니까 진짜 어디까지 갈지 기대된다.",
			World.objective(),
		]
		if found > 0:
			lines.append("아기 사자 %d마리나 찾아 줘서 고마워! 집에 가 보면 애들이 반겨 줄 거야." % found)
		await Dialogue.show_lines(Cast.name_of("lion"), lines, Cast.color_of("lion"), "lion", "silence")
		return
	if GameState.won("b02"):
		var lines := [
			"광산 수습생 가볍게 넘겼네! 이제 고철 광산이랑 고속도로까지 쭉 밀어 보자.",
			World.objective(),
		]
		if found == 0:
			lines.append("돌아다니다가 길 잃은 아기 사자(총 9마리)를 보면 꼭 말 걸어 줘. 우리 집으로 돌려보내면 쏠쏠하게 챙겨 줄게!")
		await Dialogue.show_lines(Cast.name_of("lion"), lines, Cast.color_of("lion"), "lion", "silence")
		return
	await Dialogue.show_lines(Cast.name_of("lion"), [
		"첫 상대는 동쪽 길의 광산 수습생이야. 이번엔 내가 옆에서 봐 줄게.",
		"돌아다니다가 길 잃은 아기 사자(9마리)를 찾으면 우리 집으로 보내 줘!",
	], Cast.color_of("lion"), "lion", "silence")


## 전투 5: 사돌이. 렉카 기사를 이긴 뒤
func lion_battle() -> void:
	await Dialogue.show_lines(Cast.name_of("lion"), [
		"레밀리아가 나만 보면 곡부터 밴하는 거 알아?",
		"옛날에 내 곡 치다 400만 콤보를 날렸거든. 근데 그게 내 잘못이냐?",
	], Cast.color_of("lion"), "lion", "silence")
	await Dialogue.show_lines(Cast.name_of("lion"), [
		"자, 사돌단 신청곡 1위. Showtime! 스포트라이트 켜지면 PERFECT로 RUSH 올려 봐.",
	], Cast.color_of("lion"), "lion", "showtime")
	if await Dialogue.choose(Cast.name_of("lion"), "나랑 한 판!", ["좋아, 덤벼!", "준비하고 올게"], Cast.color_of("lion"), "lion", "showtime") != 0:
		await Dialogue.show_lines(Cast.name_of("lion"), ["언제든 기다릴게."], Cast.color_of("lion"), "lion", "silence")
		return
	if not await battle("b05"):
		return
	await Dialogue.show_lines(Cast.name_of("lion"), [
		"연못 옆 방송 게시판에 올려 줘. 제목은 ‘그 사자 잡는 법’. 썸네일은 내가 맡을게!",
		"게이트에 은빛 호수 열렸어. 어서 가자!",
	], Cast.color_of("lion"), "lion", "showtime")
	await return_after_win("town")
	Dialogue.toast("래더 게이트에 은빛 호수가 열렸다!")


func talk_luna() -> void:
	if not flag("luna_met"):
		set_flag("luna_met")
		await say("luna", [
			"어, 새로 온 도전자 맞지? 반가워! 난 루나야.",
			"귀가 좀 예민해서 박자 어긋나는 소리까지 다 들리거든. 이거, 첫 만남 선물!",
		])
		give_points(80)
	elif GameState.won("b12"):
		await say("luna", ["우와, 스칼렛 성 정복자 {player}! 그랜드 마스터가 돼도 내 백스테이지 스파링은 안 피할 거지?"])
	elif flag("luna_won"):
		await say("luna", ["어, {player}! 지난번에 나한테 한 판 따냈다고 방심하면 안 돼? 오늘 손 컨디션 어때?"])
	elif GameState.won("b08"):
		await say("luna", ["트기장 우승 축하해, {player}! 챔피언 손맛이 어떤지 나도 한 판 확인해 보고 싶은데?"])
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
		if not flag("luna_won"):
			set_flag("luna_won")
			unmark("luna")
			await say("luna", [
				"으악, 집중했는데 진짜 졌네! 손 빠르다, {player}!",
				"약속은 약속이니까, 첫 스파링 승리 보너스 챙겨 가! 다음엔 내가 꼭 설욕할 거야.",
			])
			give_points(100)
			Game.autosave()
		else:
			await say("luna", ["으으, 또 졌잖아! 역시 여우 귀보다 {player} 손가락이 한 박자 빠르네."])
	else:
		await say("luna", ["후훗, 여우 귀는 못 속이지! 다음엔 꼭 이겨 봐."])


func jukebox_terminal() -> void:
	var pick = await open_screen("res://scenes/jukebox/jukebox.tscn")
	if typeof(pick) != TYPE_DICTIONARY or pick.is_empty():
		return
	if pick.get("boss_rush", false):
		await _boss_rush()
		return
	var replay_def: Dictionary = pick.get("battle_def", {})
	if replay_def.is_empty():
		return
	var id: String = pick["id"]
	await _play_replay(id, replay_def)


func _play_replay(id: String, replay_def: Dictionary, summary: Dictionary = {}) -> String:
	var previous: float = GameState.records[id]
	var medal := GameState.medal(id)
	var result := await Game.start_battle(replay_def, summary)
	if GameState.records[id] > previous or GameState.medal(id) > medal:
		Game.autosave()
	return result


func _boss_rush() -> void:
	if not GameState.won("b12"):
		return
	var summary := {}
	for number in range(3, 13):
		var id := "b%02d" % number
		var replay := Battles.get_def(id)
		replay.erase("id")
		replay["replay_id"] = id
		replay["jukebox_options"] = GameState.options_equipped
		replay["boss_rush_label"] = "BOSS RUSH  %d / 10" % (number - 2)
		if not summary.is_empty():
			replay["carry_hp"] = summary.player_hp
			replay["carry_max_hp"] = summary.player_max_hp
		if await _play_replay(id, replay, summary) != "win":
			await narrate(["보스 러시 종료!  10전 중 %d승" % (number - 3)])
			return
	await narrate(["보스 러시 완주!  광산부터 왕좌까지 10연승!"])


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
		elif style == "board":
			draw_rect(Rect2(-17, -18, 34, 19), ArcadeTheme.BASE)
			draw_rect(Rect2(-17, -18, 34, 19), accent, false, 1.0)
			ArcadeTheme.draw_quill(self, Vector2(-12, -4), 1)
			for i in 3:
				draw_rect(Rect2(2, -13 + i * 4, 11 - i * 2, 2), ArcadeTheme.INK)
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
			var label_y := 17.0 if style == "board" else -52.0 + bob
			var rect := Rect2(-bw * 0.5, label_y, bw, bh)
			draw_rect(rect, Color(0.07, 0.04, 0.12, 0.92))
			draw_rect(rect, accent, false, 1.5)
			draw_string(font, Vector2(rect.position.x, rect.position.y + 15.0), label_text, HORIZONTAL_ALIGNMENT_CENTER, bw, 13, Color.WHITE)

