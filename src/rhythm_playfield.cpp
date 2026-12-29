#include "rhythm_playfield.h"

#include <godot_cpp/classes/display_server.hpp>
#include <godot_cpp/classes/font.hpp>
#include <godot_cpp/classes/input.hpp>
#include <godot_cpp/classes/input_event_key.hpp>
#include <godot_cpp/classes/os.hpp>
#include <godot_cpp/classes/theme_db.hpp>
#include <godot_cpp/classes/time.hpp>
#include <godot_cpp/classes/viewport.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

#include <algorithm>
#include <chrono>
#include <cmath>
#include <iterator>

#ifdef _WIN32
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
#include <mmsystem.h>
#endif

using namespace godot;

namespace {

// 판정 범위(ms) — FMOD DSP + OS 믹서 지연 보정 후 체감 공정한 4K 리듬 판정
// MAX 100%(PERFECT): ±48.0ms, 이후 22.0ms마다 10% 하락, GREAT: ±114.0ms, GOOD: ±176.0ms, BREAK(MISS): > 215.0ms
constexpr double PERFECT_MS = 48.0;
constexpr double GREAT_MS = 114.0;
constexpr double GOOD_MS = 176.0;
constexpr double MISS_MS = 215.0;
constexpr double STEP_MS = 22.0;
// 롱노트 떼기(Release) 판정 배율 — 탭보다 소폭 여유 있게(PERFECT ±60ms, GREAT ±142.5ms, GOOD ±220ms, MISS/오버홀드 > 268.75ms)
constexpr double RELEASE_SCALE = 1.25;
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

#ifdef _WIN32
int godot_key_to_vk(Key p_key) {
	const int64_t code = (int64_t)p_key;
	if (code >= (int64_t)KEY_A && code <= (int64_t)KEY_Z) {
		return (int)('A' + (code - (int64_t)KEY_A));
	}
	if (code >= (int64_t)KEY_0 && code <= (int64_t)KEY_9) {
		return (int)('0' + (code - (int64_t)KEY_0));
	}
	switch (p_key) {
		case KEY_SPACE: return VK_SPACE;
		case KEY_SHIFT: return VK_SHIFT;
		case KEY_CTRL: return VK_CONTROL;
		case KEY_ALT: return VK_MENU;
		case KEY_SEMICOLON: return VK_OEM_1;
		case KEY_EQUAL: return VK_OEM_PLUS;
		case KEY_COMMA: return VK_OEM_COMMA;
		case KEY_MINUS: return VK_OEM_MINUS;
		case KEY_PERIOD: return VK_OEM_PERIOD;
		case KEY_SLASH: return VK_OEM_2;
		case KEY_QUOTELEFT: return VK_OEM_3;
		case KEY_BRACKETLEFT: return VK_OEM_4;
		case KEY_BACKSLASH: return VK_OEM_5;
		case KEY_BRACKETRIGHT: return VK_OEM_6;
		case KEY_APOSTROPHE: return VK_OEM_7;
		case KEY_LEFT: return VK_LEFT;
		case KEY_RIGHT: return VK_RIGHT;
		case KEY_UP: return VK_UP;
		case KEY_DOWN: return VK_DOWN;
		default: return 0;
	}
}
#endif

// 바형 스킨 규격 — osu!mania "R Skin v3.1 (Retsukiya)" 4K 설정을 720p로 환산한 값
// 노트: 테두리 없는 단색 막대. 그림 256x150, 레인 폭 47(480 기준) → 높이 41.25px
constexpr double BAR_NOTE_ASPECT = 150.0 / 256.0;
constexpr double BAR_NOTE_MAX_H = 47.0 * 1.5 * BAR_NOTE_ASPECT;
// 롱노트 몸통(128px 폭 그림): 좌우 12px 여백, 끝은 높이 51px의 뾰족한 손톱 모양, 흰색 75%
constexpr double BAR_LN_INSET = 12.0 / 128.0;
constexpr double BAR_LN_TIP = 51.0 / 128.0;
constexpr double BAR_LN_ALPHA = 192.0 / 255.0;
// 판정선: 흰 심지와 위아래로 번지는 빛. 1px씩 쌓으며 BAR_JUDGE_CORE번째 줄이 judge_y에 온다
constexpr int BAR_JUDGE_CORE = 6;
constexpr double BAR_JUDGE_ALPHA[] = { 0.05, 0.13, 0.25, 0.39, 0.55, 0.83, 1.0, 1.0, 0.62, 0.47, 0.32, 0.18, 0.08, 0.02 };
constexpr double BAR_JUDGE_WHITE[] = { 0.0, 0.0, 0.0, 0.0, 0.0, 0.35, 0.95, 0.75, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0 };

constexpr int CIRCLE_LN_ARC_SEGS = 28;
constexpr int CIRCLE_FILL_SEGS = 36;

// 써클 스킨 롱노트 캡슐 외곽 정점 (시계 방향, 윗부분은 반원 꼬리 캡, 아랫부분은 헤드 원 중심 y에서 수평 종료)
PackedVector2Array build_circle_ln_polygon(double p_cx, double p_top_y, double p_bot_y, double p_r, bool p_round_bottom) {
	PackedVector2Array pts;
	const bool has_span = (p_bot_y - p_top_y) > 1e-4;
	for (int i = 0; i <= CIRCLE_LN_ARC_SEGS; i++) {
		const double a = Math_PI + Math_PI * ((double)i / (double)CIRCLE_LN_ARC_SEGS);
		pts.push_back(Vector2(p_cx + p_r * std::cos(a), p_top_y + p_r * std::sin(a)));
	}
	if (p_round_bottom) {
		const int start_i = has_span ? 0 : 1;
		const int end_i = has_span ? CIRCLE_LN_ARC_SEGS : (CIRCLE_LN_ARC_SEGS - 1);
		for (int i = start_i; i <= end_i; i++) {
			const double a = Math_PI * ((double)i / (double)CIRCLE_LN_ARC_SEGS);
			pts.push_back(Vector2(p_cx + p_r * std::cos(a), p_bot_y + p_r * std::sin(a)));
		}
	} else if (has_span) {
		pts.push_back(Vector2(p_cx + p_r, p_bot_y));
		pts.push_back(Vector2(p_cx - p_r, p_bot_y));
	}
	return pts;
}

PackedVector2Array build_circle_ln_outline(double p_cx, double p_top_y, double p_bot_y, double p_r, bool p_round_bottom) {
	if (p_round_bottom) {
		PackedVector2Array pts = build_circle_ln_polygon(p_cx, p_top_y, p_bot_y, p_r, true);
		if (!pts.is_empty()) {
			pts.push_back(pts[0]);
		}
		return pts;
	}
	PackedVector2Array pts;
	const bool has_span = (p_bot_y - p_top_y) > 1e-4;
	if (has_span) {
		pts.push_back(Vector2(p_cx - p_r, p_bot_y));
	}
	for (int i = 0; i <= CIRCLE_LN_ARC_SEGS; i++) {
		const double a = Math_PI + Math_PI * ((double)i / (double)CIRCLE_LN_ARC_SEGS);
		pts.push_back(Vector2(p_cx + p_r * std::cos(a), p_top_y + p_r * std::sin(a)));
	}
	if (has_span) {
		pts.push_back(Vector2(p_cx + p_r, p_bot_y));
	}
	return pts;
}

PackedVector2Array build_circle_polygon(double p_cx, double p_cy, double p_r) {
	PackedVector2Array pts;
	for (int i = 0; i < CIRCLE_FILL_SEGS; i++) {
		const double a = Math_TAU * ((double)i / (double)CIRCLE_FILL_SEGS);
		pts.push_back(Vector2(p_cx + p_r * std::cos(a), p_cy + p_r * std::sin(a)));
	}
	return pts;
}

PackedVector2Array clip_polygon_below_y(const PackedVector2Array &p_pts, double p_min_y) {
	PackedVector2Array out;
	const int n = p_pts.size();
	if (n < 3) {
		return out;
	}
	auto push_unique = [&](const Vector2 &p_v) {
		if (out.is_empty() || out[out.size() - 1].distance_squared_to(p_v) > 1e-4) {
			out.push_back(p_v);
		}
	};
	for (int i = 0; i < n; i++) {
		const Vector2 &a = p_pts[i];
		const Vector2 &b = p_pts[(i + 1) % n];
		const bool a_in = a.y >= p_min_y;
		const bool b_in = b.y >= p_min_y;
		if (a_in) {
			push_unique(a);
		}
		if (a_in != b_in) {
			const double dy = b.y - a.y;
			const double t = std::abs(dy) > 1e-9 ? (p_min_y - a.y) / dy : 0.0;
			push_unique(Vector2(a.x + (b.x - a.x) * t, p_min_y));
		}
	}
	if (out.size() >= 2 && out[0].distance_squared_to(out[out.size() - 1]) <= 1e-4) {
		out.resize(out.size() - 1);
	}
	return out;
}

void draw_clipped_polyline(CanvasItem *p_canvas, const PackedVector2Array &p_pts, double p_min_y, const Color &p_color, float p_width) {
	const int n = p_pts.size();
	if (n < 2) {
		return;
	}
	PackedVector2Array run;
	auto flush = [&]() {
		if (run.size() >= 2) {
			p_canvas->draw_polyline(run, p_color, p_width, true);
		}
		run.clear();
	};
	for (int i = 0; i + 1 < n; i++) {
		const Vector2 &a = p_pts[i];
		const Vector2 &b = p_pts[i + 1];
		const bool a_in = a.y >= p_min_y;
		const bool b_in = b.y >= p_min_y;
		if (a_in && b_in) {
			if (run.is_empty()) {
				run.push_back(a);
			}
			if (run[run.size() - 1].distance_squared_to(b) > 1e-4) {
				run.push_back(b);
			}
		} else if (a_in && !b_in) {
			const double dy = b.y - a.y;
			const double t = std::abs(dy) > 1e-9 ? (p_min_y - a.y) / dy : 0.0;
			const Vector2 ix(a.x + (b.x - a.x) * t, p_min_y);
			if (run.is_empty()) {
				run.push_back(a);
			}
			if (run[run.size() - 1].distance_squared_to(ix) > 1e-4) {
				run.push_back(ix);
			}
			flush();
		} else if (!a_in && b_in) {
			const double dy = b.y - a.y;
			const double t = std::abs(dy) > 1e-9 ? (p_min_y - a.y) / dy : 0.0;
			const Vector2 ix(a.x + (b.x - a.x) * t, p_min_y);
			run.push_back(ix);
			if (ix.distance_squared_to(b) > 1e-4) {
				run.push_back(b);
			}
		} else {
			flush();
		}
	}
	flush();
}

void draw_clipped_circle(CanvasItem *p_canvas, double p_cx, double p_cy, double p_r, double p_clip_y, const Color &p_col) {
	if (p_cy + p_r <= p_clip_y) {
		return;
	}
	if (p_cy - p_r >= p_clip_y) {
		p_canvas->draw_circle(Vector2(p_cx, p_cy), (float)p_r, p_col, true, -1.0f, true);
		return;
	}
	const PackedVector2Array poly = clip_polygon_below_y(build_circle_polygon(p_cx, p_cy, p_r), p_clip_y);
	if (poly.size() >= 3) {
		p_canvas->draw_colored_polygon(poly, p_col);
	}
}

void draw_bar_note(CanvasItem *p_canvas, double p_x, double p_bottom_y, double p_w, double p_clip_y, const Color &p_col) {
	const double top = std::max(p_bottom_y - std::min(BAR_NOTE_MAX_H, p_w * BAR_NOTE_ASPECT), p_clip_y);
	if (p_bottom_y > top) {
		p_canvas->draw_rect(Rect2(p_x, top, p_w, p_bottom_y - top), p_col);
	}
}

// 뾰족한 끝이 정확히 p_tail_y에 온다. 끝이 판정선에 닿는 순간이 떼는 타이밍이다
void draw_bar_long_note(CanvasItem *p_canvas, double p_x, double p_tail_y, double p_bottom_y, double p_w, double p_clip_y, const Color &p_col) {
	const double top = std::max(p_tail_y, p_clip_y);
	if (p_bottom_y - top < 0.5) {
		return;
	}
	const double cx = p_x + p_w * 0.5;
	const double half = p_w * (0.5 - BAR_LN_INSET);
	const double tip_h = p_w * BAR_LN_TIP;
	auto half_at = [&](double p_y) { return half * std::clamp((p_y - p_tail_y) / tip_h, 0.0, 1.0); };
	const double shoulder = p_tail_y + tip_h;
	const bool has_shoulder = shoulder > top && shoulder < p_bottom_y;
	const double top_half = half_at(top);
	const double bottom_half = half_at(p_bottom_y);
	PackedVector2Array pts;
	pts.push_back(Vector2(cx - bottom_half, p_bottom_y));
	if (has_shoulder) {
		pts.push_back(Vector2(cx - half, shoulder));
	}
	pts.push_back(Vector2(cx - top_half, top));
	if (top_half > 0.01) {
		pts.push_back(Vector2(cx + top_half, top));
	}
	if (has_shoulder) {
		pts.push_back(Vector2(cx + half, shoulder));
	}
	pts.push_back(Vector2(cx + bottom_half, p_bottom_y));
	p_canvas->draw_colored_polygon(pts, p_col);
	p_canvas->draw_polyline(pts, Color(0, 0, 0, BAR_LN_ALPHA), 1.6f, true);
}

void draw_bar_judge_line(CanvasItem *p_canvas, double p_x, double p_y, double p_w, const Color &p_glow) {
	for (int i = 0; i < (int)std::size(BAR_JUDGE_ALPHA); i++) {
		p_canvas->draw_rect(Rect2(p_x, p_y + i - BAR_JUDGE_CORE, p_w, 1.0),
				Color(p_glow.lerp(Color(1, 1, 1), BAR_JUDGE_WHITE[i]), BAR_JUDGE_ALPHA[i]));
	}
}

void draw_circle_long_note(CanvasItem *p_canvas, double p_cx, double p_raw_tail_y, double p_body_bottom, double p_clip_y, double p_circ_r) {
	if (p_body_bottom <= p_clip_y || p_body_bottom <= p_raw_tail_y) {
		return;
	}
	// 풀 지름(cap_r = circ_r) 중성 회색 롱노트 바디 + 얇은 밝은 회색 외곽선 + 반원 상단 캡
	const double cap_r = p_circ_r;
	const Color body_col(0.50f, 0.52f, 0.55f, 0.92f);
	const Color border_col(0.76f, 0.78f, 0.82f, 0.95f);
	const PackedVector2Array body_poly = clip_polygon_below_y(
			build_circle_ln_polygon(p_cx, p_raw_tail_y, p_body_bottom, cap_r, false), p_clip_y);
	if (body_poly.size() >= 3) {
		p_canvas->draw_colored_polygon(body_poly, body_col);
	}
	const PackedVector2Array border_line = build_circle_ln_outline(p_cx, p_raw_tail_y, p_body_bottom, cap_r - 0.8, false);
	draw_clipped_polyline(p_canvas, border_line, p_clip_y, border_col, 2.0f);
}

} // namespace

