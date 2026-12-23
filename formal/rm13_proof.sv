// What is proved: encode any message, flip at most MAX_FLIPS bits, decode. The message comes back.
// `message` and `flips` have no driver, so the solver may give them any value. Everything here is
// logic without memory, so checking one moment covers every possible case.
module rm13_proof #(
    parameter int MAX_FLIPS = 1
) (
    input logic [3:0] message,
    input logic [7:0] flips
);
    logic [7:0] sent;
    logic [3:0] decoded;

    rm_encoder #(.M(3)) u_encoder (.message(message), .word(sent));
    rm13_decoder        u_decoder (.received(sent ^ flips), .message(decoded));

    always_comb begin
        // The only assumption: a limit on the number of flipped bits.
        assume ($countones(flips) <= MAX_FLIPS);

        recovered: assert (decoded == message);

        // Shows the assumption leaves real cases to check, with and without an error.
        clean_word:   cover (flips == 0 && message == 4'b1011);
        damaged_word: cover ($countones(flips) == MAX_FLIPS && decoded == message);
    end
endmodule
