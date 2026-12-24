#include "rhythm_playfield.h"

#include <godot_cpp/classes/font.hpp>
#include <godot_cpp/classes/input.hpp>
#include <godot_cpp/classes/input_event_key.hpp>
#include <godot_cpp/classes/os.hpp>
#include <godot_cpp/classes/theme_db.hpp>
#include <godot_cpp/classes/viewport.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

#include <algorithm>
#include <cmath>

using namespace godot;

namespace {

// 판정 범위(ms)
constexpr double PERFECT_MS = 40.0;
constexpr double GREAT_MS = 80.0;
constexpr double GOOD_MS = 120.0;
constexpr double MISS_MS = 120.0;
// 모든 노트가 끝나고 이만큼 지나면 chart_finished
constexpr double END_DELAY_MS = 1500.0;
// 키를 뗀 뒤 레인 빛줄기가 사라지는 시간(초)
constexpr double GLOW_FADE_SEC = 0.14;

// 레인 수별 기본 키 배치 (물리 키 기준)
std::vector<Key> default_keys(int p_count) {
	switch (p_count) {
		case 1: return { KEY_SPACE };
		case 2: return { KEY_F, KEY_J };
		case 3: return { KEY_F, KEY_SPACE, KEY_J };
		case 4: return { KEY_D, KEY_F, KEY_J, KEY_K };
		case 5: return { KEY_D, KEY_F, KEY_SPACE, KEY_J, KEY_K };
		case 6: return { KEY_S, KEY_D, KEY_F, KEY_J, KEY_K, KEY_L };
		case 7: return { KEY_S, KEY_D, KEY_F, KEY_SPACE, KEY_J, KEY_K, KEY_L };
		case 8: return { KEY_SHIFT, KEY_S, KEY_D, KEY_F, KEY_SPACE, KEY_J, KEY_K, KEY_L };
		case 9: return { KEY_A, KEY_S, KEY_D, KEY_F, KEY_SPACE, KEY_J, KEY_K, KEY_L, KEY_SEMICOLON };
		default: return { KEY_A, KEY_S, KEY_D, KEY_F, KEY_V, KEY_N, KEY_J, KEY_K, KEY_L, KEY_SEMICOLON };
	}
}

} // namespace

