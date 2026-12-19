`timescale 1ns / 1ps
//============================================================================
// seq_detector_mealy.v
// Mealy FSM that detects the pattern 1001 (overlapping).
//
// Mealy = the output depends on the current state AND the current input,
// so "detected" goes high while the 4th bit (the final 1) is still on the
// input, one step EARLIER than the Moore version, with one state fewer.
//
//   State      bits seen so far
//   S_IDLE     nothing useful yet
//   S_1        "1"
//   S_10       "10"
//   S_100      "100"   -> if din = 1 now, detected = 1
//============================================================================
module seq_detector_mealy (
    input  wire clk,
    input  wire rst,
    input  wire en,
    input  wire din,
    output wire detected,
    output reg  [1:0] state
);
    localparam [1:0] S_IDLE = 2'd0,
                     S_1    = 2'd1,
                     S_10   = 2'd2,
                     S_100  = 2'd3;

    reg [1:0] next_state;

    always @* begin
        case (state)
            S_IDLE: next_state = din ? S_1 : S_IDLE;
            S_1:    next_state = din ? S_1 : S_10;
            S_10:   next_state = din ? S_1 : S_100;
            S_100:  next_state = din ? S_1 : S_IDLE;  // 1001 found; its last 1 starts a new match
            default: next_state = S_IDLE;
        endcase
    end

    always @(posedge clk) begin
        if (rst)     state <= S_IDLE;
        else if (en) state <= next_state;
    end

    // output logic (Mealy: state AND input)
    assign detected = (state == S_100) && din;
endmodule
