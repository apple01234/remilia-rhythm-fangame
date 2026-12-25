#pragma once

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_string_array.hpp>

#include <string>
#include <unordered_map>
#include <vector>

namespace godot {

struct ChartNote {
	double time_ms = 0.0;
	double end_ms = 0.0; // end_ms > time_ms 이면 롱노트
	int lane = 0;
	int sound = -1; // 키음 인덱스. 없으면 -1
};

struct ChartSound {
	double time_ms = 0.0;
	int sound = 0;
};

// osu!mania(.osu, .osz)와 BMS(.bms, .bme, .bml, .pms) 채보.
// 시간은 모두 오디오 시작 기준 ms.
class RhythmChart : public RefCounted {
	GDCLASS(RhythmChart, RefCounted)

public:
	// path: .osu/.bms/.bme/.bml/.pms 파일 또는 .osz. osz면 entry에 안쪽 .osu 파일 이름을 준다 (비워 두면 첫 번째 .osu를 연다).
	static Ref<RhythmChart> load(const String &p_path, const String &p_entry);
	// osz 안의 .osu 파일 목록
	static PackedStringArray list_osz_charts(const String &p_path);

	String get_title() const { return title; }
	String get_artist() const { return artist; }
	String get_version() const { return version; }
	String get_format() const { return format; }
	String get_error() const { return error; }
	int get_key_count() const { return key_count; }
	bool get_has_scratch() const { return has_scratch; }
	double get_bpm() const { return bpm; }
	int get_note_count() const { return (int)notes.size(); }
	int get_long_note_count() const;
	double get_last_note_ms() const;
	int get_sound_count() const { return (int)sound_files.size(); }
	int get_missing_sound_count() const;
	// [{time_ms, end_ms, lane}] (시간순)
	Array get_note_list() const;

	// C++ 전용
	const std::vector<ChartNote> &get_notes() const { return notes; }
	const std::vector<ChartSound> &get_bgm() const { return bgm; }
	const std::vector<String> &get_sound_files() const { return sound_files; }
	// 채보 폴더(또는 osz) 안의 파일을 읽는다. 대소문자와 확장자(.wav/.ogg/.mp3) 차이는 무시한다.
	PackedByteArray read_asset(const String &p_name) const;

protected:
	static void _bind_methods();

private:
	String title;
	String artist;
	String version;
	String format;
	String error;
	int key_count = 0;
	bool has_scratch = false;
	double bpm = 0.0;

	String base_dir;
	String osz_path;
	std::vector<ChartNote> notes;
	std::vector<ChartSound> bgm;
	std::vector<String> sound_files;

	mutable bool dir_indexed = false;
	mutable std::unordered_map<std::string, String> dir_index; // 소문자 상대경로 -> 실제 경로

	bool parse_osu(const std::string &p_text);
	bool parse_bms(const std::string &p_text, bool p_pms, const String &p_file_name);
	void index_dir() const;
	String find_asset_path(const String &p_name) const;
	bool fail(const String &p_message);
};

} // namespace godot
