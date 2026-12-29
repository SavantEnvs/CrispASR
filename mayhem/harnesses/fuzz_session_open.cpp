// crispasr_session_open on a fuzzed model file: GGUF architecture detection and the
// per-backend model loaders (tensor tables, vocab KVs), plus the legacy whisper path.
// The API takes a path, so the input goes to a scratch file in the (writable) cwd.
#include <cstddef>
#include <cstdint>
#include <cstdio>
#include "crispasr.h"
#include "crispasr_session.h"

static void quiet(enum ggml_log_level, const char*, void*) {}

extern "C" int LLVMFuzzerInitialize(int*, char***) {
    whisper_log_set(quiet, nullptr);
    return 0;
}

extern "C" int LLVMFuzzerTestOneInput(const uint8_t* data, size_t size) {
    const char* path = "crispasr_fuzz_model.gguf";
    FILE* f = std::fopen(path, "wb");
    if (!f)
        return 0;
    if (size)
        std::fwrite(data, 1, size, f);
    std::fclose(f);
    crispasr_session* s = crispasr_session_open(path, 1);
    if (s)
        crispasr_session_close(s);
    std::remove(path);
    return 0;
}
