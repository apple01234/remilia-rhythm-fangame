class_name Errands
## 지역 의뢰 (선택). 전투 없이 탐험과 퍼즐로 푼다.
## 플래그: errand_<id> = 맡음, errand_<id>_done = 끝냄

const ALL := {
	"ore": ["광맥 조각 세 개", "고철 광산 입구의 노광부"],
	"witness": ["목격자 진술", "구릿빛 고속도로 입구의 조사관"],
	"frogs": ["개구리 합창단", "은빛 호숫가의 지휘자"],
	"record": ["가짜 레코드 감별", "황금 시장의 감정사"],
	"snowman": ["눈사람 찾기", "백금 설원의 꼬마"],
	"echo": ["동굴의 메아리", "다이아 동굴 동쪽 방의 메아리 바위"],
	"exam": ["고수의 시험", "마스터의 탑 3층의 시험관"],
	"ribbon": ["메이드의 리본", "스칼렛 성 앞뜰의 메이드"],
}


static func started(id: String) -> bool:
	return GameState.flag("errand_" + id)


static func done(id: String) -> bool:
	return GameState.flag("errand_%s_done" % id)


static func done_count() -> int:
	var n := 0
	for id in ALL:
		n += 1 if done(id) else 0
	return n


## 메뉴 상태 화면에 보일 진행 중인 의뢰 이름
static func active_names() -> Array:
	var out := []
	for id in ALL:
		if started(id) and not done(id):
			out.append(ALL[id][0])
	return out