RhythmPlayfield::~RhythmPlayfield() {
	stop_poll_thread();
}

PackedStringArray RhythmPlayfield::get_audio_drivers(int p_output_mode) {
	return FmodKeysounds::list_output_drivers(p_output_mode);
}

void RhythmPlayfield::_bind_methods() {
	ClassDB::bind_static_method("RhythmPlayfield", D_METHOD("get_audio_drivers", "output_mode"), &RhythmPlayfield::get_audio_drivers, DEFVAL(0));
	ClassDB::bind_method(D_METHOD("start_section", "chart", "begin_ms", "end_ms"), &RhythmPlayfield::start_section);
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
	ClassDB::bind_method(D_METHOD("set_audio_device", "value"), &RhythmPlayfield::set_audio_device);
	ClassDB::bind_method(D_METHOD("get_audio_device"), &RhythmPlayfield::get_audio_device);
	ClassDB::bind_method(D_METHOD("set_dsp_buffer_size", "value"), &RhythmPlayfield::set_dsp_buffer_size);
	ClassDB::bind_method(D_METHOD("get_dsp_buffer_size"), &RhythmPlayfield::get_dsp_buffer_size);
	ClassDB::bind_method(D_METHOD("set_polling_rate_hz", "value"), &RhythmPlayfield::set_polling_rate_hz);
	ClassDB::bind_method(D_METHOD("get_polling_rate_hz"), &RhythmPlayfield::get_polling_rate_hz);
	ClassDB::bind_method(D_METHOD("set_visual_offset_ms", "value"), &RhythmPlayfield::set_visual_offset_ms);
	ClassDB::bind_method(D_METHOD("get_visual_offset_ms"), &RhythmPlayfield::get_visual_offset_ms);
	ClassDB::bind_method(D_METHOD("set_custom_keys", "value"), &RhythmPlayfield::set_custom_keys);
	ClassDB::bind_method(D_METHOD("get_custom_keys"), &RhythmPlayfield::get_custom_keys);
	ClassDB::bind_method(D_METHOD("set_note_skin", "value"), &RhythmPlayfield::set_note_skin);
	ClassDB::bind_method(D_METHOD("get_note_skin"), &RhythmPlayfield::get_note_skin);
	ClassDB::bind_method(D_METHOD("set_key_beam", "value"), &RhythmPlayfield::set_key_beam);
	ClassDB::bind_method(D_METHOD("get_key_beam"), &RhythmPlayfield::get_key_beam);
	ClassDB::bind_method(D_METHOD("set_note_shape", "value"), &RhythmPlayfield::set_note_shape);
	ClassDB::bind_method(D_METHOD("get_note_shape"), &RhythmPlayfield::get_note_shape);
	ClassDB::bind_method(D_METHOD("set_auto_play", "value"), &RhythmPlayfield::set_auto_play);
	ClassDB::bind_method(D_METHOD("get_auto_play"), &RhythmPlayfield::get_auto_play);
	ADD_PROPERTY(PropertyInfo(Variant::BOOL, "auto_play"), "set_auto_play", "get_auto_play");
	ADD_PROPERTY(PropertyInfo(Variant::INT, "audio_output_mode"), "set_audio_output_mode", "get_audio_output_mode");
	ADD_PROPERTY(PropertyInfo(Variant::STRING, "audio_device"), "set_audio_device", "get_audio_device");
	ADD_PROPERTY(PropertyInfo(Variant::INT, "dsp_buffer_size"), "set_dsp_buffer_size", "get_dsp_buffer_size");
	ADD_PROPERTY(PropertyInfo(Variant::INT, "polling_rate_hz"), "set_polling_rate_hz", "get_polling_rate_hz");
	ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "visual_offset_ms"), "set_visual_offset_ms", "get_visual_offset_ms");
	ADD_PROPERTY(PropertyInfo(Variant::PACKED_INT32_ARRAY, "custom_keys"), "set_custom_keys", "get_custom_keys");
	ADD_PROPERTY(PropertyInfo(Variant::INT, "note_skin"), "set_note_skin", "get_note_skin");
	ADD_PROPERTY(PropertyInfo(Variant::BOOL, "key_beam"), "set_key_beam", "get_key_beam");
	ADD_PROPERTY(PropertyInfo(Variant::INT, "note_shape"), "set_note_shape", "get_note_shape");

	ADD_SIGNAL(MethodInfo("judged", PropertyInfo(Variant::STRING, "judge"), PropertyInfo(Variant::FLOAT, "accuracy"), PropertyInfo(Variant::INT, "lane")));
	ADD_SIGNAL(MethodInfo("chart_finished"));
}

