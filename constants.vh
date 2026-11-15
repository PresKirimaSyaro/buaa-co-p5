`ifndef constants_vh
`define constants_vh

// DATA promise
`define PRMS_LEN 69

// ALU_MOD
`define alu_add 5'd0
`define alu_sub 5'd1
`define alu_or  5'd2
`define alu_lui 5'd3
`define alu_sll 5'd4

// NPC_SELECTION
`define npc_imm16	2'd0
`define npc_imm26	2'd1

// DM_MOD
`define dm_by_word	2'd0
`define dm_by_hfwd	2'd1
`define dm_by_byte	2'd2

// CONTROLLER

`define funct_add	6'b10_0000
`define funct_sub	6'b10_0010
`define funct_jr	6'b00_1000
`define funct_sll	6'b00_0000
`define funct_or    6'b10_0101
`define funct_jalr  6'b00_1001
`define funct_sllv  6'b00_0100

`define opcode_ori	6'b00_1101
`define opcode_lw	6'b10_0011
`define opcode_sw	6'b10_1011
`define opcode_beq	6'b00_0100
`define opcode_lui	6'b00_1111
`define opcode_jal	6'b00_0011
`define opcode_addi 6'b00_1000
`define opcode_bne  6'b00_0101
`define opcode_j    6'b00_0010

`endif