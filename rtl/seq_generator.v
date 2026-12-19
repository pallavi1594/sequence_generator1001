`timescale 1ns / 1ps
//============================================================================
// seq_generator.v
// Programmable sequence generator: an 8-bit circular shift register.
// The pattern is loaded from the switches; on every step the register
// rotates left and its top bit is sent out, so the 8-bit pattern repeats
// forever: b7 b6 b5 b4 b3 b2 b1 b0 b7 b6 ...
//
// Default pattern 1001_0010 gives the stream 10010010 10010010 ...
// which contains 1001 twice per 8 bits (once overlapping).
//============================================================================
module seq_generator #(
    parameter [7:0] DEFAULT_PATTERN = 8'b1001_0010
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       load,      // 1-cycle pulse: load a new pattern
    input  wire [7:0] pattern,
    input  wire       en,        // advance one bit
    output wire       dout,      // current output bit
    output reg  [7:0] sr         // shift register (shown on LEDs)
);
    always @(posedge clk) begin
        if (rst)       sr <= DEFAULT_PATTERN;
        else if (load) sr <= pattern;
        else if (en)   sr <= {sr[6:0], sr[7]};   // rotate left
    end

    assign dout = sr[7];
endmodule
