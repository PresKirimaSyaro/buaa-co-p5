`include "constants.vh"
`include "decode.vh"

module ISSUE (
	input [31:0]				F_IR,
	output [`PRMS_LEN - 1:0]	F_reg_promise,
    output [`PRMS_LEN - 1:0]    F_cp0_promise
);
`DECODE_INSTRUCTIONS(F_IR)

wire [31:0] target = (
    |{cla_rcal, ins_sll, ins_jalr, ins_mflo, ins_mfhi}    ? 
        32'b1 << rd :
    |{cla_ical, cla_load, ins_lui, ins_mfc0}   ? 
        32'b1 << rt :
    |{ins_jal}  ? 
        32'b1 << 5'd31  :
    // default
        32'd0 // regard as not writing
);

wire [4:0] lag = (
    |{ins_jal, ins_jalr}  ? 
        5'd1 :
    |{cla_rcal, cla_ical, ins_lui, ins_sll, ins_mflo, ins_mfhi} ? 
        5'd2 :
    |{cla_load, ins_mfc0} ?
        5'd3 :
    // default
        5'd0
);

assign F_reg_promise = {lag, target, 32'd0};

// CP0 only accepts software writes to SR and EPC.
assign F_cp0_promise = (rd == 5'd12 || rd == 5'd14) ? (
	ins_mtc0 ? 
		{5'd1, (32'd1 << rd), 32'd0} :
		{5'b0, 32'b0, 32'b0}
) : {5'b0, 32'b0, 32'b0};

endmodule