// Checks rm_encoder against the Rust model for every message. RM_M is 3, 5 or 7.
#include <cstdint>
#include <cstdio>
#include "Vdut.h"

extern "C" {
uint8_t model13_encode(uint8_t);
uint32_t model15_encode(uint8_t);
void model17_encode(uint8_t, uint32_t*);
}

int main() {
    Vdut dut;
    int wrong = 0;
    const int messages = 2 << RM_M;
    for (int m = 0; m < messages; m++) {
        dut.message = m;
        dut.eval();
#if RM_M == 3
        wrong += dut.word != model13_encode(m);
#elif RM_M == 5
        wrong += dut.word != model15_encode(m);
#else
        uint32_t expected[4];
        model17_encode(m, expected);
        for (int i = 0; i < 4; i++) wrong += dut.word[i] != expected[i];
#endif
    }
    printf("rm_encoder M=%d: all %d messages, %d wrong\n", RM_M, messages, wrong);
    return wrong != 0;
}
