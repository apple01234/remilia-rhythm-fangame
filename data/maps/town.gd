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
	cub(at("&"), "town", ["물에 사자가 또 있길래 따라갔는데… 나였어."])


func on_enter() -> void:
	if Game.debug_auto_win or Dialogue.auto_advance:
		return
	if flag("met_lion") and not flag("tutorial_offered") and not GameState.won("b02"):
		set_flag("tutorial_offered")
		var pick := await Dialogue.choose(
			Cast.name_of("lion"),
			"동쪽에 있는 수습생이랑 붙기 전에 나랑 손 좀 풀까? 4키랑 롱노트부터 해 보자.",
			["좋아, 같이 해 보자! (추천)", "마을부터 둘러볼래"],
			Cast.color_of("lion"), "lion", "silence"
		)
		if pick == 0:
			await open_screen("res://scenes/tutorial/tutorial.tscn")
		else:
			await Dialogue.show_lines(
				Cast.name_of("lion"),
				["그래, 광장 왼쪽에 튜토리얼 단말기 있거든? 거기서 다시 하면 돼. X 눌러서 메뉴로 들어가도 되고."],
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
		"글 쓰면 방장이 읽어 줌", "원라이프 챌린지", "사돌단 신청곡  %d/12" % Requests.cleared(), "마을 안내", "닫기",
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
				await say("remilia", ["여섯 곡 들었으니까 이제 제 것도 좀 받아 주세요. 맨 밑에요, Over Me."])
			if id != "b01" and Requests.cleared() == 12:
				await say("lion", ["방장아, 열두 곡 다 나갔지? 그럼 내 거 딱 한 번만 더…."])
				await say("remilia", ["사돌아, 닉네임 바꾸면 모를 줄 알았어? Showtime 열한 개 다 지웠어."])


func read_post() -> void:
	var posts := {
		"첫 래더에서 방장 만난 썰": [
			"래더 처음 돌렸는데 상대가 REMILIA였습니다. 다음 판에 덜 떨려면 뭘 해야 하나요?",
			"어, {player} 님이다! 그때 채팅창에 물음표만 뜨길래 제가 방을 잘못 들어온 줄 알았어요.",
			"시작하기 전에 책상에 첫 마디만 쳐 보세요. …네? 이불에 벌써 쳐 보셨다고요?",
		],
		"방장님, 냉각수 비율 좀": [
			"얼음물에 커피를 얼마나 넣어야 냉각수가 되나요? 레시피 공유 부탁드립니다.",
			"일단 얼음부터 채우고 물을 붓고… 잠깐만. 저 오늘 커피 넣었어요?",
			"아까부터 그냥 물 마시고 있었네.",
		],
	}
	if GameState.won("b05"):
		posts["그 사자 잡는 법"] = [
			"사돌이가 올려 달래요. Showtime 클리어 인증합니다.",
			"아니, 썸네일이 왜 제 결과창이에요? 저거 400만 콤보 날린 날이잖아요.",
			"올린 건 {player} 님인데… 사돌아, 뒤에 너 다 보여.",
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
			"어, 우표 좀 봐요. 사자가 아홉 마린데 맨 끝에 쟤만 선글라스 꼈어.",
			"{player} 님, 이거 방송 끝나고도 볼 수 있게 책상 앞에 붙여 둘게요.",
		]
	if GameState.won("b12"):
		posts["방장님도 곡 끝나고 치시던데"] = [
			"첫판이랑 마지막 판 영상 나란히 놓고 봤어요. 이번엔 방장님 손이 안 멈추던데요?",
			"아뇨, 박자 놓친 거 아니에요. 키음이 좋아서 몇 번 더 눌러 본 거예요.",
			"채팅창에 레믹스라고 쓰지 마세요. …아, 제목 벌써 바뀌었네.",
		]
	var titles := posts.keys()
	titles.append("닫기")
	var pick := await ask("system", "글 쓰면 방장이 읽어 줌  ·  사돌단 게시판\n어느 글을 읽어 볼까요?", titles)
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
		await say("remilia", ["AUTO 켜져 있네요. 원라이프 기록 남기려면 설정에서 끄고 와 주세요."])
		return
	await say("remilia", [
		"자, 방종 전에 원라이프 한 번 갈까요? {player} 님이 치세요. 룰렛은 제가 돌릴게요.",
		"깬 곡만 한 번씩 뽑을게요. 장착한 옵션은 빠져요. 방어막 없이 MISS가 나거나 목표 정확도에 못 미치면 거기서 끝!",
	])
	if await ask("remilia", "다 합쳐서 %d곡이에요. 중간에 다시 하기는 없어요. 돌립니다?" % pool.size(), ["룰렛 돌리기", "다음에"]) != 0:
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
			var line := "자, 여기까지! 아니, ‘히히못깨’가 어떻게 벌써 올라와요? 다들 미리 써 놨죠?" if result == "quit" else "히히못깨 올라오는 속도 봐. 다들 이거 미리 쳐 놨죠?"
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
			await say("postman", ["래더가 열리니 답장이 한 보따리일세. 허허, 내일은 일찍 나서야겠어."])
		else:
			await say("postman", ["자네가 돌린 편지 말일세. 벌써 답장이 오기 시작했다네."])
		return
	if not flag("mail_got"):
		var opening := "래더가 열리자마자 편지가 쏟아지는구먼." if GameState.won("b12") else "래더가 막힌 뒤로 편지가 이렇게나 밀렸다네."
		await say("postman", [
			opening,
			"자네, 이 마을 저 마을 다닌다지? 가는 길에 네 통만 부탁해도 되겠나?",
			"고철 광산의 광부 동생, 구릿빛 톨게이트 직원, 얼음 동굴 은둔자… 마지막은 스칼렛 성 서고지기 메이드일세.",
			"멀지? 일부러 갈 것 없네. 가는 길에 전해 주고, 다 돌리거든 나한테 오게.",
		])
		set_flag("mail_got")
		unmark("postman")
		give_item("letters")
		return
	var left := MAIL.size() - mail_done()
	if left > 0:
		await say("postman", ["이제 %d통 남았군. 받는 사람 머리 위에 별표가 있을 걸세." % left])
		return
	await say("postman", ["스칼렛 성까지 다 돌고 왔다고? 아이고, 다리야. 자네 대신 내가 다 아프네.", "이 우표는 자네 걸세. 방장한테도 한 통 써 보게. 연못 오른쪽 방송 게시판에 말이야."])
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
		"아, 오늘 처음 오셨어요? 저도 출근 전에 잠깐 치고 있었는데.",
		"%s 순서로 하나씩 짚어 보세요. 계단 같죠? ‘워밍업 스퍼트’ 때는 좀 빨라져도 RUSH가 금방 차요." % GameState.key_text(GameState.active_4k_key_names()),
		"저 이기시면 광산 가는 길 열어 드릴게요.",
	])
	if await ask("trainee", "가볍게 한 판 해 볼래요?", ["좋아, 하자!", "조금 이따가"]) != 0:
		return
	if not flag("tutorial_heard"):
		set_flag("tutorial_heard")
		await Dialogue.show_lines(Cast.name_of("lion"), [
			"키는 %s, 기억나지? 노트가 선에 닿으면 딱 눌러." % GameState.key_text(GameState.active_4k_key_names()),
			"곡 끝날 때 목표 정확도만큼만 나오면 네가 이겨. 얼마나 남았는지는 상대 체력 보면 돼.",
			"네 체력도 가끔 봐 둬. 그거 0 되면 노래 한창인데도 끝나 버려.",
		], Cast.color_of("lion"), "lion", "silence")
	if not await battle("b02"):
		return
	await say("trainee", ["어? 저 거기서 매번 손이 꼬이는데, 어떻게 치셨어요?", "아, 길부터 열어 드려야죠. 반장님 만나면 동시치기 조심하세요!"])
	await return_after_win("town")
	Dialogue.toast("고철 광산 개방!  연못 옆 방송 게시판에 첫 신청곡이 도착했다.", 3.5)


