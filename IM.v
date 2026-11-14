`include "constants.vh"
`include "decode.vh"

module IM (
	input [31:0] 	pc,
	output [31:0]	instr
);

reg [31:0] codes[0:4095];

initial begin
	$readmemh("code.txt", codes);
end

wire [31:0] PCminus;
wire [11:0] index;
assign PCminus = pc - 32'h0000_3000;
assign index = PCminus[13:2];
assign instr = codes[index];
endmodule