void RhythmPlayfield::_bind_methods() {
	ClassDB::bind_method(D_METHOD("start", "chart"), &RhythmPlayfield::start);
	ClassDB::bind_method(D_METHOD("stop"), &RhythmPlayfield::stop);
	ClassDB::bind_method(D_METHOD("set_paused", "paused"), &RhythmPlayfield::set_paused);
	ClassDB::bind_method(D_METHOD("is_paused"), &RhythmPlayfield::is_paused);
	ClassDB::bind_method(D_METHOD("is_lane_holding", "lane"), &RhythmPlayfield::is_lane_holding);
	ClassDB::bind_method(D_METHOD("add_hit_sound", "pcm16", "rate", "channels"), &RhythmPlayfield::add_hit_sound);
	ClassDB::bind_method(D_METHOD("play_hit_sound", "index", "volume"), &RhythmPlayfield::play_hit_sound);
	ClassDB::bind_method(D_METHOD("get_song_time_ms"), &RhythmPlayfield::get_song_time_ms);
	ClassDB::bind_method(D_METHOD("get_key_count"), &RhythmPlayfield::get_key_count);
	ClassDB::bind_method(D_METHOD("get_max_judgments"), &RhythmPlayfield::get_max_judgments);
	ClassDB::bind_method(D_METHOD("get_failed_sound_count"), &RhythmPlayfield::get_failed_sound_count);
	ClassDB::bind_method(D_METHOD("get_key_names"), &RhythmPlayfield::get_key_names);
	ClassDB::bind_method(D_METHOD("get_last_hit_error_ms"), &RhythmPlayfield::get_last_hit_error_ms);
	ClassDB::bind_method(D_METHOD("get_active_audio_driver"), &RhythmPlayfield::get_active_audio_driver);

	ClassDB::bind_method(D_METHOD("set_scroll_speed", "value"), &RhythmPlayfield::set_scroll_speed);
	ClassDB::bind_method(D_METHOD("get_scroll_speed"), &RhythmPlayfield::get_scroll_speed);
	ClassDB::bind_method(D_METHOD("set_judge_y", "value"), &RhythmPlayfield::set_judge_y);
	ClassDB::bind_method(D_METHOD("get_judge_y"), &RhythmPlayfield::get_judge_y);
	ClassDB::bind_method(D_METHOD("set_field_center_x", "value"), &RhythmPlayfield::set_field_center_x);
	ClassDB::bind_method(D_METHOD("get_field_center_x"), &RhythmPlayfield::get_field_center_x);
	ClassDB::bind_method(D_METHOD("set_field_width", "value"), &RhythmPlayfield::set_field_width);
	ClassDB::bind_method(D_METHOD("get_field_width"), &RhythmPlayfield::get_field_width);
	ClassDB::bind_method(D_METHOD("set_lead_in_ms", "value"), &RhythmPlayfield::set_lead_in_ms);
	ClassDB::bind_method(D_METHOD("get_lead_in_ms"), &RhythmPlayfield::get_lead_in_ms);
	ClassDB::bind_method(D_METHOD("set_offset_ms", "value"), &RhythmPlayfield::set_offset_ms);
	ClassDB::bind_method(D_METHOD("get_offset_ms"), &RhythmPlayfield::get_offset_ms);
	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "scroll_speed"), "set_scroll_speed", "get_scroll_speed");
	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "judge_y"), "set_judge_y", "get_judge_y");
	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "field_center_x"), "set_field_center_x", "get_field_center_x");
	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "field_width"), "set_field_width", "get_field_width");
	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "lead_in_ms"), "set_lead_in_ms", "get_lead_in_ms");
	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "offset_ms"), "set_offset_ms", "get_offset_ms");
	ClassDB::bind_method(D_METHOD("set_judge_scale", "value"), &RhythmPlayfield::set_judge_scale);
	ClassDB::bind_method(D_METHOD("get_judge_scale"), &RhythmPlayfield::get_judge_scale);
	ClassDB::bind_method(D_METHOD("set_lane_map", "value"), &RhythmPlayfield::set_lane_map);
	ClassDB::bind_method(D_METHOD("get_lane_map"), &RhythmPlayfield::get_lane_map);
	ClassDB::bind_method(D_METHOD("set_fade_in", "value"), &RhythmPlayfield::set_fade_in);
	ClassDB::bind_method(D_METHOD("get_fade_in"), &RhythmPlayfield::get_fade_in);
	ClassDB::bind_method(D_METHOD("set_volume", "value"), &RhythmPlayfield::set_volume);
	ClassDB::bind_method(D_METHOD("get_volume"), &RhythmPlayfield::get_volume);
	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "judge_scale"), "set_judge_scale", "get_judge_scale");
	ADD_PROPERTY(PropertyInfo(Variant::PACKED_INT32_ARRAY, "lane_map"), "set_lane_map", "get_lane_map");
	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "fade_in"), "set_fade_in", "get_fade_in");
	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "volume"), "set_volume", "get_volume");
	ClassDB::bind_method(D_METHOD("set_audio_output_mode", "value"), &RhythmPlayfield::set_audio_output_mode);
	ClassDB::bind_method(D_METHOD("get_audio_output_mode"), &RhythmPlayfield::get_audio_output_mode);
	ClassDB::bind_method(D_METHOD("set_dsp_buffer_size", "value"), &RhythmPlayfield::set_dsp_buffer_size);
	ClassDB::bind_method(D_METHOD("get_dsp_buffer_size"), &RhythmPlayfield::get_dsp_buffer_size);
	ClassDB::bind_method(D_METHOD("set_visual_offset_ms", "value"), &RhythmPlayfield::set_visual_offset_ms);
	ClassDB::bind_method(D_METHOD("get_visual_offset_ms"), &RhythmPlayfield::get_visual_offset_ms);
	ClassDB::bind_method(D_METHOD("set_custom_keys", "value"), &RhythmPlayfield::set_custom_keys);
	ClassDB::bind_method(D_METHOD("get_custom_keys"), &RhythmPlayfield::get_custom_keys);
	ADD_PROPERTY(PropertyInfo(Variant::INT, "audio_output_mode"), "set_audio_output_mode", "get_audio_output_mode");
	ADD_PROPERTY(PropertyInfo(Variant::INT, "dsp_buffer_size"), "set_dsp_buffer_size", "get_dsp_buffer_size");
	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "visual_offset_ms"), "set_visual_offset_ms", "get_visual_offset_ms");
	ADD_PROPERTY(PropertyInfo(Variant::PACKED_INT32_ARRAY, "custom_keys"), "set_custom_keys", "get_custom_keys");

	ADD_SIGNAL(MethodInfo("judged", PropertyInfo(Variant::STRING, "judge"), PropertyInfo(Variant::FLOAT, "accuracy"), PropertyInfo(Variant::INT, "lane")));
	ADD_SIGNAL(MethodInfo("chart_finished"));
}

