`include "constants.vh"
`include "decode.vh"

module mips (
    input clk,
    input reset
);

// ==================== FUNCTIONS ====================
// ===================================================

// issue the promise
function [`PRMS_LEN - 1:0] issue_promise(input [31:0] IR);
// promise: 
//      0... || lag(5) || target(32) || val(32)
reg [5:0] opcode, funct;
reg [4:0] rs, rt, rd, shamt;
reg [15:0] imm16;
reg [25:0] imm26;
reg ins_add, ins_sub, ins_ori, ins_lw, ins_sw;
reg ins_lui, ins_jal, ins_jr, ins_sll, ins_or;
reg ins_addi, ins_jalr, ins_sllv;
reg [4:0] lag;
reg [31:0] target;
begin
    {opcode, rs, rt, rd, shamt, funct} = IR;
    imm16 = IR[0+: 16];
    imm26 = IR[0+: 26];

    ins_add = (~|opcode) && funct == `funct_add;
    ins_sub = (~|opcode) && funct == `funct_sub;
    ins_ori = opcode == `opcode_ori;
    ins_lw	= opcode == `opcode_lw;
    ins_sw	= opcode == `opcode_sw;
    ins_lui	= opcode == `opcode_lui;
    ins_jal	= opcode == `opcode_jal;
    ins_jr	= (~|opcode) && funct == `funct_jr;
    ins_sll	= (~|opcode) && funct == `funct_sll;
    ins_or  = (~|opcode) && funct == `funct_or;
    ins_addi    = opcode == `opcode_addi;
    ins_jalr    = (~|opcode) && funct == `funct_jalr;
    ins_sllv    = (~|opcode) && funct == `funct_sllv;

    target = (
        |{ins_add, ins_sub, ins_sll, ins_or, ins_jalr, ins_sllv}    ? 
            32'b1 << rd :
        |{ins_ori, ins_lw, ins_lui, ins_addi}   ? 
            32'b1 << rt :
        |{ins_jal}  ? 
            32'b1 << 5'd31 :
        // default
            32'd0 // regard as not writing
    );
    lag = (
        |{ins_jal, ins_jalr}  ? 
            5'd1 :
        |{ins_add, ins_sub, ins_ori, ins_lui, ins_sll, ins_or, ins_addi, ins_sllv} ? 
            5'd2 :
        |{ins_lw} ?
            5'd3 :
        // default
            5'd0
    );

    issue_promise = {lag, target, 32'd0};
end
endfunction

function [36:0] update(input [36:0] origin, input [`PRMS_LEN - 1:0] promise);
reg [4:0] obj, lag;
reg [31:0] target, val;
begin
    {lag, target, val} = promise[0+:69];
    // target == 32'd0 : promise no writing
    obj = origin[0+:5];
    update = (
        lag == 5'd0                 // data promise is ready
        && obj != 5'd0           // promise is valid
        && target[obj] ?
            {val, obj} : origin
    );
end
endfunction

function [4:0] get_bit(input [31:0] x);
integer i;
reg [4:0] res;
begin
    res = 5'd0;
    for (i = 1; i < 32; i = i + 1)
        if (x[i]) res = i[0+:5];
    get_bit = res;
end
endfunction

// ==================== END FUNCTIONS ====================
// =======================================================

// ==================== SIGNALS ====================
// =================================================

// Control signals for pipeline regs and PC
wire FD_en, FD_clr;
wire DE_en, DE_clr;
wire EM_en, EM_clr;
wire MW_en, MW_clr;

wire PC_en;
wire stall;
wire slot_clr;

// datas @F
wire [31:0] pc, pc4, pc8, ins;

// mux @F
wire [1:0] MPC;
wire [31:0] mpc_res;

// pipeline @D
wire [31:0] D_IR, D_pc4, D_pc8;
wire [`PRMS_LEN - 1:0] D_promise;

// split IR@D
wire [5:0] D_opcode, D_funct;
wire [4:0] D_rs, D_rt, D_rd, D_shamt;
wire [15:0] D_imm16;
wire [25:0] D_imm26;

// data @D
wire [31:0] RF_RD1, RF_RD2, EXT_E32, NPC_NPC;
wire [31:0] fwD_RD1, fwD_RD2;

// controls @D
wire EXT_sign, zero;
wire [1:0] NPC_sel;

// pipeline @E
wire [31:0] E_IR, E_E32, E_RD1, E_RD2, E_pc8;
wire [`PRMS_LEN - 1:0] E_promise;

// split IR@E
wire [5:0] E_opcode, E_funct;
wire [4:0] E_rs, E_rt, E_rd, E_shamt;
wire [15:0] E_imm16;
wire [25:0] E_imm26;

// data @E
wire [31:0] AO;
wire [31:0] fwE_RD1, fwE_RD2;

// controls @E
wire [4:0] ALU_Mod;

// mux @E
wire [1:0] MALUA, MALUB;
wire [31:0] malua_res, malub_res;

// pipeline@M
wire [31:0] M_IR, M_RD2, M_AO, M_pc8;
wire [`PRMS_LEN - 1:0] M_promise;

// split IR@M
wire [5:0] M_opcode, M_funct;
wire [4:0] M_rs, M_rt, M_rd, M_shamt;
wire [15:0] M_imm16;
wire [25:0] M_imm26;

// controls @M
wire [1:0] DM_Mod;
wire DM_WE, DM_sign;

// data @M
wire [31:0] DM_DR;
wire [31:0] fwM_RD2;

// pipeline@W
wire [31:0] W_IR, W_AO, W_DR, W_pc8;
wire [`PRMS_LEN - 1:0] W_promise;


// ==================== END SIGNALS ====================
// =====================================================

STALL STALL(
    .IR(D_IR), .E_promise(E_promise), .M_promise(M_promise), .W_promise(W_promise),
    .stall(stall)
);

assign {
    FD_en, DE_en, EM_en, MW_en, 
    FD_clr, DE_clr, EM_clr, MW_clr, 
    PC_en
} = {
    ~stall, 1'b1, 1'b1, 1'b1,
    ~stall & slot_clr, stall, 1'b0, 1'b0,
    ~stall
};

assign pc4 = pc + 32'd4;
assign pc8 = pc + 32'd8;

assign mpc_res = (
    MPC == 2 ? 
        fwD_RD1 :
    MPC == 1 ? 
        NPC_NPC :
        pc4
);

// modules @F
PC PC(.pc(pc), .npc(mpc_res), .clk(clk), .reset(reset), .en(PC_en));
IM mdl_IM(.pc(pc), .instr(ins));


// ==================== D LEVEL ====================

FDreg FDreg(
    .clk(clk), .reset(reset), .en(FD_en), .clr(FD_clr),
    .F_IR(ins), .F_pc4(pc4), .F_pc8(pc8), 
    .F_promise(issue_promise(ins)),
    .D_IR(D_IR), .D_pc4(D_pc4), .D_pc8(D_pc8), .D_promise(D_promise)
);

assign {D_opcode, D_rs, D_rt, D_rd, D_shamt, D_funct} = D_IR;
assign D_imm16 = D_IR[0+:16];
assign D_imm26 = D_IR[0+:26];

assign fwD_RD1 = 
    update(update(update({RF_RD1, D_rs}, W_promise), M_promise), E_promise) >> 5;
assign fwD_RD2 = 
    update(update(update({RF_RD2, D_rt}, W_promise), M_promise), E_promise) >> 5;

DCtrl DCtrl(
    .IR(D_IR), .RD1(fwD_RD1), .RD2(fwD_RD2),
    .EXT_sign(EXT_sign), .NPC_sel(NPC_sel), .MPC(MPC),
    .slot_clr(slot_clr), .zero(zero)
);

// modules @D
RF RF(
    .clk(clk), .reset(reset),
    .A1(D_rs), .A2(D_rt), 
    .RD1(RF_RD1), .RD2(RF_RD2),
    // from W:
        .WE(|W_promise[32+:32]),
        .this_PC(W_pc8 - 32'd8), 
        .A3(get_bit(W_promise[32+:32])),
        .WD(W_promise[0+:32])
);

EXT EXT(.imm16(D_imm16), .sign(EXT_sign), .E32(EXT_E32));
NPC NPC(
    .pc4(D_pc4), .imm16(D_imm16), .imm26(D_imm26),
    .NPC_sel(NPC_sel),
    .npc(NPC_NPC)
);

// ==================== E LEVEL ====================

DEreg DEreg(
    .clk(clk), .reset(reset), .en(DE_en), .clr(DE_clr),
    .D_IR(D_IR), .D_E32(EXT_E32), .D_RD1(fwD_RD1), .D_RD2(fwD_RD2), 
    .D_pc8(D_pc8), 
    .D_promise(D_promise),
    .E_IR(E_IR), .E_E32(E_E32), .E_RD1(E_RD1), .E_RD2(E_RD2), 
    .E_pc8(E_pc8), .E_promise(E_promise)
);

assign {E_opcode, E_rs, E_rt, E_rd, E_shamt, E_funct} = E_IR;
assign E_imm16 = E_IR[0+:16];
assign E_imm26 = E_IR[0+:26];

assign fwE_RD1 = 
    update(update({E_RD1, E_rs}, W_promise), M_promise) >> 5;
assign fwE_RD2 = 
    update(update({E_RD2, E_rt}, W_promise), M_promise) >> 5;

assign malua_res = (
    MALUA == 1 ?
        {{27{1'b0}}, E_shamt} :
        fwE_RD1
);
assign malub_res = (
    MALUB == 1 ?
        E_E32 :
        fwE_RD2
);

ECtrl ECtrl(.IR(E_IR), .ALU_Mod(ALU_Mod), .MALUA(MALUA), .MALUB(MALUB));

// modules @E
ALU ALU(
    .A(malua_res),
    .B(malub_res),
    .Mod(ALU_Mod), .C(AO)
);


// ==================== M LEVEL ====================

EMreg EMreg(
    .clk(clk), .reset(reset), .en(EM_en), .clr(EM_clr),
    .E_IR(E_IR), .E_RD2(fwE_RD2), .E_AO(AO), .E_pc8(E_pc8),
    .E_promise(E_promise),
    .M_IR(M_IR), .M_RD2(M_RD2), .M_AO(M_AO), .M_pc8(M_pc8), .M_promise(M_promise)
);

assign {M_opcode, M_rs, M_rt, M_rd, M_shamt, M_funct} = M_IR;
assign M_imm16 = M_IR[0+:16];
assign M_imm26 = M_IR[0+:26];

MCtrl MCtrl(.IR(M_IR), .DM_WE(DM_WE), .DM_Mod(DM_Mod), .DM_sign(DM_sign));

assign fwM_RD2 =
    update({M_RD2, M_rt}, W_promise) >> 5;

// modules @M
DM DM(
    .clk(clk), .reset(reset), .this_PC(M_pc8 - 32'd8),
    .Addr(M_AO), .WD(fwM_RD2), 
    .WE(DM_WE), .Mod(DM_Mod), .sign(DM_sign), 
    .RD(DM_DR)
);

// ==================== W LEVEL ====================


MWreg MWreg(
    .clk(clk), .reset(reset), .en(MW_en), .clr(MW_clr),
    .M_IR(M_IR), .M_AO(M_AO), .M_DR(DM_DR), .M_pc8(M_pc8),
    .M_promise(M_promise),
    .W_IR(W_IR), .W_AO(W_AO), .W_DR(W_DR), .W_pc8(W_pc8), .W_promise(W_promise)
);

endmodule