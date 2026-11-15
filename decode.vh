`ifndef DECODE_VH
`define DECODE_VH

`define DECODE_INSTRUCTIONS(IR)                                    \
    wire [5:0] opcode, funct;                                      \
    assign opcode = IR[31-:6];                                     \
    assign funct  = IR[0+:6];                                      \
                                                                    \
    wire ins_add, ins_sub, ins_ori, ins_lw, ins_sw;                 \
    wire ins_beq, ins_lui, ins_jal, ins_jr, ins_sll;                \
    wire ins_or, ins_addi, ins_bne, ins_j, ins_jalr;                \
    wire ins_sllv;  \
                                                                    \
    assign ins_add = (~|opcode) && (funct == `funct_add);           \
    assign ins_sub = (~|opcode) && (funct == `funct_sub);           \
    assign ins_ori = opcode == `opcode_ori;                         \
    assign ins_lw  = opcode == `opcode_lw;                          \
    assign ins_sw  = opcode == `opcode_sw;                          \
    assign ins_beq = opcode == `opcode_beq;                         \
    assign ins_lui = opcode == `opcode_lui;                         \
    assign ins_jal = opcode == `opcode_jal;                         \
    assign ins_jr  = (~|opcode) && (funct == `funct_jr);            \
    assign ins_sll = (~|opcode) && (funct == `funct_sll);           \
    assign ins_or  = (~|opcode) && (funct == `funct_or);            \
    assign ins_addi = opcode == `opcode_addi;                       \
    assign ins_bne  = opcode == `opcode_bne;                        \
    assign ins_j    = opcode == `opcode_j;                          \
    assign ins_jalr = (~|opcode) && (funct == `funct_jalr);         \
    assign ins_sllv = (~|opcode) && (funct == `funct_sllv);

`define DECODE_PROMISE(PRMS)            \
    wire [4:0] lag5;           \
    wire [31:0] target32, val32;                  \
    assign {lag5, target32, val32} = PRMS[0+:69];

`endif