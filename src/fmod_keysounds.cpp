#include "fmod_keysounds.h"

#include <fmod_errors.h>

#include <godot_cpp/classes/time.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

#include <algorithm>
#include <cmath>

using namespace godot;

namespace {

constexpr int DSP_BUFFER_COUNT = 4;
constexpr int SOFTWARE_CHANNELS = 256; // 동시에 실제로 섞는 소리 수
constexpr int MAX_CHANNELS = 1024;
constexpr double LOOKAHEAD_SEC = 0.5; // BGM을 이만큼 앞서 예약한다

String fmod_error(const char *p_what, FMOD_RESULT p_result) {
	return String("FMOD ") + p_what + ": " + FMOD_ErrorString(p_result);
}

String output_type_name(FMOD_OUTPUTTYPE p_type) {
	switch (p_type) {
		case FMOD_OUTPUTTYPE_ASIO: return "ASIO";
		case FMOD_OUTPUTTYPE_WASAPI: return "WASAPI";
		case FMOD_OUTPUTTYPE_COREAUDIO: return "CoreAudio";
		case FMOD_OUTPUTTYPE_PULSEAUDIO: return "PulseAudio";
		case FMOD_OUTPUTTYPE_ALSA: return "ALSA";
		case FMOD_OUTPUTTYPE_NOSOUND: return "NOSOUND";
		default: return "AUTO";
	}
}

} // namespace

FmodKeysounds::~FmodKeysounds() {
	stop();
}

PackedStringArray FmodKeysounds::list_output_drivers(int p_output_mode) {
	PackedStringArray out;
	out.push_back(String::utf8("시스템 기본 장치"));
	FMOD_SYSTEM *tmp = nullptr;
	if (FMOD_System_Create(&tmp, FMOD_VERSION) != FMOD_OK || tmp == nullptr) {
		return out;
	}
	if (p_output_mode == OUTPUT_ASIO) {
		if (FMOD_System_SetOutput(tmp, FMOD_OUTPUTTYPE_ASIO) != FMOD_OK) {
			FMOD_System_SetOutput(tmp, FMOD_OUTPUTTYPE_WASAPI);
		}
	} else if (p_output_mode == OUTPUT_WASAPI) {
		FMOD_System_SetOutput(tmp, FMOD_OUTPUTTYPE_WASAPI);
	}
	int num_drivers = 0;
	if (FMOD_System_GetNumDrivers(tmp, &num_drivers) == FMOD_OK) {
		for (int i = 0; i < num_drivers; i++) {
			char name_buf[256] = {};
			if (FMOD_System_GetDriverInfo(tmp, i, name_buf, (int)sizeof(name_buf), nullptr, nullptr, nullptr, nullptr) == FMOD_OK) {
				String dname = String::utf8(name_buf).strip_edges();
				if (!dname.is_empty() && !out.has(dname)) {
					out.push_back(dname);
				}
			}
		}
	}
	FMOD_System_Release(tmp);
	return out;
}

