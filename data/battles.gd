class_name Battles
## 스토리 리듬 전투 12판. 곡은 임시(tools/gen_placeholder_songs.py)이고,
## Suno 곡으로 채보를 만들면 같은 경로의 osz로 바꾸면 된다 (osz 안의 첫 .osu를 쓴다).
##   hp_ratio: 적 HP = 만점 피해량 x 이 값. 1보다 크면 절대 이길 수 없다
##   attack: MISS 하나당 내 HP 감소 (내 HP 100)
##   points: 이겼을 때 기본 포인트

const ALL := {
	"b01": {"enemy": "remilia", "song": "Black Box (프롤로그)", "hp_ratio": 3.0, "attack": 9, "points": 0, "forced_loss": true},
	"b02": {"enemy": "trainee", "song": "출근길 피아노", "hp_ratio": 0.4, "attack": 4, "points": 80},
	"b03": {"enemy": "foreman", "song": "First Match", "hp_ratio": 0.5, "attack": 5, "points": 120},
	"b04": {"enemy": "wrecker", "song": "Black Box", "hp_ratio": 0.55, "attack": 5, "points": 140},
	"b05": {"enemy": "lion", "song": "Lion's Circus", "hp_ratio": 0.55, "attack": 5, "points": 140},
	"b06": {"enemy": "fisher", "song": "Silver Lake (가제)", "hp_ratio": 0.6, "attack": 5, "points": 160},
	"b07": {"enemy": "guild", "song": "Golden Market (가제)", "hp_ratio": 0.6, "attack": 5, "points": 180},
	"b08": {"enemy": "champ", "song": "Sunday Arena", "hp_ratio": 0.62, "attack": 5, "points": 250},
	"b09": {"enemy": "icedj", "song": "Cold Brew", "hp_ratio": 0.62, "attack": 4, "points": 200},
	"b10": {"enemy": "magician", "song": "Roulette Fever", "hp_ratio": 0.62, "attack": 4, "points": 220, "forced_options": ["random"]},
	"b11": {"enemy": "keeper", "song": "Crimson Rank", "hp_ratio": 0.65, "attack": 4, "points": 250},
	"b12": {"enemy": "remilia", "song": "레엄령 ~Scarlet Decree~", "hp_ratio": 0.68, "attack": 4, "points": 500},
}


static func get_def(id: String) -> Dictionary:
	var d: Dictionary = ALL[id].duplicate()
	d["id"] = id
	d["chart_path"] = "res://songs/story/%s.osz" % id
	return d
