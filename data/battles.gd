class_name Battles
## 전투 규칙과 채보 빌더가 공유하는 곡 정보는 분리해서 관리한다.
const TRACKS = preload("res://data/story_tracks.json")

##   clear_acc: 곡 종료 시 달성해야 승리하는 목표 정확도(%) — 상대 남은 HP 100%→0% 환산 기준
##   attack: MISS 하나당 내 HP 감소 (내 HP 100, 0 이하가 되면 즉시 폭사)
##   points: 이겼을 때 기본 포인트
##   gimmick: b02~b08에만 존재 (b09 Reta 이상은 기믹 없는 순수 클리어 목표)

const ALL := {
	"b01": {"enemy": "remilia", "clear_acc": 101.0, "hp_ratio": 3.0, "attack": 9, "points": 0, "forced_loss": true},
	"b02": {"enemy": "trainee", "clear_acc": 70.0, "hp_ratio": 0.4, "attack": 4, "points": 80, "gimmick": {"id": "warmup", "name": "워밍업 스퍼트", "desc": "가속 x1.10 · RUSH 충전 1.5배", "duration": 8.0, "speed_mult": 1.10, "rush_mult": 1.5, "color": "#b89cff"}},
	"b03": {"enemy": "foreman", "clear_acc": 72.0, "hp_ratio": 0.5, "attack": 5, "points": 120, "gimmick": {"id": "mine_pressure", "name": "채굴 압력", "desc": "강타 x1.5 · 노미스 방어 시 HP+8 & RUSH+25", "duration": 8.0, "attack_mult": 1.5, "zero_miss_heal": 8.0, "zero_miss_rush": 25.0, "color": "#c985ff"}},
	"b04": {"enemy": "wrecker", "clear_acc": 75.0, "hp_ratio": 0.55, "attack": 5, "points": 140, "gimmick": {"id": "turbo_overdrive", "name": "터보 오버드라이브", "desc": "고속 x1.18 · 보스 돌파력 1.5배", "duration": 8.0, "speed_mult": 1.18, "break_mult": 1.5, "color": "#df7aff"}},
	"b05": {"enemy": "lion", "clear_acc": 78.0, "hp_ratio": 0.55, "attack": 5, "points": 140, "gimmick": {"id": "showtime_encore", "name": "쇼타임 앙코르", "desc": "PERFECT RUSH 2배 · MISS 추가 -5 HP", "duration": 8.0, "perfect_rush_mult": 2.0, "miss_extra_dmg": 5.0, "stage_spotlight": true, "color": "#ff6499"}},
	"b06": {"enemy": "fisher", "clear_acc": 80.0, "hp_ratio": 0.6, "attack": 5, "points": 160, "gimmick": {"id": "big_catch", "name": "대어 입질", "desc": "정밀 판정 · PERFECT 회복 · 노미스 시 RUSH+1", "duration": 9.0, "judge_scale": 0.90, "perfect_heal": 0.8, "zero_miss_rush_up": true, "color": "#64d2ff"}},
	"b07": {"enemy": "guild", "clear_acc": 82.0, "hp_ratio": 0.6, "attack": 5, "points": 180, "gimmick": {"id": "gold_rush", "name": "황금 호가", "desc": "정밀 판정 · PERFECT마다 +1P (최대 +30P)", "duration": 8.0, "judge_scale": 0.88, "attack_mult": 1.4, "perfect_bonus_p": 1, "color": "#ff9a34"}},
	"b08": {"enemy": "champ", "clear_acc": 85.0, "hp_ratio": 0.62, "attack": 5, "points": 250, "gimmick": {"id": "arena_roar", "name": "챔피언의 포효", "desc": "가속+정밀 · RUSH x3 유지 시 방어막 획득", "duration": 8.5, "speed_mult": 1.16, "judge_scale": 0.92, "attack_mult": 1.5, "hold_rush_shield": 3, "color": "#42e5ff"}},
	"b09": {"enemy": "icedj", "clear_acc": 88.0, "hp_ratio": 0.62, "attack": 4, "points": 220},
	"b10": {"enemy": "magician", "clear_acc": 90.0, "hp_ratio": 0.62, "attack": 4, "points": 250},
	"b11": {"enemy": "keeper", "clear_acc": 92.0, "hp_ratio": 0.65, "attack": 4, "points": 280},
	"b12": {"enemy": "remilia", "clear_acc": 94.0, "hp_ratio": 0.68, "attack": 4, "points": 500},
	"b13": {"enemy": "noodle_master", "clear_acc": 88.0, "hp_ratio": 0.62, "attack": 4, "points": 260},
}


static func get_def(id: String) -> Dictionary:
	var d: Dictionary = ALL[id].duplicate(true)
	if TRACKS.data.has(id):
		d.merge(TRACKS.data[id])
	d["id"] = id
	d["chart_path"] = "res://songs/story/%s.osz" % id
	return d
