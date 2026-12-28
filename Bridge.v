module Bridge(
    input [31:0]        pr_addr,
    input [31:0]        pr_wdata,
    input [3:0]         pr_byteen,
    input [1:0]         pr_readsize,
    output reg [31:0]   pr_rdata,

    output [31:0]       dev_addr,
    output [31:0]       dev_wdata,

    input [31:0]        dm_rdata,
    output [3:0]        dm_byteen,

    input [31:0]        timer0_rdata,
    output              timer0_we,

    input [31:0]        timer1_rdata,
    output              timer1_we,

    output [3:0]        int_byteen,

    output [3:0]        hit,
    output              nothisway,
    output              yomudake
);

assign dev_addr  = pr_addr;
assign dev_wdata = pr_wdata;

assign hit = {
	32'h0000_7f20 <= pr_addr && pr_addr <= 32'h0000_7f23,	// 3: hit int
	32'h0000_7f10 <= pr_addr && pr_addr <= 32'h0000_7f1b,	// 2: hit timer1
	32'h0000_7f00 <= pr_addr && pr_addr <= 32'h0000_7f0b,	// 1: hit timer0
	pr_addr <= 32'h0000_2fff								// 0: hit dm
};

wire [31:0] addr_base = (
	hit[0] ? 32'h0000_0000 :
	hit[1] ? 32'h0000_7f00 :
	hit[2] ? 32'h0000_7f10 :
	hit[3] ? 32'h0000_7f20 :
	32'h0
);
wire [31:0] offset = pr_addr - addr_base;

wire is_write = |pr_byteen;
wire is_read  = |pr_readsize;

assign nothisway = (
	|{hit[1], hit[2]} ?
		is_write && pr_byteen != 4'b1111 || is_read && pr_readsize != 2'b11 :
	1'b0
);

assign yomudake = is_write && (
	|{hit[1], hit[2]} ? 
		32'h8 <= offset && offset < 32'hb :
	// default:
		0
);

assign dm_byteen =
    hit[0] ? pr_byteen : 4'b0000;
assign timer0_we =
    hit[1] && is_write && !nothisway && !yomudake;
assign timer1_we =
    hit[2] && is_write && !nothisway && !yomudake;
assign int_byteen =
    hit[3] ? pr_byteen : 4'b0000;

always @(*) begin
case (hit)
        4'b0001: pr_rdata = dm_rdata;
        4'b0010: pr_rdata = timer0_rdata;
        4'b0100: pr_rdata = timer1_rdata;
        4'b1000: pr_rdata = 32'b0;
        default: pr_rdata = 32'b0;
    endcase
end

endmodule