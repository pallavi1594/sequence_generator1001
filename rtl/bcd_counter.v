`timescale 1ns / 1ps
//============================================================================
// bcd_counter.v
// 4-digit decimal (BCD) counter, 0000 to 9999, then wraps to 0000.
// Counting directly in BCD means no binary-to-decimal conversion is needed
// for the display.
//============================================================================
module bcd_counter (
    input  wire        clk,
    input  wire        rst,       // clears to 0000
    input  wire        inc,       // count up by one
    output reg  [15:0] bcd        // {thousands, hundreds, tens, ones}
);
    always @(posedge clk) begin
        if (rst) bcd <= 16'h0000;
        else if (inc) begin
            if (bcd[3:0] != 4'd9) bcd[3:0] <= bcd[3:0] + 4'd1;
            else begin
                bcd[3:0] <= 4'd0;
                if (bcd[7:4] != 4'd9) bcd[7:4] <= bcd[7:4] + 4'd1;
                else begin
                    bcd[7:4] <= 4'd0;
                    if (bcd[11:8] != 4'd9) bcd[11:8] <= bcd[11:8] + 4'd1;
                    else begin
                        bcd[11:8] <= 4'd0;
                        bcd[15:12] <= (bcd[15:12] == 4'd9) ? 4'd0 : bcd[15:12] + 4'd1;
                    end
                end
            end
        end
    end
endmodule
