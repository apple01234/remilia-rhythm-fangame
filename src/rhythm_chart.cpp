#include "rhythm_chart.h"

#include <godot_cpp/classes/dir_access.hpp>
#include <godot_cpp/classes/file_access.hpp>
#include <godot_cpp/classes/zip_reader.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

#include <algorithm>
#include <cctype>
#include <cmath>
#include <cstdlib>
#include <map>
#include <random>

using namespace godot;

namespace {

std::string to_std(const String &s) {
	CharString cs = s.utf8();
	return std::string(cs.get_data(), cs.length());
}

std::string lower(std::string s) {
	std::transform(s.begin(), s.end(), s.begin(), [](unsigned char c) { return (char)std::tolower(c); });
	return s;
}

std::string trim(const std::string &s) {
	size_t a = 0;
	size_t b = s.size();
	while (a < b && std::isspace((unsigned char)s[a])) {
		a++;
	}
	while (b > a && std::isspace((unsigned char)s[b - 1])) {
		b--;
	}
	return s.substr(a, b - a);
}

bool valid_utf8(const std::string &s) {
	size_t i = 0;
	while (i < s.size()) {
		unsigned char c = (unsigned char)s[i];
		int extra = c < 0x80 ? 0 : (c >> 5) == 0x6 ? 1 : (c >> 4) == 0xE ? 2 : (c >> 3) == 0x1E ? 3 : -1;
		if (extra < 0 || i + extra >= s.size()) {
			return false;
		}
		for (int k = 1; k <= extra; k++) {
			if (((unsigned char)s[i + k] >> 6) != 0x2) {
				return false;
			}
		}
		i += extra + 1;
	}
	return true;
}

// BMS는 Shift-JIS/EUC-KR인 경우가 많다. UTF-8이 아니면 ASCII 외 문자를 ?로 바꾼다.
String to_gd(const std::string &s) {
	if (valid_utf8(s)) {
		return String::utf8(s.c_str(), (int64_t)s.size());
	}
	std::string out;
	for (unsigned char c : s) {
		out += c < 0x80 ? (char)c : '?';
	}
	return String(out.c_str());
}

std::vector<std::string> split_lines(const std::string &text) {
	std::vector<std::string> lines;
	size_t start = 0;
	size_t i = 0;
	// UTF-8 BOM 제거
	if (text.size() >= 3 && (unsigned char)text[0] == 0xEF && (unsigned char)text[1] == 0xBB && (unsigned char)text[2] == 0xBF) {
		start = i = 3;
	}
	for (; i < text.size(); i++) {
		if (text[i] == '\n') {
			lines.push_back(trim(text.substr(start, i - start)));
			start = i + 1;
		}
	}
	lines.push_back(trim(text.substr(start)));
	return lines;
}

std::vector<std::string> split(const std::string &s, char sep) {
	std::vector<std::string> parts;
	size_t start = 0;
	for (size_t i = 0; i <= s.size(); i++) {
		if (i == s.size() || s[i] == sep) {
			parts.push_back(s.substr(start, i - start));
			start = i + 1;
		}
	}
	return parts;
}

double to_double(const std::string &s, double def = 0.0) {
	const char *begin = s.c_str();
	char *end = nullptr;
	double v = std::strtod(begin, &end);
	return end == begin ? def : v;
}

int base_n(char c, int base) {
	int v = -1;
	if (c >= '0' && c <= '9') {
		v = c - '0';
	} else if (c >= 'a' && c <= 'z') {
		v = c - 'a' + 10;
	} else if (c >= 'A' && c <= 'Z') {
		v = c - 'A' + 10;
	}
	return v < base ? v : -1;
}

// 두 글자 id (36진수 또는 16진수). 잘못되면 -1
int pair_id(const std::string &s, size_t i, int base) {
	if (i + 1 >= s.size()) {
		return -1;
	}
	int a = base_n(s[i], base);
	int b = base_n(s[i + 1], base);
	return (a < 0 || b < 0) ? -1 : a * base + b;
}

std::string read_file_std(const String &path) {
	PackedByteArray bytes = FileAccess::get_file_as_bytes(path);
	return std::string((const char *)bytes.ptr(), bytes.size());
}

// 없는 항목을 read_file 하면 엔진이 오류를 찍으므로, 먼저 대소문자 무시로 찾아서 읽는다.
PackedByteArray read_zip_entry(const Ref<ZIPReader> &zip, const String &name) {
	PackedStringArray files = zip->get_files();
	String wanted = name.replace("\\", "/").to_lower();
	for (int64_t i = 0; i < files.size(); i++) {
		if (files[i].replace("\\", "/").to_lower() == wanted) {
			return zip->read_file(files[i], true);
		}
	}
	return PackedByteArray();
}

} // namespace

