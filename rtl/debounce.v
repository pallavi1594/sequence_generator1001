`timescale 1ns / 1ps
//============================================================================
// debounce.v
// Cleans a mechanical push button and gives a 1-clock pulse per press.
//  1. two flip-flops synchronize the button to the clock
//  2. the value must stay the same for STABLE clocks (10 ms) to be accepted
//     (a pressed button "bounces" on and off for a few milliseconds)
//  3. a rising edge of the clean value gives one 'press' pulse
//============================================================================
module debounce #(
    parameter integer STABLE = 1_000_000      // 10 ms at 100 MHz
)(
    input  wire clk,
    input  wire btn_in,
    output reg  level,     // clean button level
    output wire press      // 1-clock pulse on each press
);
    reg [1:0]  sync = 2'b00;
    reg [31:0] cnt  = 0;
    reg        level_d = 1'b0;
    initial level = 1'b0;

    always @(posedge clk) begin
        sync <= {sync[0], btn_in};
        if (sync[1] == level) cnt <= 0;
        else if (cnt == STABLE - 1) begin
            level <= sync[1];
            cnt   <= 0;
        end else cnt <= cnt + 1;
        level_d <= level;
    end

    assign press = level & ~level_d;
endmodule
