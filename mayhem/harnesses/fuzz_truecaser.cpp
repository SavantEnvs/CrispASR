// Truecaser binary model reader (crispasr_truecase_init) + processing over loaded tables.
#include <cstddef>
#include <cstdint>
#include <cstdio>
#include "crispasr_session.h"

extern "C" int LLVMFuzzerTestOneInput(const uint8_t* data, size_t size) {
    const char* path = "crispasr_fuzz_truecase.bin";
    FILE* f = std::fopen(path, "wb");
    if (!f)
        return 0;
    if (size)
        std::fwrite(data, 1, size, f);
    std::fclose(f);
    void* tc = crispasr_truecase_init(path);
    if (tc) {
        const char* out = crispasr_truecase_process(tc, "hello from new york, said john. the end");
        if (out)
            crispasr_truecase_free_text(out);
        crispasr_truecase_free(tc);
    }
    std::remove(path);
    return 0;
}
