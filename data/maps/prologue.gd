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
		"래더 첫 판. 대기 시간 00:01.",
		"{player}  VS  REMILIA",
		"상대가 먼저 준비를 눌렀다. 위쪽 무대로 올라가자.",
	])


func meet_remilia() -> void:
	turn(field.player, Vector2i.UP)
	await Cutscene.play("prologue_intro")
	await battle("b01")
	await Cutscene.play("prologue_after")
	await go("lion_house", "@", Vector2i.DOWN)


func bgm() -> String:
	return "castle"
