class_name Cast
## 등장인물: 이름과 임시 그래픽 색. 대화창 이름과 얼굴 색, 필드/전투 그림에 쓴다.
## look: body(옷), hair(머리), 그리고 선택으로 wings(박쥐 날개), lion(사자), hat(모자 색)

const PEOPLE := {
	"player": {"name": "신입", "body": Color(0.85, 0.15, 0.25), "hair": Color(0.2, 0.12, 0.1)},
	"lion": {"name": "사돌이", "body": Color(0.92, 0.7, 0.2), "hair": Color(0.7, 0.4, 0.1), "lion": true},
	"remilia": {"name": "REMILIA", "body": Color(0.75, 0.08, 0.2), "hair": Color(0.78, 0.76, 0.95), "wings": true, "hat": Color(0.95, 0.9, 0.95)},
	"system": {"name": "", "body": Color(0.3, 0.3, 0.35), "hair": Color(0.3, 0.3, 0.35)},
	# 사돌 마을
	"elder": {"name": "촌장", "body": Color(0.45, 0.35, 0.6), "hair": Color(0.9, 0.9, 0.9)},
	"trainee": {"name": "광산 수습생", "body": Color(0.8, 0.36, 0.36), "hair": Color(0.3, 0.2, 0.15), "hat": Color(0.95, 0.8, 0.2)},
	"dealer": {"name": "룰렛 상인", "body": Color(0.2, 0.55, 0.35), "hair": Color(0.1, 0.1, 0.1), "hat": Color(0.15, 0.15, 0.15)},
	"metronome": {"name": "메트로놈 장인", "body": Color(0.55, 0.4, 0.25), "hair": Color(0.5, 0.5, 0.5)},
	"watcher": {"name": "관전 고수", "body": Color(0.25, 0.3, 0.55), "hair": Color(0.15, 0.1, 0.1)},
	"villager": {"name": "주민", "body": Color(0.4, 0.6, 0.85), "hair": Color(0.35, 0.22, 0.12)},
	"kid": {"name": "치수1", "body": Color(0.95, 0.6, 0.3), "hair": Color(0.25, 0.15, 0.1)},
	"arena_host": {"name": "트기장 사회자", "body": Color(0.85, 0.75, 0.2), "hair": Color(0.2, 0.2, 0.2)},
	"luna": {"name": "루나", "body": Color(0.85, 0.22, 0.32), "hair": Color(0.92, 0.92, 0.96)},
	# 지역 보스
	"foreman": {"name": "광산 반장", "body": Color(0.32, 0.30, 0.34), "hair": Color(0.18, 0.16, 0.18), "hat": Color(0.95, 0.80, 0.22)},
	"wrecker": {"name": "렉카 기사", "body": Color(0.95, 0.55, 0.1), "hair": Color(0.1, 0.1, 0.1), "hat": Color(0.2, 0.2, 0.25)},
	"fisher": {"name": "낚시꾼", "body": Color(0.3, 0.5, 0.45), "hair": Color(0.6, 0.6, 0.6), "hat": Color(0.85, 0.8, 0.55)},
	"guild": {"name": "상인 조합장", "body": Color(0.18, 0.15, 0.20), "hair": Color(0.28, 0.20, 0.14), "hat": Color(0.82, 0.66, 0.24)},
	"champ": {"name": "트기장 챔피언", "body": Color(0.22, 0.36, 0.68), "hair": Color(0.90, 0.92, 0.97)},
	"icedj": {"name": "빙결 DJ", "body": Color(0.20, 0.42, 0.68), "hair": Color(0.32, 0.86, 0.98)},
	"magician": {"name": "룰렛 마술사", "body": Color(0.30, 0.16, 0.48), "hair": Color(0.16, 0.10, 0.22), "hat": Color(0.16, 0.10, 0.24)},
	"keeper": {"name": "탑 관리자", "body": Color(0.28, 0.24, 0.30), "hair": Color(0.76, 0.18, 0.26)},
	"noodle_master": {"name": "가래떡 장인", "body": Color(0.96, 0.90, 0.72), "hair": Color(0.92, 0.92, 0.96), "hat": Color(0.95, 0.78, 0.32)},
	# 지역 주민
	"miner": {"name": "광부", "body": Color(0.5, 0.42, 0.32), "hair": Color(0.15, 0.1, 0.08), "hat": Color(0.95, 0.8, 0.2)},
	"driver": {"name": "운전자", "body": Color(0.3, 0.35, 0.45), "hair": Color(0.2, 0.15, 0.1)},
	"ranger": {"name": "호수 관리인", "body": Color(0.35, 0.55, 0.3), "hair": Color(0.4, 0.3, 0.2), "hat": Color(0.35, 0.55, 0.3)},
	"merchant": {"name": "상인", "body": Color(0.7, 0.35, 0.2), "hair": Color(0.3, 0.2, 0.1)},
	"snow": {"name": "설원 주민", "body": Color(0.85, 0.3, 0.3), "hair": Color(0.25, 0.2, 0.2), "hat": Color(0.9, 0.9, 0.95)},
	"spelunker": {"name": "탐험가", "body": Color(0.45, 0.4, 0.3), "hair": Color(0.6, 0.35, 0.15), "hat": Color(0.6, 0.5, 0.3)},
	"challenger": {"name": "도전자", "body": Color(0.22, 0.24, 0.30), "hair": Color(0.12, 0.12, 0.16)},
	# 추가 지역 주민
	"cub": {"name": "아기 사자", "body": Color(1.0, 0.82, 0.4), "hair": Color(0.85, 0.55, 0.2), "lion": true},
	"postman": {"name": "우체부", "body": Color(0.2, 0.45, 0.3), "hair": Color(0.25, 0.15, 0.1), "hat": Color(0.2, 0.45, 0.3)},
	"mine_brother": {"name": "광부 동생", "body": Color(0.55, 0.45, 0.3), "hair": Color(0.3, 0.2, 0.1), "hat": Color(0.95, 0.8, 0.2)},
	"rest_clerk": {"name": "톨게이트 직원", "body": Color(0.2, 0.3, 0.6), "hair": Color(0.15, 0.1, 0.1), "hat": Color(0.2, 0.3, 0.6)},
	"reed_kid": {"name": "갈대숲 아이", "body": Color(0.4, 0.75, 0.55), "hair": Color(0.35, 0.25, 0.15)},
	"keeper_w": {"name": "창고지기", "body": Color(0.5, 0.35, 0.2), "hair": Color(0.6, 0.6, 0.6)},
	"hermit": {"name": "얼음 동굴 은둔자", "body": Color(0.6, 0.7, 0.8), "hair": Color(0.95, 0.95, 0.95)},
	"miner_ghost": {"name": "수정 광부", "body": Color(0.5, 0.6, 0.9), "hair": Color(0.3, 0.3, 0.5), "hat": Color(0.7, 0.8, 1.0)},
	"combo_sage": {"name": "콤보 현자", "body": Color(0.9, 0.9, 0.95), "hair": Color(0.7, 0.7, 0.75)},
	"librarian": {"name": "서고지기 메이드", "body": Color(0.22, 0.18, 0.28), "hair": Color(0.64, 0.58, 0.70), "hat": Color(0.98, 0.98, 1.0)},
	"maid": {"name": "성의 메이드", "body": Color(0.15, 0.15, 0.2), "hair": Color(0.85, 0.85, 0.9), "hat": Color(0.98, 0.98, 1.0)},
}


