`include "constants.vh"
`include "decode.vh"

module DCtrl (
    input [31:0]    IR,
    input [31:0]    RD1,
    input [31:0]    RD2,
    input [31:0]    D_pc4,

    output          EXT_sign,
    output [31:0]   D_npc,
    output [1:0]    MPC,
    output          slot_clr,
    output          zero
);

`DECODE_INSTRUCTIONS(IR)

wire [25:0] imm26;
wire [15:0] imm16;
assign imm16 = IR[0+:16];
assign imm26 = IR[0+:26];

assign EXT_sign = |{cla_load, cla_save, ins_addi};
assign MPC = (
    |{ins_jr, ins_jalr, ins_jal, ins_j, ins_beq & zero, ins_bne & zero, ins_jap} ? 1:
    0
);
assign D_npc = (
    |{ins_j, ins_jal, ins_jap} ? {
        D_pc4[31-:4],
        imm26,
        2'b00
    } :
    |{ins_jr, ins_jalr} ? RD1 :
    D_pc4 + {{14{imm16[15]}}, imm16, 2'b00}
);
assign slot_clr = 1'b0;
assign zero = (
    ins_beq ? RD1 == RD2 :
    ins_bne ? RD1 != RD2 :
    1'b0
);
endmodule