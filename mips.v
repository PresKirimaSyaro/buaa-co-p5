`include "constants.vh"

module mips (
    input clk,
    input reset
);

// Control signals for pipeline regs and PC
wire FD_en, FD_clr;
wire DE_en, DE_clr;
wire EM_en, EM_clr;
wire MW_en, MW_clr;

wire PC_en;
assign PC_en = 1'b1;

// datas @F
wire [31:0] pc, pc4, pc8, ins;
assign pc4 = pc + 32'd4;
assign pc8 = pc + 32'd8;

// mux @F
wire [1:0] MPC;
wire [31:0] mpc_res;
assign mpc_res = (
    MPC == 2 ? 
        RF_RD1 :
    MPC == 1 ? 
        NPC_NPC :
        pc4
);

// modules @F
PC PC(.pc(pc), .npc(mpc_res), .clk(clk), .reset(reset), .en(PC_en));
IM mdl_IM(.pc(pc), .instr(ins));


// ==================== D LEVEL ====================

// pipeline
wire [31:0] D_IR, D_pc4, D_pc8;
wire [41:0] D_tag;
FDreg FDreg(
    .clk(clk), .reset(reset), .en(FD_en), .clr(FD_clr),
    .F_IR(ins), .F_pc4(pc4), .F_pc8(pc8), 
    .F_tag(),
    .D_IR(D_IR), .D_pc4(D_pc4), .D_pc8(D_pc8), .D_tag(D_tag)
);

// split IR
wire [5:0] D_opcode, D_funct;
wire [4:0] D_rs, D_rt, D_rd, D_shamt;
wire [15:0] D_imm16;
wire [25:0] D_imm26;
assign {D_opcode, D_rs, D_rt, D_rd, D_shamt, D_funct} = D_IR;
assign D_imm16 = D_IR[0+:16];
assign D_imm26 = D_IR[0+:26];

// data @D
wire [31:0] RF_RD1, RF_RD2, EXT_E32, NPC_NPC;

// controls @D
wire EXT_sign;
wire [1:0] NPC_sel;

// mux @D
wire [1:0] MRFA3;
wire [31:0] mrfa3_res;
assign mrfa3_res = (
    MRFA3 == 2 ? 
        32'd31 :
    MRFA3 == 1 ?
        D_rt :
        D_rd
);

DCtrl DCtrl(
    .IR(D_IR), .zero(RF_RD1 == RF_RD2),
    .EXT_sign(EXT_sign), .NPC_sel(NPC_sel), .MRFA3(MRFA3), .MPC(MPC)
);

// modules @D
RF RF(
    .clk(clk), .reset(reset),
    .A1(D_rs), .A2(D_rt), 
    .RD1(RF_RD1), .RD2(RF_RD2),
    .WE(RF_WE),
    // from W:
        .this_PC(W_pc8 - 32'd8), .A3(W_A3), .WD(mrfwd_res)
);

EXT EXT(.imm16(D_imm16), .sign(EXT_sign), .E32(EXT_E32));
NPC NPC(
    .pc4(D_pc4), .imm16(D_imm16), .imm26(D_imm26),
    .NPC_sel(NPC_sel),
    .npc(NPC_NPC)
);

// ==================== E LEVEL ====================

// pipeline
wire [31:0] E_IR, E_E32, E_RD1, E_RD2, E_A3, E_pc8;
wire [41:0] E_tag;
DEreg DEreg(
    .clk(clk), .reset(reset), .en(DE_en), .clr(DE_clr),
    .D_IR(D_IR), .D_E32(EXT_E32), .D_RD1(RF_RD1), .D_RD2(RF_RD2), 
    .D_A3(mrfa3_res), .D_pc8(D_pc8), 
    .D_tag(),
    .E_IR(E_IR), .E_E32(E_E32), .E_RD1(E_RD1), .E_RD2(E_RD2), 
    .E_A3(E_A3), .E_pc8(E_pc8), .E_tag(E_tag)
);

// split IR
wire [5:0] E_opcode, E_funct;
wire [4:0] E_rs, E_rt, E_rd, E_shamt;
wire [15:0] E_imm16;
wire [25:0] E_imm26;
assign {E_opcode, E_rs, E_rt, E_rd, E_shamt, E_funct} = E_IR;
assign E_imm16 = E_IR[0+:16];
assign E_imm26 = E_IR[0+:26];

// data @E
wire [31:0] AO;

// controls @E
wire [4:0] ALU_Mod;

// mux @E
wire [1:0] MALUA, MALUB;
wire [31:0] malua_res, malub_res;
assign malua_res = (
    MALUA == 1 ?
        {{27{1'b0}}, E_shamt} :
        E_RD1
);
assign malub_res = (
    MALUB == 1 ?
        E_E32 :
        E_RD2
);

ECtrl ECtrl(.IR(E_IR), .ALU_Mod(ALU_Mod), .MALUA(MALUA), .MALUB(MALUB));

// modules @E
ALU ALU(
    .A(malua_res),
    .B(malub_res),
    .Mod(ALU_Mod), .C(AO)
);


// ==================== M LEVEL ====================

// pipeline
wire [31:0] M_IR, M_RD2, M_AO, M_A3, M_pc8;
wire [41:0] M_tag;
EMreg EMreg(
    .clk(clk), .reset(reset), .en(EM_en), .clr(EM_clr),
    .E_IR(E_IR), .E_RD2(E_RD2), .E_AO(AO), .E_A3(E_A3), .E_pc8(E_pc8),
    .E_tag(),
    .M_IR(M_IR), .M_RD2(M_RD2), .M_AO(M_AO), .M_A3(M_A3), .M_pc8(M_pc8), .M_tag(M_tag)
);

// split IR
wire [5:0] M_opcode, M_funct;
wire [4:0] M_rs, M_rt, M_rd, M_shamt;
wire [15:0] M_imm16;
wire [25:0] M_imm26;
assign {M_opcode, M_rs, M_rt, M_rd, M_shamt, M_funct} = M_IR;
assign M_imm16 = M_IR[0+:16];
assign M_imm26 = M_IR[0+:26];

// controls @M
wire [1:0] DM_Mod;
wire DM_WE, DM_sign;

MCtrl MCtrl(.IR(M_IR), .DM_WE(DM_WE), .DM_Mod(DM_Mod), .DM_sign(DM_sign));

// data @M
wire [31:0] DM_DR;

// modules @M
DM DM(
    .clk(clk), .reset(reset), .this_PC(M_pc8 - 32'd8),
    .Addr(M_AO), .WD(M_RD2), 
    .WE(DM_WE), .Mod(DM_Mod), .sign(DM_sign), 
    .RD(DM_DR)
);

// ==================== W LEVEL ====================

// pipeline
wire [31:0] W_IR, W_AO, W_A3, W_DR, W_pc8;
wire [41:0] W_tag;
MWreg MWreg(
    .clk(clk), .reset(reset), .en(MW_en), .clr(MW_clr),
    .M_IR(M_IR), .M_AO(M_AO), .M_A3(M_A3), .M_DR(DM_DR), .M_pc8(M_pc8),
    .M_tag(),
    .W_IR(W_IR), .W_AO(W_AO), .W_A3(W_A3), .W_DR(W_DR), .W_pc8(W_pc8), .W_tag(W_tag)
);

// controls @W
wire RF_WE;

// mux @W
wire [1:0] MRFWD;
wire [31:0] mrfwd_res;
assign mrfwd_res = (
    MRFWD == 2 ? 
        W_pc8 :
    MRFWD == 1 ? 
        W_DR :
        W_AO
);

WCtrl WCtrl(.IR(W_IR), .RF_WE(RF_WE), .MRFWD(MRFWD));

endmodule