bool FmodKeysounds::init_system() {
	const unsigned int req_buf = std::clamp(dsp_buffer_length, 32u, 1024u);
	const String default_label = String::utf8("시스템 기본 장치");
	auto try_init = [&](FMOD_OUTPUTTYPE p_out) -> FMOD_RESULT {
		if (system != nullptr) {
			FMOD_System_Release(system);
			system = nullptr;
		}
		FMOD_RESULT res = FMOD_System_Create(&system, FMOD_VERSION);
		if (res != FMOD_OK) {
			system = nullptr;
			return res;
		}
		if (p_out != FMOD_OUTPUTTYPE_AUTODETECT) {
			res = FMOD_System_SetOutput(system, p_out);
			if (res != FMOD_OK) {
				FMOD_System_Release(system);
				system = nullptr;
				return res;
			}
		}
		if (!preferred_device.is_empty() && preferred_device != default_label) {
			int num_drivers = 0;
			if (FMOD_System_GetNumDrivers(system, &num_drivers) == FMOD_OK) {
				for (int i = 0; i < num_drivers; i++) {
					char name_buf[256] = {};
					if (FMOD_System_GetDriverInfo(system, i, name_buf, (int)sizeof(name_buf), nullptr, nullptr, nullptr, nullptr) == FMOD_OK) {
						if (String::utf8(name_buf).strip_edges() == preferred_device) {
							FMOD_System_SetDriver(system, i);
							break;
						}
					}
				}
			}
		}
		FMOD_System_SetDSPBufferSize(system, req_buf, DSP_BUFFER_COUNT);
		FMOD_System_SetSoftwareChannels(system, SOFTWARE_CHANNELS);
		res = FMOD_System_Init(system, MAX_CHANNELS, FMOD_INIT_NORMAL, nullptr);
		if (res != FMOD_OK) {
			FMOD_System_Release(system);
			system = nullptr;
		}
		return res;
	};

	FMOD_RESULT r = FMOD_ERR_INITIALIZATION;
	if (output_mode == OUTPUT_ASIO) {
		r = try_init(FMOD_OUTPUTTYPE_ASIO);
		if (r != FMOD_OK) {
			UtilityFunctions::push_warning(fmod_error("ASIO Init", r) + String::utf8(" -> WASAPI/기본 출력으로 전환합니다"));
			r = try_init(FMOD_OUTPUTTYPE_WASAPI);
		}
	} else if (output_mode == OUTPUT_WASAPI) {
		r = try_init(FMOD_OUTPUTTYPE_WASAPI);
		if (r != FMOD_OK) {
			UtilityFunctions::push_warning(fmod_error("WASAPI Init", r) + String::utf8(" -> 기본 출력으로 전환합니다"));
		}
	}
	if (r != FMOD_OK) {
		r = try_init(FMOD_OUTPUTTYPE_AUTODETECT);
	}
	if (r != FMOD_OK) {
		// 출력 장치가 없는 경우(서버, 자동 테스트): 소리 없이 시계만 실제 시간으로 돈다
		UtilityFunctions::push_warning(fmod_error("Init", r) + String::utf8(" -> 소리 없이 진행합니다"));
		r = try_init(FMOD_OUTPUTTYPE_NOSOUND);
		if (r != FMOD_OK) {
			error = fmod_error("Init", r);
			return false;
		}
	}

	FMOD_OUTPUTTYPE actual_out = FMOD_OUTPUTTYPE_AUTODETECT;
	FMOD_System_GetOutput(system, &actual_out);
	active_output_name = output_type_name(actual_out);

	int sample_rate = 48000;
	FMOD_System_GetSoftwareFormat(system, &sample_rate, nullptr, nullptr);
	int count = DSP_BUFFER_COUNT;
	FMOD_System_GetDSPBufferSize(system, &block, &count);
	rate = (double)sample_rate;
	// 섞은 소리가 실제로 들리기까지 대기하는 버퍼 길이 (FMOD DSP 링버퍼 + OS 공유 믹서 지연)
	double os_mixer_sec = 0.0;
	if (actual_out == FMOD_OUTPUTTYPE_WASAPI || actual_out == FMOD_OUTPUTTYPE_PULSEAUDIO) {
		os_mixer_sec = 0.015;
	}
	latency_sec = (double)block * count / rate + os_mixer_sec;
	FMOD_System_GetMasterChannelGroup(system, &master);
	FMOD_ChannelGroup_SetVolume(master, volume);
	r = FMOD_System_CreateChannelGroup(system, "song", &song);
	if (r != FMOD_OK) {
		error = fmod_error("CreateChannelGroup", r);
		stop();
		return false;
	}
	return true;
}

void FmodKeysounds::create_hit_sounds() {
	for (HitSound &h : hit_sounds) {
		FMOD_CREATESOUNDEXINFO info = {};
		info.cbsize = sizeof(info);
		info.length = (unsigned int)h.pcm.size();
		info.numchannels = h.channels;
		info.defaultfrequency = h.rate;
		info.format = FMOD_SOUND_FORMAT_PCM16;
		FMOD_MODE mode = FMOD_OPENMEMORY | FMOD_OPENRAW | FMOD_CREATESAMPLE | FMOD_LOOP_OFF | FMOD_2D;
		if (FMOD_System_CreateSound(system, (const char *)h.pcm.ptr(), mode, &info, &h.sound) != FMOD_OK) {
			h.sound = nullptr;
		}
	}
}

unsigned long long FmodKeysounds::read_clock() const {
	unsigned long long dsp = 0;
	unsigned long long parent = 0;
	FMOD_ChannelGroup_GetDSPClock(song, &dsp, &parent);
	return dsp;
}

int FmodKeysounds::start(const Ref<RhythmChart> &p_chart, double p_lead_in_ms, double begin_ms) {
	stop();
	error = "";
	if (!init_system()) {
		return 0;
	}

	int failed = 0;
	for (const String &name : p_chart->get_sound_files()) {
		PackedByteArray bytes = p_chart->read_asset(name);
		FMOD_SOUND *sound = nullptr;
		if (!bytes.is_empty()) {
			FMOD_CREATESOUNDEXINFO info = {};
			info.cbsize = sizeof(info);
			info.length = (unsigned int)bytes.size();
			// 미리 PCM으로 풀어 두어서 재생할 때 디코딩 지연이 없게 한다
			FMOD_MODE mode = FMOD_OPENMEMORY | FMOD_CREATESAMPLE | FMOD_LOOP_OFF | FMOD_2D;
			if (FMOD_System_CreateSound(system, (const char *)bytes.ptr(), mode, &info, &sound) != FMOD_OK) {
				sound = nullptr;
			}
		}
		if (sound == nullptr) {
			failed++;
		}
		sounds.push_back(sound);
	}
	create_hit_sounds();

	// 소리를 모두 읽은 뒤의 클럭을 0초로 잡는다
	start_clock = read_clock();
	for (const ChartSound &s : p_chart->get_bgm()) {
		double delay = s.time_ms + p_lead_in_ms - begin_ms;
		double frames = std::max(0.0, delay / 1000.0 * rate);
		schedule.push_back({ start_clock + (unsigned long long)std::llround(frames), s.sound, (unsigned int)std::max(0.0, -delay) });
	}
	std::stable_sort(schedule.begin(), schedule.end(),
			[](const Scheduled &a, const Scheduled &b) { return a.clock < b.clock; });
	last_clock = start_clock;
	last_clock_usec = Time::get_singleton()->get_ticks_usec();
	paused_state = false;
	update();
	return failed;
}

