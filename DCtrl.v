`include "constants.vh"
`include "decode.vh"

module DCtrl (
    input [31:0]    IR,
    input [31:0]    RD1,
    input [31:0]    RD2,

    output          EXT_sign,
    output [1:0]    NPC_sel,
    output [1:0]    MPC,
    output          slot_clr,
    output          zero
);

`DECODE_INSTRUCTIONS(IR)

assign EXT_sign = |{ins_lw, ins_sw, ins_addi};
assign NPC_sel = (
    |{ins_beq, ins_bne} ? `npc_imm16 :
    `npc_imm26
);
assign MPC = (
    |{ins_jr, ins_jalr} ? 2:  // use RF/RD1
    |{ins_jal, ins_beq & zero, ins_bne & zero, ins_j} ? 1: // use NPC/NPC
    0   // use pc4
);
assign slot_clr = 1'b0;
assign zero = (
    ins_beq ? RD1 == RD2 :
    ins_bne ? RD1 != RD2 :
    1'b0
);
endmodule