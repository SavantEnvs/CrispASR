// Legacy whisper ggml model loader (whisper_model_load: header, hparams, mel filters,
// vocab, tensor table) from an in-memory buffer, CPU only.
#include <cstddef>
#include <cstdint>
#include <vector>
#include "crispasr.h"

static void quiet(enum ggml_log_level, const char*, void*) {}

extern "C" int LLVMFuzzerInitialize(int*, char***) {
    whisper_log_set(quiet, nullptr);  // process-global, set once and never changed by inputs
    return 0;
}

extern "C" int LLVMFuzzerTestOneInput(const uint8_t* data, size_t size) {
    std::vector<uint8_t> buf(data, data + size);
    whisper_context_params cp = whisper_context_default_params();
    cp.use_gpu = false;
    cp.flash_attn = false;
    whisper_context* ctx = whisper_init_from_buffer_with_params_no_state(buf.data(), buf.size(), cp);
    if (ctx)
        whisper_free(ctx);
    return 0;
}