// 기호 키는 "Semicolon" 대신 ";"처럼 글자 그대로 보여 준다
static String key_label(Key p_key) {
	const int64_t code = (int64_t)p_key;
	if (code > 32 && code < 127) {
		return String::chr(code);
	}
	return OS::get_singleton()->get_keycode_string(p_key);
}

bool RhythmPlayfield::start(const Ref<RhythmChart> &p_chart) {
	return start_section(p_chart, 0, 0);
}

bool RhythmPlayfield::start_section(const Ref<RhythmChart> &p_chart, double begin_ms, double end_ms) {
	if (p_chart.is_null() || !p_chart->get_error().is_empty()) {
		return false;
	}
	stop();
	chart = p_chart;
	key_count = chart->get_key_count();
	has_scratch = chart->get_has_scratch();
	last_note_ms = 0;
	keys = default_keys(key_count);
	if (custom_keys.size() == key_count) {
		for (int i = 0; i < key_count; i++) {
			keys[i] = (Key)custom_keys[i];
		}
	}
	cached_key_labels.resize(key_count);
	for (int i = 0; i < key_count; i++) {
		cached_key_labels[i] = key_label(keys[i]);
	}
	held.assign(key_count, false);
	glow.assign(key_count, 0.0);
	rebuild_lane_colors();
	if (cached_font.is_null()) {
		cached_font = ThemeDB::get_singleton()->get_fallback_font();
	}
	lane_notes.assign(key_count, {});
	lane_cursor.assign(key_count, 0);
	notes.clear();
	const bool remap = lane_map.size() == key_count;
	for (const ChartNote &n : chart->get_notes()) {
		// Keep a hold intact when its head belongs to the selected section.
		if (end_ms > 0 && (n.time_ms < begin_ms || n.time_ms >= end_ms)) {
			continue;
		}
		last_note_ms = std::max(last_note_ms, std::max(n.time_ms, n.end_ms) - begin_ms);
		int lane = remap ? std::clamp((int)lane_map[n.lane], 0, key_count - 1) : n.lane;
		notes.push_back({ n.time_ms - begin_ms, n.end_ms - begin_ms, lane, n.sound, WAITING });
		lane_notes[lane].push_back((int)notes.size() - 1);
	}

	if (notes.empty()) {
		return false;
	}
	audio.set_output_mode(audio_output_mode);
	audio.set_output_device(audio_device);
	audio.set_dsp_buffer_length((unsigned int)std::clamp(dsp_buffer_size, 32, 1024));
	audio.set_volume((float)volume);
	failed_sounds = audio.start(chart, lead_in_ms, begin_ms);
	if (!audio.is_running()) {
		UtilityFunctions::push_error(audio.get_error());
		return false;
	}
	last_time_ms = -1e18;
	frame_time_ms = -lead_in_ms;
	finished_emitted = false;
	running = true;
	start_poll_thread();
	return true;
}

