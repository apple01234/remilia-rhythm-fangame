extends MapScript
## 프롤로그: 첫 래더 매치. REMILIA와 강제 패배 전투(b01) 뒤 사돌이네 집에서 깨어난다.

var remilia: Actor


func layout() -> Array:
	return [
		"XXXXXXXXXXXXXXX",
		"XttPtttttttPttX",
		"XtttttC1CtttttX",
		"XtttttCCCtttttX",
		"XttPttCCCttPttX",
		"Xttttt!!!tttttX",
		"XtttttCCCtttttX",
		"XttPttCCCttPttX",
		"XtttttCCCtttttX",
		"XtttttC@CtttttX",
		"XXXXXXXXXXXXXXX",
	]


func base_tile() -> String:
	return "C"


func title() -> String:
	return "래더 매치장"


func setup() -> void:
	remilia = person("remilia", at("1"), meet_remilia)
	for c in all_at("!"):
		trigger(c, meet_remilia)


func on_enter() -> void:
	await narrate([
		"래더 매치장.",
		"{player}, 오늘 드디어 래더에 첫 도전!",
		"상대를 찾았습니다. 위쪽 무대로 올라가세요.",
	])


func meet_remilia() -> void:
	turn(field.player, Vector2i.UP)
	await say("remilia", [
		"첫판부터 나랑 잡혔네?",
		"아직 손도 덜 풀린 것 같은데. 맛보기로 한 판만 버텨 봐.",
	])
	await battle("b01")
	await narrate(["...", "눈앞이 하얘졌다.", "판정선을 뒤덮은 붉은 노트만 어렴풋이 기억난다."])
	await say("remilia", [
		"어라, 벌써 끝났네.",
		"손 풀고 다시 올라와. 기다릴게.",
	])
	await narrate(["바닥에 떨어진 블랙박스에 녹화 표시가 깜빡인다."])
	await go("lion_house", "@", Vector2i.DOWN)


func bgm() -> String:
	return "castle"
