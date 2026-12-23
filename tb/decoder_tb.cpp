// Checks an RM(1,5) decoder against the Rust model. Every decoder has the same ports, so this
// file works for all three.
//
//   all    SLICE SLICES         every one of the 2^32 possible received words
//   errors LOW HIGH SLICE SLICES   all 64 codewords with every pattern of LOW..HIGH errors
//   random COUNT                random words, random gaps in the input, resets in the middle
//
// SLICE and SLICES split the work so several copies can run side by side.
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <deque>
#include "Vdut.h"

extern "C" {
uint32_t model15_encode(uint8_t);
uint8_t model15_decode(uint32_t);
}

static Vdut dut;
static uint64_t checked = 0, wrong = 0, clocks = 0;
static uint64_t slowest = 0;  // clocks from accepting a word to its answer

struct Waiting {
    uint32_t received;
    uint8_t expected;
    uint64_t accepted_at;
};
static std::deque<Waiting> waiting;

static void clock_edge() {
    dut.clk = 1;
    dut.eval();
    dut.clk = 0;
    dut.eval();
    clocks++;
    if (!dut.out_valid) return;
    if (waiting.empty()) {
        printf("answer with no word waiting\n");
        exit(1);
    }
    const Waiting w = waiting.front();
    waiting.pop_front();
    checked++;
    if (clocks - w.accepted_at > slowest) slowest = clocks - w.accepted_at;
    if (dut.message != w.expected && wrong++ < 5)
        printf("word %08x: got %d, expected %d\n", w.received, dut.message, w.expected);
}

// Offers one word and runs the clock until the decoder has taken it.
static void send(uint32_t received) {
    dut.received = received;
    dut.in_valid = 1;
    bool taken = false;
    while (!taken) {
        taken = dut.in_ready;
        if (taken) waiting.push_back({received, model15_decode(received), clocks});
        clock_edge();
    }
    dut.in_valid = 0;
}

static void finish() {
    for (int i = 0; i < 1000 && !waiting.empty(); i++) clock_edge();
    if (!waiting.empty()) {
        printf("%zu words never got an answer\n", waiting.size());
        exit(1);
    }
}

static void reset() {
    dut.rst = 1;
    dut.in_valid = 0;
    dut.clk = 0;
    dut.eval();
    dut.clk = 1;
    dut.eval();
    dut.clk = 0;
    dut.rst = 0;
    dut.eval();
    waiting.clear();  // words inside the decoder are lost
}

static uint32_t random_word() {
    static uint64_t x = 88172645463325252ull;  // xorshift64
    x ^= x << 13;
    x ^= x >> 7;
    x ^= x << 17;
    return x >> 16;
}

int main(int argc, char** argv) {
    const char* mode = argc > 1 ? argv[1] : "random";
    auto number = [&](int i, uint64_t otherwise) {
        return argc > i ? strtoull(argv[i], nullptr, 0) : otherwise;
    };
    reset();

    if (!strcmp(mode, "all")) {
        const uint64_t slice = number(2, 0), slices = number(3, 1), total = 1ull << 32;
        for (uint64_t w = total * slice / slices; w < total * (slice + 1) / slices; w++) send(w);
    } else if (!strcmp(mode, "errors")) {
        const int low = number(2, 0), high = number(3, 3);
        const uint64_t slice = number(4, 0), slices = number(5, 1);
        for (uint64_t m = slice; m < 64; m += slices) {
            const uint32_t sent = model15_encode(m);
            for (int errors = low; errors <= high; errors++) {
                uint64_t pattern = (1ull << errors) - 1;
                while (pattern < (1ull << 32)) {
                    send(sent ^ (uint32_t)pattern);
                    if (pattern == 0) break;
                    // Next larger number with the same count of ones (Gosper's method).
                    const uint64_t lowest = pattern & -pattern, carried = pattern + lowest;
                    pattern = carried | (((pattern ^ carried) >> 2) / lowest);
                }
            }
        }
    } else {
        const uint64_t count = number(2, 100000);
        for (uint64_t i = 0; i < count; i++) {
            send(random_word());
            if (random_word() % 4 == 0)  // sometimes let the input sit idle
                for (uint32_t gap = random_word() % 20; gap > 0; gap--) clock_edge();
            if (random_word() % 1000 == 0) reset();
        }
    }
    finish();
    printf("%-22s %-40s %llu words checked, %llu wrong, answer after %llu clocks\n", DUT_NAME,
           [&] { static char s[80]; s[0] = 0; for (int i = 1; i < argc; i++) { strcat(s, argv[i]); strcat(s, " "); } return s; }(),
           (unsigned long long)checked, (unsigned long long)wrong, (unsigned long long)slowest);
    return wrong != 0;
}
