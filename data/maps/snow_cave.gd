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
	cub(at("!"), "snow", ["한 번만 더 미끄럼 타려고 했는데… 여긴 너무 깜깜해."])


func talk_hermit() -> void:
	if flag("mail_got") and not flag("mail_hermit"):
		set_flag("mail_hermit")
		unmark("hermit")
		await say("hermit", [
			"내게 편지가? 이 글씨는… 마을에 두고 온 옛 친구일세.",
			"\"요즘 마을에 사돌단이라는 애들이 래더를 다시 즐겁게 만들고 있어. 한번 내려와.\"",
			"그래, 올겨울만 나면 한번 내려가 봐야겠네. 고맙네.",
		])
		give_points(50)
		await narrate(["편지를 전했다. (%d / %d)" % [mail_done(), MAIL.size()]])
		return
	if GameState.won("b12"):
		await say("hermit", ["래더가 다시 열렸다지? 오래 묵힌 외투를 꺼내 놨네. 마을까지 걸어 볼까 해서."])
	elif GameState.won("b09"):
		await say("hermit", ["빙결 DJ가 곡을 끝까지 틀었더군. 자네가 끝까지 받아 냈나 봐."])
	else:
		await say("hermit", [
			"혼자 산 지 십 년인데도 저 위에서 음악만 틀면 금세 알 수 있지.",
			"출구는 바로 위일세. 곧장 가면 미끄러져 지나치니 왼쪽으로 돌아가게.",
		])
