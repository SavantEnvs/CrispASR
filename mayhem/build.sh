#!/usr/bin/env bash
# mayhem/build.sh — CrispASR: sanitized libcrispasr (+ glint, c2pa, ggml) and the fuzz harnesses,
# plus a normal-flags build of a set of upstream Catch2 unit tests for mayhem/test.sh.
set -euo pipefail
[ -n "${SOURCE_DATE_EPOCH:-}" ] || unset SOURCE_DATE_EPOCH
: "${SANITIZER_FLAGS=-fsanitize=address,undefined -fno-sanitize-recover=all -fno-omit-frame-pointer}"
: "${DEBUG_FLAGS:=-g -gdwarf-3}"
: "${CC:=clang}" ; : "${CXX:=clang++}" ; : "${LIB_FUZZING_ENGINE:=-fsanitize=fuzzer}"
: "${MAYHEM_JOBS:=$(nproc)}"
: "${COVERAGE_FLAGS=}"
: "${STANDALONE_FUZZ_MAIN:=/opt/mayhem/StandaloneFuzzTargetMain.c}"
export SANITIZER_FLAGS DEBUG_FLAGS CC CXX LIB_FUZZING_ENGINE MAYHEM_JOBS COVERAGE_FLAGS
SRC="${SRC:-/mayhem}"
cd "$SRC"

CATCH2_SRC=/opt/toolchains/deps/catch2-3.7.1/src
COMMON_CMAKE=(-G Ninja -DBUILD_SHARED_LIBS=OFF -DGGML_NATIVE=OFF -DGGML_OPENMP=OFF
  -DCRISPASR_BUILD_EXAMPLES=OFF -DCRISPASR_BUILD_SERVER=OFF
  -DFETCHCONTENT_FULLY_DISCONNECTED=ON -DCMAKE_CXX_SCAN_FOR_MODULES=OFF)

# Two UBSan checks are relaxed (ASan and the rest of UBSan stay on and halting):
#  - shift-base: glint's fixed-point Opus/SILK code left-shifts negative values on every real stream
#    (samples/jfk.opus trips opus_silk_nlsf.cpp), which would make the audio targets crash on all inputs;
#  - nonnull-attribute: whisper's buffer loader does memcpy(dst, buf + off, 0) at end of buffer.
SAN="$SANITIZER_FLAGS${SANITIZER_FLAGS:+ -fno-sanitize=shift-base,nonnull-attribute}"
# 1) The project, instrumented (ASan+UBSan halting, SanCov edges, DWARF 3).
FUZZ_FLAGS="$SAN -fsanitize=fuzzer-no-link $DEBUG_FLAGS"
cmake -S . -B build-mayhem "${COMMON_CMAKE[@]}" -DCMAKE_BUILD_TYPE=RelWithDebInfo \
  -DCRISPASR_BUILD_TESTS=OFF \
  -DCMAKE_C_FLAGS="$FUZZ_FLAGS" -DCMAKE_CXX_FLAGS="$FUZZ_FLAGS" \
  -DCMAKE_C_FLAGS_RELWITHDEBINFO="-O1" -DCMAKE_CXX_FLAGS_RELWITHDEBINFO="-O1"
cmake --build build-mayhem --target crispasr-lib -j"$MAYHEM_JOBS"

mapfile -t LIBS < <(find build-mayhem -name '*.a' ! -name '*.o' | sort)
LINK=(-Wl,--start-group "${LIBS[@]}" -Wl,--end-group -lpthread -ldl -lm)
INC=(-I"$SRC/include" -I"$SRC/src" -I"$SRC/ggml/include" -I"$SRC/glint/include"
     -I"$SRC/third_party/c2pa-audio/include")

$CXX $SANITIZER_FLAGS $DEBUG_FLAGS -c mayhem/lsan_off.cc -o build-mayhem/lsan_off.o
$CC $SANITIZER_FLAGS $DEBUG_FLAGS -c "$STANDALONE_FUZZ_MAIN" -o build-mayhem/standalone_main.o

# c2pa-audio's public C API (c2pa_audio_verify) lives in capi.cpp, which upstream's CMake does not
# compile into crispasr_c2pa_native; build it, instrumented, for the C2PA harness.
$CXX -std=c++17 $FUZZ_FLAGS -I"$SRC/third_party/c2pa-audio/include" -I"$SRC/third_party/c2pa-audio/src" \
  -c third_party/c2pa-audio/src/capi.cpp -o build-mayhem/c2pa_capi.o

build_harness() {  # name source [extra objects...]
  local name=$1 src=$2; shift 2
  # harness TU gets SanCov too: the tokenizer code under test is header-only and lives in it
  $CXX -std=c++17 $FUZZ_FLAGS "${INC[@]}" -c "$src" -o "build-mayhem/$name.o"
  $CXX $SAN $DEBUG_FLAGS $LIB_FUZZING_ENGINE "build-mayhem/$name.o" "$@" build-mayhem/lsan_off.o \
    "${LINK[@]}" -o "$SRC/$name"
  $CXX $SAN $DEBUG_FLAGS "build-mayhem/$name.o" "$@" build-mayhem/standalone_main.o \
    build-mayhem/lsan_off.o "${LINK[@]}" -o "$SRC/$name-standalone"
}
# upstream's own harnesses
build_harness crispasr-fuzz-audio     tests/fuzz/fuzz_audio_load.cpp
build_harness crispasr-fuzz-gguf      tests/fuzz/fuzz_gguf_meta.cpp
build_harness crispasr-fuzz-tokenizer tests/fuzz/fuzz_tokenizer.cpp
# ours
build_harness crispasr-fuzz-glint-decode   mayhem/harnesses/fuzz_glint_decode.cpp
build_harness crispasr-fuzz-opus-packets   mayhem/harnesses/fuzz_opus_packets.cpp
build_harness crispasr-fuzz-c2pa-verify    mayhem/harnesses/fuzz_c2pa_verify.cpp build-mayhem/c2pa_capi.o
build_harness crispasr-fuzz-grammar        mayhem/harnesses/fuzz_grammar.cpp
build_harness crispasr-fuzz-transcript     mayhem/harnesses/fuzz_transcript_parsers.cpp
build_harness crispasr-fuzz-whisper-model  mayhem/harnesses/fuzz_whisper_model.cpp
build_harness crispasr-fuzz-vad-model      mayhem/harnesses/fuzz_vad_model.cpp
build_harness crispasr-fuzz-session-open   mayhem/harnesses/fuzz_session_open.cpp
build_harness crispasr-fuzz-truecaser      mayhem/harnesses/fuzz_truecaser.cpp
build_harness crispasr-fuzz-moonshine-tokenizer mayhem/harnesses/fuzz_moonshine_tokenizer.cpp

# 2) Upstream unit tests (Catch2), project's normal flags, for mayhem/test.sh.
cmake -S . -B build-mayhem-tests "${COMMON_CMAKE[@]}" -DCMAKE_BUILD_TYPE=Release \
  -DCRISPASR_BUILD_TESTS=ON -DCRISPASR_BUILD_EXAMPLES=ON -DCRISPASR_BUILD_SERVER=ON -DFETCHCONTENT_SOURCE_DIR_CATCH2="$CATCH2_SRC" \
  -DCMAKE_C_FLAGS="$COVERAGE_FLAGS" -DCMAKE_CXX_FLAGS="$COVERAGE_FLAGS"
cmake --build build-mayhem-tests -j"$MAYHEM_JOBS" --target \
  test-audio-formats test-wav-reader test-audio-chunking test-core-bpe test-gguf-bounds
