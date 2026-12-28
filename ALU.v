`include "constants.vh"
`include "decode.vh"

module ALU (
	input [31:0]		A,
	input [31:0]		B,
	input [4:0]			Mod,
	output reg [31:0]	C,
	output reg			overflow
);

reg [32:0] res33;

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

	case (Mod)
		`alu_add: begin
			res33 = {A[31], A} + {B[31], B};
			overflow = res33[32] ^ res33[31];
		end
		`alu_sub: begin
			res33 = {A[31], A} - {B[31], B};
			overflow = res33[32] ^ res33[31];
		end
		default: begin
			res33 = 33'd0;
			overflow = 1'b0;
		end
	endcase
end

endmodule