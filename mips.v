`include "constants.vh"
`include "decode.vh"

module mips (
    input clk,
    input reset,
    output [31:0]   i_inst_addr,
    input [31:0]    i_inst_rdata,
    input [31:0]    m_data_rdata,
    output [31:0]   m_data_addr,
    output [31:0]   m_data_wdata,
    output [3:0]    m_data_byteen,
    output [31:0]   m_inst_addr,
    output          w_grf_we,
    output [4:0]    w_grf_addr,
    output [31:0]   w_grf_wdata,
    output [31:0]   w_inst_addr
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

reg ins_lui, ins_jal, ins_jr, ins_sll, ins_jalr;

reg cla_rcal;   // (rs: 1, rt: 1) -> rd: 2
reg ins_add, ins_sub, ins_sllv, ins_or, ins_and, ins_slt, ins_sltu;

reg cla_ical;   // (rs: 1, ext32) -> rd: 2 
reg ins_addi, ins_ori, ins_andi;

reg cla_load;   // (rs: 1, ext32) -> rd: 3
reg ins_lb, ins_lbu, ins_lh, ins_lhu, ins_lw;

reg cla_save;   // (rs: 1, rt: 2)
reg ins_sb, ins_sh, ins_sw;

reg cla_mudv;
reg ins_mult, ins_multu, ins_div, ins_divu;
reg ins_mfhi, ins_mflo, ins_mthi, ins_mtlo;

reg ins_jap;

reg [4:0] lag;
reg [31:0] target;
begin
    {opcode, rs, rt, rd, shamt, funct} = IR;
    imm16 = IR[0+: 16];
    imm26 = IR[0+: 26];

    ins_add = (~|opcode) && funct == `funct_add;
    ins_sub = (~|opcode) && funct == `funct_sub;
    ins_or  = (~|opcode) && funct == `funct_or;
    ins_sllv    = (~|opcode) && funct == `funct_sllv;
    ins_and = (~|opcode) && funct == `funct_and;
    ins_slt = (~|opcode) && funct == `funct_slt;
    ins_sltu    = (~|opcode) && funct == `funct_sltu;
    cla_rcal = |{ins_add, ins_sub, ins_or, ins_sllv, ins_and, ins_slt, ins_sltu};

    ins_ori = opcode == `opcode_ori;
    ins_addi    = opcode == `opcode_addi;
    ins_andi    = opcode == `opcode_andi;
    cla_ical = |{ins_ori, ins_addi, ins_andi};

    ins_lb	= opcode == `opcode_lb;
    ins_lbu	= opcode == `opcode_lbu;
    ins_lh	= opcode == `opcode_lh;
    ins_lhu	= opcode == `opcode_lhu;
    ins_lw	= opcode == `opcode_lw;
    cla_load = |{ins_lb, ins_lbu, ins_lh, ins_lhu, ins_lw};

    ins_sb	= opcode == `opcode_sb;
    ins_sh	= opcode == `opcode_sh;
    ins_sw	= opcode == `opcode_sw;
    cla_save = |{ins_sb, ins_sh, ins_sw};

    ins_lui	= opcode == `opcode_lui;
    ins_jal	= opcode == `opcode_jal;
    ins_jr	= (~|opcode) && funct == `funct_jr;
    ins_sll	= (~|opcode) && funct == `funct_sll;
    ins_jalr    = (~|opcode) && funct == `funct_jalr;

    ins_mult    = (~|opcode) && funct == `funct_mult ;
    ins_multu   = (~|opcode) && funct == `funct_multu;
    ins_div     = (~|opcode) && funct == `funct_div  ;
    ins_divu    = (~|opcode) && funct == `funct_divu ;
    ins_mflo    = (~|opcode) && funct == `funct_mflo ;
    ins_mfhi    = (~|opcode) && funct == `funct_mfhi ;
    ins_mtlo    = (~|opcode) && funct == `funct_mtlo ;
    ins_mthi    = (~|opcode) && funct == `funct_mthi ;
    cla_mudv    = |{ins_mult, ins_multu, ins_div, ins_divu};

    ins_jap     = opcode == `opcode_jap;
    

    target = (
        |{cla_rcal, ins_sll, ins_jalr, ins_mflo, ins_mfhi}    ? 
            32'b1 << rd :
        |{cla_ical, cla_load, ins_lui}   ? 
            32'b1 << rt :
        |{ins_jal}  ? 
            32'b1 << 5'd31  :
        ins_jap     ?
            32'b1 << 5'd29  :
        // default
            32'd0 // regard as not writing
    );
    lag = (
        |{ins_jal, ins_jalr}  ? 
            5'd1 :
        |{cla_rcal, cla_ical, ins_lui, ins_sll, ins_mflo, ins_mfhi} ? 
            5'd2 :
        |{cla_load, ins_jap} ?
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
wire [31:0] RF_RD1, RF_RD2, EXT_E32, D_npc;
wire [31:0] fwD_RD1, fwD_RD2;

// controls @D
wire EXT_sign, zero;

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
wire [31:0] fwE_RD1, fwE_RD2, HI, LO;

// controls @E
wire [4:0] ALU_Mod;
wire start, buzy;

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

// data @M
wire [31:0] DM_DR;
wire [31:0] fwM_RD2;

// pipeline@W
wire [31:0] W_IR, W_AO, W_DR, W_pc8;
wire [`PRMS_LEN - 1:0] W_promise;

wire [31:0] RF_V29, fwD_V29;
wire [31:0] E_V29, fwE_V29;
wire [31:0] M_V29, fwM_V29;


// ==================== END SIGNALS ====================
// =====================================================

STALL STALL(
    .IR(D_IR), .E_promise(E_promise), .M_promise(M_promise), .W_promise(W_promise),
    .start(start), .buzy(buzy),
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
    MPC == 1 ? D_npc :
    pc4
);

// modules @F
PC PC(.pc(pc), .npc(mpc_res), .clk(clk), .reset(reset), .en(PC_en));
// IM:
    assign i_inst_addr  = pc;
    assign ins = i_inst_rdata;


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
assign fwD_V29 =
    update(update(update({RF_V29, 5'd29}, W_promise), M_promise), E_promise) >> 5;

DCtrl DCtrl(
    .IR(D_IR), .RD1(fwD_RD1), .RD2(fwD_RD2), .D_pc4(D_pc4),
    .EXT_sign(EXT_sign), .MPC(MPC), .D_npc(D_npc),
    .slot_clr(slot_clr), .zero(zero)
);

// modules @D
RF RF(
    .clk(clk), .reset(reset),
    .A1(D_rs), .A2(D_rt), 
    .RD1(RF_RD1), .RD2(RF_RD2), .V29(RF_V29),
    // from W:
        .WE(w_grf_we),
        .this_PC(w_inst_addr), 
        .A3(w_grf_addr),
        .WD(w_grf_wdata)
);

EXT EXT(.imm16(D_imm16), .sign(EXT_sign), .E32(EXT_E32));

// ==================== E LEVEL ====================

DEreg DEreg(
    .clk(clk), .reset(reset), .en(DE_en), .clr(DE_clr),
    .D_IR(D_IR), .D_E32(EXT_E32), .D_RD1(fwD_RD1), .D_RD2(fwD_RD2), .D_V29(fwD_V29),
    .D_pc8(D_pc8), 
    .D_promise(D_promise),
    .E_IR(E_IR), .E_E32(E_E32), .E_RD1(E_RD1), .E_RD2(E_RD2), .E_V29(E_V29),
    .E_pc8(E_pc8), .E_promise(E_promise)
);

assign {E_opcode, E_rs, E_rt, E_rd, E_shamt, E_funct} = E_IR;
assign E_imm16 = E_IR[0+:16];
assign E_imm26 = E_IR[0+:26];

assign fwE_RD1 = 
    update(update({E_RD1, E_rs}, W_promise), M_promise) >> 5;
assign fwE_RD2 = 
    update(update({E_RD2, E_rt}, W_promise), M_promise) >> 5;
assign fwE_V29 =
    update(update({E_V29, 5'd29}, W_promise), M_promise) >> 5;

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

ECtrl ECtrl(
    .IR(E_IR), .RD1(fwE_RD1), .RD2(fwE_RD2),
    .ALU_Mod(ALU_Mod), .MALUA(MALUA), .MALUB(MALUB), .start(start)
);

// modules @E
ALU ALU(
    .A(malua_res),
    .B(malub_res),
    .Mod(ALU_Mod), .C(AO)
);

MDU MDU(
    .start(start), .clk(clk), .reset(reset), .E_IR(E_IR),
    .A(fwE_RD1), .B(fwE_RD2),
    .LO(LO), .HI(HI), .buzy(buzy)
);


// ==================== M LEVEL ====================

EMreg EMreg(
    .clk(clk), .reset(reset), .en(EM_en), .clr(EM_clr),
    .E_IR(E_IR), .E_RD2(fwE_RD2), .E_AO(AO), .E_pc8(E_pc8), .E_LO(LO), .E_HI(HI),
    .E_V29(fwE_V29),
    .E_promise(E_promise),
    .M_IR(M_IR), .M_RD2(M_RD2), .M_AO(M_AO), .M_pc8(M_pc8), .M_promise(M_promise),
    .M_V29(M_V29)
);

assign {M_opcode, M_rs, M_rt, M_rd, M_shamt, M_funct} = M_IR;
assign M_imm16 = M_IR[0+:16];
assign M_imm26 = M_IR[0+:26];

MCtrl MCtrl(
    .IR(M_IR), .M_RD2(fwM_RD2), .M_AO(M_AO), 
    .M_V29(fwM_V29), .M_pc8(M_pc8),
    .m_data_rdata(m_data_rdata),
    
    .DM_DR(DM_DR), 
    .m_data_addr(m_data_addr), 
    .m_data_wdata(m_data_wdata), 
    .m_data_byteen(m_data_byteen)
);

assign fwM_RD2 =
    update({M_RD2, M_rt}, W_promise) >> 5;
assign fwM_V29 =
    update({M_V29, 5'd29}, W_promise) >> 5;

// DM:
    assign m_inst_addr = M_pc8 - 32'd8;

// ==================== W LEVEL ====================


MWreg MWreg(
    .clk(clk), .reset(reset), .en(MW_en), .clr(MW_clr),
    .M_IR(M_IR), .M_AO(M_AO), .M_DR(DM_DR), .M_pc8(M_pc8), .M_V29(fwM_V29),
    .M_promise(M_promise),
    .W_IR(W_IR), .W_AO(W_AO), .W_DR(W_DR), .W_pc8(W_pc8), .W_promise(W_promise)
);

assign w_grf_we     = |W_promise[32+:32];
assign w_grf_addr   = get_bit(W_promise[32+:32]);
assign w_grf_wdata  = W_promise[0+:32];
assign w_inst_addr  = W_pc8 - 32'd8;

endmodule