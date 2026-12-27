extends MapScript
## 얼음 동굴: 미끄러지는 얼음 미로를 지나 빙결 DJ 무대로


func layout() -> Array:
	return [
		"^^^^^^^^^>^^^^^^^^",
		"^I^I^II^I}^IIII^I^",
		"^^IIIIIIIIIIIII^I^",
		"^III^IIIIIIIII^I^^",
		"^IIIIIIII^IIIIIII^",
		"^^IIII!I^IIII^III^",
		"^IIII^IIII^IIIIII^",
		"^IIII^IIIIIIII^II^",
		"^IIIIII^IIIIIIII^^",
		"^III^IIIIIIIIIII^^",
		"^3SSSSSSS{SSSSSS4^",
		"^^^^^^^^^<^^^^^^^^",
	]


func base_tile() -> String:
	return "S"


func title() -> String:
	return "얼음 동굴"


func bgm() -> String:
	return "snow"


func setup() -> void:
	exit_to(at("<"), Vector2i.DOWN, "snowfield_2", Vector2i(13, 1))
	exit_to(at(">"), Vector2i.UP, "ice_stage", "{")
	sign_post(at("4"), [
		"\"빙결 DJ 무대 ↑\"",
		"\"얼음 위에서 멈출 곳을 먼저 읽듯, 174 BPM 고속 스트림도 시선을 먼저 보내라.\"",
		"\"Reta부터는 기믹 없는 순수 실력 승부.\"",
	])
	var hermit := person("hermit", at("3"), talk_hermit, Vector2i.RIGHT)
	if flag("mail_got") and not flag("mail_hermit"):
		hermit.data["mark"] = "★"
	cub(at("!"), "snow", ["미끄러지다 보니 여기까지 왔어... 무서웠어!"])


func talk_hermit() -> void:
	if flag("mail_got") and not flag("mail_hermit"):
		set_flag("mail_hermit")
		unmark("hermit")
		await say("hermit", [
			"나한테 편지? ...마을의 옛 친구구나.",
			"\"요즘 마을에 사돌단이라는 애들이 래더를 다시 즐겁게 만들고 있어. 한번 내려와.\"",
			"...그래, 이번 겨울이 끝나면 내려가 볼까. 고맙네.",
		])
		give_points(50)
		await narrate(["편지를 전했다. (%d / %d)" % [mail_done(), MAIL.size()]])
		return
	if GameState.won("b12"):
		await say("hermit", ["바람이 소식을 실어 왔네. 스칼렛 성 문이 다시 열렸다더군... 나도 슬슬 마을로 내려갈 채비를 해야겠어."])
	elif GameState.won("b09"):
		await say("hermit", ["빙결 DJ의 스트림을 뚫고 나왔군. 흔들리지 않는 눈과 손이야."])
	else:
		await say("hermit", [
			"얼음 동굴에 혼자 산 지 십 년... 래더 소식은 바람이 전해 주지.",
			"출구는 바로 위인데, 곧장 올라가면 절대 못 가. 왼쪽으로 돌아가 봐. 얼음길도 Reta 고속 스트림도 미리 읽는 자가 이기네.",
		])
