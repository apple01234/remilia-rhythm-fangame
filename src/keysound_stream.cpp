#include "keysound_stream.h"

#include <godot_cpp/classes/audio_server.hpp>
#include <godot_cpp/classes/audio_stream_mp3.hpp>
#include <godot_cpp/classes/audio_stream_ogg_vorbis.hpp>
#include <godot_cpp/classes/audio_stream_wav.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

#include <algorithm>
#include <cmath>

using namespace godot;

namespace {

// 파일 내용(매직 바이트)으로 형식을 판단해 Godot 스트림으로 읽는다.
Ref<AudioStream> stream_from_bytes(const PackedByteArray &p_bytes) {
	if (p_bytes.size() < 4) {
		return Ref<AudioStream>();
	}
	const uint8_t *b = p_bytes.ptr();
	if (b[0] == 'R' && b[1] == 'I' && b[2] == 'F' && b[3] == 'F') {
		return AudioStreamWAV::load_from_buffer(p_bytes);
	}
	if (b[0] == 'O' && b[1] == 'g' && b[2] == 'g' && b[3] == 'S') {
		return AudioStreamOggVorbis::load_from_buffer(p_bytes);
	}
	if ((b[0] == 'I' && b[1] == 'D' && b[2] == '3') || (b[0] == 0xFF && (b[1] & 0xE0) == 0xE0)) {
		return AudioStreamMP3::load_from_buffer(p_bytes);
	}
	return Ref<AudioStream>();
}

// 스트림 전체를 AudioServer 믹스 레이트의 스테레오 float로 디코딩한다.
std::vector<float> decode(const PackedByteArray &p_bytes, double p_mix_rate) {
	std::vector<float> out;
	Ref<AudioStream> stream = stream_from_bytes(p_bytes);
	if (stream.is_null()) {
		return out;
	}
	Ref<AudioStreamPlayback> playback = stream->instantiate_playback();
	if (playback.is_null()) {
		return out;
	}
	const int32_t chunk = 4096;
	const size_t max_frames = (size_t)(p_mix_rate * 600.0); // 최대 10분
	playback->start(0.0);
	while (playback->is_playing() && out.size() / 2 < max_frames) {
		PackedVector2Array frames = playback->mix_audio(1.0f, chunk);
		const Vector2 *f = frames.ptr();
		for (int64_t i = 0; i < frames.size(); i++) {
			out.push_back(f[i].x);
			out.push_back(f[i].y);
		}
	}
	// 끝부분 무음 제거
	size_t end = out.size();
	while (end >= 2 && std::fabs(out[end - 1]) < 1e-5f && std::fabs(out[end - 2]) < 1e-5f) {
		end -= 2;
	}
	out.resize(end);
	return out;
}

} // namespace

int KeysoundStream::load_chart(const Ref<RhythmChart> &p_chart, double p_lead_in_ms) {
	shared = std::make_shared<MixerShared>();
	shared->mix_rate = AudioServer::get_singleton()->get_mix_rate();
	int failed = 0;
	for (const String &name : p_chart->get_sound_files()) {
		std::vector<float> pcm = decode(p_chart->read_asset(name), shared->mix_rate);
		if (pcm.empty()) {
			failed++;
		}
		shared->samples.push_back(std::move(pcm));
	}
	for (const ChartSound &s : p_chart->get_bgm()) {
		int64_t frame = (int64_t)std::llround((s.time_ms + p_lead_in_ms) / 1000.0 * shared->mix_rate);
		shared->schedule.push_back({ std::max<int64_t>(frame, 0), s.sound });
	}
	std::stable_sort(shared->schedule.begin(), shared->schedule.end(),
			[](const MixerShared::Scheduled &a, const MixerShared::Scheduled &b) { return a.frame < b.frame; });
	return failed;
}

void KeysoundStream::play_now(int p_sound) {
	MixerShared &s = *shared;
	size_t w = s.ring_write.load(std::memory_order_relaxed);
	if (w - s.ring_read.load(std::memory_order_acquire) >= MixerShared::RING) {
		return; // 가득 참: 소리 하나를 버린다
	}
	s.ring[w % MixerShared::RING] = p_sound;
	s.ring_write.store(w + 1, std::memory_order_release);
}

Ref<AudioStreamPlayback> KeysoundStream::_instantiate_playback() const {
	Ref<KeysoundPlayback> playback;
	playback.instantiate();
	playback->shared = shared;
	return playback;
}

double KeysoundPlayback::_get_playback_position() const {
	return (double)shared->frames_mixed.load(std::memory_order_acquire) / shared->mix_rate;
}

void KeysoundPlayback::add_voice(int p_sound, int32_t p_delay) {
	if (p_sound < 0 || p_sound >= (int)shared->samples.size() || shared->samples[p_sound].empty()) {
		return;
	}
	if (voices.size() >= MAX_VOICES) {
		voices.erase(voices.begin()); // 가장 오래된 소리를 끊는다
	}
	voices.push_back({ p_sound, 0, p_delay });
}

int32_t KeysoundPlayback::_mix(AudioFrame *p_buffer, float p_rate_scale, int32_t p_frames) {
	for (int32_t i = 0; i < p_frames; i++) {
		p_buffer[i] = { 0.0f, 0.0f };
	}
	if (!playing) {
		return p_frames;
	}
	MixerShared &s = *shared;
	const int64_t base = s.frames_mixed.load(std::memory_order_relaxed);

	// 키 입력으로 요청된 소리는 이번 버퍼 처음부터
	size_t r = s.ring_read.load(std::memory_order_relaxed);
	const size_t w = s.ring_write.load(std::memory_order_acquire);
	for (; r != w; r++) {
		add_voice(s.ring[r % MixerShared::RING], 0);
	}
	s.ring_read.store(r, std::memory_order_release);

	// 예약된 소리는 샘플 단위 위치에서 시작
	while (next_scheduled < s.schedule.size() && s.schedule[next_scheduled].frame < base + p_frames) {
		const MixerShared::Scheduled &e = s.schedule[next_scheduled++];
		add_voice(e.sound, (int32_t)std::max<int64_t>(0, e.frame - base));
	}

	for (size_t v = 0; v < voices.size();) {
		Voice &voice = voices[v];
		const std::vector<float> &pcm = s.samples[voice.sound];
		const size_t total = pcm.size() / 2;
		for (int32_t i = voice.delay; i < p_frames && voice.pos < total; i++, voice.pos++) {
			p_buffer[i].left += pcm[voice.pos * 2];
			p_buffer[i].right += pcm[voice.pos * 2 + 1];
		}
		voice.delay = 0;
		if (voice.pos >= total) {
			voices.erase(voices.begin() + v);
		} else {
			v++;
		}
	}

	s.frames_mixed.store(base + p_frames, std::memory_order_release);
	return p_frames;
}
