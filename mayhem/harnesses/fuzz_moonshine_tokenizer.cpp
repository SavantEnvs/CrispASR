// Moonshine tokenizer readers: the binary tokenizer.bin format (moonshine_tokenizer::load) and the
// HF tokenizer.json format (load_json), then detokenisation over whatever vocabulary was loaded.
#include <cstddef>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <string>
#include <unistd.h>
#include <vector>
#include "moonshine-tokenizer.h"

static void exercise(const moonshine_tokenizer& tok) {
    const int32_t n = (int32_t)tok.vocab_size();
    std::vector<int32_t> ids;
    for (int32_t i = -1; i <= n && i < 512; ++i)
        ids.push_back(i);
    std::string text = tok.tokens_to_text(ids);
    for (int32_t i = 0; i < n && i < 64; ++i)
        text += tok.token_to_piece(i);
    (void)text;
}

extern "C" int LLVMFuzzerTestOneInput(const uint8_t* data, size_t size) {
    if (size > 1024u * 1024u)
        return -1;
    const char* dir = std::getenv("TMPDIR");
    std::string path = std::string(dir && *dir ? dir : "/tmp") + "/moonshine_tok_XXXXXX";
    int fd = mkstemp(&path[0]);
    if (fd < 0)
        return 0;
    size_t off = 0;
    while (off < size) {
        ssize_t w = write(fd, data + off, size - off);
        if (w <= 0)
            break;
        off += (size_t)w;
    }
    close(fd);
    {
        moonshine_tokenizer tok;
        if (tok.load(path.c_str()))
            exercise(tok);
    }
    {
        moonshine_tokenizer tok;
        if (tok.load_json(path.c_str()))
            exercise(tok);
    }
    unlink(path.c_str());
    return 0;
}
