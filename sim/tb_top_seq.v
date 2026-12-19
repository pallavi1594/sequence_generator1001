`timescale 1ns / 1ps
//============================================================================
// tb_top_seq.v  --  self-checking testbench for the complete board design
//
// Runs the real top module (fast tick and debounce for simulation) and
// presses the buttons like a user would:
//   1. default pattern 1001_0010, automatic mode, 40 steps
//   2. load 1111_0000 -> no 1001 anywhere
//   3. load 1001_1001 -> 2 matches per 8 bits
//   4. manual mode, load 1001_0000, step with the button: shows Mealy
//      firing one step before Moore and the display reading "1001"
// A reference model watches every step and checks the detection count.
//============================================================================
module tb_top_seq;
    reg clk = 0;
    always #5 clk = ~clk;                      // 100 MHz

    reg  [3:0]  btn = 4'b0001;                 // hold reset at start
    reg  [15:0] sw  = 16'h0000;
    wire [15:0] led;
    wire [3:0]  d0_an, d1_an;
    wire [7:0]  d0_seg, d1_seg;

    top_seq #(.TICK_DIV(8), .DEB_STABLE(4), .REFRESH_BITS(5)) dut (
        .clk(clk), .btn(btn), .sw(sw), .led(led),
        .D0_AN(d0_an), .D0_SEG(d0_seg), .D1_AN(d1_an), .D1_SEG(d1_seg));

    // ---------------- reference model ----------------
    reg  [3:0] ref_hist = 0;
    integer    ref_nb = 0, ref_matches = 0, steps = 0, errors = 0;
    reg  [7:0] first_bits;                     // first 8 bits after a load
    integer    nfirst = 0;

    always @(posedge clk) begin
        if (dut.clear) begin
            ref_hist <= 0; ref_nb <= 0; ref_matches <= 0; nfirst <= 0;
        end else if (dut.step) begin
            ref_hist <= {ref_hist[2:0], dut.bit_out};
            ref_nb   <= ref_nb + 1;
            steps    <= steps + 1;
            if (ref_nb >= 3 && {ref_hist[2:0], dut.bit_out} == 4'b1001) ref_matches <= ref_matches + 1;
            if (nfirst < 8) begin first_bits <= {first_bits[6:0], dut.bit_out}; nfirst <= nfirst + 1; end
        end
    end

    function integer bcd2int(input [15:0] b);
        bcd2int = b[15:12]*1000 + b[11:8]*100 + b[7:4]*10 + b[3:0];
    endfunction

    // The counter adds a match one step after Moore detects it,
    // so while Moore is still high the count is one behind.
    task check_count(input [8*40:1] name, input integer expect_matches);
        integer got;
        begin
            #1;
            got = bcd2int(dut.count_bcd);
            if (ref_matches !== expect_matches) begin
                $display("FAIL %0s: reference saw %0d matches, expected %0d", name, ref_matches, expect_matches);
                errors = errors + 1;
            end else if (got !== ref_matches - dut.det_moore) begin
                $display("FAIL %0s: count %0d, reference %0d (Moore=%b)", name, got, ref_matches, dut.det_moore);
                errors = errors + 1;
            end else
                $display("  PASS %-34s matches=%0d  display count=%04d", name, ref_matches, got);
        end
    endtask

    task press(input integer b);
        begin
            btn[b] = 1; repeat (12) @(posedge clk);
            btn[b] = 0; repeat (12) @(posedge clk);
        end
    endtask

    task run_steps(input integer n);
        integer s0;
        begin
            s0 = steps;
            wait (steps >= s0 + n);
            @(negedge clk);
        end
    endtask

    task load_pattern(input [7:0] p);
        begin
            sw[7:0] = p;
            press(1);
        end
    endtask

    task check_first8(input [7:0] p, input [8*20:1] name);
        begin
            wait (nfirst == 8); #1;
            if (first_bits !== p) begin
                $display("FAIL %0s: generator sent %b, expected %b", name, first_bits, p);
                errors = errors + 1;
            end else
                $display("  PASS generator sends %b MSB first", p);
        end
    endtask

    initial begin
        $dumpfile("tb_top_seq.vcd");
        $dumpvars(0, tb_top_seq);

        repeat (20) @(posedge clk);
        btn[0] = 0;                                  // release reset

        $display("\n=== 1. Default pattern 1001_0010, automatic ===");
        check_first8(8'b1001_0010, "default");
        run_steps(32);                               // 40 steps total
        check_count("40 steps of 10010010", 10);

        $display("\n=== 2. Pattern 1111_0000 ===");
        load_pattern(8'b1111_0000);
        check_first8(8'b1111_0000, "1111_0000");
        run_steps(24);
        check_count("32 steps of 11110000", 0);

        $display("\n=== 3. Pattern 1001_1001 ===");
        load_pattern(8'b1001_1001);
        check_first8(8'b1001_1001, "1001_1001");
        run_steps(24);
        check_count("32 steps of 10011001", 8);

        $display("\n=== 4. Manual mode, pattern 1001_0000, step by button ===");
        sw[15] = 1;
        repeat (5) @(posedge clk);
        load_pattern(8'b1001_0000);
        repeat (100) @(posedge clk);
        begin : manual
            integer s0;
            s0 = steps;
            repeat (200) @(posedge clk);
            if (steps != s0) begin $display("FAIL manual mode advanced without a press"); errors = errors + 1; end
            else $display("  PASS no step without a button press");
        end
        press(2); press(2); press(2);                // 3 bits in: 1 0 0, next bit on input = 1
        #1;
        if (led[2] !== 1'b1 || led[1] !== 1'b0) begin
            $display("FAIL before 4th bit: Mealy=%b Moore=%b (expected 1, 0)", led[2], led[1]); errors = errors + 1;
        end else $display("  PASS 4th bit (1) on the input: Mealy=1 already, Moore=0");
        press(2);                                    // 4th bit taken in
        #1;
        if (led[1] !== 1'b1 || led[2] !== 1'b0) begin
            $display("FAIL after 4th bit: Moore=%b Mealy=%b (expected 1, 0)", led[1], led[2]); errors = errors + 1;
        end else $display("  PASS after the 4th bit: Moore=1 (one step later), Mealy=0");
        if (dut.digits[31:16] !== 16'h1001) begin   // one digit per bit: 1 0 0 1
            $display("FAIL left display shows %h, expected 1 0 0 1", dut.digits[31:16]); errors = errors + 1;
        end else $display("  PASS left display shows 1 0 0 1");
        if (led[7:3] !== 5'b10000) begin
            $display("FAIL Moore state LEDs %b, expected 10000 (state 1001)", led[7:3]); errors = errors + 1;
        end else $display("  PASS state LEDs show state 1001");
        press(2);                                    // 5th step: count goes to 1
        check_count("manual: 5 presses of 10010000", 1);

        if (errors == 0) $display("\n*** TOP-LEVEL TESTS PASSED ***\n");
        else             $display("\n*** %0d ERRORS ***\n", errors);
        $finish;
    end

    initial begin #2_000_000; $display("TIMEOUT"); $finish; end
endmodule
