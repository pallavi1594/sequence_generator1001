`timescale 1ns / 1ps
//============================================================================
// tick_gen.v
// Produces a 1-clock-wide pulse every DIV clocks. Used as a clock ENABLE
// (not a new clock) so the whole design stays on the 100 MHz clock.
//   100 MHz / 50,000,000 = 2 pulses per second
//============================================================================
module tick_gen #(
    parameter integer DIV = 50_000_000
)(
    input  wire clk,
    input  wire rst,
    output reg  tick
);
    reg [31:0] cnt;
    always @(posedge clk) begin
        if (rst) begin
            cnt  <= 0;
            tick <= 1'b0;
        end else if (cnt == DIV - 1) begin
            cnt  <= 0;
            tick <= 1'b1;
        end else begin
            cnt  <= cnt + 1;
            tick <= 1'b0;
        end
    end
endmodule
