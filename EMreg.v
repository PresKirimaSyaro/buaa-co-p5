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
    input [31:0]    E_A3,
    input [31:0]    E_pc8,
    input [`PRMS_LEN - 1:0]    E_promise,

    output reg [31:0]    M_IR,
    output reg [31:0]    M_RD2,
    output reg [31:0]    M_AO,
    output reg [31:0]    M_A3,
    output reg [31:0]    M_pc8,
    output reg [`PRMS_LEN - 1:0]    M_promise
);

`DECODE_INSTRUCTIONS(E_IR)
`DECODE_PROMISE(E_promise)

always @(posedge clk) begin
    if (reset | clr) begin
        M_IR <= 32'h0000_0000;
        M_RD2 <= 32'h0000_0000;
        M_AO <= 32'h0000_0000;
        M_A3 <= 32'h0000_0000;
        M_pc8 <= 32'h0000_0000;
        M_promise <= 42'd0;
    end
    else begin
        if (en) begin
            M_IR <= E_IR;
            M_RD2 <= E_RD2;
            M_AO <= E_AO;
            M_A3 <= E_A3;
            M_pc8 <= E_pc8;
            M_promise <= (
                |{ins_add, ins_sub, ins_ori, ins_lui, ins_sll} ?
                    {E_AO, target5, 5'd0} :
                    {val32, target5, |lag5 ? lag5-5'd1 : lag5}
            );
        end
    end
end

endmodule