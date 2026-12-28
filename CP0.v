`include "constants.vh"
`include "decode.vh"

module CP0 (
	input clk,
    input reset,

	input [4:0]		RAddr,
	input [4:0]		WAddr,
	output [31:0]	RD,
	input [31:0]	WD,
	input			WE,

	input [31:0]			M_IR,
	input [`EINF_LEN - 1:0]	M_excinfo,
	input [5:0]				hw_int,
	
	output reg [31:0]		EPC,
	output req_int,
	output req_exc
);

`DECODE_INSTRUCTIONS(M_IR)
`DECODE_EXCINFO(M_excinfo)

reg [5:0] SR_IM;
reg SR_EXL, SR_IE;

reg [5:0] Cause_IP;
reg [4:0] Cause_ExcCode;
reg Cause_BD;

wire [31:0] SR		= {16'b0, SR_IM, 8'b0, SR_EXL, SR_IE};
wire [31:0] Cause	= {Cause_BD, 15'b0, Cause_IP, 3'b0, Cause_ExcCode, 2'b00};

wire [4:0] trans_ExcCode = (
	exc_map[`excid_pc_unaligned]	? 
		5'd4 :
	exc_map[`excid_pc_outofrange]	? 
		5'd4 :
	exc_map[`excid_dco_wakaranai] 	? 
		5'd10 :
	exc_map[`excid_dco_syscall] 	? 
		5'd8 :
	exc_map[`excid_teq_trap] & ins_teq		?
		5'd13 :
	exc_map[`excid_alu_overflow] 	& |{cla_load, cla_save, ins_add, ins_addi, ins_sub} ? 
		(
			cla_load ? 5'd4 :
			cla_save ? 5'd5 :
			5'd12
		) :
	exc_map[`excid_mem_malaligned] 	& |{ins_lw, ins_lh, ins_lhu, ins_sw, ins_sh} ? 
		(cla_load ? 5'd4 : 5'd5) :
	exc_map[`excid_mem_gunmu] 		& |{cla_load, cla_save} ? 
		(cla_load ? 5'd4 : 5'd5) :
	exc_map[`excid_mem_nothisway] 	& |{ins_lh, ins_lhu, ins_lb, ins_lbu, ins_sh, ins_sb} ? 
		(cla_load ? 5'd4 : 5'd5) :
	exc_map[`excid_mem_yomudake] 	& cla_save ? 
		5'd5 :
	// no hit
	5'd0
);

assign req_int 	= |(hw_int & SR_IM) && SR_IE && !SR_EXL;
assign req_exc 	= !req_int && trans_ExcCode != 5'd0 && !SR_EXL;

assign RD = (
	RAddr == 5'd12 ? SR :
	RAddr == 5'd13 ? Cause :
	RAddr == 5'd14 ? EPC :
	32'd0
);

always @(posedge clk) begin
	if (reset) begin
		SR_IM 	<= 6'b0;
		SR_EXL 	<= 1'b0;
		SR_IE	<= 1'b0;
		Cause_IP		<= 6'b0;
		Cause_ExcCode	<= 5'b0;
		Cause_BD		<= 1'b0;
		EPC		<= 32'd0;
	end
	else begin 
		Cause_IP	<= hw_int;
		if (req_int | req_exc) begin
			Cause_BD		<= is_bd;
			Cause_ExcCode	<= req_int ? 5'b0 : trans_ExcCode;
			SR_EXL <= 1'b1;
			EPC	<= (
				is_bd ?
					ins_pc - 32'd4 :
					ins_pc
			);
		end
		else if (ins_eret) SR_EXL <= 1'b0;
		else if (WE) begin
			case (WAddr)
				5'd12: begin
					SR_IM	<= WD[15:10];
					SR_EXL	<= WD[1];
					SR_IE	<= WD[0];
				end
				5'd14:
					EPC 	<= WD;
			endcase
		end
	end 
end
endmodule