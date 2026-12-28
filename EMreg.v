`include "constants.vh"
`include "decode.vh"

module EMreg (
    input clk,
    input reset,
    input en,
    input clr,

    input [31:0]    E_IR,
    input [31:0]    E_RD2,
    input [31:0]    E_AO,
    input [31:0]    E_pc8,
    input [31:0]    E_LO,
    input [31:0]    E_HI,
    input [31:0]    E_V29,
    input [`PRMS_LEN - 1:0]    E_promise,

    output reg [31:0]    M_IR,
    output reg [31:0]    M_RD2,
    output reg [31:0]    M_AO,
    output reg [31:0]    M_pc8,
    output reg [31:0]   M_V29,
    output reg [`PRMS_LEN - 1:0]    M_promise
);

`DECODE_INSTRUCTIONS(E_IR)
`DECODE_PROMISE(E_promise)

always @(posedge clk) begin
    if (reset | clr) begin
        M_IR <= 32'h0000_0000;
        M_RD2 <= 32'h0000_0000;
        M_AO <= 32'h0000_0000;
        M_pc8 <= 32'h0000_0000;
        M_V29 <= 32'h0000_0000;
        M_promise <= `PRMS_LEN'd0;
    end
    else begin
        if (en) begin
            M_IR <= E_IR;
            M_RD2 <= E_RD2;
            M_AO <= E_AO;
            M_pc8 <= E_pc8;
            M_V29 <= E_V29;
            M_promise <= (
                |{cla_rcal, cla_ical, ins_lui, ins_sll} ?
                    {5'd0, target32, E_AO}  :
                ins_mflo    ?
                    {5'd0, target32, E_LO}    :
                ins_mfhi    ?
                    {5'd0, target32, E_HI}    :
                    {|lag5 ? lag5-5'd1 : lag5, target32, val32}                
            );
        end
    end
end

endmodule