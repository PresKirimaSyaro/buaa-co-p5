`include "constants.vh"
`include "decode.vh"

module RF (
    input [4:0]     A1,
    input [4:0]     A2,
    input [4:0]     A3,
    input [31:0]    WD,
    input           WE,
    output [31:0]   RD1,
    output [31:0]   RD2,

    input   clk,
    input   reset,

	input [31:0]	this_PC
);

reg [31:0] r[0:31];

integer i;
always @(posedge clk) begin
	if (reset) begin
		for (i = 0; i < 32; i = i + 1) 
			r[i] <= 32'd0;
	end
	else begin
		if (WE && |A3) begin
			r[A3] <= WD;
			$display("%d@%h: $%d <= %h", $time, this_PC, A3, WD);
		end
	end
end

assign RD1 = r[A1];
assign RD2 = r[A2];
endmodule