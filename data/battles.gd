class_name Battles
## 전투 규칙과 채보 빌더가 공유하는 곡 정보는 분리해서 관리한다.
const TRACKS = preload("res://data/story_tracks.json")

##   hp_ratio: 적 HP = 만점 피해량 x 이 값. 1보다 크면 절대 이길 수 없다
##   attack: MISS 하나당 내 HP 감소 (내 HP 100)
##   points: 이겼을 때 기본 포인트

const ALL := {
	"b01": {"enemy": "remilia", "hp_ratio": 3.0, "attack": 9, "points": 0, "forced_loss": true},
	"b02": {"enemy": "trainee", "hp_ratio": 0.4, "attack": 4, "points": 80},
	"b03": {"enemy": "foreman", "hp_ratio": 0.5, "attack": 5, "points": 120},
	"b04": {"enemy": "wrecker", "hp_ratio": 0.55, "attack": 5, "points": 140},
	"b05": {"enemy": "lion", "hp_ratio": 0.55, "attack": 5, "points": 140},
	"b06": {"enemy": "fisher", "hp_ratio": 0.6, "attack": 5, "points": 160},
	"b07": {"enemy": "guild", "hp_ratio": 0.6, "attack": 5, "points": 180},
	"b08": {"enemy": "champ", "hp_ratio": 0.62, "attack": 5, "points": 250},
	"b09": {"enemy": "icedj", "hp_ratio": 0.62, "attack": 4, "points": 200},
	"b10": {"enemy": "magician", "hp_ratio": 0.62, "attack": 4, "points": 220, "forced_options": ["random"]},
	"b11": {"enemy": "keeper", "hp_ratio": 0.65, "attack": 4, "points": 250},
	"b12": {"enemy": "remilia", "hp_ratio": 0.68, "attack": 4, "points": 500},
}


static func get_def(id: String) -> Dictionary:
	var d: Dictionary = ALL[id].duplicate(true)
	d.merge(TRACKS.data[id])
	d["id"] = id
	d["chart_path"] = "res://songs/story/%s.osz" % id
	return d
