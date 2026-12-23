// Small decoder, second try: no transform at all. Each clock it compares the received word
// with one pattern, counts the differences and keeps the best score so far. N clocks.
// It does more arithmetic in total than the butterflies, but has almost nothing to store.
module rm_decoder_correlator #(
    parameter int M = 5,
    parameter int COPIES = 1,
    localparam int N = 2 ** M
) (
    input  logic                     clk,
    input  logic                     rst,
    input  logic                     in_valid,
    output logic                     in_ready,
    input  logic [COPIES-1:0][N-1:0] received,
    output logic                     out_valid,
    output logic [M:0]               message
);
    localparam int TOTAL = N * COPIES;
    localparam int W = $clog2(TOTAL + 1) + 1;

    typedef enum logic [1:0] {IDLE, SCAN, DONE} state_t;
    state_t state;

    logic [COPIES-1:0][N-1:0] word;
    logic [M-1:0]             position;

    // The codeword for this position with m0 = 0.
    logic [N-1:0] pattern;
    rm_encoder #(.M(M)) u_pattern (.message({1'b0, position}), .word(pattern));

    logic [W-1:0]        differences;
    logic signed [W-1:0] score;          // agreements minus differences
    logic [W-2:0]        size, best_size;
    always_comb begin
        differences = '0;
        for (int c = 0; c < COPIES; c++) begin
            for (int i = 0; i < N; i++) begin
                differences = differences + W'(word[c][i] ^ pattern[i]);
            end
        end
        score = W'(TOTAL) - (differences << 1);
        size  = score[W-1] ? (W-1)'(-score) : score[W-2:0];
    end

    assign in_ready  = state == IDLE;
    assign out_valid = state == DONE;

    always_ff @(posedge clk) begin
        if (rst) begin
            state <= IDLE;
        end else begin
            case (state)
                IDLE: if (in_valid) begin
                    word      <= received;
                    position  <= '0;
                    best_size <= '0;
                    state     <= SCAN;
                end
                SCAN: begin
                    if (size > best_size) begin  // equal is not enough: smallest position wins
                        best_size <= size;
                        message   <= {score[W-1], position};
                    end
                    position <= position + M'(1);
                    if (position == M'(N - 1)) state <= DONE;
                end
                DONE:    state <= IDLE;
                default: state <= IDLE;
            endcase
        end
    end
endmodule
