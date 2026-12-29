// Raw Opus packet decode (SILK/CELT/hybrid + PLC/FEC), as the WebM path feeds packets.
// Byte 0: bit0 channels (1/2), bits1-2 rate, bit3 try FEC. Then [u16 len][packet]...
#include <cstddef>
#include <cstdint>
#include <vector>
#include "glint/glint.h"

extern "C" int LLVMFuzzerTestOneInput(const uint8_t* data, size_t size) {
    if (size < 1)
        return -1;
    static const int rates[4] = {48000, 24000, 16000, 8000};
    const int channels = (data[0] & 1) ? 2 : 1;
    const int rate = rates[(data[0] >> 1) & 3];
    const bool fec = data[0] & 8;
    glint_opus_dec_t dec = glint_opus_dec_create(channels, rate);
    if (!dec)
        return 0;
    std::vector<float> pcm(5760 * 2);
    const int max_samples = 5760;
    size_t off = 1;
    int n = 0;
    while (off + 2 <= size && n < 64) {
        size_t plen = (size_t)data[off] | ((size_t)data[off + 1] << 8);
        off += 2;
        if (plen > size - off)
            plen = size - off;
        const uint8_t* pkt = data + off;
        off += plen;
        if (fec && (n & 1))
            glint_opus_decode_fec(dec, pkt, (int)plen, pcm.data(), rate / 50);
        else
            glint_opus_decode(dec, pkt, (int)plen, pcm.data(), max_samples);
        n++;
    }
    glint_opus_dec_destroy(dec);
    return 0;
}
