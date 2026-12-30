extends RefCounted
## 방송 게시판의 신청곡. 별은 곡마다 클리어 1개, 추가 목표 1개까지 저장한다.

const STAR_POINTS := 40
const ENCORE_COUNT := 6
const SONGS := {
	"b02": {
		"sender": "kid", "options": ["lenient", "combo"], "stat": "COMBO", "goal": 50,
		"post": "방장님, 저 몰래 연습 중인데요. 꼭 49콤보에서 끊겨요. 50 되면 무슨 소리 나요? 한 번만 들려주세요!",
		"reply": "치수1 님, 들렸죠? 자, 아까 그 계단부터 같이 쳐 봐요. 저도 49 뜨면 손에 힘이 들어가거든요.",
	},
	"b03": {
		"sender": "trainee", "options": ["mirror", "tough"], "stat": "MISS", "goal": 8,
		"post": "방장님, 손캠 보고 그대로 따라 했는데 왼손이 자꾸 꼬여요. 혹시 화면 좌우가 바뀐 건가요?",
		"reply": "에이, 그럴 리가… 어? 컵에 REMILIA가 거꾸로 쓰여 있네. 미러 켜길 잘했다.",
	},
	"b04": {
		"sender": "driver", "options": ["fast", "lenient"], "stat": "PERFECT", "goal": 800,
		"post": "톨게이트에서 차 두 대가 휙휙 지나가면 딱 이 소리가 나요. 배속 조금만 올려 보실래요?",
		"reply": "방금 차 지나갈 때 저도 모르게 눌렀어요. 근데 끝에 삑 소리, 저거 통행료 찍힌 거예요?",
	},
	"b05": {
		"sender": "lion", "options": ["fade", "heal"], "stat": "COMBO", "goal": 150,
		"post": "방장아, 나 무대 뒤에서 나올 때까지 노트 좀 가려 줘. 첫 박에 딱 맞춰서 등장하게.",
		"reply": "사돌아, 꼬리가 먼저 나왔어. 다들 그거 보고 첫 박 맞췄대.",
	},
	"b06": {
		"sender": "fisher", "options": ["mirror", "heal"], "stat": "MISS", "goal": 10,
		"post": "물에 비친 방송을 보다가 그만 줄을 놓쳤소. 긴 놈이 물었을 때는 언제쯤 손을 떼야 하오?",
		"reply": "누를 때처럼 뗄 때도 판정선을 보시면… 아, 낚싯줄 얘기셨어요?",
	},
	"b07": {
		"sender": "merchant", "options": ["random", "combo"], "stat": "PERFECT", "goal": 1400,
		"post": "오늘은 방장님 키캡을 낱개로 팝니다! 어느 자리에 꽂을지는 뽑기로 정하시죠.",
		"reply": "분명 제자리에 꽂았는데 왜 자꾸 오타가… 사돌아, 너 지금 내 키캡 들고 어디 가?",
	},
	"b08": {
		"sender": "arena_host", "options": ["fade", "combo"], "stat": "COMBO", "goal": 300,
		"post": "트기장 중계석입니다! 앞줄 관중 여러분, 콤보는 앉아서 세어 주십시오. 뒷줄에서 화면이 안 보인답니다!",
		"reply": "뒷줄 분들, 이제 보여요? 100 넘을 때부터 세 분이 다 다른 숫자 부르시던데.",
	},
	"b09": {
		"sender": "icedj", "options": ["fast", "heal"], "stat": "MISS", "goal": 12,
		"post": "냉각수 얼기 전에 한 곡 가죠. 손 시릴까 봐 배속 좀 올렸어요.",
		"reply": "얼음은 녹았는데 빨대가 안 빠져요. 잠깐, 이거 제 컵 맞아요? 밑에 빙결 DJ라고 쓰여 있는데?",
	},
	"b10": {
		"sender": "magician", "options": ["random", "fade"], "stat": "COMBO", "goal": 200,
		"post": "방장님, 눈을 감고 한 줄만 골라 보시죠. 자, 눈을 뜨시면 그 줄에만 노트가….",
		"reply": "네 줄에 다 나오잖아요! 잠깐, 채팅창도 섞였어요? 누가 제 닉으로 ‘히히못깨’ 썼어요?",
	},
	"b13": {
		"sender": "noodle_master", "options": ["mirror", "lenient"], "stat": "PERFECT", "goal": 3000,
		"post": "방송 보면서 떡을 뽑았더니 벌써 문밖까지 나갔소. 손 좀 바꿔 잡게 저쪽 끝을 잡아 주시오.",
		"reply": "잡았어요! 이쯤에서 자르면 돼요? …아직도 첫 줄이라고요?",
	},
	"b11": {
		"sender": "keeper", "options": ["mirror", "combo"], "stat": "MISS", "goal": 7,
		"post": "탑에서 내려가실 때도 계단을 두 칸씩 밟으시더군요. 이번에는 반대쪽 발부터 디뎌 보시겠습니까?",
		"reply": "올라갈 때보다 내려갈 때가 더 무섭네. 마지막 두 칸은 {player} 님이 잡아 주셨어요.",
	},
	"b12": {
		"sender": "luna", "options": ["random", "heal"], "stat": "COMBO", "goal": 400,
		"post": "방장, 오늘은 손캠 끄지 마. 왕좌에서 곡 끝나고 딸깍 소리가 한 번 더 났거든. 뭐 눌렀어?",
		"reply": "아, 그 소리요? 클립 저장이요. {player} 님이랑 친 건 제가 갖고 싶어서요.",
	},
	"b01": {
		"sender": "remilia", "options": ["lenient"], "stat": "PERFECT", "goal": 3000,
		"post": "첫판에 같이 친 그 곡, 이번엔 제가 신청할게요. 체력 안 깎이게 해 뒀으니까 마지막 마디까지 같이 가요.",
		"reply": "처음 만났을 땐 여기까지 못 들었죠? …어, 곡 끝났는데 저 또 치고 있었어요?",
	},
}


