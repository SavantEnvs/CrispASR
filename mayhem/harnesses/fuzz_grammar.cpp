// GBNF grammar parser (CLI --grammar / crispasr_session_set_grammar_text).
#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <string>
#include "grammar-parser.h"

extern "C" int LLVMFuzzerTestOneInput(const uint8_t* data, size_t size) {
    std::string src(reinterpret_cast<const char*>(data), size);  // NUL-terminated copy
    grammar_parser::parse_state st = grammar_parser::parse(src.c_str());
    if (!st.rules.empty()) {
        static FILE* devnull = std::fopen("/dev/null", "w");
        if (devnull)
            grammar_parser::print_grammar(devnull, st);
        (void)st.c_rules();
    }
    return 0;
}
