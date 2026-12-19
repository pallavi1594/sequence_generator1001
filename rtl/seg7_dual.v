`timescale 1ns / 1ps
//============================================================================
// seg7_dual.v  --  driver for the Boolean Board's two 4-digit displays
// The Boolean Board has TWO independent displays (D1 and D0), each with its
// own 4 anodes and its own 8 segment lines. Both are scanned in parallel,
// so each digit is lit 1/4 of the time (brighter than one 8-digit scan).
//
// Polarity: ACTIVE_LOW = 1 means a 0 turns a segment/digit on.
// Segment bus order: seg[7:0] = {dp, g, f, e, d, c, b, a}
//
// Digit codes (4 bits):
//   0-9 digit | 10 blank | 11 '-' | 12 'C' | 13 degree | 14 'E' | 15 'r'
// digits = {d7, d6, ..., d0}: d7..d4 go to the left display, d3..d0 right.
// Inside each display AN[0] is assumed to be the right-most digit.
//============================================================================
module seg7_dual #(
    parameter integer REFRESH_BITS = 19,    // 100MHz / 2^17 -> ~763 Hz per digit
    parameter integer ACTIVE_LOW   = 1      // 1: segments/anodes light on 0 (Boolean board)
)(
    input  wire        clk,
    input  wire        rst,
    input  wire [31:0] digits,
    input  wire [7:0]  dp_mask,              // 1 = light that digit's dot
    output reg  [7:0]  seg_left,             // {dp,g,f,e,d,c,b,a}, active low
    output reg  [3:0]  an_left,              // active low
    output reg  [7:0]  seg_right,
    output reg  [3:0]  an_right
);
    reg [REFRESH_BITS-1:0] refresh;
    always @(posedge clk)
        if (rst) refresh <= 0;
        else     refresh <= refresh + 1'b1;

    wire [1:0] sel = refresh[REFRESH_BITS-1 -: 2];

    function [6:0] pattern(input [3:0] code);        // active-high {g..a}
        case (code)
            4'd0:  pattern = 7'b0111111;
            4'd1:  pattern = 7'b0000110;
            4'd2:  pattern = 7'b1011011;
            4'd3:  pattern = 7'b1001111;
            4'd4:  pattern = 7'b1100110;
            4'd5:  pattern = 7'b1101101;
            4'd6:  pattern = 7'b1111101;
            4'd7:  pattern = 7'b0000111;
            4'd8:  pattern = 7'b1111111;
            4'd9:  pattern = 7'b1101111;
            4'd10: pattern = 7'b0000000;      // blank
            4'd11: pattern = 7'b1000000;      // -
            4'd12: pattern = 7'b0111001;      // C
            4'd13: pattern = 7'b1100011;      // degree
            4'd14: pattern = 7'b1111001;      // E
            default: pattern = 7'b1010000;    // r
        endcase
    endfunction

    wire [3:0] code_r = digits[sel*4      +: 4];     // d0..d3
    wire [3:0] code_l = digits[16 + sel*4 +: 4];     // d4..d7

    wire [7:0] on_r = {dp_mask[sel],     pattern(code_r)};
    wire [7:0] on_l = {dp_mask[4 + sel], pattern(code_l)};
    wire [3:0] an_on = 4'b0001 << sel;

    always @(posedge clk) begin
        seg_right <= ACTIVE_LOW ? ~on_r  : on_r;
        seg_left  <= ACTIVE_LOW ? ~on_l  : on_l;
        an_right  <= ACTIVE_LOW ? ~an_on : an_on;
        an_left   <= ACTIVE_LOW ? ~an_on : an_on;
    end
endmodule
