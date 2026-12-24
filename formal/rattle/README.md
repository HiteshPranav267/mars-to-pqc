# RM(1,3) proved in Rattle

[Rattle](https://github.com/anthropics/rattle) is a Rust-like language where a function carries a contract and the build fails
unless the contract is proved. This program encodes a 4-bit message, flips one bit or none, and decodes it.

**Proved, for every message below 16 and every flip:** `round_trip(message, position)` returns `message`. Also that `encode` follows
the RM(1,3) rule, and that nothing overflows, panics or runs forever. No axioms are used.

| File | What it is |
|---|---|
| [src/main.rt](src/main.rt) | The code and its contracts. Start at `round_trip` |
| [specs/Lib.antt](specs/Lib.antt) | The encoding rule, the flip and the decoder as formulas |
| [proofs/Repair.antt](proofs/Repair.antt) | The 144 cases, computed by the proof checker |
| [proofs/Lib.antt](proofs/Lib.antt) | The step that ties the code to the formulas |
| [results/](results) | The program's answers, and the six planted mistakes with the reason each was refused |

## Run it

Needs x86-64 Linux or WSL, [Bazelisk](https://bazel.build/install/bazelisk) installed as `bazel`, and Rattle built from source at commit
`3237c1496bb7566637d2bacf51c67d8c984d4e56`.

    export RATTLE=/path/to/repository/rattle     # the rattle folder inside the Rattle repository
    bash run.sh        # verify everything, then run
    bash break.sh      # plant six mistakes, all must be refused

Rattle's README asks for 32 GB of memory to build its compiler. It also built on a laptop with 16 GB (WSL with 10 GB
plus swap, two jobs at a time) in 7 h 16 min.

## What you have to trust

Rattle's proof checker, the step that turns source into the form that is proved, and its models of the processor and Linux.
Running out of stack is not ruled out by any Rattle proof.
It is an unmaintained research preview, not security audited, and its authors list known holes. The proof is about this
program, not about `model/src/lib.rs` or the RTL.
