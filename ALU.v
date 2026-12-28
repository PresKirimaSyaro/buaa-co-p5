`include "constants.vh"
`include "decode.vh"

module ALU (
	input [31:0]	A,
	input [31:0]	B,
	input [4:0]		Mod,
	output reg [31:0]	C
);

always @(*) begin
	case (Mod) 
		`alu_add:	C = A + B;
		`alu_sub: 	C = A - B;
		`alu_or:	C = A | B;
		`alu_lui:	C = {B[15:0], {16{1'b0}}};
		`alu_sll:	C = B << A[0+:5];
        `alu_and:   C = A & B;
        `alu_slt:   C = ($signed(A) < $signed(B));
        `alu_sltu:  C = (A < B);
		default:
			C = 32'd0;
	endcase
end

endmodule