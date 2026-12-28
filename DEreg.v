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
    input [`PRMS_LEN - 1:0]    D_reg_promise,
    input [`PRMS_LEN - 1:0]    D_cp0_promise,
    input [`EINF_LEN - 1:0]    D_excinfo,

    output reg [31:0]    E_IR,
    output reg [31:0]    E_E32,
    output reg [31:0]    E_RD1,
    output reg [31:0]    E_RD2,
    output reg [31:0]    E_pc8,
    output reg [`PRMS_LEN - 1:0]    E_reg_promise,
    output reg [`PRMS_LEN - 1:0]    E_cp0_promise,
    output reg [`EINF_LEN - 1:0]    E_excinfo
);

`DECODE_INSTRUCTIONS(D_IR)
`DECODE_PROMISE(D_reg_promise, lag5, target32, val32)
`DECODE_PROMISE(D_cp0_promise, cp0_lag5, cp0_target32, cp0_val32)
`DECODE_EXCINFO(D_excinfo)

always @(posedge clk) begin
    if (reset | clr) begin
        E_IR <= 32'h0000_0000;
        E_E32 <= 32'h0000_0000;
        E_RD1 <= 32'h0000_0000;
        E_RD2 <= 32'h0000_0000;
        E_reg_promise <= `PRMS_LEN'd0;
        E_cp0_promise <= `PRMS_LEN'd0;
		// clr		iff		 req_exc | req_int | stall
		// when clr = 1, means stall pipeline and insert nop bubble
		// is_bd must be stored:	e.g. mult -> beq -> mflo
		// ins_pc must be stored:	e.g. interrupt when nop @ M
		if (reset) begin
			E_pc8 <= 32'd0;
			E_excinfo <= `EINF_LEN'd0;
		end
		else begin
			E_pc8 <= D_pc8;
			E_excinfo <= {is_bd, 32'b0, ins_pc};
		end
    end
    else begin
        if (en) begin
            E_IR <= D_IR;
            E_E32 <= D_E32;
            E_RD1 <= D_RD1;
            E_RD2 <= D_RD2;
            E_pc8 <= D_pc8;
            E_excinfo <= D_excinfo;
            E_cp0_promise <= (
                ins_mtc0 && |cp0_target32 ?
                    {5'd0, cp0_target32, D_RD2} :
                    {|cp0_lag5 ? cp0_lag5-5'd1: cp0_lag5, cp0_target32, cp0_val32}
            );
            E_reg_promise <= (
                |{ins_jal, ins_jalr} ? 
                    {5'd0, target32, D_pc8} :
                    {|lag5 ? lag5-5'd1: lag5, target32, val32}
            );
        end
    end
end

endmodule