// First-order Reed-Muller encoder RM(1,M). Pure logic, no clock.
//   M = 3: 4 bits to 8.   M = 5: 6 bits to 32 (Mariner 9).   M = 7: 8 bits to 128 (HQC).
// message[M] is m0. word[i] = m0 XOR parity(i AND message[M-1:0])
module rm_encoder #(
    parameter int M = 5,
    localparam int N = 2 ** M
) (
    input  logic [M:0]   message,
    output logic [N-1:0] word
);
    for (genvar i = 0; i < N; i++) begin : g_bit
        assign word[i] = message[M] ^ (^(message[M-1:0] & M'(i)));
    end
endmodule
