`include "constants.vh"
`include "decode.vh"

module cpu (
    input clk,
    input reset,
    output [31:0]   i_inst_addr,
    input [31:0]    i_inst_rdata,

    input [31:0]    m_data_rdata,
    output [31:0]   m_data_addr,
    output [31:0]   m_data_wdata,
    output [3:0]    m_data_byteen,
	output [1:0]	m_data_readsize,

    output [31:0]   m_inst_addr,

    output          w_grf_we,
    output [4:0]    w_grf_addr,
    output [31:0]   w_grf_wdata,
    output [31:0]   w_inst_addr,

	input [5:0]		hw_int,
	input bridge_gunmu,
	input bridge_nothisway,
	input bridge_yomudake
);

// ==================== FUNCTIONS ====================
// ===================================================

function [36:0] update(input [36:0] origin, input [`PRMS_LEN - 1:0] promise);
reg [4:0] obj, lag;
reg [31:0] target, val;
begin
    {lag, target, val} = promise[0+:69];
    // target == 32'd0 : promise no writing
    obj = origin[0+:5];
    update = (
        lag == 5'd0				// data promise is ready
        && obj != 5'd0			// promise is valid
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

function [`EINF_LEN-1: 0] throw(input [4:0] set_id, input set_cond, input [`EINF_LEN-1: 0] excinfo);
reg is_bd;
reg [31:0] exc_map;
reg [31:0] ins_pc;
begin
	{is_bd, exc_map, ins_pc} = excinfo;
	throw = {is_bd, exc_map | ({31'b0, set_cond} << set_id), ins_pc};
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

// pipeline @F
wire [`PRMS_LEN - 1:0] F_reg_promise;
wire [`PRMS_LEN - 1:0] F_cp0_promise;
wire [`EINF_LEN - 1:0] F_excinfo;

// datas @F
wire [31:0] pc, pc4, pc8, ins;

// mux @F
wire [1:0] MPC;
wire [31:0] mpc_res;

// pipeline @D
wire [31:0] D_IR, D_pc4, D_pc8;
wire [`PRMS_LEN - 1:0] D_reg_promise;
wire [`PRMS_LEN - 1:0] D_cp0_promise;
wire [`EINF_LEN - 1:0] D_excinfo;

// split IR@D
wire [5:0] D_opcode, D_funct;
wire [4:0] D_rs, D_rt, D_rd, D_shamt;
wire [15:0] D_imm16;
wire [25:0] D_imm26;

// data @D
wire [31:0] RF_RD1, RF_RD2, EXT_E32, D_npc;
wire [31:0] fwD_RD1, fwD_RD2;

// controls @D
wire EXT_sign, zero, has_bd, wakaranai;

// pipeline @E
wire [31:0] E_IR, E_E32, E_RD1, E_RD2, E_pc8;
wire [`PRMS_LEN - 1:0] E_reg_promise;
wire [`PRMS_LEN - 1:0] E_cp0_promise;
wire [`EINF_LEN - 1:0] E_excinfo;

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
wire start, buzy, overflow;

// mux @E
wire [1:0] MALUA, MALUB;
wire [31:0] malua_res, malub_res;

// pipeline@M
wire [31:0] M_IR, M_RD2, M_AO, M_pc8;
wire [`PRMS_LEN - 1:0] M_reg_promise;
wire [`PRMS_LEN - 1:0] M_cp0_promise;
wire [`EINF_LEN - 1:0] M_excinfo;

// split IR@M
wire [5:0] M_opcode, M_funct;
wire [4:0] M_rs, M_rt, M_rd, M_shamt;
wire [15:0] M_imm16;
wire [25:0] M_imm26;

// data @M
wire [31:0] DM_DR;
wire [31:0] fwM_RD2;
wire [`EINF_LEN - 1:0] commit_excinfo;
wire [31:0] CP0_RD, CP0_WD;
wire [4:0] CP0_WAddr, CP0_RAddr;
wire CP0_we, mal_aligned;

// EXC & INT
wire req_int, req_exc, eret;
wire [31:0] EPC, fwD_EPC;

// pipeline@W
wire [31:0] W_IR, W_pc8;
wire [`PRMS_LEN - 1:0] W_reg_promise;


// ==================== END SIGNALS ====================
// =====================================================

STALL STALL(
    .IR(D_IR), .E_reg_promise(E_reg_promise), .M_reg_promise(M_reg_promise), .W_reg_promise(W_reg_promise),
    .E_cp0_promise(E_cp0_promise), .M_cp0_promise(M_cp0_promise),
    .start(start), .buzy(buzy),
    .stall(stall)
);

assign {FD_en, DE_en, EM_en, MW_en} 	= {req_exc | req_int | ~stall, 1'b1, 1'b1, 1'b1};
assign {FD_clr, DE_clr, EM_clr, MW_clr} = {
	req_exc | req_int | (~stall & slot_clr), 
	req_exc | req_int | stall, 
	req_exc | req_int, 
	req_exc | req_int
};
assign PC_en = ~stall | req_exc | req_int;

assign pc4 = pc + 32'd4;
assign pc8 = pc + 32'd8;

assign mpc_res = (
	req_int	? 32'h0000_4180 :
	req_exc ? 32'h0000_4180 :
    MPC == 1 ? D_npc :
    pc4
);

// modules @F
PC PC(.pc(pc), .npc(mpc_res), .clk(clk), .reset(reset), .en(PC_en));
// IM:
    assign i_inst_addr  = pc;
    assign ins = |{pc < 32'h3000 || 32'h6ffc < pc, pc[1:0] != 2'b00} ? 32'd0 : i_inst_rdata;

assign F_excinfo = {has_bd, 32'd0, pc};

ISSUE ISSUE(
    .F_IR(ins), .F_reg_promise(F_reg_promise), .F_cp0_promise(F_cp0_promise)
);

// ==================== D LEVEL ====================

FDreg FDreg(
    .clk(clk), 		.reset(reset), 	.en(FD_en), 	.clr(FD_clr),	.slot_pc(mpc_res),
    .F_IR(ins), 	.F_pc4(pc4), 	.F_pc8(pc8), 
    .D_IR(D_IR), 	.D_pc4(D_pc4), 	.D_pc8(D_pc8), 

	.F_reg_promise(F_reg_promise),	
	.D_reg_promise(D_reg_promise),
    .F_cp0_promise(F_cp0_promise), 
	.D_cp0_promise(D_cp0_promise),

	.F_excinfo(
		throw(`excid_pc_unaligned	, pc[1:0] != 2'b00,
		throw(`excid_pc_outofrange	, pc < 32'h3000 || 32'h6ffc < pc, F_excinfo))
	), 			
	.D_excinfo(D_excinfo)
);

assign {D_opcode, D_rs, D_rt, D_rd, D_shamt, D_funct} = D_IR;
assign D_imm16 = D_IR[0+:16];
assign D_imm26 = D_IR[0+:26];

assign fwD_RD1 = 
    update(update(update({RF_RD1, D_rs}, W_reg_promise), M_reg_promise), E_reg_promise) >> 5;
assign fwD_RD2 = 
    update(update(update({RF_RD2, D_rt}, W_reg_promise), M_reg_promise), E_reg_promise) >> 5;

assign fwD_EPC =
    update(update({EPC, 5'd14}, M_cp0_promise), E_cp0_promise) >> 5;

DCtrl DCtrl(
    .IR(D_IR), 				.RD1(fwD_RD1), 		.RD2(fwD_RD2), 		.D_pc4(D_pc4),		.EPC(fwD_EPC),
    .EXT_sign(EXT_sign), 	.MPC(MPC), 			.D_npc(D_npc),		.slot_clr(slot_clr),
	.zero(zero), 			.has_bd(has_bd),	.wakaranai(wakaranai)
);

// modules @D
RF RF(
    .clk(clk), .reset(reset),
    .A1(D_rs), .A2(D_rt), 
    .RD1(RF_RD1), .RD2(RF_RD2),
    // from W:
        .WE(w_grf_we),
        .this_pc(w_inst_addr), 
        .A3(w_grf_addr),
        .WD(w_grf_wdata)
);

EXT EXT(.imm16(D_imm16), .sign(EXT_sign), .E32(EXT_E32));

// ==================== E LEVEL ====================

DEreg DEreg(
    .clk(clk),		.reset(reset),		.en(DE_en),			.clr(DE_clr),
    .D_IR(D_IR), 	.D_E32(EXT_E32), 	.D_RD1(fwD_RD1), 	.D_RD2(fwD_RD2),	.D_pc8(D_pc8),
	.E_IR(E_IR), 	.E_E32(E_E32), 		.E_RD1(E_RD1), 		.E_RD2(E_RD2),		.E_pc8(E_pc8),
     
    .D_reg_promise(D_reg_promise),
    .E_reg_promise(E_reg_promise),
    .D_cp0_promise(D_cp0_promise),
	.E_cp0_promise(E_cp0_promise),

	.D_excinfo(
		throw(`excid_dco_wakaranai		, wakaranai, 
		throw(`excid_dco_syscall		, (~|D_opcode) && D_funct == `funct_syscall, D_excinfo))
	),
	.E_excinfo(E_excinfo)
);

assign {E_opcode, E_rs, E_rt, E_rd, E_shamt, E_funct} = E_IR;
assign E_imm16 = E_IR[0+:16];
assign E_imm26 = E_IR[0+:26];

assign fwE_RD1 = 
    update(update({E_RD1, E_rs}, W_reg_promise), M_reg_promise) >> 5;
assign fwE_RD2 = 
    update(update({E_RD2, E_rt}, W_reg_promise), M_reg_promise) >> 5;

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
    .IR(E_IR), 			.RD1(fwE_RD1), 		.RD2(fwE_RD2),
    .ALU_Mod(ALU_Mod), 	.MALUA(MALUA), 		.MALUB(MALUB), 		.start(start)
);

