#!/usr/bin/env bash
# mayhem/test.sh — run upstream's model-free Catch2 unit tests (built by build.sh with normal flags):
# audio decoders checked against the jfk.wav reference, WAV reader, energy chunker, GPT-2 BPE,
# GGUF bounds. Counts come from each binary's JUnit report, so a binary that produces no report
# (or a no-op binary) counts as a failure.
set -uo pipefail
[ -n "${SOURCE_DATE_EPOCH:-}" ] || unset SOURCE_DATE_EPOCH
SRC="${SRC:-/mayhem}"
cd "$SRC"

emit_ctrf() {
  local tool="$1" passed="$2" failed="$3" skipped="${4:-0}" pending="${5:-0}" other="${6:-0}"
  local tests=$(( passed + failed + skipped + pending + other ))
  cat > "${CTRF_REPORT:-$SRC/ctrf-report.json}" <<JSON
{
  "results": {
    "tool": { "name": "$tool" },
    "summary": {
      "tests": $tests,
      "passed": $passed,
      "failed": $failed,
      "pending": $pending,
      "skipped": $skipped,
      "other": $other
    }
  }
}
JSON
  printf 'CTRF {"results":{"tool":{"name":"%s"},"summary":{"tests":%d,"passed":%d,"failed":%d,"pending":%d,"skipped":%d,"other":%d}}}\n' \
    "$tool" "$tests" "$passed" "$failed" "$pending" "$skipped" "$other"
  [ "$failed" -eq 0 ]
}

BIN=build-mayhem-tests/bin
TESTS=(test-audio-formats test-wav-reader test-audio-chunking test-core-bpe test-gguf-bounds)
out=$(mktemp -d)
passed=0 failed=0 skipped=0
for t in "${TESTS[@]}"; do
  exe="$BIN/$t"
  [ -x "$exe" ] || exe=$(find build-mayhem-tests -type f -name "$t" -perm -u+x | head -1)
  if [ -z "$exe" ] || [ ! -x "$exe" ]; then
    echo "MISSING test binary $t — run mayhem/build.sh first" >&2
    failed=$((failed + 1)); continue
  fi
  xml="$out/$t.xml"
  "$exe" --reporter junit --out "$xml" >/dev/null 2>"$out/$t.err"
  rc=$?
  if [ ! -s "$xml" ] || ! grep -q '<testsuite ' "$xml"; then
    echo "FAIL $t: no JUnit report (rc=$rc)" >&2
    failed=$((failed + 1)); continue
  fi
  n=$(grep -c '<testcase ' "$xml")
  nf=$(grep -c '<failure\|<error' "$xml")
  ns=$(grep -c '<skipped' "$xml")
  if [ "$n" -eq 0 ]; then
    echo "FAIL $t: report lists no test cases" >&2
    failed=$((failed + 1)); continue
  fi
  if [ "$rc" -ne 0 ] && [ "$nf" -eq 0 ]; then nf=1; fi
  echo "$t: $n cases, $nf failed, $ns skipped (rc=$rc)"
  [ "$nf" -gt 0 ] && cat "$out/$t.err" >&2
  passed=$((passed + n - nf - ns)); failed=$((failed + nf)); skipped=$((skipped + ns))
done
rm -rf "$out"
emit_ctrf catch2 "$passed" "$failed" "$skipped"