void RhythmChart::_bind_methods() {
	ClassDB::bind_static_method("RhythmChart", D_METHOD("load", "path", "entry"), &RhythmChart::load, DEFVAL(""));
	ClassDB::bind_static_method("RhythmChart", D_METHOD("list_osz_charts", "path"), &RhythmChart::list_osz_charts);
	ClassDB::bind_method(D_METHOD("get_title"), &RhythmChart::get_title);
	ClassDB::bind_method(D_METHOD("get_artist"), &RhythmChart::get_artist);
	ClassDB::bind_method(D_METHOD("get_version"), &RhythmChart::get_version);
	ClassDB::bind_method(D_METHOD("get_format"), &RhythmChart::get_format);
	ClassDB::bind_method(D_METHOD("get_error"), &RhythmChart::get_error);
	ClassDB::bind_method(D_METHOD("get_key_count"), &RhythmChart::get_key_count);
	ClassDB::bind_method(D_METHOD("get_has_scratch"), &RhythmChart::get_has_scratch);
	ClassDB::bind_method(D_METHOD("get_bpm"), &RhythmChart::get_bpm);
	ClassDB::bind_method(D_METHOD("get_note_count"), &RhythmChart::get_note_count);
	ClassDB::bind_method(D_METHOD("get_long_note_count"), &RhythmChart::get_long_note_count);
	ClassDB::bind_method(D_METHOD("get_last_note_ms"), &RhythmChart::get_last_note_ms);
	ClassDB::bind_method(D_METHOD("get_sound_count"), &RhythmChart::get_sound_count);
	ClassDB::bind_method(D_METHOD("get_missing_sound_count"), &RhythmChart::get_missing_sound_count);
	ClassDB::bind_method(D_METHOD("get_note_list"), &RhythmChart::get_note_list);
}

bool RhythmChart::fail(const String &p_message) {
	error = p_message;
	return false;
}

Ref<RhythmChart> RhythmChart::load(const String &p_path, const String &p_entry) {
	Ref<RhythmChart> chart;
	chart.instantiate();
	String ext = p_path.get_extension().to_lower();

	if (ext == "osz") {
		chart->osz_path = p_path;
		Ref<ZIPReader> zip;
		zip.instantiate();
		if (zip->open(p_path) != OK) {
			chart->fail(String::utf8("osz 파일을 열 수 없습니다: ") + p_path);
			return chart;
		}
		String entry = p_entry;
		if (entry.is_empty()) {
			PackedStringArray files = zip->get_files();
			for (int64_t i = 0; i < files.size(); i++) {
				if (files[i].get_extension().to_lower() == "osu") {
					entry = files[i];
					break;
				}
			}
			if (entry.is_empty()) {
				zip->close();
				chart->fail(String::utf8("osz 안에 채보가 없습니다: ") + p_path);
				return chart;
			}
		}
		PackedByteArray bytes = read_zip_entry(zip, entry);
		zip->close();
		if (bytes.is_empty()) {
			chart->fail(String::utf8("osz 안에 채보가 없습니다: ") + entry);
			return chart;
		}
		chart->format = "osu";
		chart->parse_osu(std::string((const char *)bytes.ptr(), bytes.size()));
		return chart;
	}

	if (!FileAccess::file_exists(p_path)) {
		chart->fail(String::utf8("파일이 없습니다: ") + p_path);
		return chart;
	}
	chart->base_dir = p_path.get_base_dir();
	std::string text = read_file_std(p_path);
	if (ext == "osu") {
		chart->format = "osu";
		chart->parse_osu(text);
	} else if (ext == "bms" || ext == "bme" || ext == "bml" || ext == "pms") {
		chart->format = "bms";
		chart->parse_bms(text, ext == "pms", p_path.get_file());
	} else {
		chart->fail(String::utf8("지원하지 않는 채보 형식입니다: ") + ext);
	}
	return chart;
}

