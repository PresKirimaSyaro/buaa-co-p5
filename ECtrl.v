`include "constants.vh"
`include "decode.vh"

module ECtrl (
    input [31:0]    IR,
    input [31:0]    RD1,
    input [31:0]    RD2,
    
    output [4:0]    ALU_Mod,
    output [1:0]    MALUA,
    output [1:0]    MALUB,
    output          start
);

`DECODE_INSTRUCTIONS(IR)

assign ALU_Mod = (
    |{cla_load, cla_save, ins_add, ins_addi} ? 
        `alu_add :
    ins_sub ? 
        `alu_sub :
    |{ins_ori, ins_or} ? 
        `alu_or :
    |{ins_sll, ins_sllv} ? 
        `alu_sll :
    ins_lui ? 
        `alu_lui :
    |{ins_and, ins_andi} ?
        `alu_and :
    ins_slt ?
        `alu_slt :
    ins_sltu ?
        `alu_sltu :
    // default:
        `alu_add
);
assign MALUA = (
    ins_sll ? 1 :   // use zero_ext32(shamt)
    0   // use RD1
);
assign MALUB = (
    |{cla_load, cla_save, cla_ical, ins_lui} ? 1 :   // use ext32(imm16)
    0   // use RD2
);
assign start = cla_mudv;
endmodule