func talk_trainee_after() -> void:
	if GameState.won("b12"):
		await say("trainee", [
			"{player} 님, 저 기억하세요? 새벽 연습실 같이 쳤잖아요.",
			"그때 쓰시던 키로 성까지 올라가신 거예요? 저도 이제 STEP 2 연습해요. 다음에 한번 봐 주세요!",
		])
	elif GameState.won("b08"):
		await say("trainee", [
			"{player} 님, 저 결승 때 맨 앞줄에 있었어요!",
			"저희 같이 쳤던 계단 나오는데, 저도 모르게 무릎에다 치고 있더라고요.",
		])
	elif GameState.won("b05"):
		await say("trainee", [
			"광장에서 사돌이 형이랑 Showtime 치시는 거 봤어요.",
			"다음에 은빛 호수 가시거든 롱노트 좀 봐 주세요. 전 자꾸 한 박자 먼저 떼거든요.",
		])
	elif GameState.won("b03"):
		await say("trainee", [
			"{player} 님, 반장님이 먼저 얘기하시던데요? 동시치기 잘하는 신입이 왔다고요.",
			"고속도로 가실 땐 차 조심하세요. 렉카 기사님이 벌써 기다리고 계신대요.",
		])
	else:
		await say("trainee", [
			"아까 그 계단, 한 번만 더 쳐 보고 출근하려고요.",
			"반장님은 동쪽 고철 광산 맨 안쪽에 계세요. 두 개씩 같이 내려올 때 조심하시고요.",
		])


