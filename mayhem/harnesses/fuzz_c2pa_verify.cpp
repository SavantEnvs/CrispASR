// C2PA manifest verification over a fuzzed audio file (WAV/MP3/M4A/FLAC auto-detected):
// container walk, JUMBF box tree, CBOR manifest, COSE signature.
#include <cstddef>
#include <cstdint>
#include "c2pa_audio.h"

extern "C" int LLVMFuzzerTestOneInput(const uint8_t* data, size_t size) {
    (void)c2pa_audio_verify(data, size);
    return 0;
}
