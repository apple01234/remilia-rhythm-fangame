#pragma once

#include "rhythm_chart.h"

#include <fmod.h>

#include <vector>

namespace godot {

// FMOD Core로 채보의 곡 오디오와 키음을 재생한다.
// BGM은 FMOD DSP 클럭에 샘플 단위로 예약하고, 같은 클럭을 곡 시간의 기준으로 쓴다.
// 모든 함수는 메인 스레드에서 부른다.
class FmodKeysounds {
public:
	enum OutputMode : int {
		OUTPUT_AUTO = 0,
		OUTPUT_WASAPI = 1,
		OUTPUT_ASIO = 2,
	};

	~FmodKeysounds();

	// 채보의 모든 소리를 읽고 재생을 시작한다. 앞에 lead_in_ms 만큼 무음을 둔다.
	// 반환값: 읽지 못한 소리 파일 수. FMOD를 시작하지 못하면 get_error()가 채워진다.
	int start(const Ref<RhythmChart> &p_chart, double p_lead_in_ms, double begin_ms);
	void stop();
	void play_now(int p_sound);
	// 곡과 키음을 함께 멈추고 잇는다. 멈춘 동안에는 get_time_sec()도 그대로다.
	void set_paused(bool p_paused);
	// 타격음. 곡과 같은 출력 장치로 바로 낸다. 16비트 PCM, start() 전에 등록한다. 반환값: 번호
	int add_hit_sound(const PackedByteArray &p_pcm16, int p_rate, int p_channels);
	bool play_hit_sound(int p_index, float p_volume);
	// 매 프레임: 다가오는 BGM을 예약하고 FMOD를 업데이트한다.
	void update();
	// 재생 시작부터 지금 들리는 위치까지의 시간(초)
	double get_time_sec() const;
	bool is_running() const { return system != nullptr; }
	// 0~1. 시작 전에 정해 두어도 된다
	void set_volume(float p_volume);
	void set_output_mode(int p_mode) { output_mode = p_mode; }
	int get_output_mode() const { return output_mode; }
	void set_output_device(const String &p_name) { preferred_device = p_name; }
	String get_output_device() const { return preferred_device; }
	void set_dsp_buffer_length(unsigned int p_len) { dsp_buffer_length = p_len; }
	unsigned int get_dsp_buffer_length() const { return dsp_buffer_length; }
	String get_active_output_name() const { return active_output_name; }
	String get_error() const { return error; }
	static PackedStringArray list_output_drivers(int p_output_mode);

private:
	struct Scheduled {
		unsigned long long clock;
		int sound;
		unsigned int seek_ms;
	};
	struct HitSound {
		PackedByteArray pcm;
		int rate;
		int channels;
		FMOD_SOUND *sound;
	};

	FMOD_SYSTEM *system = nullptr;
	FMOD_CHANNELGROUP *master = nullptr;
	FMOD_CHANNELGROUP *song = nullptr; // 곡과 키음. 멈추면 이 그룹의 클럭과 예약도 같이 멈춘다
	std::vector<FMOD_SOUND *> sounds;
	std::vector<HitSound> hit_sounds;
	std::vector<Scheduled> schedule; // clock 순
	size_t next_scheduled = 0;
	unsigned long long start_clock = 0;
	double rate = 48000.0;
	unsigned int block = 256; // DSP 버퍼 한 블록의 샘플 수
	unsigned int dsp_buffer_length = 256;
	int output_mode = OUTPUT_AUTO;
	String preferred_device;
	String active_output_name = "AUTO";
	double latency_sec = 0.0;
	String error;
	float volume = 1.0f;
	bool paused_state = false;

	// 클럭은 블록 단위로만 올라가므로, 블록 사이는 실제 시간으로 메운다.
	mutable unsigned long long last_clock = 0;
	mutable uint64_t last_clock_usec = 0;

	bool init_system();
	void create_hit_sounds();
	unsigned long long read_clock() const;
};

} // namespace godot