PackedStringArray RhythmChart::list_osz_charts(const String &p_path) {
	PackedStringArray result;
	Ref<ZIPReader> zip;
	zip.instantiate();
	if (zip->open(p_path) != OK) {
		return result;
	}
	PackedStringArray files = zip->get_files();
	for (int64_t i = 0; i < files.size(); i++) {
		if (files[i].get_extension().to_lower() == "osu") {
			result.push_back(files[i]);
		}
	}
	zip->close();
	return result;
}

int RhythmChart::get_long_note_count() const {
	int n = 0;
	for (const ChartNote &note : notes) {
		n += note.end_ms > note.time_ms ? 1 : 0;
	}
	return n;
}

double RhythmChart::get_last_note_ms() const {
	double last = 0.0;
	for (const ChartNote &note : notes) {
		last = std::max(last, std::max(note.time_ms, note.end_ms));
	}
	return last;
}

Array RhythmChart::get_note_list() const {
	Array list;
	for (const ChartNote &note : notes) {
		Dictionary d;
		d["time_ms"] = note.time_ms;
		d["end_ms"] = note.end_ms;
		d["lane"] = note.lane;
		list.push_back(d);
	}
	return list;
}

int RhythmChart::get_missing_sound_count() const {
	int missing = 0;
	for (const String &name : sound_files) {
		if (osz_path.is_empty() && find_asset_path(name).is_empty()) {
			missing++;
		}
	}
	return missing;
}

// ---------------------------------------------------------------- 파일 찾기

void RhythmChart::index_dir() const {
	if (dir_indexed) {
		return;
	}
	dir_indexed = true;
	std::vector<std::pair<String, String>> stack = { { base_dir, "" } }; // (절대 경로, 상대 경로)
	while (!stack.empty()) {
		auto [dir, rel] = stack.back();
		stack.pop_back();
		PackedStringArray files = DirAccess::get_files_at(dir);
		for (int64_t i = 0; i < files.size(); i++) {
			dir_index[lower(to_std(rel + files[i]))] = dir.path_join(files[i]);
		}
		if (rel.count("/") < 2) {
			PackedStringArray dirs = DirAccess::get_directories_at(dir);
			for (int64_t i = 0; i < dirs.size(); i++) {
				stack.push_back({ dir.path_join(dirs[i]), rel + dirs[i] + "/" });
			}
		}
	}
}

String RhythmChart::find_asset_path(const String &p_name) const {
	String name = p_name.replace("\\", "/");
	String direct = base_dir.path_join(name);
	if (FileAccess::file_exists(direct)) {
		return direct;
	}
	index_dir();
	std::string key = lower(to_std(name));
	auto it = dir_index.find(key);
	if (it != dir_index.end()) {
		return it->second;
	}
	// BMS는 .wav로 적어 놓고 실제 파일은 .ogg인 경우가 많다
	std::string stem = key.substr(0, key.find_last_of('.') == std::string::npos ? key.size() : key.find_last_of('.'));
	for (const char *alt : { ".ogg", ".wav", ".mp3" }) {
		it = dir_index.find(stem + alt);
		if (it != dir_index.end()) {
			return it->second;
		}
	}
	return String();
}

