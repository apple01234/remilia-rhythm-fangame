extends MapScript
## 프롤로그: 첫 래더 매치. REMILIA와 강제 패배 전투(b01) 뒤 사자네 집에서 깨어난다.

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
		"오늘은 {player}의 첫 래더 매치 날이다.",
		"매칭 완료. 상대는... 맨 위에서 기다리고 있다.",
	])


func meet_remilia() -> void:
	turn(field.player, Vector2i.UP)
	await say("remilia", [
		"어머, 새 얼굴이네요?",
		"레엄령이 선포된 거 몰랐어요? 지금 래더에 들어오는 도전자는 전부...",
		"교통사고예요.",
	])
	await battle("b01")
	await narrate(["...", "눈앞이 하얘졌다.", "판정선 너머로 진홍빛 노트가 끝없이 쏟아졌다."])
	await say("remilia", [
		"교통사고 처리 완료.",
		"...정말로 다시 올라올 수 있다면, 그때 또 봐요.",
	])
	await narrate(["(블랙박스에 그날의 기록이 남았다. 언젠가 다시 보게 될 것이다.)"])
	await go("lion_house", "@", Vector2i.DOWN)


func bgm() -> String:
	return "castle"