static func get_person(id: String) -> Dictionary:
	return PEOPLE.get(id, PEOPLE["villager"])


static func name_of(id: String) -> String:
	if id == "player":
		return GameState.player_name()
	return get_person(id)["name"]


static func color_of(id: String) -> Color:
	return get_person(id)["body"]


## 도트 폴백 그래픽: 2등신 픽셀 캐릭터 (스프라이트가 없는 임시 NPC용).
static func draw_person(ci: CanvasItem, look: Dictionary, facing: Vector2i, scale := 1.0, bob := 0.0, origin := Vector2.ZERO) -> void:
	var s := scale
	var o := origin + Vector2(0, -roundf(bob))
	var body: Color = look.get("body", Color.GRAY)
	var hair: Color = look.get("hair", Color.BLACK)
	var outline := Color(0.09, 0.06, 0.12)
	ci.draw_set_transform(o, 0.0, Vector2(s, s))
	ci.draw_rect(Rect2(-12, 16, 24, 6), Color(0, 0, 0, 0.28))
	if look.get("wings", false):
		for side in [-1, 1]:
			ci.draw_rect(Rect2(side * 12 - (6 if side < 0 else 0), -10, 14, 14), Color(0.22, 0.06, 0.14))
	# 몸통 + 외곽선 (도트 블록)
	ci.draw_rect(Rect2(-14, -8, 28, 26), outline)
	ci.draw_rect(Rect2(-12, -6, 24, 22), body)
	ci.draw_rect(Rect2(-12, 12, 24, 4), body.darkened(0.3))
	# 머리 + 외곽선
	var head_col := body.lightened(0.2) if look.get("lion", false) else Color(1, 0.86, 0.74)
	if look.get("lion", false):
		ci.draw_rect(Rect2(-18, -32, 36, 28), outline)
		ci.draw_rect(Rect2(-16, -30, 32, 24), hair)
	ci.draw_rect(Rect2(-14, -30, 28, 24), outline)
	ci.draw_rect(Rect2(-12, -28, 24, 20), head_col)
	if not look.get("lion", false):
		ci.draw_rect(Rect2(-13, -30, 26, 8), hair)
		if facing == Vector2i.UP:
			ci.draw_rect(Rect2(-13, -24, 26, 16), hair)
		else:
			ci.draw_rect(Rect2(-14, -24, 4, 12), hair)
			ci.draw_rect(Rect2(10, -24, 4, 12), hair)
	if look.has("hat"):
		ci.draw_rect(Rect2(-16, -34, 32, 6), look["hat"])
		ci.draw_rect(Rect2(-10, -40, 20, 6), look["hat"])
	if facing != Vector2i.UP:
		var eye := Vector2(facing.x * 4, 0)
		var eye_color := Color(0.75, 0.05, 0.15) if look.get("wings", false) else Color(0.1, 0.08, 0.1)
		if facing.x == 0:
			ci.draw_rect(Rect2(Vector2(-6, -18) + eye, Vector2(4, 4)), eye_color)
			ci.draw_rect(Rect2(Vector2(2, -18) + eye, Vector2(4, 4)), eye_color)
		else:
			ci.draw_rect(Rect2(Vector2(-2 + facing.x * 5, -18), Vector2(4, 4)), eye_color)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
