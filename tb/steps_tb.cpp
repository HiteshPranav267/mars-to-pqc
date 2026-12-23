// Looks inside the two small decoders and compares their registers with
// model/src/hardware.rs after every clock. The web page shows those same values.
#include <cstdint>
#include <cstdio>
#include "Vdut.h"
#include "Vdut___024root.h"

extern "C" {
int16_t model_butterfly_register(uint32_t, size_t, size_t);
int16_t model_best_size(uint32_t, size_t);
uint8_t model_best_message(uint32_t, size_t);
uint32_t model15_encode(uint8_t);
}

static Vdut dut;
static uint64_t compared = 0, wrong = 0;

static void clock_edge() {
    dut.clk = 1;
    dut.eval();
    dut.clk = 0;
    dut.eval();
}

static void compare(const char* what, int clock, int got, int expected) {
    compared++;
    if (got != expected && wrong++ < 5)
        printf("clock %d, %s: got %d, expected %d\n", clock, what, got, expected);
}

int main() {
    dut.rst = 1;
    clock_edge();
    dut.rst = 0;
    uint64_t x = 88172645463325252ull;
    for (int n = 0; n < 2000; n++) {
        x ^= x << 13, x ^= x >> 7, x ^= x << 17;
        // Half codewords with a few flipped bits, half random words.
        uint32_t received = x >> 16;
        if (n % 2) received = model15_encode(n / 2 % 64) ^ (received & (received >> 8) & (received << 9));
        while (!dut.in_ready) clock_edge();
        dut.received = received;
        dut.in_valid = 1;
        clock_edge();  // clock 1 takes the word
        dut.in_valid = 0;
        dut.eval();
#ifdef rm_decoder_butterfly
        const auto& r = *dut.rootp;
        for (int clock = 1; clock <= 113; clock++) {
            const int butterflies = clock - 1 < 80 ? clock - 1 : 80;
            const int scanned = clock > 81 ? clock - 81 : 0;
            for (int i = 0; i < 32; i++) {
                // 32 numbers of 7 bits, packed one after the other.
                int v = 0;
                for (int b = 0; b < 7; b++)
                    v |= (r.rm_decoder_butterfly__DOT__value[(i * 7 + b) / 32] >> ((i * 7 + b) % 32) & 1) << b;
                if (v >= 64) v -= 128;  // sign bit
                compare("register", clock, v, model_butterfly_register(received, butterflies, i));
            }
            compare("best size", clock, r.rm_decoder_butterfly__DOT__best_size, model_best_size(received, scanned));
            // Until a score above 0 turns up, message still holds the answer to the previous word.
            if (model_best_size(received, scanned) > 0)
                compare("message", clock, dut.message, model_best_message(received, scanned));
            compare("out_valid", clock, dut.out_valid, clock == 113);
            clock_edge();
        }
#else
        const auto& r = *dut.rootp;
        for (int clock = 1; clock <= 33; clock++) {
            const int scanned = clock - 1;
            compare("word", clock, r.rm_decoder_correlator__DOT__word == received, 1);
            compare("best size", clock, r.rm_decoder_correlator__DOT__best_size, model_best_size(received, scanned));
            // Until a score above 0 turns up, message still holds the answer to the previous word.
            if (model_best_size(received, scanned) > 0)
                compare("message", clock, dut.message, model_best_message(received, scanned));
            compare("out_valid", clock, dut.out_valid, clock == 33);
            clock_edge();
        }
#endif
    }
    printf("%-22s 2000 words, %llu register values compared clock by clock, %llu wrong\n", DUT_NAME,
           (unsigned long long)compared, (unsigned long long)wrong);
    return wrong != 0;
}
