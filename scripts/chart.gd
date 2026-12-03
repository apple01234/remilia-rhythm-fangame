class_name Chart
extends RefCounted
## 채보 파일(JSON) 로더.
##
## 형식:
## {
##   "title": "곡 제목",
##   "bpm": 120,
##   "offset_ms": 0,          # 첫 박이 오디오에서 시작되는 시각. 채보 에디터의 격자 기준
##   "audio": "res://...ogg", # 비어 있으면 bpm에 맞춘 메트로놈 소리를 만들어 쓴다
##   "notes": [ {"t_ms": 2000, "lane": 0, "len_ms": 0}, ... ]
## }
## t_ms는 오디오 시작 기준 절대 시각(ms). len_ms > 0 이면 롱노트.

var title := ""
var bpm := 120.0
var offset_ms := 0.0
var audio := ""
var notes: Array[Dictionary] = []


static func load_file(path: String) -> Chart:
	var text := FileAccess.get_file_as_string(path)
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		push_error("채보를 읽을 수 없습니다: %s" % path)
		return null
	var chart := Chart.new()
	chart.title = data.get("title", "")
	chart.bpm = float(data.get("bpm", 120))
	chart.offset_ms = float(data.get("offset_ms", 0))
	chart.audio = data.get("audio", "")
	for n in data.get("notes", []):
		chart.notes.append({
			"t_ms": float(n["t_ms"]),
			"lane": int(n["lane"]),
			"len_ms": float(n.get("len_ms", 0)),
		})
	chart.notes.sort_custom(func(a, b): return a["t_ms"] < b["t_ms"])
	return chart


## 오디오 파일이 없을 때 쓰는 메트로놈. 매 박마다 딸깍, 마디 첫 박은 높은 소리.
func build_metronome(length_ms: float) -> AudioStreamWAV:
	const RATE := 44100
	var total := int(length_ms / 1000.0 * RATE)
	var data := PackedByteArray()
	data.resize(total * 2)  # 16bit 모노, 0으로 채워짐
	var beat_ms := 60000.0 / bpm
	var beat := 0
	while true:
		var start := int((offset_ms + beat * beat_ms) / 1000.0 * RATE)
		if start >= total:
			break
		var freq := 1760.0 if beat % 4 == 0 else 1100.0
		var click_len := mini(int(0.04 * RATE), total - start)
		for i in click_len:
			var env := 1.0 - float(i) / click_len
			var v := sin(TAU * freq * i / RATE) * env * 0.5
			data.encode_s16((start + i) * 2, int(v * 32767))
		beat += 1
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav
