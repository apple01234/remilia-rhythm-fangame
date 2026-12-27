class_name Options
## 룰렛 옵션 (장비 대신). 전투 전에 최대 2개 낀다. 위험 옵션은 승리 포인트 배율이 붙는다.

const ALL := {
	"lenient": {"name": "느긋한 판정", "desc": "판정 범위가 1.25배로 넓어진다.", "mult": 1.0},
	"tough": {"name": "강철 체력", "desc": "내 HP가 150이 되고 MISS 피해가 20% 줄어든다.", "mult": 1.0},
	"combo": {"name": "콤보 부스터", "desc": "RUSH 충전 1.35배 · 돌파 보너스 1.5배 · 50콤보 추가 타격.", "mult": 1.0},
	"heal": {"name": "회복 리듬", "desc": "PERFECT마다 최대 HP 0.5%, 50콤보마다 2% 회복.", "mult": 1.0},
	"mirror": {"name": "미러", "desc": "레인이 좌우로 뒤집힌다. (위험, 보상 x1.1)", "mult": 1.1},
	"random": {"name": "랜덤", "desc": "레인이 무작위로 섞인다. (위험, 보상 x1.2)", "mult": 1.2},
	"fade": {"name": "페이드 인", "desc": "노트가 중간부터 보이며 RUSH 충전 +15%. (위험, 보상 x1.2)", "mult": 1.2},
	"fast": {"name": "고속", "desc": "노트 속도가 1.5배. (위험, 보상 x1.1)", "mult": 1.1},
	"onelife": {"name": "원라이프", "desc": "MISS 한 번이면 패배(방어 1회는 유효). (위험, 보상 x1.5)", "mult": 1.5},
}


static func name_of(id: String) -> String:
	return ALL[id]["name"] if ALL.has(id) else id


static func is_risky(id: String) -> bool:
	return ALL.get(id, {}).get("mult", 1.0) > 1.0
