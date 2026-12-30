// Offline onset detector. Input is mono 16 kHz signed little-endian PCM.
// Each 5 ms frame yields positive log-spectral flux and energy in six bands.
#include <algorithm>
#include <array>
#include <cmath>
#include <complex>
#include <cstdint>
#include <fstream>
#include <vector>

int main(int argc, char **argv) {
    if (argc != 3) return 2;
    std::ifstream in(argv[1], std::ios::binary | std::ios::ate);
    if (!in || in.tellg() < 1024) return 1;
    std::vector<int16_t> samples(size_t(in.tellg()) / 2);
    in.seekg(0);
    if (!in.read(reinterpret_cast<char *>(samples.data()), samples.size()*2)) return 1;
    std::ofstream out(argv[2], std::ios::binary);
    constexpr int N = 512;
    using Complex = std::complex<float>;
    std::array<float, N> window{}, prev{};
    std::array<int, N> rev{};
    std::array<Complex, N> roots{}, x{};
    for (int i=0; i<N; ++i) {
        rev[i] = (rev[i/2] >> 1) | ((i & 1) * (N/2));
        roots[i] = std::polar(1.f, -6.28318530718f*i/N);
        window[i] = (1.f-roots[i].real())/65536.f;
    }
    for (int mid=0; mid<int(samples.size()); mid+=80) {
        for (int i=0; i<N; ++i) {
            const int t = mid + i - N/2;
            x[rev[i]] = t>=0 && t<int(samples.size()) ? samples[t]*window[i] : 0.f;
        }
        for (int k=1; k<N; k*=2)
            for (int i=0; i<N; i+=2*k)
                for (int j=0; j<k; ++j) {
                    Complex v = x[i+j+k]*roots[j*N/(2*k)];
                    x[i+j+k] = x[i+j]-v;
                    x[i+j] += v;
                }
        std::array<float,12> frame{};
        for (int j=1; j<N/2; ++j) {
            const int band = (j>5)+(j>12)+(j>25)+(j>50)+(j>100);
            float mag = std::abs(x[j]);
            float logmag = std::log1p(mag*5);
            frame[band] += std::max(0.f,logmag-prev[j]);
            frame[6+band] += mag;
            prev[j] = logmag;
        }
        out.write(reinterpret_cast<char *>(frame.data()), sizeof(frame));
    }
    return out ? 0 : 1;
}