// modules @E
ALU ALU(
    .A(malua_res),		.B(malub_res),		.Mod(ALU_Mod), 		.C(AO),
	.overflow(overflow)
);

MDU MDU(
    .start(start), 	.clk(clk), 		.reset(reset), 	.E_IR(E_IR),
    .A(fwE_RD1), 	.B(fwE_RD2),	.LO(LO), 		.HI(HI), 	
	.buzy(buzy),	.reqs(req_exc | req_int)
);


// ==================== M LEVEL ====================

EMreg EMreg(
    .clk(clk),		.reset(reset), 		.en(EM_en), 	.clr(EM_clr),
    .E_IR(E_IR), 	.E_RD2(fwE_RD2), 	.E_AO(AO), 		.E_pc8(E_pc8), 		.E_LO(LO), 		.E_HI(HI),
    .M_IR(M_IR), 	.M_RD2(M_RD2), 		.M_AO(M_AO), 	.M_pc8(M_pc8),

	.E_reg_promise(E_reg_promise),
    .M_reg_promise(M_reg_promise),
    .E_cp0_promise(E_cp0_promise), 
	.M_cp0_promise(M_cp0_promise),

	.E_excinfo(
		throw(`excid_teq_trap		, fwE_RD1 == fwE_RD2,
		throw(`excid_alu_overflow	, overflow, E_excinfo))
	),
	.M_excinfo(M_excinfo)
);