func talk_elder() -> void:
	if GameState.won("b12"):
		await say("elder", [
			"{player}, 이 밤중에 광장이 왜 이렇게 시끄러운 줄 아나?",
			"래더가 열렸다고 다들 자다 말고 뛰어나왔다네. 허허, 나도 잠은 다 잤어.",
		])
		return
	if GameState.won("b08"):
		await say("elder", ["우리 마을에서 트기장 챔피언이 나다니, 내 어깨가 다 으쓱하구먼.", "백금 설원에 갈 땐 장갑 꼭 챙기게. 손이 곱으면 키가 눌리는지도 몰라."])
		return
	if not flag("elder_gift"):
		await say("elder", ["사돌 마을엔 어쩐 일인가?", "한동안 도전자가 뜸해서 말 붙일 사람도 없었지 뭔가."])
		set_flag("elder_gift")
		await say("elder", ["빈손으로 보내긴 뭣하니 이거라도 받아 두게."])
		give_points(100)
		await say("elder", [
			"룰렛 상점에 가면 100 P로 옵션 하나를 뽑을 수 있네. 딱 한 번 돌릴 돈일세.",
			"광장에서 별표도 찾아보게. 우체부는 일손이 달린다지, 메트로놈 장인이랑 관전 고수는 솜씨 좀 보자고 난리지.",
		])
	elif GameState.won("b05"):
		await say("elder", ["사돌이랑 한 판 했다지? 광장 끝에서도 들리더구먼."])
		await narrate([World.objective()])
	else:
		var lines := ["아직 갈 길이 먼가? 여기서 잠시 쉬었다 가게."]
		if not flag("mail_got") or not flag("metro_perfect") or not flag("watch_first"):
			lines.append("광장에 별표가 보이거든 말 한번 붙여 보게. 우체부랑 메트로놈 장인, 관전 고수가 자넬 찾더군.")
		await say("elder", lines)
		await narrate([World.objective()])


