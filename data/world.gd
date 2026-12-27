class_name World
## 래더 게이트로 갈 수 있는 지역과 지금 목표.
## 지역 입구 맵마다 레이아웃에 래더 게이트 "%"와 도착 칸 "+"를 둔다.

## [이름, 맵, 열리는 조건(이겨야 하는 전투 id, 빈 문자열이면 처음부터)]
const REGIONS := [
	["사돌 마을", "town", ""],
	["고철 광산 (Iron)", "mine_entrance", "b02"],
	["구릿빛 고속도로 (Bronze)", "highway_1", "b03"],
	["은빛 호수 (Silver)", "lake_shore", "b05"],
	["황금 시장 (Gold)", "market", "b06"],
	["백금 설원 (Platinum)", "snowfield_1", "b08"],
	["다이아 동굴 (Diamond)", "cave_1", "b09"],
	["가래떡 신전 (Reta LN)", "noodle_temple", "b09"],
	["마스터의 탑 (Master)", "tower_1", "b10"],
	["스칼렛 성 (Grand Master)", "castle_gate", "b11"],
]

## [전투 id, 목표 지역의 입구, 그 전투를 이기기 전의 목표]
const OBJECTIVES := [
	["b02", "town", "마을 동쪽 길을 막은 광산 수습생을 이기자."],
	["b03", "mine_entrance", "고철 광산 깊은 곳의 광산 반장을 이기고 Iron으로 승급하자."],
	["b04", "highway_1", "래더 게이트로 구릿빛 고속도로에 가서 렉카 기사를 이기자."],
	["b05", "town", "사돌 마을 광장에서 사돌이에게 말을 걸자."],
	["b06", "lake_shore", "은빛 호수의 낚시꾼을 이기자. 전설의 비늘을 보여 줘야 한다."],
	["b07", "market", "황금 시장에서 물건을 바꿔 가며 상인 조합장을 만나자."],
	["b08", "town", "사돌 마을 트기장 결승에 나가자."],
	["b09", "snowfield_1", "백금 설원의 빙결 DJ를 이기자."],
	["b10", "cave_1", "다이아 동굴의 룰렛 마술사를 이기자."],
	["b11", "tower_1", "마스터의 탑 꼭대기에서 탑 관리자를 이기자."],
	["b12", "castle_gate", "스칼렛 성의 REMILIA에게 가자."],
]


static func next_objective() -> Array:
	for o in OBJECTIVES:
		if not GameState.won(o[0]):
			return o
	return []


static func objective() -> String:
	var goal := next_objective()
	return "래더가 다시 열렸다. 한 판 더!" if goal.is_empty() else goal[2]


static func open_regions() -> Array:
	var list := []
	for r in REGIONS:
		if r[2] == "" or GameState.won(r[2]):
			list.append(r)
	return list
