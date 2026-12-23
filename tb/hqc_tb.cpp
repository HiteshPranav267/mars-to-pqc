// Checks a decoder built with M = 7 and 3 copies (the HQC-1 size) against the Rust model:
// the 46 noisy blocks of the official test file, then codewords with random noise, then
// plain random words, which tie often.
// Usage: Vdut path/to/hqc-1.txt COUNT
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <string>
#include "Vdut.h"

extern "C" {
void model17_encode(uint8_t, uint32_t*);
uint8_t model17_decode(const uint32_t*, size_t);
}

static const int COPIES = 3, WORDS = 4 * COPIES;
static Vdut dut;
static int checked = 0, wrong = 0;

static void clock_edge() {
    dut.clk = 1;
    dut.eval();
    dut.clk = 0;
    dut.eval();
}

static uint8_t run(const uint32_t* received) {
    for (int i = 0; i < WORDS; i++) dut.received[i] = received[i];
    dut.in_valid = 1;
    while (!dut.in_ready) clock_edge();
    clock_edge();
    dut.in_valid = 0;
    for (int i = 0; i < 2000 && !dut.out_valid; i++) clock_edge();
    if (!dut.out_valid) {
        printf("no answer\n");
        exit(1);
    }
    return dut.message;
}

static void check(const uint32_t* received, uint8_t expected) {
    checked++;
    const uint8_t got = run(received);
    if (got != expected && wrong++ < 5) printf("got %02x, expected %02x\n", got, expected);
}

static uint64_t next_random() {
    static uint64_t x = 88172645463325252ull;
    x ^= x << 13;
    x ^= x >> 7;
    x ^= x << 17;
    return x;
}

int main(int argc, char** argv) {
    std::string name, value, decoder_in, decoder_out;
    std::ifstream file(argv[1]);
    while (file >> name >> value) {
        if (name == "decoder_in") decoder_in = value;
        if (name == "decoder_out") decoder_out = value;
    }
    auto hex = [](const std::string& s, size_t i) { return std::stoi(s.substr(2 * i, 2), nullptr, 16); };

    dut.rst = 1;
    clock_edge();
    dut.rst = 0;
    clock_edge();

    const size_t blocks = decoder_out.size() / 2;
    for (size_t b = 0; b < blocks; b++) {
        uint32_t received[WORDS] = {};
        for (int byte = 0; byte < 4 * WORDS; byte++) {
            const int v = hex(decoder_in, b * 4 * WORDS + byte);
            // HQC keeps position 0 in the top bit of the first byte.
            for (int k = 0; k < 8; k++)
                received[byte / 4] |= (uint32_t)(v >> (7 - k) & 1) << (byte % 4 * 8 + k);
        }
        check(received, hex(decoder_out, b));
    }
    printf("official HQC-1 blocks: %d checked, %d wrong\n", checked, wrong);
    if (checked != 46) return 1;

    const int count = argc > 2 ? atoi(argv[2]) : 2000;
    checked = 0;
    for (int n = 0; n < count; n++) {
        uint32_t received[WORDS];
        if (n % 2) {
            for (auto& w : received) w = next_random() >> 16;
        } else {
            const uint64_t percent = next_random() % 51;
            const uint8_t byte = next_random() >> 20;
            for (int c = 0; c < COPIES; c++) model17_encode(byte, received + 4 * c);
            for (int i = 0; i < 128 * COPIES; i++)
                if ((next_random() >> 20) % 100 < percent) received[i / 32] ^= 1u << (i % 32);
        }
        check(received, model17_decode(received, COPIES));
    }
    printf("random words:          %d checked, %d wrong\n", checked, wrong);
    return wrong != 0;
}
