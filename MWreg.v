`include "constants.vh"
`include "decode.vh"

module MWreg (
    input clk,
    input reset,
    input en,
    input clr,

    input [31:0]    M_IR,
    input [31:0]    M_AO,
    input [31:0]    M_DR,
    input [31:0]    M_pc8,
	input [31:0]	M_RE,
    input [`PRMS_LEN - 1:0]    M_reg_promise,

    output reg [31:0]    W_IR,
    output reg [31:0]    W_AO,
    output reg [31:0]    W_DR,
    output reg [31:0]    W_pc8,
    output reg [`PRMS_LEN - 1:0]    W_reg_promise
);

`DECODE_INSTRUCTIONS(M_IR)
`DECODE_PROMISE(M_reg_promise, lag5, target32, val32)

always @(posedge clk) begin
    if (reset | clr) begin
        W_IR <= 32'h0000_0000;
        W_AO <= 32'h0000_0000;
        W_DR <= 32'h0000_0000;
        W_pc8 <= 32'h0000_0000;
        W_reg_promise <= `PRMS_LEN'd0;
    end
    else begin
        if (en) begin
            W_IR <= M_IR;
            W_AO <= M_AO;
            W_DR <= M_DR;
            W_pc8 <= M_pc8;
            W_reg_promise <= (
				|{cla_load} ?
					{5'd0, target32, M_DR} :
				|{ins_mfc0} ?
					{5'd0, target32, M_RE} :
					{|lag5 ? lag5-5'd1: lag5, target32, val32}
			);
        end
    end
end

endmodule