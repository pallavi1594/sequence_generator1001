`timescale 1ns / 1ps
//============================================================================
// tb_seq_detector.v  --  self-checking testbench for both 1001 detectors
//
// A reference model keeps the last 4 bits. For every bit:
//   Mealy must say "detected" while the 4th bit is on the input
//   Moore must say "detected" right after that bit has been taken in
// Streams: directed cases, 2000 random bits, all 1024 10-bit streams.
//============================================================================
module tb_seq_detector;
    reg clk = 0, rst = 1, en = 0, din = 0;
    always #5 clk = ~clk;

    wire det_moore, det_mealy;
    wire [2:0] st_moore;
    wire [1:0] st_mealy;
    seq_detector_moore u_moore (.clk(clk), .rst(rst), .en(en), .din(din),
                                .detected(det_moore), .state(st_moore));
    seq_detector_mealy u_mealy (.clk(clk), .rst(rst), .en(en), .din(din),
                                .detected(det_mealy), .state(st_mealy));

    reg [3:0] hist = 4'b0000;   // reference: last 4 bits taken in
    integer   nbits = 0;        // bits since reset (a match needs at least 4)
    integer   errors = 0, ndet = 0, total = 0;

    // send one bit and check both detectors
    task send(input b);
        reg exp_mealy, exp_moore;
        begin
            din = b;
            #1;
            exp_mealy = (nbits >= 3) && ({hist[2:0], b} == 4'b1001);
            if (det_mealy !== exp_mealy) begin
                $display("FAIL Mealy at bit %0d: got %b expected %b", total, det_mealy, exp_mealy);
                errors = errors + 1;
            end
            en = 1;
            @(posedge clk); #1;
            en = 0;
            hist  = {hist[2:0], b};
            nbits = nbits + 1;
            total = total + 1;
            exp_moore = (nbits >= 4) && (hist == 4'b1001);
            if (det_moore !== exp_moore) begin
                $display("FAIL Moore at bit %0d: got %b expected %b", total, det_moore, exp_moore);
                errors = errors + 1;
            end
            if (exp_moore) ndet = ndet + 1;
            @(posedge clk); #1;               // an idle clock: state must hold when en = 0
        end
    endtask

    task send_str(input [8*32:1] s, input integer len, input integer expect_n, input [8*24:1] name);
        integer i, m0;
        begin
            m0 = ndet;
            for (i = len - 1; i >= 0; i = i - 1) send(s[i*8 + 1 +: 8] == "1");
            if (ndet - m0 !== expect_n) begin
                $display("FAIL %-22s got %0d detection(s), expected %0d", name, ndet - m0, expect_n);
                errors = errors + 1;
            end else
                $display("  PASS %-22s %2d bits -> %0d detection(s)", name, len, ndet - m0);
        end
    endtask

    task do_reset;
        begin
            rst = 1; @(posedge clk); #1; rst = 0;
            hist = 0; nbits = 0;
        end
    endtask

    // ---- coverage: every state x input combination must be exercised ----
    reg [9:0] cov_moore = 0;   // 5 states x 2 inputs
    reg [7:0] cov_mealy = 0;   // 4 states x 2 inputs
    always @(posedge clk) if (en && !rst) begin
        cov_moore[st_moore * 2 + din] <= 1'b1;
        cov_mealy[st_mealy * 2 + din] <= 1'b1;
    end

    // ---- property: Mealy fires on a bit  ->  Moore fires right after it ----
    reg mealy_seen = 0;
    always @(posedge clk) begin
        if (rst) mealy_seen <= 0;
        else if (en) begin
            #1;
            if (mealy_seen !== det_moore) begin
                $display("FAIL property: Mealy before this edge = %b but Moore after it = %b", mealy_seen, det_moore);
                errors = errors + 1;
            end
        end
    end
    always @(negedge clk) if (en) mealy_seen <= det_mealy;

    integer k, n, b, seed = 7;
    initial begin
        $dumpfile("tb_seq_detector.vcd");
        $dumpvars(0, tb_seq_detector);
        @(posedge clk); #1; rst = 0;

        $display("\n=== Directed tests ===");
        do_reset; send_str("1001",          4,  1, "basic 1001");
        do_reset; send_str("1001001",       7,  2, "overlap 1001001");
        do_reset; send_str("100100100",     9,  2, "double overlap 100100100");
        do_reset; send_str("10011001",      8,  2, "back to back 10011001");
        do_reset; send_str("1101001",       7,  1, "leading 1s 1101001");
        do_reset; send_str("1000100101",    10, 1, "near-miss 1000100101");
        do_reset; send_str("101010101",     9,  0, "no match 101010101");
        do_reset; send_str("0000",          4,  0, "zeros 0000");

        $display("\n=== 2000 random bits ===");
        do_reset;
        k = ndet;
        repeat (2000) send($random(seed) & 1);
        $display("  random stream: %0d detections checked bit by bit", ndet - k);

        $display("\n=== Exhaustive: every possible 10-bit stream (1024 streams) ===");
        k = ndet;
        for (n = 0; n < 1024; n = n + 1) begin
            do_reset;
            for (b = 9; b >= 0; b = b - 1) send(n[b]);
        end
        $display("  1024 streams x 10 bits: %0d detections checked bit by bit", ndet - k);

        $display("\n=== Reset in the middle of a pattern ===");
        do_reset; send(1); send(0); send(0);
        do_reset; send(1);          // must NOT complete the old 100 + 1
        $display("  100 | reset | 1 -> no detection (checked)");

        $display("\n=== Coverage ===");
        $display("  Moore state x input pairs hit: %b (all 1s = complete)", cov_moore);
        $display("  Mealy state x input pairs hit: %b (all 1s = complete)",  cov_mealy);
        if (cov_moore !== 10'h3FF || cov_mealy !== 8'hFF) begin
            $display("FAIL coverage incomplete"); errors = errors + 1;
        end

        if (errors == 0) $display("\n*** DETECTOR TESTS PASSED: %0d bits, %0d detections, 0 errors ***\n", total, ndet);
        else             $display("\n*** %0d ERRORS ***\n", errors);
        $finish;
    end
endmodule