func talk_kid() -> void:
	if GameState.won("b12"):
		await say("kid", [
			"{player}! 레밀리아 이겼을 때 채팅 봤어?",
			"거기서 ‘그 사자 어디 감’ 쓴 거 나야. 사돌이 아저씨가 시켰어.",
		])
	elif GameState.won("b08"):
		await say("kid", [
			"{player}, 나 결승 보다가 목이 다 쉬었어. 콤보를 처음부터 끝까지 세느라고!",
			"빙결 DJ랑도 붙을 거야? 이번엔 속으로 세야겠다.",
		])
	elif GameState.won("b05"):
		await say("kid", [
			"사돌이 아저씨랑 Showtime 쳤지? 나도 뒤에서 같이 쳤어!",
			"일요일에 트기장 나가면 나 맨 앞에 앉을 거야.",
		])
	else:
		await say("kid", [
			"일요일엔 트기장 가야 돼. 골드만 되면 결승에 나갈 수 있대!",
			"나도 레밀리아처럼 네 손가락으로 다 칠 수 있어. 봐 봐!",
		])


func talk_villager() -> void:
	if GameState.won("b12"):
		await say("villager", [
			"{player}, 어젯밤에 래더 들어가 봤어? 옛날에 보던 닉네임이 다 있더라.",
			"예전엔 한 판 지면 꼭 싸움이 났거든. 어젠 다들 한 판만 더 하자고 해서 밤샜어.",
		])
		return
	if GameState.won("b08"):
		await say("villager", ["{player}, 요새 애들이 죄다 책상을 두드려.", "뭐 하나 봤더니 네 결승 영상 틀어 놓고 따라 치더라."])
		return
	await say("villager", [
		"룰렛 옵션 써 봤어? 메뉴(X)에서 두 개까지 낄 수 있어.",
		"미러나 랜덤 같은 건 빡센 대신 이기면 포인트를 더 얹어 줘.",
		"상자 털거나 심부름 좀 해 주면 포인트 금방 모여.",
	])


func talk_metronome() -> void:
	if GameState.won("b12") and flag("metro_perfect"):
		await say("metronome", ["그랜드 마스터가 됐으니 시계 없이도 되겠군. 어디, 재 볼까?"])
	elif flag("metro_perfect"):
		await say("metronome", ["[느긋한 판정] 옵션은 잘 쓰고 있나? 몸풀기로 박자 테스트 한 번 더 해 볼 텐가?"])
	else:
		await say("metronome", ["소리는 끄고 화면에 뜬 BPM에 맞춰 17번 쳐 보게.", "오차 5% 이내면 통과, 2% 이내면 내 특별 옵션도 주지."])
	if await ask("metronome", "도전하겠나?", ["도전!", "다음에"]) != 0:
		return
	var r: Dictionary = await open_screen("res://scenes/minigame/metronome.tscn")
	if r.is_empty():
		return
	if r["error"] <= 0.02 and not flag("metro_perfect"):
		set_flag("metro_perfect")
		unmark("metronome")
		await say("metronome", ["내 메트로놈보다 자네가 낫겠어. 받아 두게."])
		await _give_reward({"option": "lenient"})
	elif r["error"] <= 0.05 and GameState.get_var("metro_wins") < 5:
		GameState.add_var("metro_wins", 1)
		await say("metronome", ["그 정도면 박자가 제법 고르군."])
		give_points(30)
	else:
		await say("metronome", ["아직 조금 어긋나는구먼. 숨 좀 돌렸다 다시 해 보게."])


func talk_watcher() -> void:
	if GameState.won("b12") and flag("watch_first"):
		await say("watcher", ["{player}, 이젠 네가 치는 걸 내가 보고 배워야겠는데? 오늘은 같이 구경할까?"])
	elif flag("watch_first"):
		await say("watcher", ["[콤보 부스터] 옵션 덕분에 RUSH 쭉쭉 차오르지? 고수 찾기 한 판 더 할래?"])
	else:
		await say("watcher", ["여섯 명 중에 고수가 딱 둘이야. 손은 안 보여 줄 거니까 판정만 보고 골라 봐.", "처음 맞히면 옵션 하나 줄게."])
	if await ask("watcher", "해 볼래?", ["해 보자", "다음에"]) != 0:
		return
	var ok: bool = await open_screen("res://scenes/minigame/watch.tscn")
	if not ok:
		await say("watcher", ["다음엔 금색을 세어 봐. 고수들은 초록색 GREAT보다 금색 PERFECT가 훨씬 자주 떠."])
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


