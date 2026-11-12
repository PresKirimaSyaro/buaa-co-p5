`include "constants.vh"

module DCtrl (
    input [31:0]    IR,
    input           zero,

    output          EXT_sign,
    output [1:0]    NPC_sel,
    
    output [1:0]    MRFA3,
    output [1:0]    MPC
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

assign EXT_sign = |{ins_lw, ins_sw};
assign NPC_sel = (
    |{ins_beq} ? `npc_imm16 :
    `npc_imm26
);
assign MRFA3 = (
    |{ins_jal} ? 2:
    |{ins_ori, ins_lw, ins_lui} ? 1:
    0
);
assign MPC = (
    |{ins_jr} ? 2:
    |{ins_jal, ins_beq & zero} ? 1:
    0
);
endmodule