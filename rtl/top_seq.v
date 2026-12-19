`timescale 1ns / 1ps
//============================================================================
// top_seq.v  --  Sequence Generator + "1001" Detector on the Boolean Board
//
// The generator sends an 8-bit pattern one bit at a time (2 bits/second,
// or one bit per button press). Two FSMs (Moore and Mealy) watch the bits
// and flag every "1001", overlapping matches included.
//
// Controls
//   btn[0]  reset
//   btn[1]  load the pattern from sw[7:0] (also clears count + detectors)
//   btn[2]  step one bit (manual mode)
//   sw[7:0] pattern to load
//   sw[15]  0 = automatic, 2 bits per second   1 = manual, btn[2] steps
//
// Outputs
//   left display  (4 digits): the last 4 bits received, e.g. "1001"
//   right display (4 digits): number of 1001 detections, 0000-9999
//   led[0]      current bit from the generator
//   led[1]      Moore detector output
//   led[2]      Mealy detector output (lights one step earlier than Moore)
//   led[7:3]    Moore state, one LED per state (IDLE,1,10,100,1001)
//   led[15:8]   generator shift register (the next bits to be sent)
//============================================================================
module top_seq #(
    parameter integer TICK_DIV     = 50_000_000,  // 100 MHz / 50e6 = 2 steps per second
    parameter integer DEB_STABLE   = 1_000_000,   // 10 ms button debounce
    parameter integer REFRESH_BITS = 19,
    parameter integer SEG_ACTIVE_LOW = 1,
    parameter integer LEFT_IS_D1   = 1            // set 0 if the two displays look swapped
)(
    input  wire        clk,
    input  wire [3:0]  btn,
    input  wire [15:0] sw,
    output wire [15:0] led,
    output wire [3:0]  D0_AN,
    output wire [7:0]  D0_SEG,
    output wire [3:0]  D1_AN,
    output wire [7:0]  D1_SEG
);
    // ---------------- buttons ----------------
    wire rst_level, load_press, step_press, unused_level1, unused_level2;
    wire unused_press0;
    debounce #(.STABLE(DEB_STABLE)) u_db0 (.clk(clk), .btn_in(btn[0]), .level(rst_level),     .press(unused_press0));
    debounce #(.STABLE(DEB_STABLE)) u_db1 (.clk(clk), .btn_in(btn[1]), .level(unused_level1), .press(load_press));
    debounce #(.STABLE(DEB_STABLE)) u_db2 (.clk(clk), .btn_in(btn[2]), .level(unused_level2), .press(step_press));

    wire rst   = rst_level;
    wire clear = rst | load_press;          // loading a new pattern starts fresh

    // ---------------- step enable ----------------
    reg [1:0] sw15_sync;
    always @(posedge clk) sw15_sync <= {sw15_sync[0], sw[15]};
    wire manual = sw15_sync[1];

    wire tick;
    tick_gen #(.DIV(TICK_DIV)) u_tick (.clk(clk), .rst(rst), .tick(tick));
    wire step = manual ? step_press : tick;

    // ---------------- generator ----------------
    wire       bit_out;
    wire [7:0] gen_sr;
    seq_generator u_gen (.clk(clk), .rst(rst), .load(load_press), .pattern(sw[7:0]),
                         .en(step), .dout(bit_out), .sr(gen_sr));

    // ---------------- detectors ----------------
    wire       det_moore, det_mealy;
    wire [2:0] st_moore;
    wire [1:0] st_mealy;
    seq_detector_moore u_moore (.clk(clk), .rst(clear), .en(step), .din(bit_out),
                                .detected(det_moore), .state(st_moore));
    seq_detector_mealy u_mealy (.clk(clk), .rst(clear), .en(step), .din(bit_out),
                                .detected(det_mealy), .state(st_mealy));

    // ---------------- count + history ----------------
    // Moore 'detected' stays high for exactly one step, so counting it once
    // at the end of that step counts each match exactly once.
    wire [15:0] count_bcd;
    bcd_counter u_cnt (.clk(clk), .rst(clear), .inc(step & det_moore), .bcd(count_bcd));

    reg [3:0] last4;                         // last 4 bits taken in by the detectors
    always @(posedge clk)
        if (clear)     last4 <= 4'b0000;
        else if (step) last4 <= {last4[2:0], bit_out};

    // ---------------- display ----------------
    // left: last 4 bits as 1/0 digits, right: detection count
    wire [31:0] digits = {3'b000, last4[3], 3'b000, last4[2], 3'b000, last4[1], 3'b000, last4[0],
                          count_bcd};
    wire [7:0] seg_l, seg_r;
    wire [3:0] an_l, an_r;
    seg7_dual #(.REFRESH_BITS(REFRESH_BITS), .ACTIVE_LOW(SEG_ACTIVE_LOW)) u_seg (
        .clk(clk), .rst(rst), .digits(digits), .dp_mask(8'b0),
        .seg_left(seg_l), .an_left(an_l), .seg_right(seg_r), .an_right(an_r));

    assign D1_SEG = LEFT_IS_D1 ? seg_l : seg_r;
    assign D1_AN  = LEFT_IS_D1 ? an_l  : an_r;
    assign D0_SEG = LEFT_IS_D1 ? seg_r : seg_l;
    assign D0_AN  = LEFT_IS_D1 ? an_r  : an_l;

    // ---------------- LEDs ----------------
    wire [4:0] moore_onehot = 5'b00001 << st_moore;   // IDLE, 1, 10, 100, 1001
    assign led = {gen_sr, moore_onehot, det_mealy, det_moore, bit_out};
endmodule