void RhythmPlayfield::set_volume(double p_v) {
	volume = std::clamp(p_v, 0.0, 1.0);
	audio.set_volume((float)volume);
}

void RhythmPlayfield::set_note_skin(int p_v) {
	note_skin = std::clamp(p_v, 0, 4);
	rebuild_lane_colors();
	queue_redraw();
}

void RhythmPlayfield::set_note_shape(int p_v) {
	note_shape = std::clamp(p_v, 0, 1);
	rebuild_lane_colors();
	queue_redraw();
}

void RhythmPlayfield::start_poll_thread() {
	stop_poll_thread();
#ifdef _WIN32
	if (auto_play || DisplayServer::get_singleton()->get_name() == "headless" || key_count <= 0) {
		return;
	}
	std::vector<int> vks;
	vks.reserve(key_count);
	lane_polled.assign(key_count, false);
	bool any_valid = false;
	for (int i = 0; i < key_count; i++) {
		int vk = godot_key_to_vk(keys[i]);
		vks.push_back(vk);
		lane_polled[i] = (vk != 0);
		any_valid = any_valid || (vk != 0);
	}
	if (!any_valid) {
		lane_polled.clear();
		return;
	}
	const int hz = std::clamp(polling_rate_hz, 1000, 8000);
	const double interval_sec = 1.0 / (double)hz;
	const std::vector<bool> init_prev = held;
	{
		std::lock_guard<std::mutex> lock(poll_mutex);
		poll_events.clear();
	}
	poll_active.store(true, std::memory_order_release);
	poll_thread = std::thread([this, vks, init_prev, interval_sec]() {
		timeBeginPeriod(1);
		std::vector<bool> prev = init_prev;
		if (prev.size() != vks.size()) {
			prev.assign(vks.size(), false);
		}
		LARGE_INTEGER freq = {};
		QueryPerformanceFrequency(&freq);
		const double inv_freq = freq.QuadPart > 0 ? 1.0 / (double)freq.QuadPart : 0.0;
		LARGE_INTEGER next_t = {};
		QueryPerformanceCounter(&next_t);
		const LONGLONG step_ticks = (LONGLONG)std::max(1.0, (double)freq.QuadPart * interval_sec);
		while (poll_active.load(std::memory_order_acquire)) {
			LARGE_INTEGER now = {};
			QueryPerformanceCounter(&now);
			HWND fg = GetForegroundWindow();
			DWORD fg_pid = 0;
			if (fg) {
				GetWindowThreadProcessId(fg, &fg_pid);
			}
			const bool focused = (fg != nullptr && fg_pid == GetCurrentProcessId());
			if (focused) {
				const uint64_t now_usec = Time::get_singleton()->get_ticks_usec();
				for (size_t i = 0; i < vks.size(); i++) {
					if (vks[i] == 0) {
						continue;
					}
					const bool down = (GetAsyncKeyState(vks[i]) & 0x8000) != 0;
					if (down != prev[i]) {
						prev[i] = down;
						std::lock_guard<std::mutex> lock(poll_mutex);
						poll_events.push_back({ (int)i, down, now_usec });
					}
				}
			}
			next_t.QuadPart += step_ticks;
			QueryPerformanceCounter(&now);
			if (now.QuadPart < next_t.QuadPart) {
				const double remain_ms = (double)(next_t.QuadPart - now.QuadPart) * inv_freq * 1000.0;
				if (remain_ms > 2.0) {
					std::this_thread::sleep_for(std::chrono::milliseconds(1));
				} else {
					std::this_thread::yield();
				}
			} else {
				next_t = now;
			}
		}
		timeEndPeriod(1);
	});
#endif
}

