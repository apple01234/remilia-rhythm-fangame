#pragma once

#include "fmod_keysounds.h"
#include "rhythm_chart.h"

#include <godot_cpp/classes/font.hpp>
#include <godot_cpp/classes/global_constants.hpp>
#include <godot_cpp/classes/input_event.hpp>
#include <godot_cpp/classes/node2d.hpp>

#include <atomic>
#include <cmath>
#include <mutex>
#include <thread>
#include <vector>

namespace godot {

// 리듬게임 플레이 영역: 채보 재생, 키 입력, 판정, 노트 그리기.
// HP 같은 게임 규칙은 judged 시그널을 받아 GDScript에서 처리한다.
class RhythmPlayfield : public Node2D {
	GDCLASS(RhythmPlayfield, Node2D)

public:
	~RhythmPlayfield();

	bool start(const Ref<RhythmChart> &p_chart);
	bool start_section(const Ref<RhythmChart> &p_chart, double begin_ms, double end_ms);
	void stop();
	// 곡, 노트, 판정을 함께 멈춘다. 풀 때는 실제로 누르고 있는 키에 맞춘다
	void set_paused(bool p_paused);
	bool is_paused() const { return paused; }
	double get_song_time_ms() const;
	bool is_lane_holding(int p_lane) const; // 롱노트를 누르고 있는 중인지
	int add_hit_sound(const PackedByteArray &p_pcm16, int p_rate, int p_channels) { return audio.add_hit_sound(p_pcm16, p_rate, p_channels); }
	bool play_hit_sound(int p_index, double p_volume) { return audio.play_hit_sound(p_index, (float)p_volume); }
	int get_key_count() const { return key_count; }
	int get_max_judgments() const; // 일반 노트 1 + 롱노트 2
	int get_failed_sound_count() const { return failed_sounds; }
	PackedStringArray get_key_names() const;
	double get_last_hit_error_ms() const { return last_hit_error_ms; }
	String get_active_audio_driver() const { return audio.get_active_output_name(); }
	static PackedStringArray get_audio_drivers(int p_output_mode);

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
	void set_auto_play(bool p_v) { auto_play = p_v; }
	bool get_auto_play() const { return auto_play; }
	// 판정 범위 배율 (1 = 기본)
	void set_judge_scale(double p_v) { judge_scale = p_v; }
	double get_judge_scale() const { return judge_scale; }
	// 채보 레인 -> 화면 레인. 비어 있거나 레인 수와 다르면 그대로. start() 전에 정한다
	void set_lane_map(const PackedInt32Array &p_v) { lane_map = p_v; }
	PackedInt32Array get_lane_map() const { return lane_map; }
	// 0~1. 판정선까지 거리 중 위쪽 이 비율 구간에서는 노트를 그리지 않는다
	void set_fade_in(double p_v) { fade_in = p_v; }
	double get_fade_in() const { return fade_in; }
	void set_volume(double p_v);
	double get_volume() const { return volume; }
	void set_audio_output_mode(int p_v) { audio_output_mode = p_v; audio.set_output_mode(p_v); }
	int get_audio_output_mode() const { return audio_output_mode; }
	void set_audio_device(const String &p_v) { audio_device = p_v; audio.set_output_device(p_v); }
	String get_audio_device() const { return audio_device; }
	void set_dsp_buffer_size(int p_v) { dsp_buffer_size = p_v; audio.set_dsp_buffer_length((unsigned int)p_v); }
	int get_dsp_buffer_size() const { return dsp_buffer_size; }
	void set_polling_rate_hz(int p_v) { polling_rate_hz = p_v < 1000 ? 1000 : (p_v > 8000 ? 8000 : p_v); }
	int get_polling_rate_hz() const { return polling_rate_hz; }
	void set_visual_offset_ms(double p_v) { visual_offset_ms = p_v; }
	double get_visual_offset_ms() const { return visual_offset_ms; }
	void set_custom_keys(const PackedInt32Array &p_v) { custom_keys = p_v; }
	PackedInt32Array get_custom_keys() const { return custom_keys; }
	void set_note_skin(int p_v);
	int get_note_skin() const { return note_skin; }
	void set_key_beam(bool p_v) { key_beam = p_v; queue_redraw(); }
	bool get_key_beam() const { return key_beam; }
	void set_note_shape(int p_v);
	int get_note_shape() const { return note_shape; }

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
	struct PollEvent {
		int lane;
		bool pressed;
		uint64_t usec;
	};

	double scroll_speed = 1.32255694; // 1ms당 픽셀 (DJMAX Respect V 기본 6.0 = 600/2722 * 6.0)
	double judge_y = 600.0;
	double field_center_x = 340.0;
	double field_width = 440.0;
	double lead_in_ms = 2000.0;
	double offset_ms = 0.0;
	bool auto_play = false;
	double judge_scale = 1.0;
	PackedInt32Array lane_map;
	double fade_in = 0.0;
	double volume = 1.0;
	int audio_output_mode = 0;
	String audio_device;
	int dsp_buffer_size = 256;
	int polling_rate_hz = 8000;
	double visual_offset_ms = 0.0;
	PackedInt32Array custom_keys;
	int note_skin = 0;
	bool key_beam = true;
	int note_shape = 0; // 0 = BAR, 1 = CIRCLE
	double last_hit_error_ms = NAN; // 마지막 판정에 타이밍 오차가 없으면 NAN
	double frame_time_ms = NAN; // _process()와 _draw()가 동일한 프레임 시간을 공유 (배속 싱크 고정)

	Ref<RhythmChart> chart;
	Ref<Font> cached_font;
	FmodKeysounds audio;
	int key_count = 0;
	bool has_scratch = false;
	bool running = false;
	bool paused = false;
	bool finished_emitted = false;
	double last_note_ms = 0.0;
	int failed_sounds = 0;
	mutable double last_time_ms = -1e18;

	std::vector<Note> notes;
	std::vector<std::vector<int>> lane_notes; // 레인별 노트 인덱스 (시간순)
	std::vector<size_t> lane_cursor; // 레인별 아직 끝나지 않은 첫 노트
	std::vector<bool> held;
	std::vector<double> glow; // 레인 빛줄기 밝기. 누르면 1, 떼면 서서히 0
	std::vector<Key> keys;
	std::vector<String> cached_key_labels;
	std::vector<Color> cached_lane_colors;
	std::vector<Color> cached_lane_hi;
	std::vector<Color> cached_lane_lo;
	std::vector<Color> cached_hold_act;
	std::vector<Color> cached_hold_idle;

	std::atomic<bool> poll_active{ false };
	std::vector<bool> lane_polled;
	std::thread poll_thread;
	std::mutex poll_mutex;
	std::vector<PollEvent> poll_events;

	size_t skip_done(int p_lane);
	void press(int p_lane, double p_time);
	void release(int p_lane, double p_time);
	void judge(const char *p_name, float p_accuracy, int p_lane);
	Color lane_color(int p_lane) const;
	void rebuild_lane_colors();
	double lane_width() const;
	void start_poll_thread();
	void stop_poll_thread();
	void drain_poll_events(double p_now_song_ms);
};

} // namespace godot