bool RhythmPlayfield::start(const Ref<RhythmChart> &p_chart) {
	if (p_chart.is_null() || !p_chart->get_error().is_empty()) {
		return false;
	}
	stop();
	chart = p_chart;
	key_count = chart->get_key_count();
	has_scratch = chart->get_has_scratch();
	last_note_ms = chart->get_last_note_ms();
	keys = default_keys(key_count);
	if (custom_keys.size() == key_count) {
		for (int i = 0; i < key_count; i++) {
			keys[i] = (Key)custom_keys[i];
		}
	}
	held.assign(key_count, false);
	glow.assign(key_count, 0.0);
	lane_notes.assign(key_count, {});
	lane_cursor.assign(key_count, 0);
	notes.clear();
	const bool remap = lane_map.size() == key_count;
	for (const ChartNote &n : chart->get_notes()) {
		int lane = remap ? std::clamp((int)lane_map[n.lane], 0, key_count - 1) : n.lane;
		notes.push_back({ n.time_ms, n.end_ms, lane, n.sound, WAITING });
		lane_notes[lane].push_back((int)notes.size() - 1);
	}

	audio.set_output_mode(audio_output_mode);
	audio.set_dsp_buffer_length((unsigned int)std::clamp(dsp_buffer_size, 64, 1024));
	audio.set_volume((float)volume);
	failed_sounds = audio.start(chart, lead_in_ms);
	if (!audio.is_running()) {
		UtilityFunctions::push_error(audio.get_error());
		return false;
	}
	last_time_ms = -1e18;
	finished_emitted = false;
	running = true;
	return true;
}

void RhythmPlayfield::set_volume(double p_v) {
	volume = std::clamp(p_v, 0.0, 1.0);
	audio.set_output_mode(audio_output_mode);
	audio.set_dsp_buffer_length((unsigned int)std::clamp(dsp_buffer_size, 64, 1024));
	audio.set_volume((float)volume);
}

void RhythmPlayfield::stop() {
	running = false;
	paused = false;
	audio.stop();
}

void RhythmPlayfield::set_paused(bool p_paused) {
	if (!running || paused == p_paused) {
		return;
	}
	paused = p_paused;
	audio.set_paused(p_paused);
	if (paused) {
		return;
	}
	// 멈춘 동안 누르거나 뗀 키는 _input을 거치지 않았다
	const double t = get_song_time_ms();
	for (int lane = 0; lane < key_count && running; lane++) {
		const bool down = Input::get_singleton()->is_physical_key_pressed(keys[lane]);
		const bool was_down = held[lane];
		held[lane] = down;
		if (was_down && !down) {
			release(lane, t);
		}
	}
}