void RhythmPlayfield::stop_poll_thread() {
	poll_active.store(false, std::memory_order_release);
	if (poll_thread.joinable()) {
		poll_thread.join();
	}
	lane_polled.clear();
	std::lock_guard<std::mutex> lock(poll_mutex);
	poll_events.clear();
}

void RhythmPlayfield::drain_poll_events(double p_now_song_ms) {
#ifdef _WIN32
	std::vector<PollEvent> local;
	{
		std::lock_guard<std::mutex> lock(poll_mutex);
		if (poll_events.empty()) {
			return;
		}
		local.swap(poll_events);
	}
	const uint64_t now_usec = Time::get_singleton()->get_ticks_usec();
	for (const PollEvent &ev : local) {
		if (!running || paused || ev.lane < 0 || ev.lane >= key_count) {
			continue;
		}
		const double age_ms = now_usec > ev.usec
				? std::clamp((double)(now_usec - ev.usec) / 1000.0, 0.0, 40.0)
				: 0.0;
		const double ev_time_ms = p_now_song_ms - age_ms;
		if (ev.pressed && !held[ev.lane]) {
			held[ev.lane] = true;
			press(ev.lane, ev_time_ms);
		} else if (!ev.pressed && held[ev.lane]) {
			held[ev.lane] = false;
			release(ev.lane, ev_time_ms);
		}
	}
#else
	(void)p_now_song_ms;
#endif
}

