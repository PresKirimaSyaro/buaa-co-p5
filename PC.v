`include "constants.vh"
`include "decode.vh"

module PC (
	input [31:0] 	    npc,
	output reg [31:0]	pc,

	input 	clk,
	input	reset,
    input   en
);

always @(posedge clk) begin
	if (reset) pc <= 32'h0000_3000;
	else if (en) pc <= npc;
end

endmodule