assign {M_opcode, M_rs, M_rt, M_rd, M_shamt, M_funct} = M_IR;
assign M_imm16 = M_IR[0+:16];
assign M_imm26 = M_IR[0+:26];

MCtrl MCtrl(
    .IR(M_IR), .M_RD2(fwM_RD2), .M_AO(M_AO), 
    .M_pc8(M_pc8),
    .m_data_rdata(m_data_rdata),
	.req_int(req_int),
	.reset(reset),

    .DM_DR(DM_DR), 
    .m_data_addr(m_data_addr), 
    .m_data_wdata(m_data_wdata), 
    .m_data_byteen(m_data_byteen),
	.m_data_readsize(m_data_readsize),
	.mal_aligned(mal_aligned)
);

assign fwM_RD2 =
	update({M_RD2, M_rt}, W_reg_promise) >> 5;

// DM:
assign m_inst_addr =
    M_pc8 < 32'd8 ? 32'd0 : M_pc8 - 32'd8;

assign commit_excinfo = 
	throw(`excid_mem_yomudake	, bridge_yomudake, 
	throw(`excid_mem_nothisway	, bridge_nothisway,
	throw(`excid_mem_gunmu		, bridge_gunmu,
	throw(`excid_mem_malaligned	, mal_aligned, M_excinfo))));

assign CP0_we   = |M_cp0_promise[32+:32];
assign CP0_WAddr = get_bit(M_cp0_promise[32+:32]);
assign CP0_RAddr = M_rd;
assign CP0_WD   = M_cp0_promise[0+:32];

CP0 CP0(
	.clk(clk),		.reset(reset),
	.RD(CP0_RD),	.WD(CP0_WD),	.WAddr(CP0_WAddr),		.RAddr(CP0_RAddr),		.WE(CP0_we),		.M_IR(M_IR),
	.M_excinfo(commit_excinfo),		.hw_int(hw_int),
	.EPC(EPC),
	.req_exc(req_exc),
	.req_int(req_int)
);

// ==================== W LEVEL ====================


MWreg MWreg(
    .clk(clk), 		.reset(reset), 	.en(MW_en), 	.clr(MW_clr),
    .M_IR(M_IR), 	.M_pc8(M_pc8),	.M_AO(M_AO), 	.M_DR(DM_DR), 	.M_RE(CP0_RD),
	.W_IR(W_IR),  	.W_pc8(W_pc8),

    .M_reg_promise(M_reg_promise),
    .W_reg_promise(W_reg_promise)
);

assign w_grf_we		= |W_reg_promise[32+:32] & ~reset;
assign w_grf_addr   = get_bit(W_reg_promise[32+:32]);
assign w_grf_wdata	= W_reg_promise[0+:32];
assign w_inst_addr	= W_pc8 - 32'd8;

endmodule