PackedByteArray RhythmChart::read_asset(const String &p_name) const {
	if (!osz_path.is_empty()) {
		Ref<ZIPReader> zip;
		zip.instantiate();
		if (zip->open(osz_path) != OK) {
			return PackedByteArray();
		}
		PackedByteArray bytes = read_zip_entry(zip, p_name);
		zip->close();
		return bytes;
	}
	String path = find_asset_path(p_name);
	return path.is_empty() ? PackedByteArray() : FileAccess::get_file_as_bytes(path);
}

// ---------------------------------------------------------------- osu!mania

bool RhythmChart::parse_osu(const std::string &p_text) {
	std::string section;
	std::string audio_file;
	std::string title_ascii;
	std::string artist_ascii;
	std::string title_unicode;
	std::string artist_unicode;
	int mode = 0;
	double circle_size = 0.0;
	std::vector<std::vector<std::string>> objects;

	for (const std::string &line : split_lines(p_text)) {
		if (line.empty() || line.rfind("//", 0) == 0) {
			continue;
		}
		if (line.front() == '[' && line.back() == ']') {
			section = line.substr(1, line.size() - 2);
			continue;
		}
		if (section == "HitObjects") {
			objects.push_back(split(line, ','));
			continue;
		}
		if (section == "TimingPoints") {
			std::vector<std::string> p = split(line, ',');
			bool uninherited = p.size() < 7 || trim(p[6]) == "1";
			double beat_len = p.size() > 1 ? to_double(p[1]) : 0.0;
			if (bpm == 0.0 && uninherited && beat_len > 0.0) {
				bpm = 60000.0 / beat_len;
			}
			continue;
		}
		size_t colon = line.find(':');
		if (colon == std::string::npos) {
			continue;
		}
		std::string key = trim(line.substr(0, colon));
		std::string value = trim(line.substr(colon + 1));
		if (key == "AudioFilename") {
			audio_file = value;
		} else if (key == "Mode") {
			mode = (int)to_double(value);
		} else if (key == "CircleSize") {
			circle_size = to_double(value);
		} else if (key == "Title") {
			title_ascii = value;
		} else if (key == "TitleUnicode") {
			title_unicode = value;
		} else if (key == "Artist") {
			artist_ascii = value;
		} else if (key == "ArtistUnicode") {
			artist_unicode = value;
		} else if (key == "Version") {
			version = to_gd(value);
		}
	}

	title = to_gd(title_unicode.empty() ? title_ascii : title_unicode);
	artist = to_gd(artist_unicode.empty() ? artist_ascii : artist_unicode);
	if (mode != 3) {
		return fail(String::utf8("osu!mania 채보만 지원합니다 (이 채보의 모드: ") + String::num_int64(mode) + ")");
	}
	key_count = (int)std::lround(circle_size);
	if (key_count < 1 || key_count > 10) {
		return fail(String::utf8("지원하지 않는 키 수입니다: ") + String::num_int64(key_count));
	}
	if (audio_file.empty()) {
		return fail(String::utf8("AudioFilename이 없습니다"));
	}
	sound_files.push_back(to_gd(audio_file));
	bgm.push_back({ 0.0, 0 });

	for (const std::vector<std::string> &p : objects) {
		if (p.size() < 4) {
			continue;
		}
		ChartNote note;
		double x = to_double(p[0]);
		note.lane = std::clamp((int)std::floor(x * key_count / 512.0), 0, key_count - 1);
		note.time_ms = to_double(p[2]);
		note.end_ms = note.time_ms;
		int type = (int)to_double(p[3]);
		if ((type & 128) && p.size() > 5) {
			note.end_ms = std::max(note.time_ms, to_double(split(p[5], ':')[0], note.time_ms));
		}
		notes.push_back(note);
	}
	std::stable_sort(notes.begin(), notes.end(), [](const ChartNote &a, const ChartNote &b) { return a.time_ms < b.time_ms; });
	if (notes.empty()) {
		return fail(String::utf8("노트가 없습니다"));
	}
	return true;
}

