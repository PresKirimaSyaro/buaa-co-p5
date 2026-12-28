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
    input [`PRMS_LEN - 1:0]		E_reg_promise,
    input [`PRMS_LEN - 1:0]		E_cp0_promise,
	input [`EINF_LEN - 1:0]		E_excinfo,

    output reg [31:0]    M_IR,
    output reg [31:0]    M_RD2,
    output reg [31:0]    M_AO,
    output reg [31:0]    M_pc8,
    output reg [`PRMS_LEN - 1:0]	M_reg_promise,
    output reg [`PRMS_LEN - 1:0]	M_cp0_promise,
	output reg [`EINF_LEN - 1:0]	M_excinfo
);

`DECODE_INSTRUCTIONS(E_IR)
`DECODE_PROMISE(E_reg_promise, lag5, target32, val32)
`DECODE_PROMISE(E_cp0_promise, cp0_lag5, cp0_target32, cp0_val32)

always @(posedge clk) begin
    if (reset | clr) begin
        M_IR 		<= 32'h0000_0000;
        M_RD2 		<= 32'h0000_0000;
        M_AO 		<= 32'h0000_0000;
        M_pc8 		<= 32'h0000_0000;
        M_reg_promise 	<= `PRMS_LEN'd0;
        M_cp0_promise 	<= `PRMS_LEN'd0;
		M_excinfo 	<= `EINF_LEN'd0;
    end
    else begin
        if (en) begin
            M_IR 		<= E_IR;
            M_RD2 		<= E_RD2;
            M_AO 		<= E_AO;
            M_pc8 		<= E_pc8;
			M_excinfo 	<= E_excinfo;
            M_cp0_promise 	<= {|cp0_lag5 ? cp0_lag5-5'd1: cp0_lag5, cp0_target32, cp0_val32};
            M_reg_promise 	<= (
                |{cla_rcal, cla_ical, ins_lui, ins_sll} ?
                    {5'd0, target32, E_AO}	:
                ins_mflo	?
                    {5'd0, target32, E_LO}	:
                ins_mfhi	?
                    {5'd0, target32, E_HI}	:
                    {|lag5 ? lag5-5'd1 : lag5, target32, val32}                
            );
        end
    end
end

endmodule