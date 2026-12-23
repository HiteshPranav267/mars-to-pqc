// Fast decoder: the whole Hadamard transform laid out as a pipeline.
// Takes a new word every clock. The answer comes out 2*M + 2 clocks later.
//
//   1 clock   turn bits into signs (and add the copies, if the word was sent more than once)
//   M clocks  one transform stage each, N/2 butterflies side by side
//   1 clock   split each score into size and sign
//   M clocks  knock-out tournament for the largest size
module rm_decoder_parallel #(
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
    // A signed number needs this many bits after the signs are added up,
    // and one more after every stage, because a + b can be twice as large.
    localparam int W0 = $clog2(COPIES + 1) + 1;
    localparam int W = W0 + M;       // width of the final scores
    localparam int LATENCY = 2 * M + 2;

    assign in_ready = 1'b1;

    // The valid bit travels alongside the data.
    logic [LATENCY-1:0] valid;
    always_ff @(posedge clk) begin
        if (rst) valid <= '0;
        else valid <= {valid[LATENCY-2:0], in_valid};
    end
    assign out_valid = valid[LATENCY-1];

    // value[s][i]: position i after s stages. Stored at full width here, but each stage only
    // has registers for the bits it can use. The rest are copies of the sign bit.
    logic [M:0][N-1:0][W-1:0] value;

    for (genvar i = 0; i < N; i++) begin : g_sign
        logic signed [W0-1:0] sum, sum_next;
        always_comb begin
            sum_next = '0;
            for (int c = 0; c < COPIES; c++) begin
                sum_next = received[c][i] ? sum_next - W0'(1) : sum_next + W0'(1);
            end
        end
        always_ff @(posedge clk) sum <= sum_next;
        assign value[0][i] = W'(sum);
    end

    for (genvar s = 0; s < M; s++) begin : g_stage
        localparam int GAP = 2 ** s;
        localparam int WS = W0 + s + 1;
        for (genvar k = 0; k < N / 2; k++) begin : g_butterfly
            localparam int TOP = (k / GAP) * 2 * GAP + k % GAP;
            logic signed [WS-1:0] a, b, plus, minus;
            assign a = value[s][TOP][WS-1:0];
            assign b = value[s][TOP+GAP][WS-1:0];
            always_ff @(posedge clk) begin
                plus  <= a + b;
                minus <= a - b;
            end
            assign value[s+1][TOP]     = W'(plus);
            assign value[s+1][TOP+GAP] = W'(minus);
        end
    end

    // Tournament. Node 1 is the final, nodes 2-3 the semi-finals, nodes N to 2N-1 the scores.
    // The left player has the smaller position and also wins a draw.
    // Nobody asks for the size of the overall winner, node 1, so that part is unused.
    // verilator lint_off UNUSEDSIGNAL
    logic [2*N-1:1][W-2:0] size;
    // verilator lint_on UNUSEDSIGNAL
    logic [2*N-1:1]        negative;
    logic [2*N-1:1][M-1:0] position;

    for (genvar i = 0; i < N; i++) begin : g_size
        logic [W-1:0] score;
        assign score = value[M][i];
        assign position[N+i] = M'(i);
        always_ff @(posedge clk) begin
            negative[N+i] <= score[W-1];
            size[N+i]     <= score[W-1] ? (W-1)'(-score) : score[W-2:0];
        end
    end

    for (genvar n = 1; n < N; n++) begin : g_match
        logic left_wins;
        assign left_wins = size[2*n] >= size[2*n+1];
        always_ff @(posedge clk) begin
            size[n]     <= left_wins ? size[2*n]     : size[2*n+1];
            negative[n] <= left_wins ? negative[2*n] : negative[2*n+1];
            position[n] <= left_wins ? position[2*n] : position[2*n+1];
        end
    end

    assign message = {negative[1], position[1]};
endmodule
