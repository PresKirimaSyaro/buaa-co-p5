`include "constants.vh"

module MCtrl (
    input [31:0]    IR,
    
    output          DM_WE,
    output [1:0]    DM_Mod,
    output          DM_sign
);
wire [5:0] opcode, funct;
assign opcode = IR[31-: 6];
assign funct = IR[0+: 6];

wire ins_add, ins_sub, ins_ori, ins_lw, ins_sw, ins_beq, ins_lui, ins_jal, ins_jr, ins_sll;
assign ins_add 	= (~|opcode) && funct == `funct_add;
assign ins_sub 	= (~|opcode) && funct == `funct_sub;
assign ins_ori 	= opcode == `opcode_ori;
assign ins_lw	= opcode == `opcode_lw;
assign ins_sw	= opcode == `opcode_sw;
assign ins_beq	= opcode == `opcode_beq;
assign ins_lui	= opcode == `opcode_lui;
assign ins_jal	= opcode == `opcode_jal;
assign ins_jr	= (~|opcode) && funct == `funct_jr;
assign ins_sll	= (~|opcode) && funct == `funct_sll;

assign DM_WE = |{ins_sw};
assign DM_Mod = `dm_by_word;
assign DM_sign = 1'b0;
endmodule