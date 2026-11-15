`include "constants.vh"
`include "decode.vh"

module ECtrl (
    input [31:0]    IR,
    
    output [4:0]    ALU_Mod,
    output [1:0]    MALUA,
    output [1:0]    MALUB
);

`DECODE_INSTRUCTIONS(IR)

assign ALU_Mod = (
    |{ins_add, ins_lw, ins_sw, ins_addi} ? `alu_add :
    ins_sub ? `alu_sub :
    |{ins_ori, ins_or}      ? `alu_or :
    |{ins_sll, ins_sllv}    ? `alu_sll :
    ins_lui ? `alu_lui :
        `alu_add
);
assign MALUA = (
    ins_sll ? 1 :   // use zero_ext32(shamt)
    0   // use RD1
);
assign MALUB = (
    |{ins_ori, ins_lw, ins_sw, ins_lui, ins_addi} ? 1 :   // use ext32(imm16)
    0   // use RD2
);
endmodule