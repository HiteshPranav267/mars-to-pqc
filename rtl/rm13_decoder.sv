// RM(1,3) decoder as pure logic: 8 bits in, 4 bits out, no clock.
// The same steps as model/src/lib.rs, small enough to prove completely.
module rm13_decoder (
    input  logic [7:0] received,
    output logic [3:0] message
);
    // Column 0 holds the signs, column 3 the scores. 5 bits are enough for -8 to +8.
    logic [3:0][7:0][4:0] value;

    for (genvar i = 0; i < 8; i++) begin : g_sign
        assign value[0][i] = received[i] ? 5'b11111 : 5'b00001;  // -1 or +1
    end

    for (genvar s = 0; s < 3; s++) begin : g_stage
        localparam int GAP = 2 ** s;
        for (genvar k = 0; k < 4; k++) begin : g_butterfly
            localparam int TOP = (k / GAP) * 2 * GAP + k % GAP;
            assign value[s+1][TOP]     = value[s][TOP] + value[s][TOP+GAP];
            assign value[s+1][TOP+GAP] = value[s][TOP] - value[s][TOP+GAP];
        end
    end

    // Largest size wins. Equal does not replace, so the smallest position wins a tie.
    logic [3:0] size, best_size;
    always_comb begin
        best_size = '0;
        message   = '0;
        for (int i = 0; i < 8; i++) begin
            size = value[3][i][4] ? 4'(-value[3][i]) : value[3][i][3:0];
            if (size > best_size) begin
                best_size = size;
                message   = {value[3][i][4], 3'(i)};
            end
        end
    end
endmodule
