`include "constants.vh"
`include "decode.vh"

module DCtrl (
    input [31:0]    IR,
    input [31:0]    RD1,
    input [31:0]    RD2,
    input [31:0]    D_pc4,
	input [31:0]	EPC,

    output          EXT_sign,
    output [31:0]   D_npc,
    output [1:0]    MPC,
    output          slot_clr,
    output          zero,
	output			has_bd,
	output			wakaranai
);

`DECODE_INSTRUCTIONS(IR)

assign EXT_sign = |{cla_load, cla_save, ins_addi};
assign MPC = (
    |{ins_jr, ins_jalr, ins_jal, ins_j, ins_beq & zero, ins_bne & zero, ins_eret} ? 1:
    0
);
assign D_npc = (
    |{ins_j, ins_jal} ? {
        D_pc4[31-:4],
        imm26,
        2'b00
    } :
    |{ins_jr, ins_jalr} ? RD1 :
	ins_eret ? EPC :
    D_pc4 + {{14{imm16[15]}}, imm16, 2'b00}
);
assign slot_clr = ins_eret;
assign zero = (
    ins_beq ? RD1 == RD2 :
    ins_bne ? RD1 != RD2 :
    1'b0
);
assign has_bd = ~slot_clr & |{
	ins_jr, ins_jalr, ins_jal, ins_j, ins_beq, ins_bne
};
assign wakaranai = ~decode_success;
endmodule