`include "constants.vh"
`include "decode.vh"

module DM (
	input [31:0]		Addr,
	input [31:0]		WD,
	input				WE,
	input [1:0]			Mod,
	input				sign,
	output reg [31:0]	RD,
	
	input	clk,
	input	reset,

	input [31:0]	this_PC
);

reg [31:0] mem[0:3072];

wire [11:0] word_addr;
wire [1:0] 	byte_code;

assign {word_addr, byte_code} = Addr[0+:14];

integer i;
always @(posedge clk) begin
	if (reset) begin
		for (i = 0; i < 3072; i = i + 1)	
			mem[i] <= 32'd0;
	end
	else begin
		if (WE) begin
			case (Mod)
				`dm_by_word: begin
					$display("%d@%h: *%h <= %h", $time, this_PC, Addr, WD);
					mem[word_addr] <= WD;
				end
				`dm_by_hfwd: begin
					mem[word_addr][{byte_code[1], 4'b0000} +: 16] <= WD[0+:16];
				end
				`dm_by_byte: begin
					mem[word_addr][{byte_code, 3'b000} +: 8] <= WD[0+:8];
				end
				default:;

			endcase
		end
	end
end

reg [15:0]	hfwd_RD;
reg [7:0]	byte_RD;
always @(*) begin
	case (Mod)
		`dm_by_word: begin
			hfwd_RD = 0;
			byte_RD = 0;
			RD 		= mem[word_addr];
		end

		`dm_by_hfwd: begin
			hfwd_RD = mem[word_addr][{byte_code[1], 4'b0000} +: 16];
			byte_RD = 0;
			RD = {
				{16{sign & hfwd_RD[15]}},
				hfwd_RD
			};
		end
		`dm_by_byte: begin
			hfwd_RD = 0;
			byte_RD = mem[word_addr][{byte_code, 3'b000} +: 8];
			RD = {
				{24{sign & byte_RD[7]}},
				byte_RD
			};
		end
	endcase
end
endmodule