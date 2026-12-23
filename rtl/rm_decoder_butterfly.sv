// Small decoder, first try: one butterfly, used again and again.
// N registers hold the numbers. Each clock two are read, and a + b and a - b go back to the
// same two places. After M * N/2 clocks they hold the scores. Then N clocks to find the peak.
module rm_decoder_butterfly #(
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
    localparam int W = $clog2(COPIES + 1) + 1 + M;

    typedef enum logic [1:0] {IDLE, TRANSFORM, SCAN, DONE} state_t;
    state_t state;

    logic [N-1:0][W-1:0]    value;
    logic [$clog2(M+1)-1:0] stage;
    logic [M-1:0]           count;     // butterfly number, then scan position

    // The two places this butterfly works on: put a 0 or a 1 into the butterfly number at bit
    // `stage`. Example, stage 1: butterfly 3 = 011 gives 101 and 111, positions 5 and 7.
    logic [M-1:0] low_mask, top, bottom;
    always_comb begin
        low_mask = (M'(1) << stage) - M'(1);
        top      = ((count & ~low_mask) << 1) | (count & low_mask);
        bottom   = top | (M'(1) << stage);
    end

    logic signed [W-1:0] a, b;
    assign a = value[state == SCAN ? count : top];
    assign b = value[bottom];

    logic [W-2:0] size, best_size;
    assign size = a[W-1] ? (W-1)'(-a) : a[W-2:0];

    // The signs, or their sum if the word was sent more than once.
    logic [N-1:0][W-1:0] start;
    for (genvar i = 0; i < N; i++) begin : g_start
        logic [W-1:0] sum;
        always_comb begin
            sum = '0;
            for (int c = 0; c < COPIES; c++) begin
                sum = received[c][i] ? sum - W'(1) : sum + W'(1);
            end
        end
        assign start[i] = sum;
    end

    assign in_ready  = state == IDLE;
    assign out_valid = state == DONE;

    always_ff @(posedge clk) begin
        if (rst) begin
            state <= IDLE;
        end else begin
            case (state)
                IDLE: if (in_valid) begin
                    value     <= start;
                    stage     <= '0;
                    count     <= '0;
                    best_size <= '0;
                    state     <= TRANSFORM;
                end
                TRANSFORM: begin
                    value[top]    <= a + b;
                    value[bottom] <= a - b;
                    count         <= count + M'(1);
                    if (count == M'(N / 2 - 1)) begin
                        count <= '0;
                        stage <= stage + 1'b1;
                        if (int'(stage) == M - 1) state <= SCAN;
                    end
                end
                SCAN: begin
                    if (size > best_size) begin  // equal is not enough: smallest position wins
                        best_size <= size;
                        message   <= {a[W-1], count};
                    end
                    count <= count + M'(1);
                    if (count == M'(N - 1)) state <= DONE;
                end
                DONE: state <= IDLE;
            endcase
        end
    end
endmodule
