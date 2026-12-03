#pragma once

#include "keysound_stream.h"
#include "rhythm_chart.h"

#include <godot_cpp/classes/audio_stream_player.hpp>
#include <godot_cpp/classes/global_constants.hpp>
#include <godot_cpp/classes/input_event.hpp>
#include <godot_cpp/classes/node2d.hpp>

#include <vector>

namespace godot {

// 리듬게임 플레이 영역: 채보 재생, 키 입력, 판정, 노트 그리기.
// HP 같은 게임 규칙은 judged 시그널을 받아 GDScript에서 처리한다.
class RhythmPlayfield : public Node2D {
	GDCLASS(RhythmPlayfield, Node2D)

public:
	bool start(const Ref<RhythmChart> &p_chart);
	void stop();
	double get_song_time_ms() const;
	int get_key_count() const { return key_count; }
	int get_max_judgments() const; // 일반 노트 1 + 롱노트 2
	int get_failed_sound_count() const { return failed_sounds; }
	PackedStringArray get_key_names() const;

	void set_scroll_speed(double p_v) { scroll_speed = p_v; }
	double get_scroll_speed() const { return scroll_speed; }
	void set_judge_y(double p_v) { judge_y = p_v; }
	double get_judge_y() const { return judge_y; }
	void set_field_center_x(double p_v) { field_center_x = p_v; }
	double get_field_center_x() const { return field_center_x; }
	void set_field_width(double p_v) { field_width = p_v; }
	double get_field_width() const { return field_width; }
	void set_lead_in_ms(double p_v) { lead_in_ms = p_v; }
	double get_lead_in_ms() const { return lead_in_ms; }
	void set_offset_ms(double p_v) { offset_ms = p_v; }
	double get_offset_ms() const { return offset_ms; }

	void _process(double p_delta) override;
	void _draw() override;
	void _input(const Ref<InputEvent> &p_event) override;

protected:
	static void _bind_methods();

private:
	enum State : uint8_t {
		WAITING,
		HOLDING,
		DONE,
	};
	struct Note {
		double time_ms;
		double end_ms;
		int lane;
		int sound;
		State state;
	};

	double scroll_speed = 0.9; // 1ms당 픽셀
	double judge_y = 600.0;
	double field_center_x = 340.0;
	double field_width = 440.0;
	double lead_in_ms = 2000.0;
	double offset_ms = 0.0;

	Ref<RhythmChart> chart;
	Ref<KeysoundStream> stream;
	AudioStreamPlayer *player = nullptr;
	int key_count = 0;
	bool has_scratch = false;
	bool running = false;
	bool finished_emitted = false;
	double last_note_ms = 0.0;
	int failed_sounds = 0;
	mutable double last_time_ms = -1e18;

	std::vector<Note> notes;
	std::vector<std::vector<int>> lane_notes; // 레인별 노트 인덱스 (시간순)
	std::vector<size_t> lane_cursor; // 레인별 아직 끝나지 않은 첫 노트
	std::vector<bool> held;
	std::vector<Key> keys;

	size_t skip_done(int p_lane);
	void press(int p_lane, double p_time);
	void release(int p_lane, double p_time);
	void judge(const char *p_name, float p_accuracy, int p_lane);
	Color lane_color(int p_lane) const;
	double lane_width() const;
};

} // namespace godot
