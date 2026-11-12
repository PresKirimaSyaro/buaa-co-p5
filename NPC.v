`include "constants.vh"

module NPC (
    input [31:0]    	pc4,
    input [15:0]    	imm16,
    input [25:0]    	imm26,
    input           	zero,
    input [1:0]     	NPC_sel,
    output reg [31:0]	npc
);

wire [31:0] ext16;
assign ext16 = {
    {14{imm16[15]}},
    imm16,
    2'b00
};

always @(*) begin
	case (NPC_sel)
		`npc_imm16:	npc = pc4 + ({32{zero}} & ext16);
		`npc_imm26: npc = {
			pc4[31-: 4],
			imm26,
			2'b00
		};
        default:
            npc = 32'd0;
	endcase
end

endmodule