func _lion_hint() -> String:
	if GameState.won("b10"):
		return "이제 마스터의 탑이야. 꼭대기에 가거든 관리자한테 래더 닫힌 날 얘기 좀 물어봐."
	if GameState.won("b09"):
		return "다이아 동굴 가면 룰렛 마술사한테 안부 좀 전해 줘. 그 룰렛 아직도 돌리냐고."
	if GameState.won("b08"):
		return "다음은 백금 설원이야. 빙결 DJ 만나면 컵 조심해. 걔 우퍼에다 컵을 올려놔."
	if GameState.won("b07"):
		return "참가권 챙겼지? 마을 북쪽 트기장으로 가. 나도 좋은 자리 잡아 놔야겠다."
	if GameState.won("b06"):
		return "황금 시장에선 사과부터 받아. 바로 먹지 말고, 그걸로 물건을 바꿔 가면 조합장을 만날 수 있어."
	if GameState.won("b05"):
		return "은빛 호수 낚시꾼은 전설의 비늘을 보여 줘야 붙어 줘. 일단 낚싯대부터 빌려."
	if GameState.won("b03"):
		return "래더 게이트 타고 구릿빛 고속도로로 가 봐. 렉카 기사 만나고 나면 내 차례다!"
	return "이제 광산 반장한테 가자. 고철 광산 맨 안쪽에 있어."


func talk_lion() -> void:
	if GameState.won("b04") and not GameState.won("b05"):
		await lion_battle()
		return
	var found := cubs_found()
	if GameState.won("b12"):
		var lines := ["야, 나 아직도 웃겨. 곡 끝났는데도 레밀리아가 계속 치잖아. 너 첫날에 딱 그랬거든."]
		if found == CUBS.size():
			lines.append("애들도 아홉 마리 다 왔겠다, 오늘은 다 같이 리플레이나 볼까?")
		else:
			lines.append("아직 집에 못 온 애들이 있어. 같이 좀 찾아 주라. 지금까지 찾은 건 %d/%d마리야." % [found, CUBS.size()])
		await Dialogue.show_lines(Cast.name_of("lion"), lines, Cast.color_of("lion"), "lion", "showtime")
		return
	if GameState.won("b11"):
		await Dialogue.show_lines(Cast.name_of("lion"), [
			"{player}, 이제 저 문만 열면 되네.",
			"그날 블랙박스 챙겼지? 마지막에 레밀리아가 한 말, 둘이 같이 들어 봐.",
		], Cast.color_of("lion"), "lion", "silence")
		return
	if GameState.won("b08"):
		var lines := [
			"야, {player}! 결승 때 마지막 연타 들어가는데 내 갈기가 다 쭈뼛 서더라.",
			_lion_hint(),
		]
		if found > 0 and found < CUBS.size():
			lines.append("집에 온 애들도 네 편이래. 한번 들러 봐. 너 준다고 뭘 모으더라. (%d/%d)" % [found, CUBS.size()])
		await Dialogue.show_lines(Cast.name_of("lion"), lines, Cast.color_of("lion"), "lion", "showtime")
		return
	if GameState.won("b05"):
		var lines := [
			"너랑 Showtime 끝까지 치니까 속이 다 시원하더라. 누군 맨날 시작도 전에 밴부터 하는데.",
			_lion_hint(),
		]
		if found > 0:
			lines.append("벌써 %d마리나 찾아 줬네. 고맙다. 집에 들러 봐, 애들이 널 기다려." % found)
		await Dialogue.show_lines(Cast.name_of("lion"), lines, Cast.color_of("lion"), "lion", "silence")
		return
	if GameState.won("b02"):
		var lines := [
			"수습생이 그러더라. 너 계단 꽤 잘 친다며?",
			_lion_hint(),
		]
		if found == 0:
			lines.append("우리 애들 아홉 마리 다 밖에 있어. 작은 사자 보이면 말 좀 걸어 줘. 집에 오면 나도 한턱낼게.")
		await Dialogue.show_lines(Cast.name_of("lion"), lines, Cast.color_of("lion"), "lion", "silence")
		return
	await Dialogue.show_lines(Cast.name_of("lion"), [
		"동쪽 길에 광산 수습생 보이지? 걔부터 만나 봐. 내가 옆에서 보고 있을게.",
		"참, 작은 사자 보이면 집에 좀 보내 줘. 아홉 마리나 되니까 잘 좀 봐 줘라.",
	], Cast.color_of("lion"), "lion", "silence")


