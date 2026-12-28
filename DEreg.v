`include "constants.vh"
`include "decode.vh"

module DEreg (
    input clk,
    input reset,
    input en,
    input clr,

    input [31:0]    D_IR,
    input [31:0]    D_E32,
    input [31:0]    D_RD1,
    input [31:0]    D_RD2,
    input [31:0]    D_pc8,
    input [31:0]    D_V29,
    input [`PRMS_LEN - 1:0]    D_promise,

    output reg [31:0]    E_IR,
    output reg [31:0]    E_E32,
    output reg [31:0]    E_RD1,
    output reg [31:0]    E_RD2,
    output reg [31:0]    E_pc8,
    output reg [31:0]   E_V29,
    output reg [`PRMS_LEN - 1:0]    E_promise
);

`DECODE_INSTRUCTIONS(D_IR)
`DECODE_PROMISE(D_promise)

always @(posedge clk) begin
    if (reset | clr) begin
        E_IR <= 32'h0000_0000;
        E_E32 <= 32'h0000_0000;
        E_RD1 <= 32'h0000_0000;
        E_RD2 <= 32'h0000_0000;
        E_pc8 <= 32'h0000_0000;
        E_V29 <= 32'h0000_0000;
        E_promise <= `PRMS_LEN'd0;
    end
    else begin
        if (en) begin
            E_IR <= D_IR;
            E_E32 <= D_E32;
            E_RD1 <= D_RD1;
            E_RD2 <= D_RD2;
            E_pc8 <= D_pc8;
            E_V29 <= D_V29;
            E_promise <= (
                |{ins_jal, ins_jalr} ? 
                    {5'd0, target32, D_pc8} :
                    {|lag5 ? lag5-5'd1: lag5, target32, val32}
            );
        end
    end
end

endmodule