void FmodKeysounds::stop() {
	if (system != nullptr) {
		FMOD_System_Release(system); // 이 시스템으로 만든 소리도 모두 해제된다
	}
	system = nullptr;
	master = nullptr;
	song = nullptr;
	paused_state = false;
	for (HitSound &h : hit_sounds) {
		h.sound = nullptr;
	}
	sounds.clear();
	schedule.clear();
	next_scheduled = 0;
}

void FmodKeysounds::set_volume(float p_volume) {
	volume = p_volume;
	if (master != nullptr) {
		FMOD_ChannelGroup_SetVolume(master, volume);
	}
}

void FmodKeysounds::play_now(int p_sound) {
	if (system == nullptr || p_sound < 0 || p_sound >= (int)sounds.size() || sounds[p_sound] == nullptr) {
		return;
	}
	FMOD_System_PlaySound(system, sounds[p_sound], song, false, nullptr);
}

void FmodKeysounds::set_paused(bool p_paused) {
	if (song != nullptr) {
		paused_state = p_paused;
		FMOD_ChannelGroup_SetPaused(song, p_paused);
		FMOD_System_Update(system);
		last_clock = read_clock();
		last_clock_usec = Time::get_singleton()->get_ticks_usec();
	}
}

int FmodKeysounds::add_hit_sound(const PackedByteArray &p_pcm16, int p_rate, int p_channels) {
	hit_sounds.push_back({ p_pcm16, p_rate, p_channels, nullptr });
	return (int)hit_sounds.size() - 1;
}

bool FmodKeysounds::play_hit_sound(int p_index, float p_volume) {
	if (system == nullptr || p_index < 0 || p_index >= (int)hit_sounds.size() || hit_sounds[p_index].sound == nullptr) {
		return false;
	}
	FMOD_CHANNEL *channel = nullptr;
	if (FMOD_System_PlaySound(system, hit_sounds[p_index].sound, nullptr, true, &channel) != FMOD_OK) {
		return false;
	}
	FMOD_Channel_SetVolume(channel, p_volume);
	return FMOD_Channel_SetPaused(channel, false) == FMOD_OK;
}

void FmodKeysounds::update() {
	if (system == nullptr) {
		return;
	}
	const unsigned long long horizon = read_clock() + (unsigned long long)(LOOKAHEAD_SEC * rate);
	while (next_scheduled < schedule.size() && schedule[next_scheduled].clock < horizon) {
		const Scheduled &e = schedule[next_scheduled++];
		if (e.sound < 0 || e.sound >= (int)sounds.size() || sounds[e.sound] == nullptr) {
			continue;
		}
		// 멈춘 상태로 만들고 시작 클럭을 정한 뒤 풀어야 정확한 위치에서 시작한다
		FMOD_CHANNEL *channel = nullptr;
		if (FMOD_System_PlaySound(system, sounds[e.sound], song, true, &channel) == FMOD_OK) {
			if (e.seek_ms > 0 && FMOD_Channel_SetPosition(channel, e.seek_ms, FMOD_TIMEUNIT_MS) != FMOD_OK) {
				FMOD_Channel_Stop(channel);
				continue;
			}
			FMOD_Channel_SetDelay(channel, e.clock, 0, false);
			FMOD_Channel_SetPaused(channel, false);
		}
	}
	FMOD_System_Update(system);
}

double FmodKeysounds::get_time_sec() const {
	if (system == nullptr) {
		return 0.0;
	}
	if (paused_state) {
		return (double)(last_clock - start_clock) / rate - latency_sec;
	}
	const unsigned long long clock = read_clock();
	const uint64_t usec = Time::get_singleton()->get_ticks_usec();
	if (clock != last_clock) {
		last_clock = clock;
		last_clock_usec = usec;
	}
	const double elapsed_sec = usec > last_clock_usec ? (double)(usec - last_clock_usec) / 1e6 : 0.0;
	const double since = std::min(elapsed_sec, (double)block / rate);
	return (double)(clock - start_clock) / rate + since - latency_sec;
}
