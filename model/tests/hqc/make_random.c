// Made hqc-ref-random-N.txt. Runs the official HQC reference decoder on random words, which
// have many ties, unlike the words in the official test file.
// From a copy of https://gitlab.com/pqc-hqc/hqc (commit in README.md here), for HQC-1:
//   gcc -Isrc/common -Isrc/ref -Isrc/ref/hqc-1 -Isrc/common/hqc-1 make_random.c src/ref/reed_muller.c
#include <stdio.h>
#include "parameters.h"
#include "reed_muller.h"

int main(void) {
    static uint64_t words[VEC_N1N2_SIZE_64];
    uint8_t *bytes = (uint8_t *)words, out[VEC_N1_SIZE_BYTES];
    uint32_t x = 2026;
    for (int round = 0; round < 6; round++) {
        for (size_t i = 0; i < VEC_N1N2_SIZE_BYTES; i++) {
            x = x * 1664525u + 1013904223u;
            bytes[i] = x >> 24;
        }
        reed_muller_decode(out, words);
        const size_t size = PARAM_N2 / 8;
        for (size_t block = 0; block < VEC_N1_SIZE_BYTES; block++) {
            for (size_t i = 0; i < size; i++) printf("%02x", bytes[block * size + i]);
            printf(" %02x\n", out[block]);
        }
    }
    return 0;
}