bool RhythmPlayfield::is_lane_holding(int p_lane) const {
	if (p_lane < 0 || p_lane >= key_count) {
		return false;
	}
	const std::vector<int> &ids = lane_notes[p_lane];
	const size_t cursor = lane_cursor[p_lane];
	return cursor < ids.size() && notes[ids[cursor]].state == HOLDING;
}

double RhythmPlayfield::get_song_time_ms() const {
	if (!audio.is_running()) {
		return last_time_ms > -1e17 ? last_time_ms : -lead_in_ms;
	}
	double secs = audio.get_time_sec();
	// 믹스 경계에서 시간이 살짝 뒤로 가지 않도록 단조 증가로 만든다
	last_time_ms = std::max(last_time_ms, secs * 1000.0 - lead_in_ms - offset_ms);
	return last_time_ms;
}

int RhythmPlayfield::get_max_judgments() const {
	int count = 0;
	for (const Note &n : notes) {
		count += n.end_ms > n.time_ms ? 2 : 1;
	}
	return count;
}

// 기호 키는 "Semicolon" 대신 ";"처럼 글자 그대로 보여 준다
static String key_label(Key p_key) {
	const int64_t code = (int64_t)p_key;
	if (code > 32 && code < 127) {
		return String::chr(code);
	}
	return OS::get_singleton()->get_keycode_string(p_key);
}

PackedStringArray RhythmPlayfield::get_key_names() const {
	PackedStringArray names;
	for (Key k : keys) {
		names.push_back(key_label(k));
	}
	return names;
}

void RhythmPlayfield::judge(const char *p_name, float p_accuracy, int p_lane) {
	emit_signal("judged", String(p_name), p_accuracy, p_lane);
}

void RhythmPlayfield::_input(const Ref<InputEvent> &p_event) {
	if (!running || paused) {
		return;
	}
	Ref<InputEventKey> key = p_event;
	if (key.is_null() || key->is_echo()) {
		return;
	}
	Key code = key->get_physical_keycode();
	for (int lane = 0; lane < key_count; lane++) {
		if (keys[lane] != code) {
			continue;
		}
		double t = get_song_time_ms();
		if (key->is_pressed() && !held[lane]) {
			held[lane] = true;
			press(lane, t);
		} else if (!key->is_pressed() && held[lane]) {
			held[lane] = false;
			release(lane, t);
		}
		get_viewport()->set_input_as_handled();
		return;
	}
}

void RhythmPlayfield::press(int p_lane, double p_time) {
	const std::vector<int> &ids = lane_notes[p_lane];
	size_t cursor = skip_done(p_lane);
	// 키음: 다음 노트의 소리, 레인에 노트가 더 없으면 마지막 노트의 소리
	int sound_note = cursor < ids.size() ? ids[cursor] : (ids.empty() ? -1 : ids.back());
	if (sound_note >= 0 && notes[sound_note].sound >= 0) {
		audio.play_now(notes[sound_note].sound);
	}
	if (cursor >= ids.size()) {
		return;
	}
	Note &n = notes[ids[cursor]];
	double signed_err = p_time - n.time_ms;
	double diff = std::fabs(signed_err);
	if (n.state != WAITING || diff > MISS_MS * judge_scale) {
		return; // 너무 일찍 누름
	}
	last_hit_error_ms = signed_err;
	// 정확도: 20ms 안이면 100%, 그 뒤로 11ms마다 10%씩 내려가고 최소 10%
	double d = diff / judge_scale;
	float rate = d <= 20.0 ? 1.0f : std::max(0.1f, 1.0f - 0.1f * (float)std::ceil((d - 20.0) / 11.0));
	if (diff <= PERFECT_MS * judge_scale) {
		judge("PERFECT", rate, p_lane);
	} else if (diff <= GREAT_MS * judge_scale) {
		judge("GREAT", rate, p_lane);
	} else {
		judge("GOOD", rate, p_lane);
	}
	n.state = n.end_ms > n.time_ms ? HOLDING : DONE;
}

