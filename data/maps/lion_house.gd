extends MapScript
## 사자네 집. 프롤로그 뒤 여기서 깨어나 사자를 만난다. 그 뒤 사자는 마을 광장에 있다.

var lion: Actor


func layout() -> Array:
	return [
		"wwwwwwwwwww",
		"wnFFFFFFFnw",
		"wF@FFFF1FFw",
		"wFFFFFFFFFw",
		"wFFnnFFFF2w",
		"wFFFF>FFFFw",
		"wwwwwDwwwww",
	]


func base_tile() -> String:
	return "F"


func title() -> String:
	return "사자네 집"


func setup() -> void:
	if not flag("met_lion"):
		lion = person("lion", at("1"), func(): pass, Vector2i.LEFT)
	sign_post(at("2"), ["벽에 사돌단 깃발이 걸려 있다.", "\"즐겁게 치고, 끝까지 올라간다\""])
	door(Vector2i(5, 6), "town", "{", Vector2i.DOWN)


func on_enter() -> void:
	if flag("met_lion"):
		return
	await wait(0.4)
	await narrate(["...", "따뜻한 이불 냄새가 난다."])
	await say("lion", [
		"오, 정신이 들었어? 래더 입구에 쓰러져 있길래 데려왔어.",
		"나는 사자. 사돌단이야. 래더를 사랑하는 사람들의 모임이지.",
		"너 REMILIA를 만났구나? 첫 판부터 교통사고라니, 운도 없지.",
		"요즘 래더는 레엄령 때문에 엉망이야. 정상의 스칼렛 성에서 REMILIA가 올라오는 사람을 전부 돌려보내거든.",
		"그런데 말이야... 아무도 이유를 몰라.",
	])
	var i := await ask("lion", "다시 올라가 볼 거지?", ["당연하지", "...조금 무서운데"])
	if i == 0:
		await say("lion", ["좋아, 그 눈빛! 사돌단이 같이 갈게."])
	else:
		await say("lion", ["무서운 게 당연해. 그래도 혼자가 아니야. 사돌단이 같이 갈게."])
	await say("lion", [
		"래더는 티어마다 지역이 있어. Beginner인 우리는 여기 사돌 마을부터야.",
		"지역의 승급전 상대를 이기면 티어가 오르고 다음 지역으로 가는 래더 게이트가 열려.",
		"먼저 마을 동쪽 길을 막고 있는 광산 수습생을 이겨 보자.",
		"아, 마을 단말기에서 싱크 보정을 먼저 해 두면 좋아. 판정이 훨씬 편해질 거야.",
		"메뉴는 X 키야. 저장도 거기서 할 수 있어.",
	])
	set_flag("met_lion")
	await say("lion", ["난 마을 광장에 먼저 가 있을게. 막히면 언제든 말 걸어!"])
	await walk(lion, "ddlld")
	remove(lion)


func bgm() -> String:
	return "town"
