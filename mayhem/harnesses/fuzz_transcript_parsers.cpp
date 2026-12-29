// Transcript / sidecar text parsers used by the CLI align and --vad-import paths:
// SRT cues, JSON segments, aligner word tokenisers, serialized VAD slices.
#include <cstddef>
#include <cstdint>
#include <string>
#include <vector>
#include "crispasr_aligner.h"
#include "crispasr_vad.h"

extern "C" int LLVMFuzzerTestOneInput(const uint8_t* data, size_t size) {
    std::string s(reinterpret_cast<const char*>(data), size);
    (void)crispasr_parse_srt_cues(s);
    (void)crispasr_parse_json_segments(s);
    (void)crispasr_tokenise_align_words(s);
    (void)crispasr_tokenise_align_display_words(s);
    std::vector<crispasr_audio_slice> slices;
    int sr = 0;
    float chunk = 0.f;
    bool raw = false;
    (void)crispasr_parse_vad_slices(s, slices, &sr, &chunk, &raw);
    return 0;
}