// 같은 프레임 안에서 끝난 노트는 _process가 아직 커서를 넘기지 않았으므로 여기서 넘긴다.
size_t RhythmPlayfield::skip_done(int p_lane) {
	const std::vector<int> &ids = lane_notes[p_lane];
	size_t &cursor = lane_cursor[p_lane];
	while (cursor < ids.size() && notes[ids[cursor]].state == DONE) {
		cursor++;
	}
	return cursor;
}

void RhythmPlayfield::release(int p_lane, double p_time) {
	const std::vector<int> &ids = lane_notes[p_lane];
	size_t cursor = skip_done(p_lane);
	if (cursor >= ids.size()) {
		return;
	}
	Note &n = notes[ids[cursor]];
	if (n.state != HOLDING) {
		return;
	}
	n.state = DONE;
	last_hit_error_ms = NAN; // 롱노트 끝은 타이밍 오차를 재지 않는다
	if (p_time < n.end_ms - GOOD_MS * judge_scale) {
		judge("MISS", 0.0f, p_lane); // 롱노트를 일찍 뗌
	} else {
		judge("PERFECT", 1.0f, p_lane);
	}
}

void RhythmPlayfield::_process(double p_delta) {
	queue_redraw();
	for (int lane = 0; lane < key_count; lane++) {
		glow[lane] = held[lane] && running ? 1.0 : std::max(0.0, glow[lane] - p_delta / GLOW_FADE_SEC);
	}
	if (!running || paused) {
		return;
	}
	audio.update();
	double t = get_song_time_ms();
	bool all_done = true;
	for (int lane = 0; lane < key_count; lane++) {
		const std::vector<int> &ids = lane_notes[lane];
		size_t &cursor = lane_cursor[lane];
		while (cursor < ids.size()) {
			Note &n = notes[ids[cursor]];
			if (n.state == HOLDING && t >= n.end_ms) {
				n.state = DONE;
				last_hit_error_ms = NAN;
				judge("PERFECT", 1.0f, lane); // 끝까지 누르고 있음
			} else if (n.state == WAITING && t - n.time_ms > MISS_MS * judge_scale) {
				n.state = DONE;
				judge("MISS", 0.0f, lane);
			}
			if (!running) {
				return; // 시그널을 받은 쪽에서 stop()을 부른 경우
			}
			if (n.state != DONE) {
				break;
			}
			cursor++;
		}
		all_done = all_done && cursor >= ids.size();
	}
	if (all_done && !finished_emitted && t > last_note_ms + END_DELAY_MS) {
		finished_emitted = true;
		emit_signal("chart_finished");
	}
}

double RhythmPlayfield::lane_width() const {
	return key_count > 0 ? std::min(100.0, field_width / key_count) : 100.0;
}

Color RhythmPlayfield::lane_color(int p_lane) const {
	if (has_scratch && p_lane == 0) {
		return Color(0.9, 0.15, 0.25);
	}
	int keys_without_scratch = key_count - (has_scratch ? 1 : 0);
	int i = p_lane - (has_scratch ? 1 : 0);
	if (keys_without_scratch % 2 == 1 && i == keys_without_scratch / 2) {
		return Color(1.0, 0.8, 0.3); // 가운데 레인
	}
	int from_edge = std::min(i, keys_without_scratch - 1 - i);
	return from_edge % 2 == 0 ? Color(0.95, 0.95, 0.95) : Color(0.45, 0.7, 1.0);
}

