`ifndef constants_vh
`define constants_vh

// DATA promise
`define PRMS_LEN 69

// EXCEPTION info
`define EINF_LEN 65

// ALU_MOD
`define alu_add     5'd0
`define alu_sub     5'd1
`define alu_or      5'd2
`define alu_lui     5'd3
`define alu_sll     5'd4
`define alu_and     5'd5
`define alu_slt     5'd6
`define alu_sltu    5'd7

// NPC_SELECTION
`define npc_imm16	2'd0
`define npc_imm26	2'd1

// DM_MOD
`define dm_by_word	2'd0
`define dm_by_hfwd	2'd1
`define dm_by_byte	2'd2

// CONTROLLER

`define funct_add	6'h20
`define funct_sub	6'h22
`define funct_or    6'h25
`define funct_and   6'h24
`define funct_sllv  6'h04
`define funct_slt   6'h2a
`define funct_sltu  6'h2b

`define funct_sll	6'b00_0000

`define opcode_lui	6'hf

`define funct_mfhi  6'h10
`define funct_mflo  6'h12
`define funct_mthi  6'h11
`define funct_mtlo  6'h13
`define funct_mult  6'h18
`define funct_multu 6'h19
`define funct_div   6'h1a
`define funct_divu  6'h1b

`define funct_jr	6'b00_1000
`define funct_jalr  6'b00_1001
`define opcode_beq	6'b00_0100
`define opcode_jal	6'b00_0011
`define opcode_bne  6'b00_0101
`define opcode_j    6'b00_0010
`define funct_teq	6'b11_0100

`define opcode_ori	6'hd
`define opcode_addi 6'h8
`define opcode_andi 6'hc

`define opcode_lb   6'h20
`define opcode_lbu  6'h24
`define opcode_lh   6'h21
`define opcode_lhu  6'h25
`define opcode_lw	6'h23

`define opcode_sb   6'h28
`define opcode_sh   6'h29
`define opcode_sw   6'h2b

`define funct_syscall	6'b00_1100
`define opcode_cop0		6'b01_0000
`define rs_mfc0			5'b0_0000
`define rs_mtc0			5'b0_0100

// exception ids

`define excid_nothing			5'd0
`define excid_pc_unaligned		5'd1
`define excid_pc_outofrange		5'd2
`define excid_dco_wakaranai		5'd3
`define excid_dco_syscall		5'd4
`define excid_alu_overflow		5'd5
`define excid_mem_malaligned	5'd6
`define excid_mem_gunmu			5'd7
`define excid_mem_nothisway		5'd8
`define excid_mem_yomudake		5'd9
`define excid_teq_trap			5'd10

`endif