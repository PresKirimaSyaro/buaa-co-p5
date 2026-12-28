module mips(
    input clk,
    input reset,

    input interrupt,
    output [31:0] macroscopic_pc,

    output [31:0] i_inst_addr,
    input  [31:0] i_inst_rdata,

    output [31:0] m_data_addr,
    input  [31:0] m_data_rdata,
    output [31:0] m_data_wdata,
    output [3:0]  m_data_byteen,

    output [31:0] m_int_addr,
    output [3:0]  m_int_byteen,

    output [31:0] m_inst_addr,

    output        w_grf_we,
    output [4:0]  w_grf_addr,
    output [31:0] w_grf_wdata,
    output [31:0] w_inst_addr
);

wire [31:0] dev_addr, dev_wdata;

wire [31:0] timer0_rdata;
wire timer0_we;
wire timer0_irq;

wire [31:0] timer1_rdata;
wire timer1_we;
wire timer1_irq;

wire [31:0] cpu_addr, cpu_rdata, cpu_wdata;
wire [3:0] cpu_byteen;
wire [1:0] cpu_readsize;

wire [3:0] hit;
wire nothisway;
wire yomudake;

Bridge Bridge(
    .pr_addr(cpu_addr),
    .pr_wdata(cpu_wdata),
    .pr_byteen(cpu_byteen),
    .pr_readsize(cpu_readsize),
    .pr_rdata(cpu_rdata),

    .dev_addr(dev_addr),
    .dev_wdata(dev_wdata),

    .dm_rdata(m_data_rdata),
    .dm_byteen(m_data_byteen),

    .timer0_rdata(timer0_rdata),
    .timer0_we(timer0_we),

    .timer1_rdata(timer1_rdata),
    .timer1_we(timer1_we),

    .int_byteen(m_int_byteen),

    .hit(hit),
    .nothisway(nothisway),
    .yomudake(yomudake)
);

assign m_data_addr  = dev_addr;
assign m_data_wdata = dev_wdata;
assign m_int_addr = dev_addr;

TC timer0(
    .clk(clk),
    .reset(reset),
    .Addr(dev_addr[2+:30]),
    .WE(timer0_we),
    .Din(dev_wdata),
    .Dout(timer0_rdata),
    .IRQ(timer0_irq)
);

TC timer1(
    .clk(clk),
    .reset(reset),
    .Addr(dev_addr[2+:30]),
    .WE(timer1_we),
    .Din(dev_wdata),
    .Dout(timer1_rdata),
    .IRQ(timer1_irq)
);

wire [5:0] hw_int = {
    3'b000,
    interrupt,
    timer1_irq,
    timer0_irq
};

cpu cpu(
	.clk(clk),	.reset(reset),
	.i_inst_addr(i_inst_addr),
	.i_inst_rdata(i_inst_rdata),

	.m_data_rdata(cpu_rdata),
	.m_data_addr(cpu_addr),
	.m_data_wdata(cpu_wdata),
	.m_data_byteen(cpu_byteen),
	.m_data_readsize(cpu_readsize),

	.m_inst_addr(m_inst_addr),
	
	.w_grf_we(w_grf_we),
	.w_grf_addr(w_grf_addr),
	.w_grf_wdata(w_grf_wdata),
	.w_inst_addr(w_inst_addr),

	.hw_int(hw_int),

	.bridge_gunmu(~|hit),
	.bridge_nothisway(nothisway),
	.bridge_yomudake(yomudake)
);

assign macroscopic_pc = m_inst_addr;

endmodule