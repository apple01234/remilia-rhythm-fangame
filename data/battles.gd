class_name Battles
## 전투 규칙과 채보 빌더가 공유하는 곡 정보는 분리해서 관리한다.
const TRACKS = preload("res://data/story_tracks.json")

##   hp_ratio: 적 HP = 만점 피해량 x 이 값. 1보다 크면 절대 이길 수 없다
##   attack: MISS 하나당 내 HP 감소 (내 HP 100)
##   points: 이겼을 때 기본 포인트

const ALL := {
	"b01": {"enemy": "remilia", "hp_ratio": 3.0, "attack": 9, "points": 0, "forced_loss": true},
	"b02": {"enemy": "trainee", "hp_ratio": 0.4, "attack": 4, "points": 80, "gimmick": {"id": "warmup", "name": "워밍업 가속", "desc": "하이라이트 구간 배속 x1.12", "duration": 8.0, "speed_mult": 1.12, "color": "#b89cff"}},
	"b03": {"enemy": "foreman", "hp_ratio": 0.5, "attack": 5, "points": 120, "gimmick": {"id": "mine_dust", "name": "광산 먼지", "desc": "상단 페이드 인 시야 제한", "duration": 8.0, "fade_in": 0.24, "color": "#c985ff"}},
	"b04": {"enemy": "wrecker", "hp_ratio": 0.55, "attack": 5, "points": 140, "gimmick": {"id": "turbo_tow", "name": "터보 견인", "desc": "고속도로 급가속 (배속 x1.22)", "duration": 8.0, "speed_mult": 1.22, "color": "#df7aff"}},
	"b05": {"enemy": "lion", "hp_ratio": 0.55, "attack": 5, "points": 140, "gimmick": {"id": "spotlight", "name": "스포트라이트", "desc": "하이라이트 페이드 + 배속 x1.15", "duration": 8.0, "speed_mult": 1.15, "fade_in": 0.22, "color": "#ff6499"}},
	"b06": {"enemy": "fisher", "hp_ratio": 0.6, "attack": 5, "points": 160, "gimmick": {"id": "lake_mist", "name": "은빛 물안개", "desc": "짙은 호수 안개 (페이드 34%)", "duration": 9.0, "fade_in": 0.34, "color": "#64d2ff"}},
	"b07": {"enemy": "guild", "hp_ratio": 0.6, "attack": 5, "points": 180, "gimmick": {"id": "gold_rush", "name": "황금 호가", "desc": "가속 x1.16 + 정밀 판정", "duration": 8.0, "speed_mult": 1.16, "judge_scale": 0.90, "color": "#ff9a34"}},
	"b08": {"enemy": "champ", "hp_ratio": 0.62, "attack": 5, "points": 250, "gimmick": {"id": "arena_roar", "name": "챔피언의 포효", "desc": "결승전 풀 스로틀 (배속 x1.24)", "duration": 8.5, "speed_mult": 1.24, "color": "#42e5ff"}},
	"b09": {"enemy": "icedj", "hp_ratio": 0.62, "attack": 4, "points": 200, "gimmick": {"id": "frost_bite", "name": "빙결 감속", "desc": "서리 장막 + 저속 변속 (x0.86)", "duration": 8.5, "speed_mult": 0.86, "fade_in": 0.26, "color": "#33ea98"}},
	"b10": {"enemy": "magician", "hp_ratio": 0.62, "attack": 4, "points": 220, "forced_options": ["random"], "gimmick": {"id": "roulette_shift", "name": "룰렛 셔플", "desc": "클라이맥스 페이드 + 배속 x1.18", "duration": 8.0, "speed_mult": 1.18, "fade_in": 0.25, "color": "#ffee44"}},
	"b11": {"enemy": "keeper", "hp_ratio": 0.65, "attack": 4, "points": 250, "gimmick": {"id": "crimson_pressure", "name": "붉은 위압", "desc": "정밀 판정 + 붉은 페이드 30%", "duration": 9.0, "fade_in": 0.30, "judge_scale": 0.85, "color": "#ff756b"}},
	"b12": {"enemy": "remilia", "hp_ratio": 0.68, "attack": 4, "points": 500, "gimmick": {"id": "scarlet_overdrive", "name": "SCARLET OVERDRIVE", "desc": "최종 폭주 (가속 · 페이드 · 정밀 판정)", "duration": 9.5, "speed_mult": 1.22, "fade_in": 0.28, "judge_scale": 0.88, "color": "#ffd74b"}},
}


static func get_def(id: String) -> Dictionary:
	var d: Dictionary = ALL[id].duplicate(true)
	d.merge(TRACKS.data[id])
	d["id"] = id
	d["chart_path"] = "res://songs/story/%s.osz" % id
	return d
