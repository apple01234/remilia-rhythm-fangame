extends MapScript
## 고철 광산 3층 (선로 창고): 바위 세 개를 발판 세 개에 올리면 반장실 계단이 열린다


func layout() -> Array:
	return [
		"#######>########",
		"#######?########",
		"#::#:::}:::#:::#",
		"#:::::2:::::::2#",
		"#:##::#::#::##:#",
		"#::::::::::1:::#",
		"#::1::#:##:#:::#",
		"#5:::1:::::::2:#",
		"#3::#::{::#::4!#",
		"#######<########",
	]


func base_tile() -> String:
	return ":"


func title() -> String:
	return "고철 광산 3층"


func bgm() -> String:
	return "mine"


func setup() -> void:
	pickup(at("5"), "ore_3", {"item": "ore"})
	exit_to(at("<"), Vector2i.DOWN, "mine_2", "}")
	exit_to(at(">"), Vector2i.UP, "mine_boss", "{")
	for c in all_at("2"):
		plate(c)
	var plates := all_at("2")
	for c in (plates if flag("mine3_gate") else all_at("1")):
		boulder(c)
	gate(at("?"), "mine3_gate")
	sign_post(at("3"), [
		"바위 세 개를 노란 발판 세 개에 올리면 계단 문이 열린다.",
		"바위는 밀기만 할 수 있다. 벽 구석에 박히면 끝.",
		"막히면 아래층에 다녀오면 바위가 제자리로 돌아온다.",
	])
	mail_person("mine_brother", at("4"), [
		"형이 광산 입구에서 도시락 찾고 있지 않았어? 덜렁이라니까.",
		"바위는 먼저 오른쪽 위 발판부터 채우는 게 편해. 나머진 비밀!",
	], [
		"편지? 마을에서? ...엄마한테서다!",
		"\"밥 잘 챙겨 먹고, 반장님 말 잘 듣고, 래더는 즐겁게.\" 하하, 엄마도 참.",
		"고마워. 이거 수고비야.",
	], Vector2i.LEFT)
	cub(at("!"), "mine", ["으앙, 바위 굴러가는 소리가 무서워서 여기 숨어 있었어..."])


func on_boulder_moved() -> void:
	if flag("mine3_gate") or not boulders_on(all_at("2")):
		return
	set_flag("mine3_gate")
	_redraw_all()
	Dialogue.toast("드르륵... 계단 문이 열렸다!")
