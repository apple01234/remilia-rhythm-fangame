#pragma once

#include "rhythm_chart.h"

#include <godot_cpp/classes/audio_stream.hpp>
#include <godot_cpp/classes/audio_stream_playback.hpp>

#include <array>
#include <atomic>
#include <memory>
#include <vector>

namespace godot {

// 메인 스레드와 오디오 스레드가 공유하는 데이터.
// samples와 schedule은 재생 시작 전에만 쓰고, 재생 중에는 읽기만 한다.
struct MixerShared {
	struct Scheduled {
		int64_t frame;
		int sound;
	};

	std::vector<std::vector<float>> samples; // 스테레오 인터리브, AudioServer 믹스 레이트
	std::vector<Scheduled> schedule; // frame 순 정렬 (BGM, osu 곡 오디오)
	double mix_rate = 44100.0;
	std::atomic<int64_t> frames_mixed{ 0 };

	// 키를 눌렀을 때 바로 낼 소리. 메인 스레드가 쓰고 오디오 스레드가 읽는 단일 생산자/소비자 링 버퍼.
	static constexpr size_t RING = 256;
	std::array<int, RING> ring{};
	std::atomic<size_t> ring_write{ 0 };
	std::atomic<size_t> ring_read{ 0 };
};

// 채보의 곡 오디오와 키음을 샘플 단위로 정확하게 섞는 스트림.
// 섞은 프레임 수가 곧 곡 시간의 기준 시계가 된다.
class KeysoundStream : public AudioStream {
	GDCLASS(KeysoundStream, AudioStream)

public:
	// 채보의 모든 소리를 디코딩하고 BGM을 예약한다. 앞에 lead_in_ms 만큼 무음을 둔다.
	// 반환값: 읽지 못한 소리 파일 수
	int load_chart(const Ref<RhythmChart> &p_chart, double p_lead_in_ms);
	void play_now(int p_sound);
	int64_t get_frames_mixed() const { return shared->frames_mixed.load(std::memory_order_acquire); }
	double get_mix_rate() const { return shared->mix_rate; }

	Ref<AudioStreamPlayback> _instantiate_playback() const override;
	String _get_stream_name() const override { return "KeysoundStream"; }
	double _get_length() const override { return 0.0; }
	bool _is_monophonic() const override { return true; }

protected:
	static void _bind_methods() {}

private:
	std::shared_ptr<MixerShared> shared = std::make_shared<MixerShared>();
};

class KeysoundPlayback : public AudioStreamPlayback {
	GDCLASS(KeysoundPlayback, AudioStreamPlayback)

public:
	std::shared_ptr<MixerShared> shared;

	void _start(double p_from_pos) override { playing = true; }
	void _stop() override { playing = false; }
	bool _is_playing() const override { return playing; }
	double _get_playback_position() const override;
	int32_t _mix(AudioFrame *p_buffer, float p_rate_scale, int32_t p_frames) override;

protected:
	static void _bind_methods() {}

private:
	struct Voice {
		int sound;
		size_t pos;
		int32_t delay; // 이번 버퍼에서 시작할 위치
	};
	static constexpr size_t MAX_VOICES = 256;

	std::vector<Voice> voices;
	size_t next_scheduled = 0;
	bool playing = false;

	void add_voice(int p_sound, int32_t p_delay);
};

} // namespace godot
