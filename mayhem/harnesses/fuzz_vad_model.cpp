// Silero VAD ggml model loader (whisper_vad_init_with_params) over an in-memory loader;
// on success, run speech detection on half a second of silence.
#include <cstddef>
#include <cstdint>
#include <cstring>
#include <vector>
#include "crispasr.h"

namespace {
struct mem_src {
    const uint8_t* p;
    size_t n, off;
};
size_t rd(void* c, void* out, size_t len) {
    mem_src* m = static_cast<mem_src*>(c);
    size_t k = len < m->n - m->off ? len : m->n - m->off;
    std::memcpy(out, m->p + m->off, k);
    m->off += k;
    return k;
}
bool eof(void* c) {
    mem_src* m = static_cast<mem_src*>(c);
    return m->off >= m->n;
}
void cl(void*) {}
void quiet(enum ggml_log_level, const char*, void*) {}
}  // namespace

extern "C" int LLVMFuzzerInitialize(int*, char***) {
    whisper_log_set(quiet, nullptr);
    return 0;
}

extern "C" int LLVMFuzzerTestOneInput(const uint8_t* data, size_t size) {
    mem_src m{data, size, 0};
    whisper_model_loader ld{&m, rd, eof, cl};
    whisper_vad_context_params p = whisper_vad_default_context_params();
    p.use_gpu = false;
    p.n_threads = 1;
    whisper_vad_context* v = whisper_vad_init_with_params(&ld, p);
    if (v) {
        std::vector<float> pcm(8000, 0.f);
        (void)whisper_vad_detect_speech(v, pcm.data(), (int)pcm.size());
        whisper_vad_free(v);
    }
    return 0;
}
