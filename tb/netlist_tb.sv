// Runs the gate-level netlist from LibreLane on words from the Rust model.
// Icarus Verilog, with the SKY130 cell models. See tb/run_netlist.sh.
`timescale 1ns / 1ps
module netlist_tb;
    logic clk = 0, rst = 1, in_valid = 0;
    logic [31:0] received = 0;
    wire in_ready, out_valid;
    wire [5:0] message;

    `DUT dut (.clk, .rst, .in_valid, .in_ready, .received, .out_valid, .message);

    always #50 clk = ~clk;

    logic [31:0] words [2000];
    logic [5:0]  answers [2000];
    int file, sent = 0, checked = 0, wrong = 0, got;

    initial begin
        file = $fopen("vectors.txt", "r");
        for (int i = 0; i < 2000; i++) begin
            got = $fscanf(file, "%h %h", words[i], answers[i]);
            if (got != 2) $fatal(1, "vectors.txt is too short");
        end
        repeat (30) @(negedge clk);  // long enough to fill the pipeline with known values
        rst = 0;
    end

    // Inputs change on the falling edge, far away from the rising edge the flip-flops use.
    always @(negedge clk) if (!rst) begin
        if (out_valid === 1'b1) begin
            if (message !== answers[checked]) wrong++;
            checked++;
        end
        if (checked == 2000) begin
            $display("%s netlist: %0d words checked, %0d wrong", `NAME, checked, wrong);
            $finish;
        end
        in_valid = 0;
        if (in_ready === 1'b1 && sent < 2000) begin
            received = words[sent];
            in_valid = 1;
            sent++;
        end
    end

    initial #100_000_000 $fatal(1, "timed out after %0d answers", checked);
endmodule
