extends RefCounted
## 방송 게시판의 신청곡. 별은 곡마다 클리어 1개, 추가 목표 1개까지 저장한다.

const STAR_POINTS := 40
const ENCORE_COUNT := 6
const SONGS := {
	"b02": {
		"sender": "kid", "options": ["lenient", "combo"], "stat": "COMBO", "goal": 50,
		"post": "방장님, 새벽에 몰래 연습하는데 자꾸 마흔아홉에서 끊겨요. 딱 한 번만 오십 뜨는 거 보여 주세요.",
		"reply": "치수1 님, 아직 안 주무시죠? 방금 그 계단부터 같이 쳐 봐요. 저도 마흔아홉에서 손에 힘 들어가거든요.",
	},
	"b03": {
		"sender": "trainee", "options": ["mirror", "tough"], "stat": "MISS", "goal": 8,
		"post": "방장님 손캠 따라 했는데 왼손이 영 이상해요. 혹시 화면에 비친 거 보고 치신 적 있어요?",
		"reply": "수습생 님, 저도 화면 돌려 봤는데… 어? 제 컵에 REMILIA가 거꾸로 써 있네. 미러 켜길 잘했다.",
	},
	"b04": {
		"sender": "driver", "options": ["fast", "lenient"], "stat": "PERFECT", "goal": 800,
		"post": "톨게이트에 서 있으면 차 지나가는 소리가 딱 이 곡 배속 올린 거랑 같아요. 방장님도 들어 보실래요?",
		"reply": "차 지나가는 데서 손이 먼저 나갔어요. 잠깐, 마지막에 삑 소리 난 건 통행료였어요?",
	},
	"b05": {
		"sender": "lion", "options": ["fade", "heal"], "stat": "COMBO", "goal": 150,
		"post": "방장아, 오늘은 내가 무대 뒤에서 나올 때까지 노트도 좀 숨겨 줘. 등장 타이밍은 내가 알아서 잡을게!",
		"reply": "사돌아, 꼬리가 먼저 나왔어. 채팅창에 다들 꼬리 보고 첫 박 맞췄대.",
	},
	"b06": {
		"sender": "fisher", "options": ["mirror", "heal"], "stat": "MISS", "goal": 10,
		"post": "물에 비친 방송을 보다가 줄을 놨습니다. 긴 거 하나만 물면 끝까지 잡고 있는 법 좀 알려 주시죠.",
		"reply": "누를 땐 잘 보셨죠? 놓을 때도 판정선 보세요. …아, 낚싯줄 얘기였어요?",
	},
	"b07": {
		"sender": "merchant", "options": ["random", "combo"], "stat": "PERFECT", "goal": 1400,
		"post": "오늘 장터에선 방장님 키캡을 낱개로 팝니다. 어느 자리에 꽂을지는 뽑기로 정해 주세요.",
		"reply": "아까 뽑은 거 제자리에 꽂아 놨는데 글 쓰니까 자꾸 오타가… 사돌아, 내 키캡 들고 어디 가.",
	},
	"b08": {
		"sender": "arena_host", "options": ["fade", "combo"], "stat": "COMBO", "goal": 300,
		"post": "트기장 중계석입니다. 관중이 콤보를 세겠다고 일어섰는데 앞줄이 화면을 반쯤 가렸습니다!",
		"reply": "뒷줄 분들 이제 보여요? 아까 백 넘어갈 때부터 세 분이 서로 다른 숫자 외치던데요.",
	},
	"b09": {
		"sender": "icedj", "options": ["fast", "heal"], "stat": "MISS", "goal": 12,
		"post": "냉각수 얼기 전에 한 곡 갑시다. 손 시릴까 봐 배속은 미리 올려 뒀어요.",
		"reply": "얼음은 다 녹았는데 빨대가 안 빠져요. 이거 제 컵 맞아요? 밑에 빙결 DJ라고 써 있는데.",
	},
	"b10": {
		"sender": "magician", "options": ["random", "fade"], "stat": "COMBO", "goal": 200,
		"post": "방장님이 고른 레인을 맞혀 보죠. 잠깐 눈을 감았다 뜨면 노트가 손안에 나타날 겁니다.",
		"reply": "네 줄 다 나오잖아요! 잠깐, 채팅창도 섞였어요? 방금 제 닉으로 히히못깨 누가 썼어요.",
	},
	"b13": {
		"sender": "noodle_master", "options": ["mirror", "lenient"], "stat": "PERFECT", "goal": 3000,
		"post": "방송 보며 뽑은 가래떡이 문밖까지 늘어졌소. 양손을 바꿔서라도 끝을 좀 잡아 주시오.",
		"reply": "잡았어요! 이제 잘라도 돼요? …아직도 첫 줄이에요?",
	},
	"b11": {
		"sender": "keeper", "options": ["mirror", "combo"], "stat": "MISS", "goal": 7,
		"post": "방장님이 탑을 내려갈 때도 계단을 두 칸씩 밟는다는 제보가 있습니다. 반대 방향으로도 해 보시죠.",
		"reply": "탑 올라갈 때보다 내려갈 때가 더 떨리네. 마지막 두 칸은 {player} 님이 잡아 줬어요.",
	},
	"b12": {
		"sender": "luna", "options": ["random", "heal"], "stat": "COMBO", "goal": 400,
		"post": "방장, 오늘은 손캠 끄지 마. 왕좌에서 마지막 노트 치고 뭘 누르는지 다들 궁금하대.",
		"reply": "마지막에 누른 거요? 클립 저장이요. {player} 님이랑 친 건 제가 갖고 싶어서요.",
	},
	"b01": {
		"sender": "remilia", "options": ["lenient"], "stat": "PERFECT", "goal": 3000,
		"post": "첫 래더 때 그 곡, 이번엔 제가 신청할게요. 체력은 안 깎이게 해 뒀어요. 마지막 마디까지 같이 쳐요.",
		"reply": "처음 만났을 때는 여기까지 못 들었죠? …어, 다 끝났는데 저 아직 건반 누르고 있네요.",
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