## 전투 5: 사돌이. 렉카 기사를 이긴 뒤
func lion_battle() -> void:
	await Dialogue.show_lines(Cast.name_of("lion"), [
		"레밀리아가 왜 나만 보면 밴부터 누르는지 알아?",
		"옛날에 내 곡 치다가 400만 콤보 날렸거든. 아니, 그게 내 잘못이냐고.",
	], Cast.color_of("lion"), "lion", "silence")
	await Dialogue.show_lines(Cast.name_of("lion"), [
		"사돌단 신청곡 1위, Showtime! 조명 켜지면 PERFECT 노려. RUSH가 두 배로 차거든.",
	], Cast.color_of("lion"), "lion", "showtime")
	if await Dialogue.choose(Cast.name_of("lion"), "넌 밴 안 할 거지?", ["좋아, 덤벼!", "준비하고 올게"], Cast.color_of("lion"), "lion", "showtime") != 0:
		await Dialogue.show_lines(Cast.name_of("lion"), ["그래, 손 풀고 와. 선곡은 해 놨어."], Cast.color_of("lion"), "lion", "silence")
		return
	if not await battle("b05"):
		return
	await Dialogue.show_lines(Cast.name_of("lion"), [
		"연못 옆 게시판에 ‘그 사자 잡는 법’으로 올려 줘. 썸네일? 딱 좋은 게 있지!",
		"은빛 호수는 이제 게이트로 가면 돼.",
	], Cast.color_of("lion"), "lion", "showtime")
	await return_after_win("town")
	Dialogue.toast("래더 게이트에 은빛 호수가 열렸다!")


func talk_luna() -> void:
	if not flag("luna_met"):
		set_flag("luna_met")
		await say("luna", [
			"어, 낯선 발소리다. 처음 왔지? 난 루나야.",
			"귀가 좋아서 그래. 누가 박자 하나만 놓쳐도 들리거든. 자, 이건 인사 대신!",
		])
		give_points(80)
	elif GameState.won("b12"):
		await say("luna", ["{player}, 발소리 들으니까 딱 알겠더라. 그랜드 마스터님, 오늘도 한 판 어때?"])
	elif flag("luna_won"):
		await say("luna", ["{player}, 지난번 마지막 마디 기억나? 나 거기만 따로 연습했어."])
	elif GameState.won("b08"):
		await say("luna", ["{player}, 결승 잘 들었어! 그 연타, 나한테도 한번 들려줄래?"])
	else:
		await say("luna", ["마침 조용해졌네. 지금 치면 네 키 소리도 잘 들리겠다."])
	var pick := await ask("luna", "한 판 칠래, 수다나 떨래?", ["가볍게 한 판 붙기", "동네 소식 듣기", "다음에 할게"])
	if pick == 1:
		await play_dialogue("res://data/dialogues/luna_backstage.dialogue", "start")
		return
	if pick != 0:
		await say("luna", ["그래, 이따 봐. 발소리 들리면 자리 비워 둘게."])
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
				"아, 졌다! {player}, 마지막에 네 키 소리 듣다가 내 걸 놓쳤어.",
				"자, 첫 승 기념이야. 다음엔 내 쪽 볼륨 좀 올려야겠다.",
			])
			give_points(100)
			Game.autosave()
		else:
			await say("luna", ["또 졌네. 이상하다, 연습할 땐 내가 반 박자 빨랐는데."])
	else:
		await say("luna", ["들었지? 마지막에 따닥, 거기서 내가 따라잡았어!"])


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

