`timescale 1ns / 1ps
//============================================================================
// seq_detector_moore.v
// Moore FSM that detects the pattern 1001 in a serial bit stream.
// Overlapping: in 1001001 the pattern is found twice (the last 1 of the
// first 1001 is the first 1 of the next one).
//
// Moore = the output depends only on the current state, so "detected"
// goes high one step AFTER the 4th bit has been taken in.
//
//   State      meaning (bits seen so far that match the pattern)
//   S_IDLE     nothing useful yet
//   S_1        "1"
//   S_10       "10"
//   S_100      "100"
//   S_1001     "1001"  -> detected = 1
//============================================================================
module seq_detector_moore (
    input  wire clk,
    input  wire rst,       // synchronous, active high
    input  wire en,        // take in one bit when en = 1
    input  wire din,       // serial input bit
    output wire detected,  // 1 while in S_1001
    output reg  [2:0] state
);
    localparam [2:0] S_IDLE = 3'd0,
                     S_1    = 3'd1,
                     S_10   = 3'd2,
                     S_100  = 3'd3,
                     S_1001 = 3'd4;

    reg [2:0] next_state;

    // next-state logic (combinational)
    always @* begin
        case (state)
            S_IDLE: next_state = din ? S_1    : S_IDLE;
            S_1:    next_state = din ? S_1    : S_10;
            S_10:   next_state = din ? S_1    : S_100;
            S_100:  next_state = din ? S_1001 : S_IDLE;
            S_1001: next_state = din ? S_1    : S_10;   // overlap: last 1 starts a new match
            default: next_state = S_IDLE;
        endcase
    end

    // state register
    always @(posedge clk) begin
        if (rst)     state <= S_IDLE;
        else if (en) state <= next_state;
    end

    // output logic (Moore: from state only)
    assign detected = (state == S_1001);
endmodule
