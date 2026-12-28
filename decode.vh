`ifndef DECODE_VH
`define DECODE_VH

`define DECODE_INSTRUCTIONS(IR)                             \
    wire [5:0] opcode, funct;                               \
    assign opcode = IR[31-:6];                              \
    assign funct  = IR[0+:6];                               \
    \
    wire ins_lui;   \
    wire ins_sll;   \
    wire ins_beq, ins_jal, ins_jr;      \
    wire ins_bne, ins_j, ins_jalr;      \
    wire ins_mult, ins_multu, ins_div, ins_divu;            \
    wire ins_mflo, ins_mfhi, ins_mtlo, ins_mthi;            \
    \
    wire ins_addi, ins_andi, ins_ori;                       \
    wire ins_add, ins_sub, ins_or, ins_and, ins_sllv, ins_slt, ins_sltu;       \
    wire ins_lb, ins_lbu, ins_lh, ins_lhu, ins_lw;          \
    wire ins_sb, ins_sh, ins_sw;                            \
    \
    wire cla_load, cla_save, cla_rcal, cla_ical, cla_mudv;  \
    \
    assign ins_add  = (~|opcode) && (funct == `funct_add);  \
    assign ins_sub  = (~|opcode) && (funct == `funct_sub);  \
    assign ins_or   = (~|opcode) && (funct == `funct_or);   \
    assign ins_and  = (~|opcode) && (funct == `funct_and);  \
    assign ins_sllv = (~|opcode) && (funct == `funct_sllv); \
    assign ins_slt  = (~|opcode) && (funct == `funct_slt);  \
    assign ins_sltu = (~|opcode) && (funct == `funct_sltu); \
    assign cla_rcal = |{ins_add, ins_sub, ins_or, ins_and, ins_sllv, ins_slt, ins_sltu};        \
    \
    assign ins_addi = opcode == `opcode_addi;               \
    assign ins_ori  = opcode == `opcode_ori;                \
    assign ins_andi = opcode == `opcode_andi;               \
    assign cla_ical = |{ins_ori, ins_addi, ins_andi};       \
    \
    assign ins_beq = opcode == `opcode_beq;                 \
    assign ins_lui = opcode == `opcode_lui;                 \
    assign ins_jal = opcode == `opcode_jal;                 \
    assign ins_jr  = (~|opcode) && (funct == `funct_jr);    \
    assign ins_sll = (~|opcode) && (funct == `funct_sll);   \
    assign ins_bne  = opcode == `opcode_bne;                \
    assign ins_j    = opcode == `opcode_j;                  \
    assign ins_jalr = (~|opcode) && (funct == `funct_jalr); \
    \
    assign ins_lb   = opcode == `opcode_lb;                 \
    assign ins_lbu  = opcode == `opcode_lbu;                \
    assign ins_lh   = opcode == `opcode_lh;                 \
    assign ins_lhu  = opcode == `opcode_lhu;                \
    assign ins_lw   = opcode == `opcode_lw;                 \
    assign cla_load = |{ins_lb, ins_lbu, ins_lh, ins_lhu, ins_lw};  \
    \
    assign ins_sb   = opcode == `opcode_sb;                 \
    assign ins_sh   = opcode == `opcode_sh;                 \
    assign ins_sw   = opcode == `opcode_sw;                 \
    assign cla_save = |{ins_sb, ins_sh, ins_sw};            \
    \
    assign ins_mult = (~|opcode) && funct == `funct_mult;   \
    assign ins_multu = (~|opcode) && funct == `funct_multu; \
    assign ins_div  = (~|opcode) && funct == `funct_div;    \
    assign ins_divu = (~|opcode) && funct == `funct_divu;   \
    assign ins_mflo = (~|opcode) && funct == `funct_mflo;   \
    assign ins_mfhi = (~|opcode) && funct == `funct_mfhi;   \
    assign ins_mtlo = (~|opcode) && funct == `funct_mtlo;   \
    assign ins_mthi = (~|opcode) && funct == `funct_mthi;   \
    assign cla_mudv = |{ins_mult, ins_multu, ins_div, ins_divu}; \
    \
    wire ins_jap;    \
    assign ins_jap  = opcode == `opcode_jap;

`define DECODE_PROMISE(PRMS)                        \
    wire [4:0] lag5;                                \
    wire [31:0] target32, val32;                    \
    assign {lag5, target32, val32} = PRMS[0+:69];

`endif