// ---------------------------------------------------------------- BMS

bool RhythmChart::parse_bms(const std::string &p_text, bool p_pms, const String &p_file_name) {
	struct RawEvent {
		int measure;
		int channel;
		double frac;
		int value;
	};
	std::vector<RawEvent> raw;
	std::map<int, double> measure_len;
	std::unordered_map<int, std::string> wav_def;
	std::unordered_map<int, double> bpm_def;
	std::unordered_map<int, double> stop_def;
	std::string title_s;
	std::string subtitle_s;
	std::string artist_s;
	std::string level_s;
	double base_bpm = 130.0;
	int lnobj = -1;

	// #RANDOM / #IF 처리
	std::mt19937 rng(std::random_device{}());
	std::vector<int> random_values;
	struct IfState {
		bool active;
		bool taken;
	};
	std::vector<IfState> if_stack;
	auto skipping = [&]() {
		for (const IfState &s : if_stack) {
			if (!s.active) {
				return true;
			}
		}
		return false;
	};

	for (const std::string &line : split_lines(p_text)) {
		if (line.size() < 2 || line[0] != '#') {
			continue;
		}
		std::string upper = line;
		std::transform(upper.begin(), upper.end(), upper.begin(), [](unsigned char c) { return (char)std::toupper(c); });
		auto arg = [&](size_t n) { return trim(line.substr(std::min(n, line.size()))); };

		if (upper.rfind("#RANDOM", 0) == 0 || upper.rfind("#SETRANDOM", 0) == 0) {
			bool set = upper[1] == 'S';
			int n = std::max(1, (int)to_double(arg(set ? 10 : 7), 1));
			random_values.push_back(set ? n : std::uniform_int_distribution<int>(1, n)(rng));
			continue;
		}
		if (upper.rfind("#ENDRANDOM", 0) == 0) {
			if (!random_values.empty()) {
				random_values.pop_back();
			}
			continue;
		}
		if (upper.rfind("#IF", 0) == 0) {
			int cur = random_values.empty() ? 0 : random_values.back();
			bool hit = (int)to_double(arg(3), -1) == cur;
			if_stack.push_back({ hit, hit });
			continue;
		}
		if (upper.rfind("#ELSEIF", 0) == 0) {
			if (!if_stack.empty()) {
				int cur = random_values.empty() ? 0 : random_values.back();
				bool hit = !if_stack.back().taken && (int)to_double(arg(7), -1) == cur;
				if_stack.back().active = hit;
				if_stack.back().taken |= hit;
			}
			continue;
		}
		if (upper.rfind("#ELSE", 0) == 0) {
			if (!if_stack.empty()) {
				if_stack.back().active = !if_stack.back().taken;
				if_stack.back().taken = true;
			}
			continue;
		}
		if (upper.rfind("#ENDIF", 0) == 0) {
			if (!if_stack.empty()) {
				if_stack.pop_back();
			}
			continue;
		}
		if (skipping()) {
			continue;
		}

		// 채널 줄: #mmmcc:data
		if (line.size() > 7 && std::isdigit((unsigned char)line[1]) && std::isdigit((unsigned char)line[2]) &&
				std::isdigit((unsigned char)line[3]) && line[6] == ':') {
			int measure = (int)to_double(line.substr(1, 3));
			int channel = pair_id(upper, 4, 36);
			std::string data = trim(line.substr(7));
			if (channel == 2) { // 마디 길이
				measure_len[measure] = to_double(data, 1.0);
				continue;
			}
			size_t pairs = data.size() / 2;
			for (size_t k = 0; k < pairs; k++) {
				int value = pair_id(data, k * 2, channel == 3 ? 16 : 36);
				if (value > 0) {
					raw.push_back({ measure, channel, (double)k / pairs, value });
				}
			}
			continue;
		}

		if (upper.rfind("#WAV", 0) == 0 && line.size() > 6) {
			wav_def[pair_id(upper, 4, 36)] = arg(6);
		} else if (upper.rfind("#BPM", 0) == 0) {
			if (line.size() > 4 && std::isspace((unsigned char)line[4])) {
				base_bpm = to_double(arg(4), base_bpm);
			} else if (line.size() > 6) {
				bpm_def[pair_id(upper, 4, 36)] = to_double(arg(6));
			}
		} else if (upper.rfind("#STOP", 0) == 0 && line.size() > 7) {
			stop_def[pair_id(upper, 5, 36)] = to_double(arg(7));
		} else if (upper.rfind("#LNOBJ", 0) == 0) {
			lnobj = pair_id(arg(6), 0, 36);
		} else if (upper.rfind("#SUBTITLE", 0) == 0) {
			subtitle_s = arg(9);
		} else if (upper.rfind("#TITLE", 0) == 0) {
			title_s = arg(6);
		} else if (upper.rfind("#ARTIST", 0) == 0) {
			artist_s = arg(7);
		} else if (upper.rfind("#PLAYLEVEL", 0) == 0) {
			level_s = arg(10);
		}
	}

	// 마디 위치 -> 박자 -> ms
	int max_measure = 0;
	for (const RawEvent &e : raw) {
		max_measure = std::max(max_measure, e.measure);
	}
	std::vector<double> measure_beat(max_measure + 2, 0.0);
	for (int m = 0; m <= max_measure; m++) {
		auto it = measure_len.find(m);
		measure_beat[m + 1] = measure_beat[m] + 4.0 * (it == measure_len.end() ? 1.0 : it->second);
	}
	struct TimedEvent {
		double beat;
		int order; // 같은 위치면 BPM 변경 -> 노트 -> 정지 순서
		int channel;
		int value;
	};
	std::vector<TimedEvent> events;
	for (const RawEvent &e : raw) {
		double beat = measure_beat[e.measure] + e.frac * (measure_beat[e.measure + 1] - measure_beat[e.measure]);
		int order = (e.channel == 3 || e.channel == 8) ? 0 : (e.channel == 9 ? 2 : 1);
		events.push_back({ beat, order, e.channel, e.value });
	}
	std::stable_sort(events.begin(), events.end(), [](const TimedEvent &a, const TimedEvent &b) {
		return a.beat != b.beat ? a.beat < b.beat : a.order < b.order;
	});

	// 채널 -> 레인. BMS: 16=스크래치, 11~15=1~5번, 18,19=6,7번. PMS: 11~15=1~5번, 22~25=6~9번.
	auto slot_of = [&](int channel) -> int {
		int hi = channel / 36;
		int lo = channel % 36;
		bool visible = hi == 1 || hi == 2;
		bool ln = hi == 5 || hi == 6;
		if (!visible && !ln) {
			return -1;
		}
		bool p2 = hi == 2 || hi == 6;
		if (p_pms) {
			if (!p2 && lo >= 1 && lo <= 5) {
				return lo;
			}
			if (p2 && lo >= 2 && lo <= 5) {
				return lo + 4;
			}
			return -1;
		}
		return p2 ? 100 + lo : lo;
	};
	constexpr int SLOT_COUNT = 140; // 2P 채널은 100 + 채널 번호
	std::vector<bool> used(SLOT_COUNT, false);
	for (const TimedEvent &e : events) {
		int slot = slot_of(e.channel);
		if (slot >= 0) {
			used[slot] = true;
		}
	}
	std::vector<int> lane_slots;
	if (p_pms) {
		lane_slots = { 1, 2, 3, 4, 5, 6, 7, 8, 9 };
	} else {
		for (int s = 101; s < 110; s++) {
			if (used[s]) {
				return fail(String::utf8("DP(더블 플레이) BMS는 지원하지 않습니다"));
			}
		}
		has_scratch = used[6];
		if (has_scratch) {
			lane_slots.push_back(6);
		}
		for (int s : { 1, 2, 3, 4, 5 }) {
			lane_slots.push_back(s);
		}
		if (used[8] || used[9]) {
			lane_slots.push_back(8);
			lane_slots.push_back(9);
		}
	}
	key_count = (int)lane_slots.size();
	std::vector<int> lane_of_slot(SLOT_COUNT, -1);
	for (size_t i = 0; i < lane_slots.size(); i++) {
		lane_of_slot[lane_slots[i]] = (int)i;
	}

	// 키음 id -> 인덱스
	std::unordered_map<int, int> sound_index;
	auto sound_of = [&](int id) -> int {
		auto def = wav_def.find(id);
		if (def == wav_def.end()) {
			return -1;
		}
		auto it = sound_index.find(id);
		if (it != sound_index.end()) {
			return it->second;
		}
		int idx = (int)sound_files.size();
		sound_files.push_back(to_gd(def->second));
		sound_index[id] = idx;
		return idx;
	};

	double cur_bpm = base_bpm;
	double cur_beat = 0.0;
	double cur_ms = 0.0;
	std::vector<int> last_note_in_lane(key_count, -1);
	std::vector<int> open_ln(key_count, -1);
	for (const TimedEvent &e : events) {
		cur_ms += (e.beat - cur_beat) * 60000.0 / cur_bpm;
		cur_beat = e.beat;
		if (e.channel == 3 && e.value > 0) {
			cur_bpm = e.value;
		} else if (e.channel == 8) {
			auto it = bpm_def.find(e.value);
			if (it != bpm_def.end() && it->second > 0.0) {
				cur_bpm = it->second;
			}
		} else if (e.channel == 9) {
			auto it = stop_def.find(e.value);
			if (it != stop_def.end()) {
				cur_ms += it->second / 48.0 * 60000.0 / cur_bpm;
			}
		} else if (e.channel == 1) {
			int s = sound_of(e.value);
			if (s >= 0) {
				bgm.push_back({ cur_ms, s });
			}
		} else {
			int slot = slot_of(e.channel);
			int lane = slot >= 0 ? lane_of_slot[slot] : -1;
			if (lane < 0) {
				continue;
			}
			bool ln_channel = e.channel / 36 == 5 || e.channel / 36 == 6;
			if (ln_channel) { // LNTYPE 1: 시작과 끝이 번갈아 나온다
				if (open_ln[lane] < 0) {
					notes.push_back({ cur_ms, cur_ms, lane, sound_of(e.value) });
					open_ln[lane] = (int)notes.size() - 1;
				} else {
					notes[open_ln[lane]].end_ms = cur_ms;
					open_ln[lane] = -1;
				}
			} else if (e.value == lnobj && last_note_in_lane[lane] >= 0) {
				notes[last_note_in_lane[lane]].end_ms = cur_ms; // #LNOBJ: 앞 노트를 롱노트로
			} else {
				notes.push_back({ cur_ms, cur_ms, lane, sound_of(e.value) });
				last_note_in_lane[lane] = (int)notes.size() - 1;
			}
		}
	}
	std::stable_sort(notes.begin(), notes.end(), [](const ChartNote &a, const ChartNote &b) { return a.time_ms < b.time_ms; });

	title = to_gd(subtitle_s.empty() ? title_s : title_s + " " + subtitle_s);
	artist = to_gd(artist_s);
	version = level_s.empty() ? p_file_name.get_basename() : "Lv." + to_gd(level_s);
	bpm = base_bpm;
	if (notes.empty()) {
		return fail(String::utf8("노트가 없습니다"));
	}
	return true;
}
