`include "constants.vh"
`include "decode.vh"

module DCtrl (
    input [31:0]    IR,
    input           zero,

    output          EXT_sign,
    output [1:0]    NPC_sel,
    
    output [1:0]    MRFA3,
    output [1:0]    MPC
);

`DECODE_INSTRUCTIONS(IR)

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