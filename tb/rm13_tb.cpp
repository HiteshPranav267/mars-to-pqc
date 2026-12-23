// Compares rm13_decoder, the circuit proved in formal/, with the Rust model for all 256 words.
#include <cstdint>
#include <cstdio>
#include "Vdut.h"

extern "C" uint8_t model13_decode(uint8_t);

int main() {
    Vdut dut;
    int wrong = 0;
    for (int word = 0; word < 256; word++) {
        dut.received = word;
        dut.eval();
        wrong += dut.message != model13_decode(word);
    }
    printf("rm13_decoder: all 256 words, %d wrong\n", wrong);
    return wrong != 0;
}