void RhythmPlayfield::_draw() {
	if (key_count == 0) {
		return;
	}
	const double w = lane_width();
	const double x0 = field_center_x - w * key_count / 2.0;
	const double bottom = judge_y + 120.0;
	const Color line_color(0.3, 0.2, 0.25);

	for (int lane = 0; lane < key_count; lane++) {
		double x = x0 + lane * w;
		draw_rect(Rect2(x, 0, w, bottom), Color(0.12, 0.08, 0.1).lerp(Color(0.24, 0.1, 0.16), glow[lane]));
		// 누른 레인의 빛줄기. 도트 화면에 맞춰 부드러운 그라데이션 대신 계단으로 옅어진다
		for (int i = 0; i < 10 && glow[lane] > 0.0; i++) {
			const double fade = 1.0 - i / 10.0;
			draw_rect(Rect2(x, judge_y - (i + 1) * 24, w, 24), Color(lane_color(lane), 0.34 * fade * fade * glow[lane]));
		}
		draw_line(Vector2(x, 0), Vector2(x, bottom), line_color, 2.0);
	}
	draw_line(Vector2(x0 + key_count * w, 0), Vector2(x0 + key_count * w, bottom), line_color, 2.0);
	draw_rect(Rect2(x0, judge_y - 4, w * key_count, 8), Color(1.0, 0.8, 0.3));

	const double t = get_song_time_ms() - visual_offset_ms; // +면 노트가 늦게 보인다
	const double hide_y = judge_y * fade_in; // 이 위로는 노트를 그리지 않는다
	for (int lane = 0; lane < key_count; lane++) {
		const double x = x0 + lane * w;
		const Color c = lane_color(lane);
		const std::vector<int> &ids = lane_notes[lane];
		for (size_t k = lane_cursor[lane]; k < ids.size(); k++) {
			const Note &n = notes[ids[k]];
			double head_y = judge_y - (n.time_ms - t) * scroll_speed;
			if (head_y < -40.0) {
				break; // 이 뒤 노트는 화면 위쪽 밖
			}
			if (n.state == DONE) {
				continue;
			}
			if (n.end_ms > n.time_ms) {
				double tail_y = judge_y - (n.end_ms - t) * scroll_speed;
				double body_bottom = n.state == HOLDING ? judge_y : head_y;
				tail_y = std::max(tail_y, hide_y);
				if (body_bottom > tail_y) {
					const bool active = n.state == HOLDING;
					draw_rect(Rect2(x + w * 0.22, tail_y, w * 0.56, body_bottom - tail_y), Color(active ? c.lightened(0.25) : c, active ? 0.85 : 0.5));
				}
			}
			if (n.state != HOLDING && head_y >= hide_y) {
				draw_rect(Rect2(x + 4, head_y - 10, w - 8, 20), c);
				draw_rect(Rect2(x + 4, head_y - 10, w - 8, 4), c.lightened(0.6));
				draw_rect(Rect2(x + 4, head_y + 6, w - 8, 4), c.darkened(0.35));
			}
		}
	}

	Ref<Font> font = ThemeDB::get_singleton()->get_fallback_font();
	for (int lane = 0; lane < key_count; lane++) {
		// 키 모양 버튼. 누르면 내려앉고 레인 색으로 켜진다
		const double x = x0 + lane * w;
		const double y = judge_y + 34.0 + 3.0 * glow[lane];
		const Color cap = Color(0.2, 0.14, 0.2).lerp(lane_color(lane), glow[lane]);
		draw_rect(Rect2(x + 10, judge_y + 38, w - 20, 26), line_color);
		draw_rect(Rect2(x + 10, y, w - 20, 24), cap);
		draw_string(font, Vector2(x, y + 18), key_label(keys[lane]), HORIZONTAL_ALIGNMENT_CENTER, w, 16,
				glow[lane] > 0.5 ? Color(0.08, 0.05, 0.1) : Color(1, 1, 1));
	}
}