void RhythmPlayfield::stop() {
	stop_poll_thread();
	running = false;
	paused = false;
	frame_time_ms = NAN;
	audio.stop();
}

void RhythmPlayfield::set_paused(bool p_paused) {
	if (!running || paused == p_paused) {
		return;
	}
	paused = p_paused;
	if (paused) {
		stop_poll_thread();
	}
	audio.set_paused(p_paused);
	if (paused || auto_play) {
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
	start_poll_thread();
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
	if (!running || paused || auto_play) {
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
#ifdef _WIN32
		// Windows 8000Hz 폴링 스레드가 활성화된 레인은 정확한 서브밀리초 타임스탬프(ev.usec)를 우선 사용한다.
		// _input()이 먼저 held[lane]을 덮어써서 폴링 스레드 이벤트를 무시하는 경합을 막는다.
		if (poll_active.load(std::memory_order_acquire) && lane < (int)lane_polled.size() && lane_polled[lane]) {
			drain_poll_events(t);
			get_viewport()->set_input_as_handled();
			return;
		}
#endif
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
	// 앞 노트를 놓친 상태에서 다음 노트를 정박에 쳤을 때 연쇄 BAD(노트 락)가 나지 않도록 더 가까운 노트를 우선 판정한다
	while (cursor + 1 < ids.size()) {
		Note &cur = notes[ids[cursor]];
		const Note &nxt = notes[ids[cursor + 1]];
		if (cur.state == WAITING && p_time > cur.time_ms &&
				std::fabs(p_time - nxt.time_ms) < std::fabs(p_time - cur.time_ms)) {
			cur.state = DONE;
			last_hit_error_ms = NAN;
			judge("MISS", 0.0f, p_lane);
			if (!running) {
				return;
			}
			cursor = skip_done(p_lane);
		} else {
			break;
		}
	}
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
	// 정확도: ±48ms 안이면 100%, 이후 22ms마다 10% 하락
	double d = diff / judge_scale;
	float rate = d <= PERFECT_MS ? 1.0f : std::max(0.1f, 1.0f - 0.1f * (float)std::ceil((d - PERFECT_MS) / STEP_MS));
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
	const double rel_scale = judge_scale * RELEASE_SCALE;
	const double signed_err = p_time - n.end_ms;
	const double diff = std::fabs(signed_err);
	if (diff > MISS_MS * rel_scale) {
		last_hit_error_ms = NAN;
		judge("MISS", 0.0f, p_lane); // 롱노트를 너무 일찍 떼거나 너무 늦게 뗌
		return;
	}
	last_hit_error_ms = NAN; // 롱노트 끝은 판정하되, 누른 시점의 FAST/SLOW 통계에서는 제외한다.
	const double d = diff / rel_scale;
	const float rate = d <= PERFECT_MS ? 1.0f : std::max(0.1f, 1.0f - 0.1f * (float)std::ceil((d - PERFECT_MS) / STEP_MS));
	if (diff <= PERFECT_MS * rel_scale) {
		judge("PERFECT", rate, p_lane);
	} else if (diff <= GREAT_MS * rel_scale) {
		judge("GREAT", rate, p_lane);
	} else {
		judge("GOOD", rate, p_lane);
	}
}

void RhythmPlayfield::_process(double p_delta) {
	bool any_glow = false;
	for (int lane = 0; lane < key_count; lane++) {
		glow[lane] = held[lane] && running ? 1.0 : std::max(0.0, glow[lane] - p_delta / GLOW_FADE_SEC);
		if (glow[lane] > 0.0) {
			any_glow = true;
		}
	}
	if (!running || paused) {
		if (any_glow) {
			queue_redraw();
		}
		return;
	}
	frame_time_ms = get_song_time_ms();
	drain_poll_events(frame_time_ms);
	if (!running) {
		return;
	}
	queue_redraw();
	audio.update();
	const double t = frame_time_ms;
	const double rel_miss_ms = MISS_MS * judge_scale * RELEASE_SCALE;
	bool all_done = true;
	for (int lane = 0; lane < key_count; lane++) {
		const std::vector<int> &ids = lane_notes[lane];
		size_t &cursor = lane_cursor[lane];
		while (cursor < ids.size()) {
			Note &n = notes[ids[cursor]];
			if (auto_play) {
				// 한 프레임에 시작과 끝이 모두 지나도 채보 시각으로 각각 판정한다.
				if (n.state == WAITING && t >= n.time_ms) {
					glow[lane] = 1.0;
					press(lane, n.time_ms);
					held[lane] = n.state == HOLDING;
				}
				if (running && n.state == HOLDING && t >= n.end_ms) {
					held[lane] = false;
					release(lane, n.end_ms);
				}
			} else if (n.state == HOLDING && t - n.end_ms > rel_miss_ms) {
				n.state = DONE;
				last_hit_error_ms = NAN;
				judge("MISS", 0.0f, lane); // 롱노트 끝을 지나도록 떼지 않음(오버홀드)
			} else if (n.state == WAITING && t - n.time_ms > MISS_MS * judge_scale) {
				n.state = DONE;
				last_hit_error_ms = NAN;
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
	const bool default_bar = note_shape == 0 && note_skin == 0;
	if (has_scratch && p_lane == 0) {
		return default_bar ? Color(0.298, 1.0, 0.208) : Color(0.95, 0.25, 0.35);
	}
	int keys_without_scratch = key_count - (has_scratch ? 1 : 0);
	int i = p_lane - (has_scratch ? 1 : 0);
	if (keys_without_scratch % 2 == 1 && i == keys_without_scratch / 2) {
		if (default_bar) {
			return Color(0.996, 0.827, 0.212);
		}
		return note_shape == 1 && note_skin == 0 ? Color(1.0, 0.90, 0.58) : Color(1.0, 0.8, 0.3); // 가운데 레인
	}
	int from_edge = std::min(i, keys_without_scratch - 1 - i);
	const bool outer = (from_edge % 2 == 0);
	if (note_shape == 1 && note_skin == 0) {
		// 기본 써클 스킨: 외곽 레인 순백(#FFFFFF), 내측 레인 파스텔 민트(#C6FBD2)
		return outer ? Color(1.0, 1.0, 1.0) : Color(0.7765, 0.9843, 0.8235);
	}
	switch (note_skin) {
		case 1: return outer ? Color(0.98, 0.92, 0.90) : Color(0.95, 0.24, 0.38); // 스칼렛
		case 2: return outer ? Color(0.84, 0.96, 1.0) : Color(0.32, 0.72, 1.0);   // 아이스 크리스탈
		case 3: return outer ? Color(1.0, 0.95, 0.78) : Color(1.0, 0.72, 0.22);   // 골드 아케이드
		case 4: return outer ? Color(0.42, 0.98, 0.82) : Color(0.96, 0.38, 0.88); // 네온 펄스
		default: return outer ? Color(1.0, 1.0, 1.0) : Color(0.208, 0.784, 1.0);  // 클래식 (R Skin)
	}
}

void RhythmPlayfield::rebuild_lane_colors() {
	cached_lane_colors.resize(key_count);
	for (int lane = 0; lane < key_count; lane++) {
		cached_lane_colors[lane] = lane_color(lane);
	}
	// 롱노트 몸통은 모든 레인이 스킨의 바깥 레인 색을 함께 쓴다
	cached_hold_color = lane_color(has_scratch && key_count > 1 ? 1 : 0);
}

void RhythmPlayfield::_draw() {
	if (key_count == 0) {
		return;
	}
	if ((int)cached_lane_colors.size() != key_count) {
		rebuild_lane_colors();
	}
	const double w = lane_width();
	const double x0 = field_center_x - w * key_count / 2.0;
	const double bottom = judge_y + 120.0;
	const bool is_circle = (note_shape == 1);
	const Color line_color = is_circle ? Color(0.20, 0.19, 0.23) : Color(0.3, 0.2, 0.25);
	const Color bg_idle = is_circle ? Color(0.045, 0.04, 0.055) : Color(0, 0, 0);
	const Color bg_lit = is_circle ? Color(0.13, 0.10, 0.14) : Color(0.07, 0.07, 0.09);
	const double circ_r = w * 0.45;

	for (int lane = 0; lane < key_count; lane++) {
		const double x = x0 + lane * w;
		const Color &lc = cached_lane_colors[lane];
		const Color lane_bg = key_beam ? bg_idle.lerp(bg_lit, glow[lane]) : bg_idle;
		draw_rect(Rect2(x, 0, w, bottom), lane_bg);
		if (key_beam && glow[lane] > 0.004) {
			const double beam_alpha = is_circle ? 0.22 : 0.34;
			for (int i = 0; i < 6; i++) {
				const double fade = 1.0 - i / 6.0;
				draw_rect(Rect2(x, judge_y - (i + 1) * 36, w, 36), Color(lc, beam_alpha * fade * fade * glow[lane]));
			}
		}
		if (is_circle || lane == 0) { // 바형 스킨은 레인 사이에 선이 없다
			draw_line(Vector2(x, 0), Vector2(x, bottom), line_color, is_circle ? 1.5 : 2.0);
		}
	}
	draw_line(Vector2(x0 + key_count * w, 0), Vector2(x0 + key_count * w, bottom), line_color, is_circle ? 1.5 : 2.0);
	if (is_circle) {
		for (int lane = 0; lane < key_count; lane++) {
			const Vector2 rc(x0 + (lane + 0.5) * w, judge_y);
			const Color &lc = cached_lane_colors[lane];
			const double press_t = held[lane] ? 1.0 : (key_beam ? glow[lane] : 0.0);
			const Color interior = Color(0.03, 0.03, 0.04, 0.94).lerp(lc, press_t);
			const Color ring_col = Color(0.45, 0.46, 0.49, 0.95).lerp(lc, press_t);
			draw_circle(rc, (float)(circ_r - 1.0), interior, true, -1.0f, true);
			draw_arc(rc, (float)(circ_r - 1.2), 0.0, Math_TAU, 48, ring_col, 2.6f, true);
		}
	} else {
		Color glow_col(1.0, 0.447, 0.824);
		switch (note_skin) {
			case 2: glow_col = Color(0.55, 0.92, 1.0); break;
			case 3: glow_col = Color(1.0, 0.8, 0.3); break;
			case 4: glow_col = Color(0.95, 0.38, 0.88); break;
			default: break;
		}
		draw_bar_judge_line(this, x0, judge_y, w * key_count, glow_col);
	}

	const double now_ms = std::isnan(frame_time_ms) ? get_song_time_ms() : frame_time_ms;
	const double t = now_ms - visual_offset_ms; // +면 노트가 늦게 보인다
	const double hide_y = judge_y * fade_in; // 이 위로는 노트를 그리지 않는다
	const double clip_y = std::max(0.0, hide_y);
	const double top_cull = -(circ_r + 16.0);
	const double bot_cull = bottom + circ_r + 16.0;
	for (int lane = 0; lane < key_count; lane++) {
		const double x = x0 + lane * w;
		const double cx = x + w * 0.5;
		const Color &c = cached_lane_colors[lane];
		const std::vector<int> &ids = lane_notes[lane];
		for (size_t k = lane_cursor[lane]; k < ids.size(); k++) {
			const Note &n = notes[ids[k]];
			if (n.state == DONE) {
				continue;
			}
			const double head_y = judge_y - (n.time_ms - t) * scroll_speed;
			if (head_y < top_cull) {
				break; // 이 뒤 노트는 화면 위쪽 밖
			}
			if (head_y > bot_cull && n.state != HOLDING) {
				continue;
			}
			if (n.end_ms > n.time_ms) {
				const double raw_tail_y = judge_y - (n.end_ms - t) * scroll_speed;
				const bool is_holding = (n.state == HOLDING);
				const double body_bottom = is_holding ? judge_y : head_y;
				if (is_circle) {
					draw_circle_long_note(this, cx, raw_tail_y, body_bottom, clip_y, circ_r);
					if (is_holding && raw_tail_y < judge_y) {
						// 홀드 중에는 수용체(judge_y) 위에 밝은 솔리드 헤드 원을 유지하고 끝점에 도달하면 사라져 떼기 타이밍을 명확히 알린다
						draw_clipped_circle(this, cx, judge_y, circ_r, clip_y, c);
					}
				} else {
					draw_bar_long_note(this, x, raw_tail_y, body_bottom, w, clip_y, Color(cached_hold_color, is_holding ? 0.95 : BAR_LN_ALPHA));
				}
			}
			if (n.state != HOLDING) {
				if (is_circle) {
					draw_clipped_circle(this, cx, head_y, circ_r, clip_y, c);
				} else {
					// 노트 하단 엣지를 정확히 head_y 에 맞춰 배속이 변해도 판정선과 싱크가 어긋나지 않게 한다.
					draw_bar_note(this, x, head_y, w, clip_y, c);
				}
			}
		}
	}

	if (cached_font.is_null()) {
		cached_font = ThemeDB::get_singleton()->get_fallback_font();
	}
	const double key_base_y = is_circle ? (judge_y + circ_r + 8.0) : (judge_y + 34.0);
	const double key_h = is_circle ? 22.0 : 24.0;
	for (int lane = 0; lane < key_count; lane++) {
		// 키 모양 버튼. 누르면 내려앉고 레인 색으로 켜진다
		const double x = x0 + lane * w;
		const double y = key_base_y + 3.0 * glow[lane];
		const Color cap = Color(0.2, 0.14, 0.2).lerp(cached_lane_colors[lane], glow[lane]);
		draw_rect(Rect2(x + 10, key_base_y + 4.0, w - 20, key_h + 2.0), line_color);
		draw_rect(Rect2(x + 10, y, w - 20, key_h), cap);
		const String label = lane < (int)cached_key_labels.size() ? cached_key_labels[lane] : key_label(keys[lane]);
		draw_string(cached_font, Vector2(x, y + (is_circle ? 16.0 : 18.0)), label, HORIZONTAL_ALIGNMENT_CENTER, w, 16,
				glow[lane] > 0.5 ? Color(0.08, 0.05, 0.1) : Color(1, 1, 1));
	}
}
