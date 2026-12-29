// glint in-memory audio decode: auto-detect (MP3, AAC ADTS, Ogg-Opus, Ogg-Vorbis, FLAC, WAV)
// plus the resampler, and the standalone WAV reader. Buffer API, no files.
#include <cstddef>
#include <cstdint>
#include "glint/glint.h"

extern "C" int LLVMFuzzerTestOneInput(const uint8_t* data, size_t size) {
    if (size < 1 || size > 4u * 1024u * 1024u)
        return -1;
    const uint8_t mode = data[0];
    const uint8_t* p = data + 1;
    const int len = (int)(size - 1);
    static const int rates[4] = {0, 16000, 48000, 8000};
    int sr = 0, ch = 0, frames = 0;
    void* out = glint_decode_audio_ex(p, len, rates[(mode >> 1) & 3], mode & 1, &sr, &ch, &frames);
    glint_free(out);
    sr = ch = frames = 0;
    float* w = glint_wav_read(p, len, &sr, &ch, &frames);
    glint_free(w);
    return 0;
}