static func stars(id: String) -> int:
	return GameState.get_var("request_" + id)


static func cleared() -> int:
	var n := 0
	for id in SONGS:
		if id != "b01" and stars(id) > 0:
			n += 1
	return n


static func unlocked(id: String) -> bool:
	if id == "b01":
		return GameState.won("b12") and cleared() >= ENCORE_COUNT
	return GameState.won(id)


static func battle_def(id: String) -> Dictionary:
	var d := Battles.get_def(id)
	d.erase("id")
	d["request_id"] = id
	d["forced_options"] = SONGS[id].options
	if id == "b07":
		d.gimmick.erase("perfect_bonus_p")
		d.gimmick.desc = "정밀 판정 · MISS 피해 1.4배"
	if id == "b01":
		d.erase("forced_loss")
		d["attack"] = 0
		d["clear_acc"] = 50.0
	return d


static func target(id: String) -> String:
	var song: Dictionary = SONGS[id]
	return "%s %d %s" % [song.stat, song.goal, "이하" if song.stat == "MISS" else "이상"]


static func met_goal(id: String, value: int) -> bool:
	var song: Dictionary = SONGS[id]
	return value <= song.goal if song.stat == "MISS" else value >= song.goal


static func grade(id: String, result: Dictionary) -> int:
	if not result.get("won", false) or result.auto_play or result.practice:
		return 0
	var song: Dictionary = SONGS[id]
	var value: int = result.max_combo if song.stat == "COMBO" else result.counts[song.stat]
	return 2 if met_goal(id, value) else 1


static func reward(id: String, result: Dictionary) -> int:
	var earned := grade(id, result)
	var gain := maxi(0, earned - stars(id))
	if gain > 0:
		GameState.set_var("request_" + id, earned)
		GameState.points += gain * STAR_POINTS
	return gain
