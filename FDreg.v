`include "constants.vh"
`include "decode.vh"

module FDreg (
    input clk,
    input reset,
    input en,
    input clr,

    input [31:0]    F_IR,
    input [31:0]    F_pc4,
    input [31:0]    F_pc8,
    input [`PRMS_LEN - 1:0]    F_promise,

    output reg [31:0]   D_IR,
    output reg [31:0]   D_pc4,
    output reg [31:0]   D_pc8,
    output reg [`PRMS_LEN - 1:0]   D_promise
);

always @(posedge clk) begin
    if (reset | clr) begin
        D_IR <= 32'h0000_0000;
        D_pc4 <= 32'h0000_0000;
        D_pc8 <= 32'h0000_0000;
        D_promise <= `PRMS_LEN'd0;
    end
    else begin
        if (en) begin
            D_IR <= F_IR;
            D_pc4 <= F_pc4;
            D_pc8 <= F_pc8;
            D_promise <= F_promise;
        end
    end
end

endmodule