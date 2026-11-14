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
    |{ins_add, ins_lw, ins_sw} ? `alu_add :
    ins_sub ? `alu_sub :
    ins_ori ? `alu_or :
    ins_sll ? `alu_sll :
    ins_lui ? `alu_lui :
        `alu_add
);
assign MALUA = (
    ins_sll ? 1 :
    0
);
assign MALUB = (
    |{ins_ori, ins_lw, ins_sw, ins_lui} ? 1 :
    0
);
endmodule