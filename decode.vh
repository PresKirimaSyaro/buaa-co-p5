`ifndef DECODE_VH
`define DECODE_VH

`define DECODE_INSTRUCTIONS(IR) 									\
    wire [5:0] opcode 	= IR[31-:6]; 								\
    wire [5:0] funct  	= IR[0+:6]; 								\
	wire [4:0] rs		= IR[25:21];								\
	wire [4:0] rt		= IR[20:16];								\
	wire [4:0] rd		= IR[15:11];								\
	wire [4:0] shamt	= IR[10:6];									\
	wire [15:0] imm16	= IR[0+:16];								\
	wire [25:0] imm26 	= IR[0+:26];								\
    																\
    wire ins_add  = (~|opcode) && funct == `funct_add;	 			\
    wire ins_sub  = (~|opcode) && funct == `funct_sub;	 			\
    wire ins_or   = (~|opcode) && funct == `funct_or; 				\
    wire ins_and  = (~|opcode) && funct == `funct_and; 				\
    wire ins_sllv = (~|opcode) && funct == `funct_sllv; 			\
    wire ins_slt  = (~|opcode) && funct == `funct_slt; 				\
    wire ins_sltu = (~|opcode) && funct == `funct_sltu; 			\
    wire cla_rcal = |{ins_add, ins_sub, ins_or, ins_and, ins_sllv, ins_slt, ins_sltu}; \
    																\
    wire ins_addi = opcode == `opcode_addi; 						\
    wire ins_ori  = opcode == `opcode_ori; 							\
    wire ins_andi = opcode == `opcode_andi; 						\
    wire cla_ical = |{ins_ori, ins_addi, ins_andi}; 				\
    																\
    wire ins_lb   = opcode == `opcode_lb; 							\
    wire ins_lbu  = opcode == `opcode_lbu; 							\
    wire ins_lh   = opcode == `opcode_lh; 							\
    wire ins_lhu  = opcode == `opcode_lhu; 							\
    wire ins_lw   = opcode == `opcode_lw; 							\
    wire cla_load = |{ins_lb, ins_lbu, ins_lh, ins_lhu, ins_lw}; 	\
    																\
    wire ins_sb   = opcode == `opcode_sb; 							\
    wire ins_sh   = opcode == `opcode_sh; 							\
    wire ins_sw   = opcode == `opcode_sw; 							\
    wire cla_save = |{ins_sb, ins_sh, ins_sw}; 						\
    																\
    wire ins_mult  = (~|opcode) && funct == `funct_mult; 			\
    wire ins_multu = (~|opcode) && funct == `funct_multu; 			\
    wire ins_div   = (~|opcode) && funct == `funct_div; 			\
    wire ins_divu  = (~|opcode) && funct == `funct_divu; 			\
    wire cla_mudv  = |{ins_mult, ins_multu, ins_div, ins_divu}; 	\
																	\
    wire ins_beq 	= opcode == `opcode_beq; 						\
    wire ins_lui 	= opcode == `opcode_lui; 						\
    wire ins_jal 	= opcode == `opcode_jal; 						\
    wire ins_jr  	= (~|opcode) && funct == `funct_jr; 			\
    wire ins_sll 	= (~|opcode) && funct == `funct_sll; 			\
    wire ins_bne 	= opcode == `opcode_bne; 						\
    wire ins_j   	= opcode == `opcode_j; 							\
    wire ins_jalr 	= (~|opcode) && funct == `funct_jalr; 			\
	wire ins_mflo  	= (~|opcode) && funct == `funct_mflo; 			\
    wire ins_mfhi  	= (~|opcode) && funct == `funct_mfhi; 			\
    wire ins_mtlo  	= (~|opcode) && funct == `funct_mtlo; 			\
    wire ins_mthi  	= (~|opcode) && funct == `funct_mthi; 			\
    																\
    wire ins_syscall	= (~|opcode) && funct == `funct_syscall; 	\
	wire ins_mfc0	= opcode == `opcode_cop0 && rs == `rs_mfc0;		\
	wire ins_mtc0	= opcode == `opcode_cop0 && rs == `rs_mtc0;		\
	wire ins_eret	= IR == 32'h4200_0018;							\
	wire ins_teq	= (~|opcode) && funct == `funct_teq;			\
    																\
    wire decode_success = |{ 										\
        cla_rcal, cla_ical, cla_load, cla_save, cla_mudv, 			\
        ins_beq, ins_lui, ins_jal, ins_jr, 							\
        ins_sll, ins_bne, ins_j, ins_jalr, 							\
        ins_mflo, ins_mfhi, ins_mtlo, ins_mthi, 					\
		ins_syscall, ins_mfc0, ins_mtc0, ins_eret, ins_teq			\
    };

`define DECODE_PROMISE(PRMS, LAG, TARGET, VAL)                        \
    wire [4:0] LAG;                                \
    wire [31:0] TARGET, VAL;                    \
    assign {LAG, TARGET, VAL} = PRMS[0+:`PRMS_LEN];

`define DECODE_EXCINFO(EINF)                     	\
    wire is_bd;                                  	\
    wire [31:0] exc_map, ins_pc;                  	\
    assign {is_bd, exc_map, ins_pc} = EINF[0+:`EINF_LEN];

`endif
